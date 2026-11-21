#!/usr/bin/env python3
"""Minimal two-pass RV32I assembler for software/impl_a.S.

Supports the 37 RV32I instructions of the CPU (no pseudo-instructions),
registers x0..x31 plus the alias sp, labels, '#' comments and the directives
.option/.section/.globl/.text (ignored). Writes a $readmemh image of exactly
512 words (IMEM size); fails if the program does not fit.

Usage: rv32i_asm.py <source.S> <output.hex>
"""
import re
import sys

IMEM_WORDS = 512

R_OPS = {  # name: (funct7, funct3)
    "add": (0x00, 0), "sub": (0x20, 0), "sll": (0x00, 1), "slt": (0x00, 2),
    "sltu": (0x00, 3), "xor": (0x00, 4), "srl": (0x00, 5), "sra": (0x20, 5),
    "or": (0x00, 6), "and": (0x00, 7),
}
I_ALU = {"addi": 0, "slti": 2, "sltiu": 3, "xori": 4, "ori": 6, "andi": 7}
I_SHIFT = {"slli": (0x00, 1), "srli": (0x00, 5), "srai": (0x20, 5)}
LOADS = {"lb": 0, "lh": 1, "lw": 2, "lbu": 4, "lhu": 5}
STORES = {"sb": 0, "sh": 1, "sw": 2}
BRANCHES = {"beq": 0, "bne": 1, "blt": 4, "bge": 5, "bltu": 6, "bgeu": 7}


def fail(lineno, msg):
    sys.exit(f"rv32i_asm: line {lineno}: {msg}")


def reg(tok, lineno):
    tok = tok.strip()
    if tok == "sp":
        return 2
    m = re.fullmatch(r"x([0-9]|[12][0-9]|3[01])", tok)
    if not m:
        fail(lineno, f"bad register '{tok}'")
    return int(m.group(1))


def num(tok, lineno):
    try:
        return int(tok.strip(), 0)
    except ValueError:
        fail(lineno, f"bad number '{tok}'")


def check_range(val, bits, signed, lineno):
    lo, hi = (-(1 << (bits - 1)), (1 << (bits - 1)) - 1) if signed else (0, (1 << bits) - 1)
    if not lo <= val <= hi:
        fail(lineno, f"immediate {val} out of range [{lo}, {hi}]")


def mem_operand(tok, lineno):
    m = re.fullmatch(r"\s*(-?\w+)\s*\(\s*(\w+)\s*\)\s*", tok)
    if not m:
        fail(lineno, f"bad memory operand '{tok}'")
    return num(m.group(1), lineno), reg(m.group(2), lineno)


def encode(op, args, pc, labels, lineno):
    def target(tok):
        if tok not in labels:
            fail(lineno, f"unknown label '{tok}'")
        return labels[tok] - pc

    if op in R_OPS:
        f7, f3 = R_OPS[op]
        rd, rs1, rs2 = (reg(a, lineno) for a in args)
        return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | 0x33
    if op in I_ALU:
        rd, rs1, imm = reg(args[0], lineno), reg(args[1], lineno), num(args[2], lineno)
        check_range(imm, 12, True, lineno)
        return ((imm & 0xFFF) << 20) | (rs1 << 15) | (I_ALU[op] << 12) | (rd << 7) | 0x13
    if op in I_SHIFT:
        f7, f3 = I_SHIFT[op]
        rd, rs1, sh = reg(args[0], lineno), reg(args[1], lineno), num(args[2], lineno)
        check_range(sh, 5, False, lineno)
        return (f7 << 25) | (sh << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | 0x13
    if op in LOADS:
        rd = reg(args[0], lineno)
        imm, rs1 = mem_operand(args[1], lineno)
        check_range(imm, 12, True, lineno)
        return ((imm & 0xFFF) << 20) | (rs1 << 15) | (LOADS[op] << 12) | (rd << 7) | 0x03
    if op in STORES:
        rs2 = reg(args[0], lineno)
        imm, rs1 = mem_operand(args[1], lineno)
        check_range(imm, 12, True, lineno)
        imm &= 0xFFF
        return ((imm >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (STORES[op] << 12) \
            | ((imm & 0x1F) << 7) | 0x23
    if op in BRANCHES:
        rs1, rs2, off = reg(args[0], lineno), reg(args[1], lineno), target(args[2])
        check_range(off, 13, True, lineno)
        off &= 0x1FFF
        return (((off >> 12) & 1) << 31) | (((off >> 5) & 0x3F) << 25) | (rs2 << 20) \
            | (rs1 << 15) | (BRANCHES[op] << 12) | (((off >> 1) & 0xF) << 8) \
            | (((off >> 11) & 1) << 7) | 0x63
    if op in ("lui", "auipc"):
        rd, imm = reg(args[0], lineno), num(args[1], lineno)
        check_range(imm, 20, False, lineno)
        return (imm << 12) | (rd << 7) | (0x37 if op == "lui" else 0x17)
    if op == "jal":
        rd, off = reg(args[0], lineno), target(args[1])
        check_range(off, 21, True, lineno)
        off &= 0x1FFFFF
        return (((off >> 20) & 1) << 31) | (((off >> 1) & 0x3FF) << 21) \
            | (((off >> 11) & 1) << 20) | (((off >> 12) & 0xFF) << 12) | (rd << 7) | 0x6F
    if op == "jalr":
        rd = reg(args[0], lineno)
        imm, rs1 = mem_operand(args[1], lineno)
        check_range(imm, 12, True, lineno)
        return ((imm & 0xFFF) << 20) | (rs1 << 15) | (rd << 7) | 0x67
    fail(lineno, f"unsupported instruction '{op}'")


def assemble(text):
    items, labels, pc = [], {}, 0
    for lineno, line in enumerate(text.splitlines(), 1):
        line = line.split("#", 1)[0].strip()
        while True:
            m = re.match(r"^([A-Za-z_]\w*):\s*(.*)$", line)
            if not m:
                break
            if m.group(1) in labels:
                fail(lineno, f"duplicate label '{m.group(1)}'")
            labels[m.group(1)] = pc
            line = m.group(2)
        if not line or line.startswith("."):
            continue
        parts = line.split(None, 1)
        args = [a.strip() for a in re.split(r",(?![^(]*\))", parts[1])] if len(parts) > 1 else []
        items.append((pc, parts[0].lower(), args, lineno))
        pc += 4
    words = [encode(op, args, addr, labels, ln) for addr, op, args, ln in items]
    if len(words) > IMEM_WORDS:
        sys.exit(f"rv32i_asm: program has {len(words)} words, IMEM holds {IMEM_WORDS}")
    return words


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    with open(sys.argv[1]) as f:
        words = assemble(f.read())
    with open(sys.argv[2], "w") as f:
        for i in range(IMEM_WORDS):
            f.write(f"{words[i] if i < len(words) else 0:08x}\n")
    print(f"rv32i_asm: {len(words)} instructions -> {sys.argv[2]} ({IMEM_WORDS} lines)")


if __name__ == "__main__":
    main()
