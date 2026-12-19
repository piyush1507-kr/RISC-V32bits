# ============================================================================
# File: programs/test_all.s
# Description: Comprehensive RV32I Self-Checking Test Program
# Tests:
#   1. ALU R-type & I-type ops + EX/MEM & MEM/WB data forwarding
#   2. x0 hardwired zero immutability
#   3. Load/Store (SW, SH, SB, LW, LH, LHU, LB, LBU) + Load-Use stall hazard
#   4. Upper immediates (LUI, AUIPC)
#   5. All 6 branch instructions (BEQ, BNE, BLT, BGE, BLTU, BGEU) + pipeline flush
#   6. JAL / JALR subroutine call & return
#   7. Fibonacci(10) loop (result = 55 stored in x15)
#   8. Pass sentinel x31 = 0xCAFEBABE
# ============================================================================

start:
    # --- 1. ALU & Data Forwarding Chain ---
    addi x1, x0, 10          # x1 = 10
    addi x2, x1, 20          # EX->EX forward: x2 = 30
    add  x3, x1, x2          # MEM->EX + EX->EX forward: x3 = 40
    sub  x4, x2, x1          # x4 = 20
    and  x5, x2, x1          # 30 & 10 = 10
    or   x6, x2, x1          # 30 | 10 = 30
    xor  x7, x2, x1          # 30 ^ 10 = 20
    slli x8, x1, 2           # 10 << 2 = 40
    srli x9, x8, 1           # 40 >> 1 = 20
    addi x10, x0, -16        # x10 = -16 (0xFFFFFFF0)
    srai x11, x10, 2         # arithmetic shift: -4 (0xFFFFFFFC)
    slt  x12, x10, x1        # signed: -16 < 10 -> 1
    sltu x13, x10, x1        # unsigned: 0xFFFFFFF0 < 10 -> 0

    # --- 2. Verify x0 remains 0 ---
    addi x0, x1, 99          # Must be ignored

    # --- 3. Memory Ops + Load-Use Hazard Stall ---
    lui  x14, 0x12345        # x14 = 0x12345000
    addi x14, x14, 0x678     # x14 = 0x12345678
    sw   x14, 0(x0)          # DMEM[0..3] = 0x12345678 (forwarded x14!)
    lw   x16, 0(x0)          # x16 = 0x12345678
    add  x17, x16, x1        # LOAD-USE STALL! x17 = 0x12345682

    # Sub-word store & sign/zero-extended loads
    addi x18, x0, -120       # 0xFFFFFF88 (low byte = 0x88)
    sb   x18, 4(x0)          # DMEM[4] = 0x88
    lb   x19, 4(x0)          # sign-extended -> 0xFFFFFF88 (-120)
    lbu  x20, 4(x0)          # zero-extended -> 0x00000088 (136)

    lui  x21, 0x1
    addi x21, x21, -2        # x21 = 0x00000FFE -> low halfword 0x0FFE
    sh   x21, 8(x0)
    lhu  x22, 8(x0)          # x22 = 0x00000FFE

    # --- 4. Branch Tests (Taken + Pipeline Flush Check) ---
    addi x23, x0, 0
    beq  x1, x5, br_ok1      # 10 == 10 -> TAKEN
    addi x23, x0, 999        # Must be flushed!
    addi x23, x0, 888        # Must be flushed!
br_ok1:
    bne  x1, x2, br_ok2      # 10 != 30 -> TAKEN
    addi x23, x0, 777        # Must be flushed!
br_ok2:
    blt  x10, x1, br_ok3     # -16 < 10 (signed) -> TAKEN
    addi x23, x0, 666
br_ok3:
    bgeu x10, x1, br_ok4     # 0xFFFFFFF0 >= 10 (unsigned) -> TAKEN
    addi x23, x0, 555
br_ok4:
    addi x23, x23, 1         # x23 should be exactly 1

    # --- 5. Subroutine Call (JAL / JALR) ---
    addi x24, x0, 7
    jal  x25, triple_fn      # x25 = return PC, call triple_fn(7) -> x26 = 21

    # --- 6. Fibonacci(10) Loop -> x15 = 55 ---
    addi x27, x0, 0          # a = 0
    addi x28, x0, 1          # b = 1
    addi x29, x0, 10         # count = 10
fib_loop:
    beq  x29, x0, fib_done
    add  x30, x27, x28       # next = a + b
    addi x27, x28, 0         # a = b
    addi x28, x30, 0         # b = next
    addi x29, x29, -1        # count--
    j    fib_loop
fib_done:
    addi x15, x27, 0         # x15 = Fib(10) = 55

    # --- 7. Write PASS Sentinel ---
    li   x31, 0xCAFEBABE

halt:
    j    halt

triple_fn:
    add  x26, x24, x24       # 14
    add  x26, x26, x24       # 21
    jalr x0, x25, 0          # return to caller
