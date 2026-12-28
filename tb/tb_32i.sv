`timescale 1ns / 1ps

module tb_rv32i ();
   logic clk = 0;
  logic rst_n = 0;
  logic rx = 1;                 // UART idle = 1
  logic [7:0] GPI = 8'h3C;      // SW0~7
  logic [3:0] sw_gpio = 4'h9;   // SW8~11
  wire  [7:0] GPO, GPIO, fnd_font;
  wire  [3:0] fnd_com;
  wire        tx;

  assign GPIO[7:4] = sw_gpio;   // [3:0]은 DUT가 출력

  rv32i_top dut (
      .clk     (clk),
      .rst     (~rst_n),
      .GPI     (GPI),
      .rx      (rx),
      .GPIO    (GPIO),
      .GPO     (GPO),
      .tx      (tx),
      .fnd_font(fnd_font),
      .fnd_com (fnd_com)
  );


  always #5 clk = ~clk;

`ifdef VCS
  initial begin
    $fsdbDumpfile("wave.fsdb");
    $fsdbDumpvars(0, tb_rv32i);
  end
`endif

  initial begin
    #10;
    rst_n = 1;

    // #25000;
    #10ms;
    $finish;
  end

endmodule

