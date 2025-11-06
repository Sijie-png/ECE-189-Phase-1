`timescale 1ns / 1ps
import buffer_pkgs::*;

module decode_module #(
    parameter type F = fetch_t,
    parameter type D = decode_t
)(
    input logic clk_i,
    input logic reset_i,
    
    //upstream (prod to skid)
    input logic valid_prod_i,
    output logic ready_prod_o,
    input F data_i,
    
    //downstream (skid to cons)
    input logic ready_cons_i,
    output logic valid_cons_o,
    output D data_o
);
    //internal vars for decoding instr
    logic [6:0] opcode;
    logic [2:0] func3;
    //decode opcode, func3
    assign opcode = data_i.instr[6:0];
    assign func3 = data_i.instr[14:12];
    
    //internal vars to pass through to skid buffer:
    logic [31:0] pc_cons_i;
    assign pc_cons_i = data_i.pc;
    logic decode_valid;
    logic valid_dec_in;
    D data_o_comb; 
    logic supported_instr;
    
    
    
    always_comb begin
        data_o_comb = '0;
        supported_instr = 0;
        valid_dec_in = 0;
        //determine aluop based on opcode
        case (opcode)
            7'b0100011 : begin
                data_o_comb.aluop = NA; //don't use ALU, use load/store functional unit
                if (func3 == 3'b001 || func3 == 3'b010) //sw or sh
                    supported_instr = 1;
            end //store
            7'b0000011 : begin //load
                data_o_comb.aluop = NA; //don't use ALU, use load/store functional unit
                if (func3 == 3'b010 || func3 == 3'b100) //lw or lbu
                    supported_instr = 1;
            end
            7'b1100111 : begin //jalr
                data_o_comb.aluop = ADD;
                if (func3 == 3'b000)
                    supported_instr = 1;
            end
            7'b1100011 : begin //bne
                data_o_comb.aluop = SUB;
                if (func3 == 3'b001)
                    supported_instr = 1;
            end
            7'b0110111 : begin //lui
                data_o_comb.aluop = LSHIFT;
                supported_instr = 1;
            end
            7'b0010011 : begin //addi,sltiu,ori
                if (func3 == 3'b000) //add
                    data_o_comb.aluop = ADD;
                    supported_instr = 1;
                if (func3 == 3'b011) //sltiu
                    data_o_comb.aluop = SLTIU;
                    supported_instr = 1;
                if (func3 == 3'b110) //ori
                    data_o_comb.aluop = ORR;  
                    supported_instr = 1;  
            end
            7'b0110011 : begin //and, sub, sra
                if (func3 == 3'b000) //sub
                    data_o_comb.aluop = SUB;
                    supported_instr = 1;
                if (func3 == 3'b111) //and
                    data_o_comb.aluop = ANDD;
                    supported_instr = 1;
                if (func3 == 3'b101) //sra
                    data_o_comb.aluop = RSHIFT;   
                    supported_instr = 1;
            end
            default: begin//should never happen
                data_o_comb.aluop = NA;
                supported_instr = 0;
            end
        endcase     
            
            //get immediate
        case (opcode) 
            7'b1100111, //i-type: jalr
            7'b0000011, //i-type: lw, lbu
            7'b0010011 : begin //i-type: addi, sltiu, ori, 
                data_o_comb.imm[11:0] = data_i.instr[31:20];
                data_o_comb.imm = {{20{data_i.instr[31]}}, data_i.instr[31:20]};
                data_o_comb.immUsed = 1;
//                valid_dec_in = 1;
            end
            7'b0100011 : begin //s-type: sw, sh   
                data_o_comb.imm[11:5] = data_i.instr[31:25];
                data_o_comb.imm[4:0] = data_i.instr[11:7];
                data_o_comb.imm = {{20{data_i.instr[31]}}, data_i.instr[31:25], data_i.instr[11:7]};
                data_o_comb.immUsed = 1;
//                valid_dec_in = 1;
            end        
            7'b0110111 : begin //u-type: lui
                data_o_comb.imm = {data_i.instr[31:12], 12'b0};
                data_o_comb.immUsed = 1;
//                valid_dec_in = 1;
            end
            7'b1100011 : begin //b-type: bne
                data_o_comb.imm = {{19{data_i.instr[31]}}, data_i.instr[31], data_i.instr[7], data_i.instr[30:25], data_i.instr[11:8], 1'b0};
                data_o_comb.immUsed = 1;
//                valid_dec_in = 1;
            end
            default: begin // sub, and, sra
                data_o_comb.imm = '0;
                data_o_comb.immUsed = 0;
            end         
        endcase
       
        //choose func units, loadstore, lstype
        case (opcode)
            7'b0100011 : begin //sh, sw
                data_o_comb.funcU = MEM;
                data_o_comb.loadStore = STORE;
                if (func3 == 3'b001) //sh
                    data_o_comb.lsType = BHW;
                if (func3 == 3'b010) //sw
                    data_o_comb.lsType = WORD;
//                valid_dec_in = 1;
            end
            7'b0000011 : begin//lbu, lw
                data_o_comb.funcU = MEM;
                data_o_comb.loadStore = LOAD;
                if (func3 == 3'b100) //lbu
                    data_o_comb.lsType = BHW;
                if (func3 == 3'b010) //lw
                    data_o_comb.lsType = WORD;
//                valid_dec_in = 1;
            end
            default : begin 
                data_o_comb.funcU = ALU;
                data_o_comb.loadStore = 0;
                data_o_comb.lsType = 0;
            end
        endcase 
        
        //choose branch and jump 
        case (opcode)
            7'b1100111 : begin //jalr
                data_o_comb.branch = 0;
                data_o_comb.jump = 1;
            end
            7'b1100011 : begin //bne
                data_o_comb.branch = 1;
                data_o_comb.jump = 0;
            end
            default : begin
                data_o_comb.branch = 0;
                data_o_comb.jump = 0;
            end
        endcase
        
        case (opcode) //find rs1, rs2, rd
            7'b0010011, //addi, sltiu, ori
            7'b0000011, //lw, lbu
            7'b1100111 : begin //jalr (all i types)
                data_o_comb.rs1 = data_i.instr[19:15];
                data_o_comb.rs1Used = 1;
                data_o_comb.rs2 = '0;
                data_o_comb.rs2Used = 0;
                data_o_comb.rd = data_i.instr[11:7];
                data_o_comb.rdUsed = 1;
            end
            7'b1100011, //bne
            7'b0100011 : begin //sw, sh. S and B type
                data_o_comb.rs1 = data_i.instr[19:15];
                data_o_comb.rs1Used = 1;       
                data_o_comb.rs2 = data_i.instr[24:20];
                data_o_comb.rs2Used = 1;
                data_o_comb.rd = '0;
                data_o_comb.rdUsed = 0;
            end
            7'b0110011 : begin //r type: and, sra, sub
                data_o_comb.rs1 = data_i.instr[19:15];
                data_o_comb.rs1Used = 1; 
                data_o_comb.rs2 = data_i.instr[24:20];
                data_o_comb.rs2Used = 1;
                data_o_comb.rd = data_i.instr[11:7];
                data_o_comb.rdUsed = 1;
            end
            7'b0110111 : begin //u type: lui
                data_o_comb.rs1 = '0;
                data_o_comb.rs1Used = 0;
                data_o_comb.rs2 = '0;
                data_o_comb.rs2Used = 0;
                data_o_comb.rd = data_i.instr[11:7];
                data_o_comb.rdUsed = 1;
            end
            default: begin //should never be here
                data_o_comb.rs1 = '0;
                data_o_comb.rs1Used = 0;
                data_o_comb.rs2 = '0;
                data_o_comb.rs2Used = 0;
                data_o_comb.rd = '0;
                data_o_comb.rdUsed = 0;
            end
        endcase 
        //pass info to skid buffer 
        //pc
        //prod, cons, 
        //ex stage initiates stall, decode has simple passthrough to skid 
        valid_dec_in = supported_instr;
        decode_valid = valid_prod_i & valid_dec_in;
        
        end
        D buffer_output_d;
        logic buffer_ready_i;
        logic buffer_valid_o;
        
         skid_buffer_revised #(
            .T(D)
         ) decode_skid (
            .clk       (clk_i),
            .reset     (reset_i),
            .valid_in  (decode_valid),
            .ready_in  (buffer_ready_i),
            .data_in   (data_o_comb),
            .valid_out (buffer_valid_o),
            .ready_out (ready_cons_i),
            .data_out  (buffer_output_d)
        );

        assign data_o = buffer_output_d;
        assign ready_prod_o = buffer_ready_i;
        assign valid_cons_o = buffer_valid_o;
        
    
        
endmodule
