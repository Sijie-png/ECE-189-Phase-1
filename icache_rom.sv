`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
//wrapper around Block Memory Generator for i-Cache (ROM)
// Notes:
//   - Width = 32 bits per instruction
//   - Depth = 32 words (may change later)
//   - Read latency = 1 (BRAM primitive output register ON)
//////////////////////////////////////////////////////////////////////////////////
module icache_rom (
  input  logic        clk_i,
  input  logic        en_i,          // tie to 1'b1 or gate with fetch enable
  input  logic [4:0]  addr_i,        // 32 words = 5 bits
  output logic [31:0] instr_o
);
  // BMGEN IP wrapper created by Vivado (OOC)
  // IMPORTANT: instance/module name must match your IP's Component Name
  icache_bram u_bram (
    .clka  (clk_i),
    .ena   (en_i),
    .addra (addr_i),
    .douta (instr_o)
  );
endmodule
