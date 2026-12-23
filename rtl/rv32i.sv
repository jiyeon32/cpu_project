`timescale 1ns / 1ps

module rv32i_top (
    input       clk,
    input       rst,
    input [7:0] GPI,
    input       rx,        //from uart 

    output [7:0] GPO,
    output       tx,
    output [7:0] fnd_font,
    output [3:0] fnd_com
);
  parameter RAM_DEPTH   = 256;
  parameter RAM_A_WIDTH = $clog2(RAM_DEPTH) - 1;

  //active-high rst -->inside: active-low rst_n
  logic rst_n;
  assign rst_n = ~rst;


  logic [31:0] instr, instr_addr;
  logic        dwe;
  logic [ 2:0] itype;
  logic [31:0] addr;
  logic [31:0] wdata;
  logic [31:0] rdata;

  // APB BUS SIGNAL
  logic [31:0] PADDR;  // to completer
  logic [ 5:0] PSELx;  // to select completer
  logic        PENABLE;  // APB enable
  logic        PWRITE;  // write enable
  logic [31:0] PWDATA;  // from CPU
  logic [ 5:0] PREADY;  // from completer
  logic [31:0] PRDATA0;  // from APB data ram
  logic [31:0] PRDATA1;
  logic [31:0] PRDATA2;
  logic [31:0] PRDATA3;
  logic [31:0] PRDATA4;
  logic [31:0] PRDATA5;

  // from / to CPU
  logic        wreq;  // write transfer
  logic        rreq;  // read transfer
  logic        READY;  // to CPU

  rv32i_cpu U_RV32I_CPU (.*);

  instruction_mem U_INSTR_ROM (.*);


  apb_requester U_APB_REQ (
      .PCLK(clk),
      .PRESETn(rst_n),
      // APB REQUESTER
      .*,
      .PSELx(PSELx),  // to select completer chip select
      .PREADY({PREADY[5:4], 1'b0, PREADY[2:0]}),  // from completer
      .PRDATA0(PRDATA0),
      .PRDATA1(PRDATA1),
      .PRDATA2(PRDATA2),
      .PRDATA3(PRDATA3),
      .PRDATA4(PRDATA4),
      .PRDATA5(PRDATA5)
  );

  apb_data_mem #(
      .DEPTH(RAM_DEPTH)
  ) U_APB_DATA_MEM (
      .PCLK(clk),
      .PADDR(PADDR[23:0]),
      .PSEL(PSELx[0]),  //from register
      .PREADY(PREADY[0]),
      .PRDATA(PRDATA0),
      .*
  );

  apb_gpo U_APB_GPO (
      .PCLK(clk),
      .PRESETn(rst_n),
      .PSEL(PSELx[1]),
      .GPO(GPO),
      .PREADY(PREADY[1]),
      .PRDATA(PRDATA1),
      .*
  );

  apb_gpi U_APB_GPI (
      .PCLK(clk),
      .PRESETn(rst_n),
      .PSEL(PSELx[2]),
      .GPI(GPI),
      .PREADY(PREADY[2]),
      .PRDATA(PRDATA2),
      .*
  );


endmodule
