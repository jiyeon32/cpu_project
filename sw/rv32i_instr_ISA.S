# RV32I 37개 명령어 자가검증
# x30 = 현재 테스트 번호, x8 = RAM 주소, x5~x7 = 연산용, x29 = 기대값
# 통과: LED=0xFF, FND=37 / 실패: LED=FND=실패한 테스트 번호

.macro TEST n
    addi x30, x0, \n
.endm
.macro CHECK reg, expect        # reg != expect 이면 fail
    li   x29, \expect
    bne  \reg, x29, fail
.endm

.section .init
.globl _start
_start:
    li   x5, -1                 # x5 = 0xFFFFFFFF (signed -1, unsigned 최대)
    li   x6, 1

# ---------- B-type : 분기됨 / 분기 안 됨 둘 다 확인 ----------
    TEST 1                      # BNE (CHECK가 사용하므로 제일 먼저)
    bne  x5, x6, 1f
    j    fail
1:  bne  x5, x5, fail
    TEST 2                      # BEQ
    beq  x5, x5, 1f
    j    fail
1:  beq  x5, x6, fail
    TEST 3                      # BLT  : -1 < 1
    blt  x5, x6, 1f
    j    fail
1:  blt  x6, x5, fail
    TEST 4                      # BGE  : 1 >= -1
    bge  x6, x5, 1f
    j    fail
1:  bge  x5, x6, fail
    TEST 5                      # BLTU : 1 < 0xFFFFFFFF
    bltu x6, x5, 1f
    j    fail
1:  bltu x5, x6, fail
    TEST 6                      # BGEU : 0xFFFFFFFF >= 1
    bgeu x5, x6, 1f
    j    fail
1:  bgeu x6, x5, fail

# ---------- U-type / J-type / JALR ----------
    TEST 7                      # LUI
    lui  x7, 0x12345
    CHECK x7, 0x12345000
    TEST 8                      # JAL : 점프 + 복귀 주소
    jal  x7, 1f
2:  j    fail
1:  addi x28, x0, %lo(2b)
    bne  x7, x28, fail
    TEST 9                      # AUIPC : x7 = PC + 0x1000
    jal  x28, 1f                # x28 = 바로 다음 명령어의 주소
1:  auipc x7, 1
    sub  x7, x7, x28
    CHECK x7, 0x1000
    TEST 10                     # JALR : 점프 + 복귀 주소
    addi x28, x0, %lo(1f)
    jalr x7, 0(x28)
2:  j    fail
1:  addi x28, x0, %lo(2b)
    bne  x7, x28, fail

# ---------- I-type ----------
    li   x5, 0x80000005         # 음수, 하위 비트 0101
    TEST 11                     # ADDI
    addi x7, x5, -6
    CHECK x7, 0x7FFFFFFF
    TEST 12                     # SLTI  : 음수 < 1 -> 1
    slti x7, x5, 1
    CHECK x7, 1
    TEST 13                     # SLTIU : 큰 양수 < 1 -> 0, 5 < -1(최대) -> 1
    sltiu x7, x5, 1
    CHECK x7, 0
    li   x7, 5
    sltiu x7, x7, -1
    CHECK x7, 1
    TEST 14                     # XORI
    xori x7, x5, -1
    CHECK x7, 0x7FFFFFFA
    TEST 15                     # ORI
    ori  x7, x5, 0x0F0
    CHECK x7, 0x800000F5
    TEST 16                     # ANDI
    andi x7, x5, 0x00C
    CHECK x7, 4
    TEST 17                     # SLLI
    slli x7, x5, 4
    CHECK x7, 0x50
    TEST 18                     # SRLI : 빈자리 0
    srli x7, x5, 1
    CHECK x7, 0x40000002
    TEST 19                     # SRAI : 빈자리 부호비트
    srai x7, x5, 1
    CHECK x7, 0xC0000002

# ---------- R-type ----------
    li   x6, 0x21               # 시프트량은 하위 5비트(=1)만 사용
    TEST 20                     # ADD
    add  x7, x5, x6
    CHECK x7, 0x80000026
    TEST 21                     # SUB
    sub  x7, x5, x6
    CHECK x7, 0x7FFFFFE4
    TEST 22                     # SLL
    sll  x7, x5, x6
    CHECK x7, 0xA
    TEST 23                     # SLT
    slt  x7, x5, x6
    CHECK x7, 1
    TEST 24                     # SLTU
    sltu x7, x5, x6
    CHECK x7, 0
    TEST 25                     # XOR
    xor  x7, x5, x6
    CHECK x7, 0x80000024
    TEST 26                     # SRL
    srl  x7, x5, x6
    CHECK x7, 0x40000002
    TEST 27                     # SRA
    sra  x7, x5, x6
    CHECK x7, 0xC0000002
    TEST 28                     # OR
    or   x7, x5, x6
    CHECK x7, 0x80000025
    TEST 29                     # AND
    and  x7, x5, x6
    CHECK x7, 1

# ---------- Store / Load ----------
    lui  x8, 0x10000            # RAM = 0x1000_0000
    li   x5, 0x8899AABB
    TEST 30                     # SW + LW
    sw   x5, 0(x8)
    lw   x7, 0(x8)
    bne  x7, x5, fail
    TEST 31                     # LW : 음수 offset
    addi x28, x8, 8
    lw   x7, -8(x28)
    bne  x7, x5, fail
    TEST 32                     # LB  : 부호 확장
    lb   x7, 1(x8)
    CHECK x7, 0xFFFFFFAA
    TEST 33                     # LBU : 0 확장
    lbu  x7, 1(x8)
    CHECK x7, 0xAA
    TEST 34                     # LH
    lh   x7, 2(x8)
    CHECK x7, 0xFFFF8899
    TEST 35                     # LHU
    lhu  x7, 2(x8)
    CHECK x7, 0x8899
    li   x6, 0x12345677
    TEST 36                     # SB : 1번 바이트만 바뀌어야 함
    sb   x6, 1(x8)
    lw   x7, 0(x8)
    CHECK x7, 0x889977BB
    TEST 37                     # SH : 상위 2바이트만 바뀌어야 함
    sh   x6, 2(x8)
    lw   x7, 0(x8)
    CHECK x7, 0x567777BB

# ---------- x0는 항상 0 ----------
    TEST 38
    addi x0, x0, 5
    bne  x0, x8, 1f             # x0(0) != RAM 주소 -> 정상
    j    fail
1:  CHECK x0, 0

pass:
    li   x30, 37
    li   x31, 0xFF
    j    show
fail:
    addi x31, x30, 0
show:
    lui  x9, 0x20000            # GPO
    li   x10, 0xFF
    sw   x10, 0(x9)             # GPO DDR
    sw   x31, 4(x9)             # LED
    lui  x9, 0x20003            # FND
    li   x10, 1
    sw   x10, 0(x9)             # FND on
    sw   x30, 4(x9)             # FND 표시
end:
    j    end
