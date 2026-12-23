`timescale 1ns / 1ps

import rv32i_pkg::*;

module tb_rv32i ();
  logic clk = 0;
  logic rst_n = 0;
  logic [7:0] GPI, GPO;

  rv32i_top dut (
      .clk  (clk),
      .rst  (~rst_n),
      .GPI  (GPI),
      .GPO  (GPO)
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

    #25000;
    $finish;
  end

endmodule

