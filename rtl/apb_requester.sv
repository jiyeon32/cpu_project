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
