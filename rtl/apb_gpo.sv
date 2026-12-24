`timescale 1ns/1ps
module apb_gpo #(
    parameter int WIDTH = 8,
    parameter bit DRIVE_ZERO_WHEN_DISABLED = 0
) (
    input logic clk, rst_n, psel, enable, write_en,
    input logic [11:0] offset,
    input logic [31:0] wdata,
    output logic ready,
    output logic [31:0] rdata,
    output wire [WIDTH-1:0] pins
);
    localparam logic [11:0] DDR_ADDR = 12'h000, DATA_ADDR = 12'h004;
    logic [WIDTH-1:0] ddr, odr;

    assign ready = psel && enable;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ddr <= '0;
            odr <= '0;
        end else begin

            if (ready && write_en && offset == DDR_ADDR) ddr <= wdata[WIDTH-1:0];
            if (ready && write_en && offset == DATA_ADDR) odr <= wdata[WIDTH-1:0];
        end
    end
    always_comb begin
        rdata = '0;
        if (ready && !write_en) begin
            case (offset)
                DDR_ADDR:  rdata[WIDTH-1:0] = ddr;
                DATA_ADDR: rdata[WIDTH-1:0] = odr;
                default: ;
            endcase
        end
    end
    for (genvar pin = 0; pin < WIDTH; pin++) begin : gen_output
        assign pins[pin] = ddr[pin] ? odr[pin] :
                           (DRIVE_ZERO_WHEN_DISABLED ? 1'b0 : 1'bz);
    end
endmodule
