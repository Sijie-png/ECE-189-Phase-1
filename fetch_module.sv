`timescale 1ns / 1ps
// Description: Fetch one instruction at a time from i-cache ROM.
//              ROM read latency = 1 cycle. Skid buffer decouples downstream.
// Notes:
//   - ROM depth = 32 words -> addr = pc[5:2]
//   - Outputs use ready/valid from skid buffer
//////////////////////////////////////////////////////////////////////////////////
import buffer_pkgs::*;   // brings fetch_t {pc,instr}

module fetch #(
    parameter int DEPTH = 32, //represents # of instructions 
    parameter type F = fetch_t
)(
    input  logic        clk_i,
    input  logic        reset_i,
    
    // downstream (fetch -> decode)
    output logic        valid_cons_o,
    input  logic        ready_cons_i,
    output F      data_o,
    
    // redirect control (branch/jump)
    input  logic        redirect_i,
    input  logic [31:0] redirect_pc_i
);

  // ==============================
  // PC and ROM interface (lat=1)
  // ==============================
    logic [31:0] pc_now, pc_next;  //pc_d is next, pc_q is now
    localparam int DBITS = $clog2(DEPTH)-1;
    // address into 32x32 ROM: drop bottom 2 bits, keep 5 -> pc[6:2]
    //goes into rom
    logic [DBITS:0]  rom_addr = pc_now[DBITS+2:2];
    logic [31:0] rom_instr;
    
    // i-cache ROM instance (BMGEN wrapper)
    icache_rom f_icache (
        .clk  (clk_i),
        .en   (1'b1),       // keep enabled; we control flow with skid ready
        .addr (rom_addr),
        .instr(rom_instr) //get instr from f_icache
    );
    
    // align PC with ROM data (read latency = 1)
    logic [31:0] pc_stage_now;    // PC associated with rom_instr
    logic        have_beat_q;   // beat valid at ROM output stage //do we have the PC?
    
    // Backpressure from skid (use this to hold PC)
    logic skid_ready_in;        // 1: skid can accept a new beat this cycle
    
    //computes next PC
    always_comb begin
        pc_next = pc_now;
        if (redirect_i) 
            pc_next = redirect_pc_i;
        else            
            pc_next = pc_now + 32'd4; //default pc+4
    end
    
    // -----------------------------------------------
    // Issue read each cycle only if skid can accept.
    // This creates a single-entry elastic stage in front
    // of the skid (pc_stage_q/instr from ROM).
    // -----------------------------------------------
    always_ff @(posedge clk_i) begin
        if (reset_i) begin
            pc_now        <= 32'h0000_0000;
            pc_stage_now  <= 32'h0000_0000;
            have_beat_q <= 1'b0;
        end else begin
        // advance PC only when the skid can accept a new beat
            if (skid_ready_in) begin
                pc_now <= pc_next;
            end
            // capture PC that aligns with rom_instr (1-cycle later)
            pc_stage_now <= pc_now;
            
            // generate a valid beat every time we advanced PC last cycle
            // i.e., when skid_ready_in was 1 in the previous cycle.
            // Simple approach: have_beat_q mirrors skid_ready_in delayed by 1.
            //have_beat_q basically indicates that rom output is valid/aligned with pc_stage_now, acts as valid_in into skid buffer
            have_beat_q <= skid_ready_in;
        end
    end
    
    // ======================================
    // Instr and pc that send to skid
    // ======================================
    F   data_to_skid;
    assign data_to_skid.pc    = pc_stage_now;
    assign data_to_skid.instr = rom_instr;
    
    // Skid outputs
    F skid_data_out;
    logic skid_valid_out;
    
    // Push into skid only when we actually have a ROM beat
    // (have_beat_q is the "valid_in" for the skid)
    skid_buffer_revised #(
        .T(fetch_t)
    ) u_fetch_skid (
        .clk(clk_i),
        .reset(reset_i),
        // upstream (fetch -> skid)
        .valid_in(have_beat_q),
        .ready_in(skid_ready_in),
        .data_in(data_to_skid),
        // downstream (skid -> decode)
        .valid_out(skid_valid_out),
        .ready_out(ready_cons_i),
        .data_out(skid_data_out)
    );
    //at start of clock cycle: have pc, skid buffer status
    //at end of every clock cycle: 
        //get instr corresp to PC
        //increment pc accordingly
        //have_beat_q matches skid buffer status at start of cycle 
    
    // Export skid as our interface
    assign valid_cons_o = skid_valid_out;
    assign data_o  = skid_data_out;
    
endmodule
