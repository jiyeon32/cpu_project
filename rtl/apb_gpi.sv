`timescale 1ns/1ps
module apb_gpi #(parameter int WIDTH = 8) (
    input logic clk, rst_n, psel, enable, write_en,
    input logic [11:0] offset,
    input logic [31:0] wdata,
    output logic ready,
    output logic [31:0] rdata,
    input logic [WIDTH-1:0] pins
);
    localparam logic [11:0] DDR_ADDR = 12'h000, DATA_ADDR = 12'h004;
    logic [WIDTH-1:0] ddr;
    (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] sync1, sync2;
    wire [WIDTH-1:0] idr = sync2 & ddr;
    assign ready = psel && enable;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ddr <= '0;
            sync1 <= '0;
            sync2 <= '0;
        end else begin
            sync1 <= pins;
            sync2 <= sync1;
            if (ready && write_en && offset == DDR_ADDR) ddr <= wdata[WIDTH-1:0];

        end
    end
    always_comb begin
        rdata = '0;
        if (ready && !write_en) begin
            case (offset)
                DDR_ADDR:  rdata[WIDTH-1:0] = ddr;
                DATA_ADDR: rdata[WIDTH-1:0] = idr;
                default: ;
            endcase
        end
    end

endmodule
