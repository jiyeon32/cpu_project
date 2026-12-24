`timescale 1ns/1ps
module gpio_peripherals_top #(
    parameter int GPO_WIDTH = 8,
    parameter int GPI_WIDTH = 8,
    parameter int GPIO_WIDTH = 16,
    parameter bit GPO_ZERO_DISABLED = 0,
    parameter bit GPIO_READ_OUTPUTS = 0,
    parameter bit GPIO_SPLIT_IO = 0
) (
    input  logic clk, rst_n, PSEL, PENABLE, PWRITE,
    input  logic [31:0] PADDR, PWDATA,
    output logic PREADY,
    output logic [31:0] PRDATA,
    input  logic [GPI_WIDTH-1:0] GPI,
    output wire [GPO_WIDTH-1:0] GPO,
    inout  wire [GPIO_WIDTH-1:0] GPIO,
    input  wire [GPIO_WIDTH-1:0] GPIO_IN,
    output wire [GPIO_WIDTH-1:0] GPIO_OUT, GPIO_OE
);
    logic [2:0] sel, ready;
    logic [31:0] gpo_data, gpi_data, gpio_data;

    assign sel[0] = PSEL && PADDR[31:12] == 20'h20000;
    assign sel[1] = PSEL && PADDR[31:12] == 20'h20001;
    assign sel[2] = PSEL && PADDR[31:12] == 20'h20002;
    assign PREADY = (|ready) || (PSEL && PENABLE && !(|sel));

    always_comb begin
        case (sel)
            3'b001: PRDATA = gpo_data;
            3'b010: PRDATA = gpi_data;
            3'b100: PRDATA = gpio_data;
            default: PRDATA = '0;
        endcase
    end

    apb_gpo #(.WIDTH(GPO_WIDTH), .DRIVE_ZERO_WHEN_DISABLED(GPO_ZERO_DISABLED)) U_APB_GPO (
        .clk(clk), .rst_n(rst_n), .psel(sel[0]), .enable(PENABLE),
        .write_en(PWRITE), .offset(PADDR[11:0]), .wdata(PWDATA),
        .ready(ready[0]), .rdata(gpo_data), .pins(GPO)
    );
    apb_gpi #(.WIDTH(GPI_WIDTH)) U_APB_GPI (
        .clk(clk), .rst_n(rst_n), .psel(sel[1]), .enable(PENABLE),
        .write_en(PWRITE), .offset(PADDR[11:0]), .wdata(PWDATA),
        .ready(ready[1]), .rdata(gpi_data), .pins(GPI)
    );
    apb_gpio #(.WIDTH(GPIO_WIDTH), .READ_OUTPUT_PINS(GPIO_READ_OUTPUTS),
        .SPLIT_IO(GPIO_SPLIT_IO)) U_APB_GPIO (
        .clk(clk), .rst_n(rst_n), .psel(sel[2]), .penable(PENABLE),
        .pwrite(PWRITE), .offset(PADDR[11:0]), .pwdata(PWDATA),
        .pready(ready[2]), .prdata(gpio_data), .gpio(GPIO),
        .gpio_in(GPIO_IN), .gpio_out(GPIO_OUT), .gpio_oe(GPIO_OE)
    );
endmodule
