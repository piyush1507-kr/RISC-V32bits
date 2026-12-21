# ============================================================================
# File: programs/print.s
# Description: Prints "Hello World\n" via ECALL trap -> MMIO UART (0x10000000)
#              Inspired by Sangam-SoC running on our 5-stage RV32I+Zicsr core!
# ============================================================================

    .section .text
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0           # Register M-mode trap handler
    lui  s0, 0x10000         # s0 = 0x1000_0000 (MMIO UART TX)

    li   a0, 0x48            # 'H'
    ecall
    li   a0, 0x65            # 'e'
    ecall
    li   a0, 0x6c            # 'l'
    ecall
    li   a0, 0x6c            # 'l'
    ecall
    li   a0, 0x6f            # 'o'
    ecall
    li   a0, 0x20            # ' '
    ecall
    li   a0, 0x57            # 'W'
    ecall
    li   a0, 0x6f            # 'o'
    ecall
    li   a0, 0x72            # 'r'
    ecall
    li   a0, 0x6c            # 'l'
    ecall
    li   a0, 0x64            # 'd'
    ecall
    li   a0, 0x0a            # '\n'
    ecall

    li   x31, 0xCAFEBABE
done:
    j    done

handler:
    sb   a0, 0(s0)           # Write ASCII byte to MMIO UART
    csrr t1, mepc
    addi t1, t1, 4           # Advance past ECALL
    csrw mepc, t1
    mret
