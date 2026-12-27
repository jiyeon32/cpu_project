`timescale 1ns / 1ps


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
