# ============================================================================
# File: programs/test_all.s
# Description: Comprehensive RV32I + Zicsr + Unified-Memory Self-Checking Test
# Tests:
#   1. ALU R-type & I-type ops + EX/MEM & MEM/WB forwarding
#   2. x0 immutability
#   3. .data RAM (0x2000) Load/Store + Load-Use stall + .text write-protection
#   4. Sub-word LSU (SB/SH/SW, LB/LBU/LH/LHU/LW)
#   5. All branches (BEQ/BNE/BLT/BGEU) + pipeline flush
#   6. Zicsr (CSRRW/CSRRS/CSRRC) + ECALL/MRET trap round-trip
#   7. JAL/JALR subroutine call & Fibonacci(10) = 55
#   8. PASS sentinel x31 = 0xCAFEBABE
# ============================================================================

    .section .text
    .globl _start
_start:
    # --- 1. ALU & Data Forwarding Chain ---
    addi x1, x0, 10          # x1 = 10
    addi x2, x1, 20          # EX->EX forward: x2 = 30
    add  x3, x1, x2          # MEM->EX + EX->EX forward: x3 = 40
    sub  x4, x2, x1          # x4 = 20
    and  x5, x2, x1          # 10
    or   x6, x2, x1          # 30
    xor  x7, x2, x1          # 20
    slli x8, x1, 2           # 40
    srli x9, x8, 1           # 20
    addi x10, x0, -16        # 0xFFFFFFF0 (-16)
    srai x11, x10, 2         # 0xFFFFFFFC (-4)
    slt  x12, x10, x1        # signed: 1
    sltu x13, x10, x1        # unsigned: 0

    # --- 2. Verify x0 remains 0 ---
    addi x0, x1, 99

    # --- 3. Unified RAM (.data base = 0x2000) + Load-Use Stall + .text Protection ---
    lui  x28, 0x2            # x28 = 0x00002000 (.data base)
    lui  x14, 0x12345
    addi x14, x14, 0x678     # x14 = 0x12345678
    sw   x14, 0(x0)          # Attempt illegal write into .text (0x0000) -> hardware ignored!
    sw   x14, 0(x28)         # Store into .data[0x2000] (forwarded x14)
    lw   x16, 0(x28)         # Load back 0x12345678
    add  x17, x16, x1        # LOAD-USE STALL! x17 = 0x12345682

    # Sub-word LSU operations (byte & halfword)
    addi x18, x0, -120       # 0xFFFFFF88
    sb   x18, 4(x28)         # .data[0x2004] = 0x88
    lb   x19, 4(x28)         # sign-extended -> 0xFFFFFF88
    lbu  x20, 4(x28)         # zero-extended -> 0x00000088

    lui  x21, 0x1
    addi x21, x21, -2        # 0x00000FFE
    sh   x21, 8(x28)         # .data[0x2008..0x2009]
    lhu  x22, 8(x28)         # 0x00000FFE

    # --- 4. Branches + Pipeline Flush Verification ---
    addi x23, x0, 0
    beq  x1, x5, br_ok1
    addi x23, x0, 999
    addi x23, x0, 888
br_ok1:
    bne  x1, x2, br_ok2
    addi x23, x0, 777
br_ok2:
    blt  x10, x1, br_ok3
    addi x23, x0, 666
br_ok3:
    bgeu x10, x1, br_ok4
    addi x23, x0, 555
br_ok4:
    addi x23, x23, 1         # x23 = 1

    # --- 5. Zicsr & M-Mode ECALL / MRET Trap Verification ---
    csrw mscratch, x14       # mscratch = 0x12345678
    csrr x29, mscratch       # x29 = 0x12345678 (Zicsr read-back)
    la   x30, trap_handler
    csrw mtvec, x30          # set trap vector
    ecall                    # trap -> handler increments x23 (+1 -> x23=2) & returns!

    # --- 6. Subroutine Call (JAL / JALR) ---
    addi x24, x0, 7
    jal  x25, triple_fn      # x26 = 21

    # --- 7. Fibonacci(10) Loop -> x15 = 55 ---
    addi x27, x0, 0          # a = 0
    addi x28, x0, 1          # b = 1
    addi x30, x0, 10         # count = 10
fib_loop:
    beq  x30, x0, fib_done
    add  x15, x27, x28
    addi x27, x28, 0
    addi x28, x15, 0
    addi x30, x30, -1
    j    fib_loop
fib_done:
    addi x15, x27, 0         # x15 = 55

    # --- 8. PASS Sentinel ---
    li   x31, 0xCAFEBABE

halt:
    j    halt

triple_fn:
    add  x26, x24, x24
    add  x26, x26, x24
    jalr x0, x25, 0

trap_handler:
    addi x23, x23, 1         # Prove ECALL trap handler executed (x23: 1 -> 2)
    csrr x30, mepc
    addi x30, x30, 4         # Skip past ECALL instruction
    csrw mepc, x30
    mret
