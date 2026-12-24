`timescale 1ns/1ps
module instruction_mem (
    input  logic [31:0] instr_addr,
    output logic [31:0] instr
);
    // GPI byte to GPO; GPIO upper input nibble to lower output nibble.
    always_comb begin
        case (instr_addr[31:2])
            30'd0:  instr = 32'h200000b7; // lui  x1, 0x20000
            30'd1:  instr = 32'h200013b7; // lui  x7, 0x20001
            30'd2:  instr = 32'h200025b7; // lui  x11, 0x20002
            30'd3:  instr = 32'h0ff00413; // addi x8, x0, 255
            30'd4:  instr = 32'h0083a023; // sw   x8, 0(x7)
            30'd5:  instr = 32'h0080a023; // sw   x8, 0(x1)
            30'd6:  instr = 32'h00f00693; // addi x13, x0, 15
            30'd7:  instr = 32'h00d5a023; // sw x13, 0(x11), GPIO DDR
            30'd8:  instr = 32'h0043a483; // lw x9, 4(x7), GPI IDR
            30'd9:  instr = 32'h0090a223; // sw x9, 4(x1), GPO ODR
            30'd10: instr = 32'h0085a603; // lw x12, 8(x11), GPIO IDR
            30'd11: instr = 32'h00465613; // srli x12, x12, 4
            30'd12: instr = 32'h00c5a223; // sw x12, 4(x11), GPIO ODR
            30'd13: instr = 32'hfedff06f; // jal x0, -20
            default: instr = 32'h00000013;
        endcase
    end
endmodule
