`timescale 1ns / 1ps

module fnd_controller(
    input  logic        clk,
    input  logic        rst,
    input  logic        en,
    input  logic [13:0] fnd_data,
    output logic [3:0]  fnd_com,
    output logic [7:0]  fnd_font
);

    logic o_tick;
    logic [1:0] ds_sel;
    logic [3:0] ds1,ds10,ds100,ds1000,mux_out,com_data;

    assign fnd_com = en ? com_data : 4'b1111;

    clk_div_800hz U_CLK_DIV_800HZ(
        .clk(clk),
        .rst(rst),
        .o_tick(o_tick)
    );

    counter_4 U_COUNTER_4 (
        .clk(clk),
        .rst(rst),
        .i_tick(o_tick),
        .ds_sel(ds_sel)
    );

    digit_splitter U_DIGIT_SPLITTER (
        .dsin(fnd_data),
        .ds1(ds1),
        .ds10(ds10),
        .ds100(ds100),
        .ds1000(ds1000)
    );

    mux_4x1 U_MUX_4X1 (
        .sel(ds_sel),
        .in0(ds1),
        .in1(ds10),
        .in2(ds100),
        .in3(ds1000),
        .mux_out(mux_out)
    );

    decoder_2x4 U_DECODER_2X4 (
        .ds_sel(ds_sel),
        .fnd_com(com_data)
    );

    bcd U_BCD (
        .bin(mux_out),
        .fnd_font(fnd_font)
    );



endmodule

module clk_div_800hz(
    input  logic clk,
    input  logic rst,
    output logic o_tick
);

    logic [16:0] counter_reg;

    always_ff @(posedge clk, posedge rst) begin
        if(rst) begin
            counter_reg <= 17'd0;
            o_tick <= 1'b0;
        end else begin
            counter_reg <= counter_reg + 1;
            if(counter_reg == (125_000-1)) begin
                counter_reg <= 17'd0;
                o_tick <= 1'b1;
            end else begin
                o_tick <= 1'b0;
            end
        end
    end
endmodule

module counter_4 (
    input  logic clk,
    input  logic rst,
    input  logic i_tick,
    output logic [1:0] ds_sel
);
    logic [1:0] counter_reg;

    assign ds_sel = counter_reg;

    always_ff @(posedge clk, posedge rst) begin
        if(rst) begin
            counter_reg <= 2'b0;
        end else if(i_tick) begin
            counter_reg <= counter_reg + 1;
        end
    end
endmodule

module mux_4x1 (
    input  logic [1:0] sel,
    input  logic [3:0] in0,
    input  logic [3:0] in1,
    input  logic [3:0] in2,
    input  logic [3:0] in3,
    output logic [3:0] mux_out
);

    always_comb begin
        case(sel)
        2'b00 : mux_out = in0;
        2'b01 : mux_out = in1;
        2'b10 : mux_out = in2;
        2'b11 : mux_out = in3;
        endcase
    end
endmodule

module digit_splitter (
    input  logic [13:0] dsin,
    output logic [3:0]  ds1,
    output logic [3:0]  ds10,
    output logic [3:0]  ds100,
    output logic [3:0]  ds1000
);

    assign ds1 = dsin % 10; 
    assign ds10 = (dsin / 10) % 10; 
    assign ds100 = (dsin / 100) % 10;  
    assign ds1000 = (dsin / 1000) % 10;  
endmodule

module decoder_2x4 (
    input  logic [1:0] ds_sel,
    output logic [3:0] fnd_com
);

    always_comb begin
        case (ds_sel)
            2'b00:   fnd_com = 4'b1110;
            2'b01:   fnd_com = 4'b1101;
            2'b10:   fnd_com = 4'b1011;
            2'b11:   fnd_com = 4'b0111;
            default: fnd_com = 4'b1111;
        endcase
    end
endmodule

module bcd (
    input  logic [3:0] bin,
    output logic [7:0] fnd_font
);

    always_comb begin
        case (bin)
            4'b0000: fnd_font = 8'hc0;
            4'b0001: fnd_font = 8'hf9;
            4'b0010: fnd_font = 8'ha4;
            4'b0011: fnd_font = 8'hb0;
            4'b0100: fnd_font = 8'h99;
            4'b0101: fnd_font = 8'h92;
            4'b0110: fnd_font = 8'h82;
            4'b0111: fnd_font = 8'hf8;
            4'b1000: fnd_font = 8'h80;
            4'b1001: fnd_font = 8'h90;
            4'b1010: fnd_font = 8'h88;
            4'b1011: fnd_font = 8'h83;
            4'b1100: fnd_font = 8'hc6;
            4'b1101: fnd_font = 8'ha1;
            4'b1110: fnd_font = 8'h86;
            4'b1111: fnd_font = 8'h8e;
            default: fnd_font = 8'hff;
        endcase
    end
endmodule


