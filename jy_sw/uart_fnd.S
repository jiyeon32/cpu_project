# Stackless RV32I; assembly equivalent of uart_fnd.c.
# x10: UART base, x14: FND base, x11: received word.
# All accesses are aligned LW/SW and no RAM is required.
_start:
    lui  x10, 0x20004
    lui  x14, 0x20003
    addi x15, x0, 1
    sw   x15, 0(x14)
rx_wait:
    lw   x11, 8(x10)
    andi x11, x11, 2
    beq  x11, x0, rx_wait
    lw   x11, 4(x10)
    sw   x11, 4(x14)
tx_wait:
    lw   x12, 8(x10)
    andi x12, x12, 1
    beq  x12, x0, tx_wait
    sw   x11, 0(x10)
    jal  x0, rx_wait
