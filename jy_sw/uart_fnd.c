// C equivalent of the supplied RV32I ROM.
// No byte reassembly is needed: APB UART already handles 32-bit words.
typedef unsigned int u32;
#define MMIO(addr) (*(volatile u32 *)(addr))

#define UART_TX_DATA MMIO(0x20004000u)
#define UART_RX_DATA MMIO(0x20004004u)
#define UART_STATUS  MMIO(0x20004008u)
#define TX_READY 1u
#define RX_VALID 2u

#define FND_CTR MMIO(0x20003000u)
#define FND_ODR MMIO(0x20003004u)

// Here getc/putc transfer a complete 4-byte word, not a single char.
static inline int UART_getc(u32 *rdata) {
    if (!(UART_STATUS & RX_VALID))
        return 0;
    *rdata = UART_RX_DATA;
    return 1;
}
static inline void UART_putc(u32 wdata) {
    while (!(UART_STATUS & TX_READY)) {}
    UART_TX_DATA = wdata;
}
static inline void FND_init(u32 enable) {
    FND_CTR = enable & 1u;
}
static inline void FND_write(u32 wdata) {
    FND_ODR = wdata;
}
__attribute__((noreturn)) void _start(void) {
    u32 word;
    FND_init(1u);
    for (;;) {
        if (UART_getc(&word)) {
            FND_write(word);
            UART_putc(word);
        }
    }
}
