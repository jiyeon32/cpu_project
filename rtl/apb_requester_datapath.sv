`timescale 1ns / 1ps

module apb_requester_datapath (
    input  logic clk, rst, capture, selected,
    input  logic [31:0] Addr, wData,
    input  logic [2:0] itype,
    input  logic wReq,
    input  logic [5:0] PReady,
    input  logic [31:0] PRData [0:5],
    output logic [31:0] PAddr, PWdata, rData,
    output logic [2:0] ptype,
    output logic PWRITE, selected_ready,
    output logic [5:0] PSel
);
    logic [5:0] target_select;
    integer slave_index;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            PAddr <= '0;
            PWdata <= '0;
            ptype <= '0;
            PWRITE <= 1'b0;
        end else if (capture) begin
            PAddr <= Addr;
            PWdata <= wData;
            ptype <= itype;
            PWRITE <= wReq;
        end
    end

    // RAM is 256 bytes. The low alias runs the preceding lesson's ROM.
    // MMIO pages are 4 KiB apart; each completer exposes one data register.
    always_comb begin
        target_select = '0;
        if (PAddr[31:8] == 24'h100000 || PAddr[31:8] == 24'h000000)
            target_select[0] = 1'b1;
        else begin
            case (PAddr[31:12])
                20'h20000: target_select[1] = 1'b1; // GPO
                20'h20001: target_select[2] = 1'b1; // GPI
                20'h20002: target_select[3] = 1'b1; // GPIO
                20'h20003: target_select[4] = 1'b1; // FND
                20'h20004: target_select[5] = 1'b1; // UART data register
                default:   target_select = '0;
            endcase
        end
    end

    assign PSel = selected ? target_select : '0;

    always_comb begin
        // Unmapped addresses complete with zero and have no side effects.
        selected_ready = !(|target_select);
        rData = '0;
        for (slave_index = 0; slave_index < 6; slave_index++) begin
            if (target_select[slave_index]) begin
                selected_ready = PReady[slave_index];
                rData = PRData[slave_index];
            end
        end
    end
endmodule
