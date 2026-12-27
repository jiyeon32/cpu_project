`timescale 1ns / 1ps

// ------------------------------------------------------------
// UART FIFO
//  - Depth : 4 entries
//  - Width : 8 bits
//  - Read  : Combinational head output
//  - Write : Synchronous push
// ------------------------------------------------------------
module uart_fifo (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       push,
    input  logic       pop,
    input  logic [7:0] din,

    output logic [7:0] head,
    output logic       full,
    output logic       empty
);

    // ------------------------------------------------------------
    // 1. FIFO Storage and Pointers
    // ------------------------------------------------------------
    logic [7:0] mem [0:3];

    logic [1:0] wr;
    logic [1:0] rd;
    logic [2:0] count;

    // ------------------------------------------------------------
    // 2. FIFO Status and Read Data
    // ------------------------------------------------------------
    assign head  = mem[rd];
    assign empty = (count == 3'd0);
    assign full  = (count == 3'd4);

    // ------------------------------------------------------------
    // 3. FIFO Memory Write
    //    상위 모듈에서 full 상태를 확인한 뒤 push를 발생시킨다.
    // ------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (push) begin
            mem[wr] <= din;
        end
    end

    // ------------------------------------------------------------
    // 4. FIFO Pointer and Count Control
    // ------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr    <= 2'd0;
            rd    <= 2'd0;
            count <= 3'd0;
        end else begin
            if (push) begin
                wr <= wr + 1'b1;
            end

            if (pop) begin
                rd <= rd + 1'b1;
            end

            case ({push, pop})
                2'b10: begin
                    count <= count + 1'b1;
                end

                2'b01: begin
                    count <= count - 1'b1;
                end

                2'b00: begin
                    count <= count;
                end

                2'b11: begin
                    count <= count;
                end

                default: begin
                    count <= count;
                end
            endcase
        end
    end

endmodule
