`timescale 1ns / 1ps

module apb_uart (
    input  logic        PCLK,
    input  logic        PRESETn,
    input  logic        PSEL,
    input  logic        PENABLE,
    input  logic        PWRITE,
    input  logic        rx,
    input  logic [31:0] PADDR,
    input  logic [31:0] PWDATA,

    output logic        PREADY,
    output logic        tx,
    output logic [31:0] PRDATA
);

    // ------------------------------------------------------------
    // 1. UART Register Map
    // ------------------------------------------------------------
    localparam logic [11:0] TX_DATA = 12'h000;
    localparam logic [11:0] RX_DATA = 12'h004;
    localparam logic [11:0] STATUS  = 12'h008;
    localparam logic [11:0] CTRL    = 12'h00C;

    // ------------------------------------------------------------
    // 2. Internal Signals
    // ------------------------------------------------------------
    logic [11:0] off;

    logic access;
    logic fire;

    logic wr_word;
    logic rd_word;
    logic clear_errors;

    logic [31:0] tx_hold_reg;
    logic [1:0]  tx_byte_cnt;
    logic tx_hold_valid;
    logic tx_word_ready;

    logic [7:0] tx_byte;
    logic tx_push;
    logic tx_pop;
    logic tx_full;
    logic tx_empty;
    logic [7:0] tx_head;
    logic tx_busy;

    logic [31:0] rx_hold_reg;
    logic [1:0]  rx_byte_cnt;
    logic rx_word_valid;
    logic rx_done;
    logic frame_err;

    logic rx_full;
    logic rx_empty;
    logic [7:0] rx_head;
    logic [7:0] rx_data;
    logic rx_push;
    logic rx_pop;

    logic overrun;
    logic framing;

    assign off = PADDR[11:0];

    // ------------------------------------------------------------
    // 3. APB Transaction Control
    // ------------------------------------------------------------
    assign access = PSEL && PENABLE;

    // TX_DATA Write는 Holding Register가 비어 있을 때 수락한다.
    // RX_DATA Read는 완성된 32-bit Word가 있을 때 수락한다.
    assign PREADY = access
                  && (!(PWRITE && (off == TX_DATA)) || tx_word_ready)
                  && (!(!PWRITE && (off == RX_DATA)) || rx_word_valid);

    assign fire = access && PREADY;

    assign wr_word = fire && PWRITE && (off == TX_DATA);
    assign rd_word = fire && !PWRITE && (off == RX_DATA);

    assign clear_errors = fire && PWRITE &&
                          (off == CTRL) && PWDATA[0];

    // ------------------------------------------------------------
    // 4. UART Register Read Data
    // ------------------------------------------------------------
    always_comb begin
        PRDATA = 32'd0;

        case (off)
            RX_DATA: begin
                PRDATA = rx_hold_reg;
            end

            STATUS: begin
                PRDATA = {
                    24'd0,
                    framing,
                    overrun,
                    rx_empty,
                    rx_full,
                    tx_empty,
                    tx_full,
                    rx_word_valid,
                    tx_word_ready
                };
            end

            default: begin
                PRDATA = 32'd0;
            end
        endcase
    end

    // ------------------------------------------------------------
    // 5. TX Holding Register 및 Word-to-Byte Serializer
    // ------------------------------------------------------------
    // 새 32-bit Word를 받을 수 있는 상태인지 나타낸다.
    assign tx_word_ready = !tx_hold_valid;

    // Holding Register의 Byte를 Little Endian 순서로 FIFO에 전달한다.
    assign tx_byte = tx_hold_reg[8 * tx_byte_cnt +: 8];

    // Holding Register에 데이터가 있고 FIFO 공간이 있으면 Push한다.
    assign tx_push = tx_hold_valid && !tx_full;

    // FIFO에 데이터가 있고 UART TX가 Busy가 아니면 Pop한다.
    assign tx_pop = !tx_empty && !tx_busy;

    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            tx_hold_reg   <= 32'd0;
            tx_hold_valid <= 1'b0;
            tx_byte_cnt   <= 2'd0;
        end else begin
            if (wr_word) begin
                tx_hold_reg   <= PWDATA;
                tx_hold_valid <= 1'b1;
                tx_byte_cnt   <= 2'd0;
            end else if (tx_push) begin
                tx_byte_cnt <= tx_byte_cnt + 1'b1;

                if (tx_byte_cnt == 2'd3) begin
                    tx_hold_valid <= 1'b0;
                end
            end
        end
    end

    // ------------------------------------------------------------
    // 6. RX FIFO 및 Byte-to-Word Assembler
    // ------------------------------------------------------------
    // 완성된 Word를 아직 CPU가 읽지 않았다면 추가 Byte 결합을 멈춘다.
    assign rx_pop = !rx_empty && !rx_word_valid;

    // RX FIFO가 가득 찬 경우라도 같은 Clock에 Pop이 발생하면 Push를 허용한다.
    assign rx_push = rx_done && (!rx_full || rx_pop);

    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            rx_hold_reg   <= 32'd0;
            rx_byte_cnt   <= 2'd0;
            rx_word_valid <= 1'b0;

            framing      <= 1'b0;
            overrun      <= 1'b0;
        end else begin
            if (clear_errors) begin
                framing <= 1'b0;
                overrun <= 1'b0;
            end

            if (frame_err) begin
                framing <= 1'b1;
            end

            if (rx_done && !rx_push) begin
                overrun <= 1'b1;
            end

            // CPU가 RX_DATA를 읽으면 완성된 Word를 소비한 것으로 처리한다.
            if (rd_word) begin
                rx_word_valid <= 1'b0;
            end

            // RX FIFO에서 꺼낸 Byte를 Holding Register의 해당 위치에 저장한다.
            if (rx_pop) begin
                rx_hold_reg[8 * rx_byte_cnt +: 8] <= rx_head;
                rx_byte_cnt <= rx_byte_cnt + 1'b1;

                if (rx_byte_cnt == 2'd3) begin
                    rx_word_valid <= 1'b1;
                end
            end
        end
    end

    // ------------------------------------------------------------
    // 7. TX FIFO
    //    4 x 8-bit FIFO
    // ------------------------------------------------------------
    uart_fifo txq (
        .clk    (PCLK),
        .rst_n  (PRESETn),
        .push   (tx_push),
        .pop    (tx_pop),
        .din    (tx_byte),
        .head   (tx_head),
        .full   (tx_full),
        .empty  (tx_empty)
    );

    // ------------------------------------------------------------
    // 8. RX FIFO
    //    4 x 8-bit FIFO
    // ------------------------------------------------------------
    uart_fifo rxq (
        .clk    (PCLK),
        .rst_n  (PRESETn),
        .push   (rx_push),
        .pop    (rx_pop),
        .din    (rx_data),
        .head   (rx_head),
        .full   (rx_full),
        .empty  (rx_empty)
    );

    // ------------------------------------------------------------
    // 9. UART Physical Layer
    // ------------------------------------------------------------
    uart_phy phy (
        .clk       (PCLK),
        .rst_n     (PRESETn),
        .rx        (rx),
        .tx_start  (tx_pop),
        .tx_data   (tx_head),
        .tx        (tx),
        .tx_busy   (tx_busy),
        .rx_done   (rx_done),
        .frame_err (frame_err),
        .rx_data   (rx_data)
    );

endmodule
