# Implementation C program: 3x3 valid convolution, stride 1, no kernel flip,
# computed by the CONV accelerator (MMIO group 2, base 0x4000_0200):
#   C[r][c] = sum_{i,j} K[i][j] * IMG[r+i][c+j]
# IMG pixels unsigned 8-bit, K signed 8-bit, C signed 32-bit.
# The CPU only moves data and controls the accelerator; it multiplies nothing.
#
# DMEM layout (identical to Implementation A, doc/spec/riscv_soc_conv3x3_design_spec.md):
#   0x000 H, 0x004 W (unsigned words, 3..16)
#   0x008 status word: testbench writes PASS = 1, program writes FAIL = 0
#   0x010 IMG (1 byte/pixel, row stride W bytes)
#   0x110 K   (9 signed bytes, row-major, padded to 16 B)
#   0x120 C   (32 bit/element, row stride W-2 words) - written here
#   0x430 GOLDEN (same format as C)                  - written by testbench
#   0x740..0xFFF stack, sp = 0x0000_1000
# CONV registers (word offsets from 0x4000_0200):
#   0x00 CTRL (bit0 START)  0x04 STATUS (bit0 BUSY, bit1 DONE)
#   0x08 IMG_WIDTH  0x0C IMG_HEIGHT  0x10 IMG_ADDR  0x14 IMG_DATA
#   0x18 KER_ADDR   0x1C KER_DATA    0x20 OUT_ADDR  0x24 OUT_DATA (RO)
# Flow: configure W/H, stream IMG and K into the accelerator (auto-increment
# pointers), START, poll DONE, stream the output into C, then the same
# compare / report / halt sequence as Implementation A.
#
# CONV accesses (without the DONE polls) = 3 + H*W + 1 + 9 + 1 + 1 + (H-2)(W-2):
# 115 for 8x8, 467 for 16x16.
#
# Registers: x2 sp, x5 H, x6 W, x7 H-2, x8 W-2, x9 row, x10 column,
# x11 C pointer, x12 output value, x13 K pointer, x16 coefficient counter,
# x17 pixel / temp, x18 coefficient / temp, x21 temp, x22 GOLDEN pointer,
# x23 C end, x24 MMIO base, x26 IMG pointer, x27 CONV base.
    .option norvc
    .section .text
    .globl _start
_start:
    lui  sp, 1                # sp = 0x0000_1000
    lui  x24, 0x40000         # MMIO base 0x4000_0000
    sw   x0, 4(x24)           # LED_OUT = 0 while running
    addi x27, x24, 0x200      # CONV base 0x4000_0200
    lw   x5, 0(x0)            # H
    lw   x6, 4(x0)            # W
    sw   x6, 8(x27)           # IMG_WIDTH  = W
    sw   x5, 12(x27)          # IMG_HEIGHT = H

    # Image: H x W pixels, row-major, IMG_ADDR auto-increments
    sw   x0, 16(x27)          # IMG_ADDR = 0
    addi x26, x0, 0x010       # IMG base
    addi x9, x0, 0
img_row:
    addi x10, x0, 0
img_col:
    lbu  x17, 0(x26)          # pixel, zero-extended
    sw   x17, 20(x27)         # IMG_DATA
    addi x26, x26, 1
    addi x10, x10, 1
    blt  x10, x6, img_col
    addi x9, x9, 1
    blt  x9, x5, img_row

    # Kernel: 9 coefficients, KER_ADDR auto-increments
    sw   x0, 24(x27)          # KER_ADDR = 0
    addi x13, x0, 0x110       # K base
    addi x16, x0, 9
ker_loop:
    lb   x18, 0(x13)          # coefficient, sign-extended
    sw   x18, 28(x27)         # KER_DATA
    addi x13, x13, 1
    addi x16, x16, -1
    bne  x16, x0, ker_loop

    # Start and wait for DONE
    addi x21, x0, 1
    sw   x21, 0(x27)          # CONV_CTRL.START = 1
poll:
    lw   x21, 4(x27)          # CONV_STATUS
    andi x21, x21, 2          # DONE
    beq  x21, x0, poll

    # Output: (H-2) x (W-2) words into C, OUT_ADDR auto-increments on read
    sw   x0, 32(x27)          # OUT_ADDR = 0
    addi x7, x5, -2           # output rows
    addi x8, x6, -2           # output columns
    addi x11, x0, 0x120       # C base
    addi x9, x0, 0
out_row:
    addi x10, x0, 0
out_col:
    lw   x12, 36(x27)         # OUT_DATA
    sw   x12, 0(x11)          # store C element
    addi x11, x11, 4
    addi x10, x10, 1
    blt  x10, x8, out_col
    addi x9, x9, 1
    blt  x9, x7, out_row

    # Compare / report / halt: identical to Implementation A
    addi x23, x11, 0          # end of C
    addi x11, x0, 0x120
    addi x22, x0, 0x430       # GOLDEN base
cmp_loop:
    bge  x11, x23, report
    lw   x17, 0(x11)
    lw   x18, 0(x22)
    bne  x17, x18, mismatch
    addi x11, x11, 4
    addi x22, x22, 4
    jal  x0, cmp_loop
mismatch:
    sw   x0, 8(x0)            # status = FAIL, stop comparing
report:
    lw   x17, 8(x0)           # status word
    sw   x17, 4(x24)          # LED_OUT = status (LED_OUT[0] = 1 on PASS)
halt:
    jal  x0, halt
