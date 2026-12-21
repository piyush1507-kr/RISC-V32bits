# ============================================================================
# File: programs/sum.s
# Description: Computes Sum(1..20) = 210 into x8 (inspired by Sangam-SoC)
# ============================================================================

    .section .text
    .globl _start
_start:
    addi x8, x0, 0           # sum = 0
    addi x5, x0, 1           # i = 1
    addi x6, x0, 21          # limit = 21
loop:
    beq  x5, x6, done
    add  x8, x8, x5          # sum += i
    addi x5, x5, 1           # i++
    j    loop
done:
    li   x31, 0xCAFEBABE
halt:
    j    halt
