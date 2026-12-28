`timescale 1ns / 1ps

import rv32i_pkg::*;

module rv32i_datapath (
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] instr,
    input  logic        fetch_en,
    input  logic        decode_en,
    input  logic        execute_en,
    input  logic        mem_read_en,
    input  logic        pc_en,
    input  logic        rf_we,
    input  logic        alusrc,
    input  logic [ 3:0] alu_control,
    input  logic [ 2:0] wbsrc,
    input  logic        jal, jalr,
    input  logic        branch,
    input  logic [31:0] drdata,
    output logic [31:0] daddr,
    output logic [31:0] dwdata,
    output logic [31:0] pc,
    output logic [31:0] instr_reg
);

    logic [31:0] RD1, RD2;
    logic [31:0] alu_result, imm_ext, alusrc_mux;
    logic [31:0] wb_mux;
    logic        b_taken;
    logic [31:0] pc_plus_imm;
    logic [31:0] pc_plus_4;

    logic [31:0] dec_rd1, dec_rd2, dec_imm;
    logic [31:0] exe_alu, exe_rd2;
    logic [31:0] mem_drdata;

    // Keep the instruction stable until the next FETCH.
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            instr_reg       <= 32'd0;
            dec_rd1         <= 32'd0;
            dec_rd2         <= 32'd0;
            dec_imm         <= 32'd0;
            exe_alu         <= 32'd0;
            exe_rd2         <= 32'd0;
            mem_drdata      <= 32'd0;
        end else begin
            if (fetch_en)
                instr_reg <= instr;
            if (decode_en) begin
                dec_rd1 <= RD1;
                dec_rd2 <= RD2;
                dec_imm <= imm_ext;
            end
            if (execute_en) begin
                exe_alu         <= alu_result;
                exe_rd2         <= dec_rd2;
            end
            if (mem_read_en)
                mem_drdata <= drdata;
        end
    end

    rtype_e rtype_dbg;
    assign rtype_dbg = rtype_e'(alu_control);

    assign daddr  = exe_alu;
    assign dwdata = exe_rd2;

    register_file U_REG_FILE (
        .clk  (clk),
        .rf_we(rf_we),
        .RA1  (instr_reg[19:15]),
        .RA2  (instr_reg[24:20]),
        .WA   (instr_reg[11:7]),
        .WD   (wb_mux),
        .RD1  (RD1),
        .RD2  (RD2)
    );

    imm_extends U_IMM_EXT (
        .instr  (instr_reg),
        .imm_ext(imm_ext)
    );

    mux_2x1 U_ALUSRC_MUX (
        .sel    (alusrc),
        .in0    (dec_rd2),
        .in1    (dec_imm),
        .mux_out(alusrc_mux)
    );

    alu U_ALU (
        .in1        (dec_rd1),
        .in2        (alusrc_mux),
        .alu_control(alu_control),
        .b_taken    (b_taken),
        .alu_result (alu_result)
    );

    always_comb begin
        case (wbsrc)
            3'd0: wb_mux = alu_result;
            3'd1: wb_mux = mem_drdata;
            3'd2: wb_mux = dec_imm;
            3'd3: wb_mux = pc_plus_imm;
            3'd4: wb_mux = pc_plus_4;
            default: wb_mux = 0;
        endcase
    end

    program_counter U_PC (
        .clk    (clk),
        .rst    (rst),
        .b_taken(b_taken),
        .branch (branch),
        .imm_ext(imm_ext),
        .decode_en(decode_en),
        .execute_en(execute_en),
        .pc_en(pc_en),
        .jal(jal), .jalr(jalr), .alu_result(alu_result),
        .pc_plus_4(pc_plus_4),
        .pc_plus_imm(pc_plus_imm),
        .pc(pc)
    );

endmodule

module register_file (
    input  logic        clk,
    input  logic        rf_we,
    input  logic [ 4:0] RA1,
    input  logic [ 4:0] RA2,
    input  logic [ 4:0] WA,
    input  logic [31:0] WD,
    output logic [31:0] RD1,
    output logic [31:0] RD2
);

    logic [31:0] register_file [1:31];

    always @(posedge clk) begin
        if (rf_we && (WA != 5'd0)) begin
            register_file[WA] <= WD;
        end
    end

    assign RD1 = (RA1 == 5'd0) ? 32'd0 : register_file[RA1];
    assign RD2 = (RA2 == 5'd0) ? 32'd0 : register_file[RA2];

endmodule

module alu (
    input  logic [31:0] in1,
    input  logic [31:0] in2,
    input  logic [ 3:0] alu_control,
    output logic        b_taken,
    output logic [31:0] alu_result
);

    always_comb begin
        case (alu_control)
            ADD:     alu_result = in1 + in2;
            SUB:     alu_result = in1 - in2;
            XOR:     alu_result = in1 ^ in2;
            OR:      alu_result = in1 | in2;
            AND:     alu_result = in1 & in2;
            SLL:     alu_result = in1 << in2[4:0];
            SRL:     alu_result = in1 >> in2[4:0];
            SRA:     alu_result = $signed(in1) >>> in2[4:0];
            SLT:     alu_result = ($signed(in1) < $signed(in2)) ? 32'd1 : 32'd0;
            SLTU:    alu_result = (in1 < in2) ? 32'd1 : 32'd0;
            default: alu_result = 32'd0;
        endcase
    end

    always_comb begin
        case (alu_control[2:0])  // B-type funct3
            3'b000:  b_taken = (in1 == in2);                   // BEQ
            3'b001:  b_taken = (in1 != in2);                   // BNE
            3'b100:  b_taken = ($signed(in1) <  $signed(in2));  // BLT
            3'b101:  b_taken = ($signed(in1) >= $signed(in2));  // BGE
            3'b110:  b_taken = (in1 <  in2);                   // BLTU
            3'b111:  b_taken = (in1 >= in2);                   // BGEU
            default: b_taken = 1'b0;
        endcase
    end

endmodule

module imm_extends (
    input  logic [31:0] instr,
    output logic [31:0] imm_ext
);

    always_comb begin
        case (instr[6:0])
            OP_STYPE: begin
                imm_ext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            end

            OP_ITYPE, OP_ILTYPE, OP_JALR: begin
                imm_ext = {{20{instr[31]}}, instr[31:20]};
            end

            OP_JAL: imm_ext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
            OP_LUI, OP_AUIPC: imm_ext = {instr[31:12], 12'b0};
            OP_BTYPE: begin
                // B-type immediate: imm[12|11|10:5|4:1|0]
                imm_ext = {{20{instr[31]}}, instr[7],
                           instr[30:25], instr[11:8], 1'b0};
            end

            default: imm_ext = 32'd0;
        endcase
    end

endmodule

module mux_2x1 (
    input  logic        sel,
    input  logic [31:0] in0,
    input  logic [31:0] in1,
    output logic [31:0] mux_out
);

    assign mux_out = sel ? in1 : in0;

endmodule

module program_counter (
    input  logic        execute_en,
    input  logic        decode_en,
    input  logic        pc_en,
    input  logic        clk,
    input  logic        rst,
    input  logic        b_taken,
    input  logic        branch,
    input  logic [31:0] imm_ext,
    input  logic        jal, jalr,
    input  logic [31:0] alu_result,
    output logic [31:0] pc_plus_4,
    output logic [31:0] pc_plus_imm,
    output logic [31:0] pc
);

    logic [31:0] pc_next, exe_pc_next, current_pc;
    // Present the pending PC to ROM before the FETCH edge captures IR.
    assign pc = pc_en ? exe_pc_next : current_pc;
    assign pc_next = jalr ? {alu_result[31:1], 1'b0} :
                     (jal || (branch && b_taken)) ? pc_plus_imm : pc_plus_4;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            pc_plus_4   <= 32'd0;
            pc_plus_imm <= 32'd0;
        end else if (decode_en) begin
            pc_plus_4   <= current_pc + 32'd4;
            pc_plus_imm <= current_pc + imm_ext;
        end
    end


    always_ff @(posedge clk or posedge rst) begin
        if (rst)
            exe_pc_next <= 32'd0;
        else if (execute_en)
            exe_pc_next <= pc_next;
    end

    register_pc U_PC (
        .clk (clk),
        .rst (rst),
        .en  (pc_en),
        .pc_d(exe_pc_next),
        .pc_q(current_pc)
    );

endmodule

module register_pc (
    input  logic        en,
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] pc_d,
    output logic [31:0] pc_q
);

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            pc_q <= 32'd0;
        end else if (en) begin
            pc_q <= pc_d;
        end
    end

endmodule
