#define __IO volatile
typedef unsigned int u32;

typedef struct { __IO u32 DDR, ODR; }      GPO_typedef;   // 00, 04
typedef struct { __IO u32 DDR, IDR; }      GPI_typedef;   // 00, 04
typedef struct { __IO u32 DDR, ODR, IDR; } GPIO_typedef;  // 00, 04, 08
typedef struct { __IO u32 CTR, ODR; }      FND_typedef;   // 00, 04
typedef struct { __IO u32 TXD, RXD, STS, CTR; } UART_typedef; // 00, 04, 08, 0C

#define GPOA   ((GPO_typedef  *)0x20000000u)
#define GPIB   ((GPI_typedef  *)0x20001000u)
#define GPIOC  ((GPIO_typedef *)0x20002000u)
#define FND    ((FND_typedef  *)0x20003000u)
#define UART0  ((UART_typedef *)0x20004000u)

// UART STATUS (offset 0x08)
#define TX_READY  (1u << 0)   // 4바이트 워드를 쓸 수 있음
#define RX_VALID  (1u << 1)   // 4바이트 워드가 도착함
#define TX_EMPTY  (1u << 3)
#define UART_ERR  (3u << 6)   // [6] overrun, [7] framing

// 자가진단 실패 비트
#define ERR_GPO   (1u << 0)
#define ERR_GPI   (1u << 1)
#define ERR_GPIO  (1u << 2)
#define ERR_FND   (1u << 3)
#define ERR_UART  (1u << 4)

// 문자 4개를 UART 워드 하나로 묶음 (하위 바이트부터 전송)
#define WORD4(a,b,c,d) ((u32)(a) | (u32)(b)<<8 | (u32)(c)<<16 | (u32)(d)<<24)

#ifndef RESULT_MS
#define RESULT_MS 2000   // 자가진단 결과 표시 시간
#define COUNT_MS  1000   // FND 카운트 주기
#endif

// addi(3clk) + bnez(3clk) = 6clk, 100MHz에서 1ms = 16667회
static void delay_ms(u32 ms) {
    while (ms--) {
        u32 n = 16667;
        __asm__ volatile("1: addi %0,%0,-1\n bnez %0,1b" : "+r"(n));
    }
}

static void uart_putw(u32 w) {
    while (!(UART0->STS & TX_READY));
    UART0->TXD = w;
}

static u32 self_test(void) {
    u32 err = 0;

    GPOA->DDR = 0xFF;
    GPOA->ODR = 0xA5;
    if (GPOA->DDR != 0xFF || GPOA->ODR != 0xA5) err |= ERR_GPO;
    GPOA->ODR = 0x5A;
    if (GPOA->ODR != 0x5A) err |= ERR_GPO;

    GPIB->DDR = 0xFF;
    if (GPIB->DDR != 0xFF) err |= ERR_GPI;

    GPIOC->DDR = 0x0F;                 // [3:0] LED 출력, [7:4] 스위치 입력
    GPIOC->ODR = 0x0A;
    if (GPIOC->DDR != 0x0F || GPIOC->ODR != 0x0A) err |= ERR_GPIO;
    if (GPIOC->IDR & 0x0F) err |= ERR_GPIO;   // 출력 핀은 0으로 읽혀야 함

    FND->CTR = 1;
    FND->ODR = 9999;
    if (FND->CTR != 1 || FND->ODR != 9999) err |= ERR_FND;

    UART0->CTR = 1;                    // 에러 플래그 클리어
    if ((UART0->STS & (TX_READY | TX_EMPTY | UART_ERR)) != (TX_READY | TX_EMPTY))
        err |= ERR_UART;

    return err;
}

// "1234" -> 1234, 숫자가 아니면 fallback 반환
static u32 parse4(u32 w, u32 fallback) {
    u32 val = 0;
    for (int i = 0; i < 4; i++) {
        u32 d = (w & 0xFF) - '0';
        if (d > 9) return fallback;
        val = (val << 3) + (val << 1) + d;   // val*10 + d
        w >>= 8;
    }
    return val;
}

int main(void) {
    u32 count = 0, ms = 0;
    u32 err = self_test();

    GPOA->ODR = err;                   // 0이면 모두 통과
    FND->ODR  = err;
    if (err) uart_putw(WORD4('F','A','I','L'));
    else     uart_putw(WORD4('P','A','S','S'));
    uart_putw(WORD4(' ',' ','\r','\n'));
    delay_ms(RESULT_MS);
    while (err);                       // 실패하면 에러 코드를 표시한 채 정지

    while (1) {
        GPOA->ODR  = GPIB->IDR;                 // SW0~7   -> LD0~7
        GPIOC->ODR = (GPIOC->IDR >> 4) & 0x0F;  // SW8~11  -> LD8~11

        if (UART0->STS & RX_VALID) {            // 4바이트가 모였을 때만 읽기
            u32 w = UART0->RXD;
            uart_putw(w);                       // 에코
            count = parse4(w, count);           // "1234" -> FND 1234
            ms = 0;
        }

        FND->ODR = count;
        delay_ms(1);
        if (++ms >= COUNT_MS) {
            ms = 0;
            if (++count >= 10000) count = 0;
        }
    }
}
