`timescale 1ns / 1ps

module apb_requester (
    input logic clk, rst, wReq, rReq,
    input logic [31:0] Addr, wData,
    input logic [2:0] itype,
    input logic [5:0] PReady,
    input logic [31:0] PRData [0:5],
    output logic [31:0] PAddr, PWdata, rData,
    output logic [2:0] ptype,
    output logic PWRITE, PEnable, READY,
    output logic [5:0] PSel
);
    typedef enum logic [1:0] {IDLE, SETUP, ACCESS} apb_state_e;
    apb_state_e apb_state;
    logic capture, selected, selected_ready;

    assign capture = !rst && apb_state == IDLE && (wReq || rReq);
    assign selected = !rst && apb_state != IDLE;
    assign PEnable = !rst && apb_state == ACCESS;
    assign READY = PEnable && selected_ready;

    apb_requester_datapath U_DATAPATH (.*);

    always_ff @(posedge clk or posedge rst) begin
        if (rst)
            apb_state <= IDLE;
        else begin
            case (apb_state)
                IDLE:   if (capture) apb_state <= SETUP;
                SETUP:  apb_state <= ACCESS;
                ACCESS: if (READY) apb_state <= IDLE;
                default: apb_state <= IDLE;
            endcase
        end
    end
endmodule

module apb_mmio_register #(
    parameter bit READ_ONLY = 1'b0
) (
    input logic clk, rst, PSel, PEnable, PWRITE,
    input logic [31:0] PWdata, pin_data,
    input logic [2:0] ptype,
    output logic PReady,
    output logic [31:0] PRData
);
    logic [31:0] register_value;
    logic [31:0] read_value;
    assign PReady = PSel && PEnable;
    assign read_value = READ_ONLY ? pin_data : register_value;

    always_comb begin
        case (ptype)
            3'b000: PRData = {{24{read_value[7]}}, read_value[7:0]};
            3'b001: PRData = {{16{read_value[15]}}, read_value[15:0]};
            3'b100: PRData = {24'b0, read_value[7:0]};
            3'b101: PRData = {16'b0, read_value[15:0]};
            default: PRData = read_value;
        endcase
    end

    always_ff @(posedge clk or posedge rst) begin
        if (rst)
            register_value <= '0;
        else if (PReady && PWRITE && !READ_ONLY) begin
            case (ptype)
                3'b000: register_value[7:0] <= PWdata[7:0];
                3'b001: register_value[15:0] <= PWdata[15:0];
                3'b010: register_value <= PWdata;
                default: ;
            endcase
        end
    end
endmodule
