`timescale 1ns / 1ps

// UART-specific FND completer. The original apb_fnd.sv and
// fnd_controller.sv remain unchanged (decimal counter application).
module apb_fnd_hex (
    input  logic        PCLK,
    input  logic        PRESETn,
    input  logic [11:0] PADDR,
    input  logic [31:0] PWDATA,
    input  logic        PWRITE,
    input  logic        PENABLE,
    input  logic        PSEL,
    output logic        PREADY,
    output logic [31:0] PRDATA,
    input  logic        display_mode,
    output logic [3:0]  fnd_com,
    output logic [7:0]  fnd_font
);

    localparam logic [11:0] CTR = 12'h000;
    localparam logic [11:0] ODR = 12'h004;

    logic ctr;
    logic [31:0] odr;

    assign PREADY = PSEL && PENABLE;

    // Full 32-bit word is committed in one APB write.
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            ctr <= 1'b0;
            odr <= 32'd0;
        end else if (PREADY && PWRITE) begin
            case (PADDR)
                CTR: ctr <= PWDATA[0];
                ODR: odr <= PWDATA;
                default: ;
            endcase
        end
    end

    always_comb begin
        case (PADDR)
            CTR: PRDATA = {31'd0, ctr};
            ODR: PRDATA = odr;
            default: PRDATA = 32'd0;
        endcase
    end

    // SW15 is asynchronous to PCLK: synchronize before selection.
    (* ASYNC_REG = "TRUE" *) logic [1:0] mode_sync;
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            mode_sync <= 2'b00;
        else
            mode_sync <= {mode_sync[0], display_mode};
    end

    logic [15:0] display_data;
    assign display_data = mode_sync[1] ? odr[31:16] : odr[15:0];

    fnd_controller_hex U_FND_HEX (
        .clk(PCLK),
        .rst(~PRESETn),
        .en(ctr),
        .fnd_data(display_data),
        .fnd_com(fnd_com),
        .fnd_font(fnd_font)
    );
endmodule

// Reuse the original divider, digit counter, multiplexer, anode
// decoder and A-F capable segment decoder from fnd_controller.sv.
// Only the data splitting differs: four HEX nibbles, not decimal /10.
module fnd_controller_hex (
    input  logic        clk,
    input  logic        rst,
    input  logic        en,
    input  logic [15:0] fnd_data,
    output logic [3:0]  fnd_com,
    output logic [7:0]  fnd_font
);
    logic o_tick;
    logic [1:0] ds_sel;
    logic [3:0] mux_out, com_data;

    assign fnd_com = en ? com_data : 4'b1111;

    clk_div_800hz U_CLK_DIV_800HZ (
        .clk(clk), .rst(rst), .o_tick(o_tick)
    );
    counter_4 U_COUNTER_4 (
        .clk(clk), .rst(rst), .i_tick(o_tick), .ds_sel(ds_sel)
    );
    mux_4x1 U_MUX_4X1 (
        .sel(ds_sel),
        .in0(fnd_data[3:0]),
        .in1(fnd_data[7:4]),
        .in2(fnd_data[11:8]),
        .in3(fnd_data[15:12]),
        .mux_out(mux_out)
    );
    decoder_2x4 U_DECODER_2X4 (
        .ds_sel(ds_sel), .fnd_com(com_data)
    );
    bcd U_BCD (
        .bin(mux_out), .fnd_font(fnd_font)
    );
endmodule
