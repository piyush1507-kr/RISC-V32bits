# ============================================================================
# File: programs/print.s
# Description: Prints "Hello World\n" via JAL/RET subroutine -> MMIO UART
#              (0x10000000) using pure RV32I base instructions.
# ============================================================================

    .section .text
    .globl _start
_start:
    lui  s0, 0x10000         # s0 = 0x1000_0000 (MMIO UART TX)

    li   a0, 0x48            # 'H'
    jal  ra, putchar
    li   a0, 0x65            # 'e'
    jal  ra, putchar
    li   a0, 0x6c            # 'l'
    jal  ra, putchar
    li   a0, 0x6c            # 'l'
    jal  ra, putchar
    li   a0, 0x6f            # 'o'
    jal  ra, putchar
    li   a0, 0x20            # ' '
    jal  ra, putchar
    li   a0, 0x57            # 'W'
    jal  ra, putchar
    li   a0, 0x6f            # 'o'
    jal  ra, putchar
    li   a0, 0x72            # 'r'
    jal  ra, putchar
    li   a0, 0x6c            # 'l'
    jal  ra, putchar
    li   a0, 0x64            # 'd'
    jal  ra, putchar
    li   a0, 0x0a            # '\n'
    jal  ra, putchar

    li   x31, 0xCAFEBABE
done:
    j    done

putchar:
    sb   a0, 0(s0)           # Write ASCII byte to MMIO UART
    ret
