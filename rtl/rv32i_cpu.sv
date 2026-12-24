`timescale 1ns / 1ps

package rv32i_pkg;

    `define SIM_DEBUG

    // Opcode
    typedef enum logic [6:0] {
        OP_RTYPE  = 7'b011_0011,
        OP_LUI = 7'h37,
        OP_JAL = 7'h6f,
        OP_JALR = 7'h67,
        OP_AUIPC = 7'h17,
        OP_BTYPE  = 7'b110_0011,
        OP_STYPE  = 7'b010_0011,
        OP_ILTYPE = 7'b000_0011,
        OP_ITYPE  = 7'b001_0011
    } opcode_e;

    // R-type ALU operations
    typedef enum logic [3:0] {
        ADD  = 4'b0_000,
        SUB  = 4'b1_000,
        XOR  = 4'b0_100,
        OR   = 4'b0_110,
        AND  = 4'b0_111,
        SLL  = 4'b0_001,
        SRL  = 4'b0_101,
        SRA  = 4'b1_101,
        SLT  = 4'b0_010,
        SLTU = 4'b0_011
    } rtype_e;

    // Store operations
    typedef enum logic [2:0] {
        SB = 3'b000,
        SH = 3'b001,
        SW = 3'b010
    } stype_e;

    typedef enum logic [2:0] { LB=0, LH=1, LW=2, LBU=4, LHU=5 } iltype_e;
    typedef enum logic [2:0] { BEQ=0, BNE=1, BLT=4, BGE=5, BLTU=6, BGEU=7 } btype_e;
endpackage

module rv32i_cpu (
    input  logic        clk,
    input  logic        rst,

    // Instruction ROM
    input  logic [31:0] instr,
    output logic [31:0] instr_addr,

    // Data memory
    input  logic [31:0] drdata,
    input  logic        READY,
    output logic        rReq,
    output logic        dwe,
    output logic [ 2:0] itype,
    output logic [31:0] daddr,
    output logic [31:0] dwdata
);

    logic       rf_we;
    logic [3:0] alu_control;
    logic       alusrc;
    logic [2:0] wbsrc;
    logic jal, jalr;
    logic branch;
    logic fetch_en, decode_en, execute_en, mem_read_en, pc_en;
    logic [31:0] instr_reg;

    rv32i_control_unit U_RV32I_CONTROL_UNIT (
        .opcode(instr_reg[6:0]),
        .funct3(instr_reg[14:12]),
        .funct7(instr_reg[31:25]),
        .*
    );

    rv32i_datapath U_RV32I_DATAPATH (
        .clk  (clk),
        .rst  (rst),
        .instr(instr),
        .pc   (instr_addr),
        .*
    );

endmodule
