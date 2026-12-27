`timescale 1ns / 1ps

// ------------------------------------------------------------
// UART Physical Layer
//  - System Clock : 100 MHz
//  - Baud Rate    : 9600 bps
//  - Oversampling : 16x
//  - Frame Format : 8N1
//  - Clock Domain : Single Clock Domain
// ------------------------------------------------------------
module uart_phy (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       rx,
    input  logic       tx_start,
    input  logic [7:0] tx_data,

    output logic       tx,
    output logic       tx_busy,
    output logic       rx_done,
    output logic       frame_err,
    output logic [7:0] rx_data
);

    // ------------------------------------------------------------
    // 1. Baud Tick Generator
    //    100MHz / (9600bps x 16) = 약 651 clocks
    // ------------------------------------------------------------
    localparam logic [9:0] BAUD_TICK_LAST = 10'd650;

    logic [9:0] div_count;
    logic b_tick;

    assign b_tick = (div_count == BAUD_TICK_LAST);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div_count <= 10'd0;
        end else begin
            if (b_tick) begin
                div_count <= 10'd0;
            end else begin
                div_count <= div_count + 1'b1;
            end
        end
    end

    // ------------------------------------------------------------
    // 2. UART TX / RX State Definition
    // ------------------------------------------------------------
    typedef enum logic [1:0] {
        IDLE  = 2'd0,
        START = 2'd1,
        DATA  = 2'd2,
        STOP  = 2'd3
    } state_t;

    state_t tx_state;
    state_t rx_state;

    // ------------------------------------------------------------
    // 3. UART TX Internal Registers
    // ------------------------------------------------------------
    logic [7:0] tx_shift;

    logic [3:0] tx_b_tick_cnt_reg;
    logic [2:0] tx_bit_cnt_reg;

    logic pending;

    // TX가 데이터를 처리 중이거나 다음 전송을 기다리는 상태인지 나타낸다.
    assign tx_busy = pending || (tx_state != IDLE);

    // ------------------------------------------------------------
    // 4. UART TX FSM
    // ------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_state          <= IDLE;
            pending           <= 1'b0;
            tx                <= 1'b1;

            tx_b_tick_cnt_reg <= 4'd0;
            tx_bit_cnt_reg    <= 3'd0;
            tx_shift          <= 8'd0;
        end else begin
            // 새 Byte를 한 번만 Holding Register에 저장한다.
            if (tx_start && !tx_busy) begin
                tx_shift <= tx_data;
                pending  <= 1'b1;
            end else if (b_tick) begin
                if (tx_state == IDLE) begin
                    // Pending 데이터가 있으면 Start Bit를 출력한다.
                    if (pending) begin
                        pending           <= 1'b0;
                        tx                <= 1'b0;
                        tx_state          <= START;
                        tx_b_tick_cnt_reg <= 4'd0;
                        tx_bit_cnt_reg    <= 3'd0;
                    end
                end else begin
                    tx_b_tick_cnt_reg <= tx_b_tick_cnt_reg + 1'b1;

                    // 각 UART Bit를 16개의 Baud Tick 동안 유지한다.
                    if (tx_b_tick_cnt_reg == 4'd15) begin
                        case (tx_state)
                            START: begin
                                tx       <= tx_shift[0];
                                tx_state <= DATA;
                            end

                            DATA: begin
                                if (tx_bit_cnt_reg == 3'd7) begin
                                    tx       <= 1'b1;
                                    tx_state <= STOP;
                                end else begin
                                    tx_bit_cnt_reg <= tx_bit_cnt_reg + 1'b1;
                                    tx           <= tx_shift[1];
                                    tx_shift     <= tx_shift >> 1;
                                end
                            end

                            STOP: begin
                                tx_state <= IDLE;
                            end

                            default: begin
                                tx_state <= IDLE;
                            end
                        endcase
                    end
                end
            end
        end
    end

    // ------------------------------------------------------------
    // 5. RX Input Synchronizer
    //    외부 비동기 RX 입력을 2단 Flip-Flop으로 동기화한다.
    // ------------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) logic [1:0] sync_rx;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_rx <= 2'b11;
        end else begin
            sync_rx <= {sync_rx[0], rx};
        end
    end

    // ------------------------------------------------------------
    // 6. UART RX Internal Registers
    // ------------------------------------------------------------
    logic [3:0] rx_b_tick_cnt_reg;
    logic [2:0] rx_bit_cnt_reg;

    // ------------------------------------------------------------
    // 7. UART RX FSM
    // ------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_state          <= IDLE;
            rx_b_tick_cnt_reg <= 4'd0;
            rx_bit_cnt_reg    <= 3'd0;

            rx_done           <= 1'b0;
            frame_err         <= 1'b0;
            rx_data           <= 8'd0;
        end else begin
            // 완료 및 오류 신호는 기본적으로 1 Clock Pulse로 유지한다.
            rx_done   <= 1'b0;
            frame_err <= 1'b0;

            if (b_tick) begin
                rx_b_tick_cnt_reg <= rx_b_tick_cnt_reg + 1'b1;

                case (rx_state)
                    IDLE: begin
                        rx_b_tick_cnt_reg <= 4'd0;

                        // RX Line이 Low가 되면 Start Bit 후보로 진입한다.
                        if (!sync_rx[1]) begin
                            rx_state <= START;
                        end
                    end

                    START: begin
                        // Start Bit 중앙(8번째 Tick)에서 Low인지 확인한다.
                        if (rx_b_tick_cnt_reg == 4'd7) begin
                            rx_b_tick_cnt_reg <= 4'd0;
                            rx_bit_cnt_reg    <= 3'd0;

                            if (sync_rx[1]) begin
                                rx_state <= IDLE;
                            end else begin
                                rx_state <= DATA;
                            end
                        end
                    end

                    DATA: begin
                        // 각 Data Bit의 중앙(16번째 Tick)에서 샘플링한다.
                        if (rx_b_tick_cnt_reg == 4'd15) begin
                            rx_data[rx_bit_cnt_reg] <= sync_rx[1];
                            rx_bit_cnt_reg <= rx_bit_cnt_reg + 1'b1;

                            if (rx_bit_cnt_reg == 3'd7) begin
                                rx_state <= STOP;
                            end
                        end
                    end

                    STOP: begin
                        // Stop Bit가 High이면 정상 수신 완료이다.
                        if (rx_b_tick_cnt_reg == 4'd15) begin
                            rx_done   <= sync_rx[1];
                            frame_err <= !sync_rx[1];
                            rx_state  <= IDLE;
                        end
                    end

                    default: begin
                        rx_state <= IDLE;
                    end
                endcase
            end
        end
    end

endmodule
