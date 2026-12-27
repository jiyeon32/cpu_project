`timescale 1ns / 1ps

module uart_fnd_soc (
    input  logic clk,
    input  logic rst,
    input  logic rx,
    output logic tx,
    input  logic [15:0] sw,
    output logic [3:0] fnd_com,
    output logic [7:0] fnd_font
);

    // ------------------------------------------------------------
    // 1. Reset Synchronizer
    //    외부 Active High Reset을 내부 Active Low Reset으로 변환한다.
    // ------------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) logic [1:0] sync_rst = 2'b00;
    logic rst_n;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            sync_rst <= 2'b00;
        end else begin
            sync_rst <= {sync_rst[0], 1'b1};
        end
    end

    assign rst_n = sync_rst[1];

    // ------------------------------------------------------------
    // 2. CPU <-> APB Requester Interface
    // ------------------------------------------------------------
    logic [31:0] instr_addr;
    logic [31:0] instr;

    logic [31:0] addr;
    logic [31:0] wdata;
    logic [31:0] rdata;

    logic [2:0] itype;
    logic wreq;
    logic rreq;
    logic READY;

    // ------------------------------------------------------------
    // 3. APB Requester <-> Completer Interface
    // ------------------------------------------------------------
    logic [31:0] PADDR;
    logic [31:0] PWDATA;
    logic [31:0] PRDATA4; // FND
    logic [31:0] PRDATA5; // UART

    logic [5:0] PSELx;
    logic [5:0] PREADY;

    logic PENABLE;
    logic PWRITE;

    // Only FND (slot 4) and UART (slot 5) are connected.
    assign PREADY[3:0] = 4'b0000;

    // ------------------------------------------------------------
    // 4. Instruction Memory
    //    128 x 32-bit Instruction ROM
    // ------------------------------------------------------------
    logic [31:0] instr_rom [0:127];

    initial begin
        $readmemh("rv32i_instr.mem", instr_rom);
    end

    assign instr = instr_rom[instr_addr[8:2]];

    // ------------------------------------------------------------
    // 5. RV32I CPU
    //    기존 CPU 모듈의 포트와 내부 설계는 변경하지 않는다.
    // ------------------------------------------------------------
    rv32i_cpu cpu (
        .clk        (clk),
        .rst_n      (rst_n),
        .instr      (instr),
        .instr_addr (instr_addr),
        .rdata      (rdata),
        .wdata      (wdata),
        .addr       (addr),
        .READY      (READY),
        .itype      (itype),
        .wreq       (wreq),
        .rreq       (rreq)
    );

    // ------------------------------------------------------------
    // 6. APB Requester
    //    기존 APB Requester 모듈을 그대로 사용한다.
    // ------------------------------------------------------------
    apb_requester bus_ifc (
        .PCLK       (clk),
        .PRESETn    (rst_n),

        .PADDR      (PADDR),
        .PSELx      (PSELx),
        .PENABLE    (PENABLE),
        .PWRITE     (PWRITE),
        .PWDATA     (PWDATA),
        .PREADY     (PREADY),

        .PRDATA0    (32'd0),
        .PRDATA1    (32'd0),
        .PRDATA2    (32'd0),
        .PRDATA3    (32'd0),
        .PRDATA4    (PRDATA4),
        .PRDATA5    (PRDATA5),

        .addr       (addr),
        .wdata      (wdata),
        .wreq       (wreq),
        .rreq       (rreq),
        .READY      (READY),
        .rdata      (rdata)
    );

    // ------------------------------------------------------------
    // 7. APB UART Completer
    //    Address Decoder에서 PSELx[5]가 선택될 때 접근한다.
    // ------------------------------------------------------------
    apb_uart uart (
        .PCLK       (clk),
        .PRESETn    (rst_n),
        .PSEL       (PSELx[5]),
        .PENABLE    (PENABLE),
        .PWRITE     (PWRITE),
        .PADDR      (PADDR),
        .PWDATA     (PWDATA),
        .PREADY     (PREADY[5]),
        .PRDATA     (PRDATA5),
        .rx         (rx),
        .tx         (tx)
    );

    // ------------------------------------------------------------
    // 8. APB FND Completer (HEX), base address 0x20003000
    //    Reuses the teammate's existing display scan/decoder blocks.
    // ------------------------------------------------------------
    apb_fnd_hex fnd (
        .PCLK       (clk),
        .PRESETn    (rst_n),
        .PADDR      (PADDR[11:0]),
        .PWDATA     (PWDATA),
        .PWRITE     (PWRITE),
        .PENABLE    (PENABLE),
        .PSEL       (PSELx[4]),
        .PREADY     (PREADY[4]),
        .PRDATA     (PRDATA4),
        .display_mode (sw[15]),
        .fnd_com    (fnd_com),
        .fnd_font   (fnd_font)
    );

endmodule
