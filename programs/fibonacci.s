# ============================================================================
# File: programs/fibonacci.s
# Description: Computes Fib(12) = 144 into x10 and stores Fib(0..12) in .data
# ============================================================================

    .section .text
    .globl _start
_start:
    lui  x2, 0x2             # base = 0x2000 (.data)
    addi x5, x0, 0           # a = 0
    addi x6, x0, 1           # b = 1
    addi x7, x0, 12          # N = 12
    addi x8, x0, 0           # offset = 0
fib_loop:
    sw   x5, 0(x2)
    addi x2, x2, 4
    beq  x7, x0, fib_done
    add  x9, x5, x6
    addi x5, x6, 0
    addi x6, x9, 0
    addi x7, x7, -1
    j    fib_loop
fib_done:
    addi x10, x5, 0          # x10 = Fib(12) = 144
    li   x31, 0xCAFEBABE
halt:
    j    halt
