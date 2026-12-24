`timescale 1ns/1ps
module basys3_gpio_top (
    input  logic clk, rst, btnR,
    input  logic [7:0] sw,
    input  logic [3:0] gpio_sw,
    output wire [15:0] led
);
    // Center button asserts reset. Right button starts the CPU until reset.
    (* ASYNC_REG = "TRUE" *) logic [1:0] start_sync = 2'b00;
    (* ASYNC_REG = "TRUE" *) logic [1:0] reset_pipe = 2'b00;
    logic run_latched = 1'b0;
    wire [7:0] gpo, gpi_sample;
    wire [7:0] gpio_sample, gpio_out, gpio_oe;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            start_sync <= 2'b00;
            run_latched <= 1'b0;
            reset_pipe <= 2'b00;
        end else begin
            start_sync <= {start_sync[0], btnR};
            if (start_sync[1]) run_latched <= 1'b1;
            reset_pipe <= {reset_pipe[0], run_latched};
        end
    end

    rv32i_gpio_system U_SYSTEM (
        .clk(clk), .rst_n(reset_pipe[1]), .GPI(sw), .GPO(gpo),
        .GPIO_IN({gpio_sw, 4'b0}), .GPIO_OUT(gpio_out), .GPIO_OE(gpio_oe),
        .GPI_SAMPLE(gpi_sample), .GPIO_SAMPLE(gpio_sample)
    );
    assign led[7:0]  = reset_pipe[1] ? gpo : 8'b0;
    assign led[11:8] = reset_pipe[1] ? (gpio_out[3:0] & gpio_oe[3:0]) : 4'b0;
    assign led[15:12] = 4'b0;
endmodule
