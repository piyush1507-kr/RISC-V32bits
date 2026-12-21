# ============================================================================
# File: programs/bubble_sort.s
# Description: In-place Bubble Sort of 8 integers in .data (0x2000..0x201C)
#              Initial array: [42, 7, 19, 3, 88, 12, 5, 25]
#              Sorted array:  [3, 5, 7, 12, 19, 25, 42, 88]
# ============================================================================

    .section .text
    .globl _start
_start:
    lui  s0, 0x2             # s0 = 0x2000 (.data base)

    # Store unsorted array into .data
    addi t0, x0, 42
    sw   t0, 0(s0)
    addi t0, x0, 7
    sw   t0, 4(s0)
    addi t0, x0, 19
    sw   t0, 8(s0)
    addi t0, x0, 3
    sw   t0, 12(s0)
    addi t0, x0, 88
    sw   t0, 16(s0)
    addi t0, x0, 12
    sw   t0, 20(s0)
    addi t0, x0, 5
    sw   t0, 24(s0)
    addi t0, x0, 25
    sw   t0, 28(s0)

    # Outer loop: i = 7 down to 1
    addi s1, x0, 7
outer_loop:
    beq  s1, x0, sort_done
    addi s2, x0, 0           # j = 0
    mv   s3, s0              # ptr = &arr[0]
inner_loop:
    beq  s2, s1, next_outer
    lw   t1, 0(s3)           # arr[j]
    lw   t2, 4(s3)           # arr[j+1]
    bge  t2, t1, no_swap     # if arr[j+1] >= arr[j], already ordered
    sw   t2, 0(s3)           # swap
    sw   t1, 4(s3)
no_swap:
    addi s3, s3, 4
    addi s2, s2, 1
    j    inner_loop
next_outer:
    addi s1, s1, -1
    j    outer_loop

sort_done:
    lw   a0, 0(s0)           # min = 3
    lw   a1, 28(s0)          # max = 88
    li   x31, 0xCAFEBABE
halt:
    j    halt
