`timescale 1ns / 1ps

module rv32i_top (
    input       clk,
    input       rst,
    input [7:0] GPI,
    input       rx,        //from uart 

    inout  [7:0] GPIO,  // [3:0]: LD8-LD11, [7:4]: SW8-SW11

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
  logic [ 2:0] itype;
  logic [31:0] daddr;
  logic [31:0] dwdata;
  logic [31:0] drdata;

  // APB BUS SIGNAL
  logic [31:0] PAddr;  // to completer
  logic [ 5:0] PSel;  // to select completer
  logic        PEnable;  // APB enable
  logic        PWRITE;  // write enable
  logic [31:0] PWdata;  // from CPU
  logic [ 2:0] ptype;  // access size, held during the transfer
  logic [ 5:0] PReady;  // from completer
  logic [31:0] PRData[0:5];  // 0:RAM 1:GPO 2:GPI 3:GPIO 4:FND 5:UART

  // from / to CPU
  logic        wReq;  // write transfer
  logic        rReq;  // read transfer
  logic        READY;  // to CPU

  rv32i_cpu U_RV32I_CPU (
      .dwe(wReq),
      .*
  );

  instruction_mem U_INSTR_ROM (.*);


  apb_requester U_APB_REQ (
      .Addr (daddr),
      .wData(dwdata),
      .rData(drdata),
      .*
  );

  apb_data_mem #(
      .DEPTH(RAM_DEPTH)
  ) U_APB_DATA_MEM (
      .PCLK(clk),
      .itype(ptype),
      .PADDR(PAddr[23:0]),
      .PSEL(PSel[0]),  //from register
      .PENABLE(PEnable),
      .PWDATA(PWdata),
      .PREADY(PReady[0]),
      .PRDATA(PRData[0]),
      .*
  );

  apb_gpo #(
      .WIDTH(8),
      .DRIVE_ZERO_WHEN_DISABLED(1)
  ) U_APB_GPO (
      .psel(PSel[1]),
      .enable(PEnable),
      .write_en(PWRITE),
      .offset(PAddr[11:0]),
      .wdata(PWdata),
      .ready(PReady[1]),
      .rdata(PRData[1]),
      .pins(GPO),
      .*
  );

  apb_gpi #(
      .WIDTH(8)
  ) U_APB_GPI (
      .psel(PSel[2]),
      .enable(PEnable),
      .write_en(PWRITE),
      .offset(PAddr[11:0]),
      .wdata(PWdata),
      .ready(PReady[2]),
      .rdata(PRData[2]),
      .pins(GPI),
      .*
  );

  apb_gpio #(
      .WIDTH(8),
      .READ_OUTPUT_PINS(0),
      .SPLIT_IO(0)
  ) U_APB_GPIO (
      .psel(PSel[3]),
      .penable(PEnable),
      .pwrite(PWRITE),
      .offset(PAddr[11:0]),
      .pwdata(PWdata),
      .pready(PReady[3]),
      .prdata(PRData[3]),
      .gpio(GPIO),
      .gpio_in('0),  // used only when SPLIT_IO = 1
      .gpio_out(),
      .gpio_oe(),
      .*
  );

  apb_fnd U_APB_FND (
      .PCLK(clk),
      .PRESETn(rst_n),
      .PADDR(PAddr[11:0]),
      .PWDATA(PWdata),
      .PENABLE(PEnable),
      .PSEL(PSel[4]),
      .PREADY(PReady[4]),
      .PRDATA(PRData[4]),
      .*
  );

  apb_uart U_APB_UART (
      .PCLK(clk),
      .PRESETn(rst_n),
      .PSEL(PSel[5]),
      .PENABLE(PEnable),
      .PADDR(PAddr),
      .PWDATA(PWdata),
      .PREADY(PReady[5]),
      .PRDATA(PRData[5]),
      .*
  );

endmodule
