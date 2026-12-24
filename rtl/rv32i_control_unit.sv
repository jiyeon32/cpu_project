`timescale 1ns / 1ps

module rv32i_control_unit (
    input logic READY,
    output logic rReq,
    input  logic       clk,
    input  logic       rst,
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic [6:0] funct7,
    output logic       rf_we,
    output logic       branch,
    output logic       jal,
    output logic       jalr,
    output logic       alusrc,
    output logic [3:0] alu_control,
    output logic [2:0] wbsrc,
    output logic [2:0] itype,
    output logic       dwe,
    output logic       fetch_en,
    output logic       decode_en,
    output logic       execute_en,
    output logic       mem_read_en,
    output logic       pc_en
);

    localparam logic [6:0] OP_RTYPE  = 7'b011_0011;
    localparam logic [6:0] OP_STYPE  = 7'b010_0011;
    localparam logic [6:0] OP_ILTYPE = 7'b000_0011;
    localparam logic [6:0] OP_ITYPE  = 7'b001_0011;
    localparam logic [6:0] OP_BTYPE  = 7'b110_0011;
    localparam logic [6:0] OP_LUI    = 7'b011_0111;
    localparam logic [6:0] OP_AUIPC  = 7'b001_0111;
    localparam logic [6:0] OP_JAL    = 7'b110_1111;
    localparam logic [6:0] OP_JALR   = 7'b110_0111;

    localparam logic [3:0] ALU_ADD   = 4'b0_000;

    localparam logic [2:0] WB_ALU    = 3'b000;
    localparam logic [2:0] WB_MEM    = 3'b001;
    localparam logic [2:0] WB_IMM    = 3'b010;
    localparam logic [2:0] WB_PC_IMM = 3'b011;
    localparam logic [2:0] WB_PC_4   = 3'b100;

    typedef enum logic [2:0] {
        FETCH, DECODE, EXECUTE, MEM, WB
    } state_e;
    state_e state;
    logic writes_rd, writes_mem;

    // Only memory operations enter MEM; only loads enter WB.
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= FETCH;
        end else begin
            case (state)
                FETCH:   state <= DECODE;
                DECODE:  state <= EXECUTE;
                EXECUTE: state <= (opcode == OP_STYPE || opcode == OP_ILTYPE) ? MEM : FETCH;
                MEM:     if (READY) state <= (opcode == OP_ILTYPE) ? WB : FETCH;
                WB:      state <= FETCH;
                default: state <= FETCH;
            endcase
        end
    end

    assign fetch_en    = !rst && state == FETCH;
    assign decode_en   = !rst && state == DECODE;
    assign execute_en  = !rst && state == EXECUTE;
    assign rReq = !rst && state == MEM && opcode == OP_ILTYPE;
    assign mem_read_en = rReq && READY;
    assign pc_en       = !rst && state == FETCH;
    assign rf_we       = !rst && writes_rd &&
                         ((state == EXECUTE && opcode != OP_ILTYPE) || state == WB);
    assign dwe         = !rst && state == MEM && writes_mem;

`ifdef SIM_DEBUG
    import rv32i_pkg::*;

    opcode_e opcode_dbg;
    rtype_e  rtype_dbg;
    stype_e  stype_dbg;
    iltype_e iltype_dbg;
    btype_e  btype_dbg;

    assign opcode_dbg = opcode_e'(opcode);
    assign rtype_dbg  = rtype_e'(alu_control);
    assign stype_dbg  = stype_e'(funct3);
    assign iltype_dbg = iltype_e'(funct3);
    assign btype_dbg  = btype_e'(funct3);
`endif

    always_comb begin
        writes_rd   = 1'b0;
        branch      = 1'b0;
        jal         = 1'b0;
        jalr        = 1'b0;
        alusrc      = 1'b0;
        alu_control = ALU_ADD;
        wbsrc       = WB_ALU;
        itype       = 3'b000;
        writes_mem  = 1'b0;

        case (opcode)
            OP_RTYPE: begin
                writes_rd   = 1'b1;
                alu_control = {funct7[5], funct3};
            end

            OP_STYPE: begin
                alusrc      = 1'b1;
                itype       = funct3;
                writes_mem  = 1'b1;
            end

            OP_ILTYPE: begin
                writes_rd   = 1'b1;
                alusrc      = 1'b1;
                wbsrc       = WB_MEM;
                itype       = funct3;
            end

            OP_ITYPE: begin
                writes_rd   = 1'b1;
                alusrc      = 1'b1;
                itype       = funct3;

                if (funct3 == 3'b101) begin
                    alu_control = {funct7[5], funct3}; // SRLI, SRAI
                end else begin
                    alu_control = {1'b0, funct3};
                end
            end

            OP_LUI: begin
                writes_rd   = 1'b1;
                wbsrc       = WB_IMM;
            end

            OP_AUIPC: begin
                writes_rd   = 1'b1;
                wbsrc       = WB_PC_IMM;
            end

            OP_BTYPE: begin
                branch      = 1'b1;
                alu_control = {1'b0, funct3};
            end

            OP_JAL: begin
                writes_rd   = 1'b1;
                jal         = 1'b1;
                wbsrc       = WB_PC_4;
            end

            OP_JALR: begin
                if (funct3 == 3'b000) begin
                    writes_rd   = 1'b1;
                    jalr        = 1'b1;
                    alusrc      = 1'b1;
                    alu_control = ALU_ADD;
                    wbsrc       = WB_PC_4;
                end
            end

            default: begin
                // Use the default control values.
            end
        endcase
    end

endmodule
