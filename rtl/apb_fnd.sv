`timescale 1ns / 1ps
 module apb_fnd (
    input  logic 		    PCLK,
	  input  logic 		    PRESETn,
	  input  logic [11:0]	PADDR,
	  input  logic [31:0]	PWDATA,
	  input  logic 		    PWRITE,
	  input  logic 		    PENABLE,
	  input  logic 		    PSEL,
	  output logic 		    PREADY,
	  output logic [31:0]	PRDATA,
    output logic [3:0]  fnd_com,
    output logic [7:0]  fnd_font
 );


    logic ctr;
    logic [13:0] odr;

    assign PREADY = PSEL&PENABLE;

    always_ff @(posedge PCLK, negedge PRESETn) begin
        if(!PRESETn) begin
             odr <= 14'b0;
             ctr <= 1'b0;
		end else if(PREADY&PWRITE)begin
			if(PADDR[11:2] == 10'd0) ctr <= PWDATA[0];
			else if(PADDR[11:2] == 10'd1) odr <= PWDATA[13:0];
		end
    end

    always_comb begin
      PRDATA = (PADDR[11:2] == 0) ? ctr : odr;
    end


   fnd_controller U_FND_CONTROLLER (
      .clk(PCLK),
      .rst(~PRESETn),
      .en(ctr),
      .fnd_data(odr),
      .fnd_com(fnd_com),
      .fnd_font(fnd_font)
   );
   
 endmodule