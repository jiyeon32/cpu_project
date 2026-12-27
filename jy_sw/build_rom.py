#!/usr/bin/env python3
"""Encode the small stackless RV32I program into the 128-word ROM.
Supports only the explicit instructions used in uart_fnd.S.
"""
from pathlib import Path
import re

root = Path(__file__).resolve().parent
labels, instructions = {}, []
for raw in (root / "uart_fnd.S").read_text().splitlines():
    line = raw.split("#", 1)[0].strip()
    if not line:
        continue
    if line.endswith(":"):
        labels[line[:-1]] = 4 * len(instructions)
    else:
        instructions.append(line)

def reg(s):
    assert re.fullmatch(r"x\d+", s)
    n = int(s[1:])
    assert 0 <= n <= 31
    return n

def signed(n, bits):
    assert -(1 << (bits - 1)) <= n < (1 << (bits - 1))
    return n & ((1 << bits) - 1)

def encode(line, pc):
    op, *a = re.split(r"[,\s()]+", line.rstrip(")"))
    if op == "lui":
        imm = int(a[1], 0)
        assert 0 <= imm < 2**20
        return imm << 12 | reg(a[0]) << 7 | 0x37
    if op in ("addi", "andi"):
        return (signed(int(a[2], 0), 12) << 20 | reg(a[1]) << 15 |
                (7 if op == "andi" else 0) << 12 | reg(a[0]) << 7 | 0x13)
    if op in ("lw", "sw"):
        r, imm, base = reg(a[0]), signed(int(a[1], 0), 12), reg(a[2])
        if op == "lw":
            return imm << 20 | base << 15 | 2 << 12 | r << 7 | 0x03
        return (imm >> 5) << 25 | r << 20 | base << 15 | 2 << 12 | (imm & 31) << 7 | 0x23
    if op == "beq":
        off = labels[a[2]] - pc
        assert off % 2 == 0
        imm = signed(off, 13)
        return ((imm >> 12) & 1) << 31 | ((imm >> 5) & 63) << 25 | reg(a[1]) << 20 | reg(a[0]) << 15 | ((imm >> 1) & 15) << 8 | ((imm >> 11) & 1) << 7 | 0x63
    if op == "jal":
        off = labels[a[1]] - pc
        assert off % 2 == 0
        imm = signed(off, 21)
        return ((imm >> 20) & 1) << 31 | ((imm >> 1) & 1023) << 21 | ((imm >> 11) & 1) << 20 | ((imm >> 12) & 255) << 12 | reg(a[0]) << 7 | 0x6f
    raise ValueError(op)

words = [encode(line, 4*i) for i, line in enumerate(instructions)]
assert 0 < len(words) <= 128 and all(w & 3 == 3 for w in words)
(root.parent / "rv32i_instr.mem").write_text(
    "".join(f"{w:08x}\n" for w in words + [0x13] * (128 - len(words)))
)
for i, (line, word) in enumerate(zip(instructions, words)):
    print(f"{i*4:04x}: {word:08x}  {line}")
