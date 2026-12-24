`timescale 1ns/1ps
module apb_gpio #(
    parameter int WIDTH = 16,
    parameter bit READ_OUTPUT_PINS = 0,
    parameter bit SPLIT_IO = 0
) (
    input  logic clk, rst_n, psel, penable, pwrite,
    input  logic [11:0] offset,
    input  logic [31:0] pwdata,
    output logic pready,
    output logic [31:0] prdata,
    inout  wire [WIDTH-1:0] gpio,
    input  wire [WIDTH-1:0] gpio_in,
    output wire [WIDTH-1:0] gpio_out, gpio_oe
);
    localparam logic [11:0] CTL_ADDR = 12'h000;
    localparam logic [11:0] ODATA_ADDR = 12'h004;
    localparam logic [11:0] IDATA_ADDR = 12'h008;

    logic [WIDTH-1:0] ctl, odata;
    (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] pin_meta, pin_sync;
    wire [WIDTH-1:0] read_mask = READ_OUTPUT_PINS ? {WIDTH{1'b1}} : ~ctl;
    // Split mode connects fixed-direction board switches and LEDs to the IP.
    // The default mode retains the bidirectional GPIO pin interface.
    wire [WIDTH-1:0] pin_value = SPLIT_IO
        ? ((gpio_in & ~ctl) | (odata & ctl)) : gpio;
    assign gpio_out = odata;
    assign gpio_oe = ctl;

    assign pready = psel && penable;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctl <= '0;
            odata <= '0;
            pin_meta <= '0;
            pin_sync <= '0;
        end else begin
            pin_meta <= pin_value & read_mask;
            pin_sync <= pin_meta;
            if (pready && pwrite) begin
                case (offset)
                    CTL_ADDR:   ctl <= pwdata[WIDTH-1:0];
                    ODATA_ADDR: odata <= pwdata[WIDTH-1:0];
                    default: ;
                endcase
            end
        end
    end

    always_comb begin
        prdata = '0;
        if (psel && !pwrite) begin
            case (offset)
                CTL_ADDR:   prdata[WIDTH-1:0] = ctl;
                ODATA_ADDR: prdata[WIDTH-1:0] = odata;
                IDATA_ADDR: prdata[WIDTH-1:0] = pin_sync & read_mask;
                default: ;
            endcase
        end
    end

    for (genvar i = 0; i < WIDTH; i++) begin : gen_pin
        if (!SPLIT_IO) begin : gen_bidir
            assign gpio[i] = ctl[i] ? odata[i] : 1'bz;
        end
    end
endmodule

