#!/usr/bin/env python3
"""
RV32I + Zicsr Assembler & Golden SoC Reference Simulator
- Assembles RV32I + Zicsr + M-mode trap assembly (.s) into 32-bit hex (.hex)
  for unified_mem.v ($readmemh).
- Simulates unified 16 KiB RAM (with .text write-protection < 0x2000),
  Machine-mode CSRs/traps (ECALL/EBREAK/MRET), and MMIO UART (0x1000_0000).
"""

import argparse
import re

ABI_REGS = {
    "zero": 0, "ra": 1, "sp": 2, "gp": 3, "tp": 4,
    "t0": 5, "t1": 6, "t2": 7, "s0": 8, "fp": 8, "s1": 9,
    "a0": 10, "a1": 11, "a2": 12, "a3": 13, "a4": 14, "a5": 15,
    "a6": 16, "a7": 17, "s2": 18, "s3": 19, "s4": 20, "s5": 21,
    "s6": 22, "s7": 23, "s8": 24, "s9": 25, "s10": 26, "s11": 27,
    "t3": 28, "t4": 29, "t5": 30, "t6": 31,
}
for i in range(32):
    ABI_REGS[f"x{i}"] = i

CSR_NAMES = {
    "mstatus": 0x300,
    "mtvec": 0x305,
    "mscratch": 0x340,
    "mepc": 0x341,
    "mcause": 0x342,
    "mtval": 0x343,
    "mcycle": 0xB00,
    "minstret": 0xB02,
}

TEXT_END = 0x2000
MEM_BYTES = 16384
UART_ADDR = 0x10000000


def parse_reg(tok: str) -> int:
    t = tok.strip().lower()
    if t not in ABI_REGS:
        raise ValueError(f"Unknown register: {tok}")
    return ABI_REGS[t]


def parse_csr(tok: str) -> int:
    t = tok.strip().lower()
    if t in CSR_NAMES:
        return CSR_NAMES[t]
    return int(t, 0) & 0xFFF


def parse_imm(tok: str, labels: dict, pc: int) -> int:
    t = tok.strip()
    if t in labels:
        return labels[t] - pc
    return int(t, 0)


def mask(val: int, bits: int) -> int:
    return val & ((1 << bits) - 1)


def sext(val: int, bits: int) -> int:
    sign = 1 << (bits - 1)
    val &= (1 << bits) - 1
    return (val ^ sign) - sign


def encode_r(opcode, rd, funct3, rs1, rs2, funct7):
    return (
        (mask(funct7, 7) << 25)
        | (mask(rs2, 5) << 20)
        | (mask(rs1, 5) << 15)
        | (mask(funct3, 3) << 12)
        | (mask(rd, 5) << 7)
        | mask(opcode, 7)
    )


def encode_i(opcode, rd, funct3, rs1, imm):
    return (
        (mask(imm, 12) << 20)
        | (mask(rs1, 5) << 15)
        | (mask(funct3, 3) << 12)
        | (mask(rd, 5) << 7)
        | mask(opcode, 7)
    )


def encode_s(opcode, funct3, rs1, rs2, imm):
    imm_u = mask(imm, 12)
    return (
        (((imm_u >> 5) & 0x7F) << 25)
        | (mask(rs2, 5) << 20)
        | (mask(rs1, 5) << 15)
        | (mask(funct3, 3) << 12)
        | ((imm_u & 0x1F) << 7)
        | mask(opcode, 7)
    )


def encode_b(opcode, funct3, rs1, rs2, imm):
    if imm % 2 != 0:
        raise ValueError(f"Branch offset must be even: {imm}")
    imm_u = mask(imm, 13)
    return (
        (((imm_u >> 12) & 0x1) << 31)
        | (((imm_u >> 5) & 0x3F) << 25)
        | (mask(rs2, 5) << 20)
        | (mask(rs1, 5) << 15)
        | (mask(funct3, 3) << 12)
        | (((imm_u >> 1) & 0xF) << 8)
        | (((imm_u >> 11) & 0x1) << 7)
        | mask(opcode, 7)
    )


def encode_u(opcode, rd, imm):
    return (mask(imm, 20) << 12) | (mask(rd, 5) << 7) | mask(opcode, 7)


def encode_j(opcode, rd, imm):
    if imm % 2 != 0:
        raise ValueError(f"JAL offset must be even: {imm}")
    imm_u = mask(imm, 21)
    return (
        (((imm_u >> 20) & 0x1) << 31)
        | (((imm_u >> 1) & 0x3FF) << 21)
        | (((imm_u >> 11) & 0x1) << 20)
        | (((imm_u >> 12) & 0xFF) << 12)
        | (mask(rd, 5) << 7)
        | mask(opcode, 7)
    )


def expand_pseudo(line: str):
    parts = re.split(r"[\s,]+", line.strip())
    op = parts[0].lower()
    args = [p for p in parts[1:] if p]

    if op == "nop":
        return ["addi x0, x0, 0"]
    if op == "mv":
        return [f"addi {args[0]}, {args[1]}, 0"]
    if op == "j":
        return [f"jal x0, {args[0]}"]
    if op == "jr":
        return [f"jalr x0, {args[0]}, 0"]
    if op == "ret":
        return ["jalr x0, x1, 0"]
    if op == "csrr":
        return [f"csrrs {args[0]}, {args[1]}, x0"]
    if op == "csrw":
        return [f"csrrw x0, {args[0]}, {args[1]}"]
    if op == "la":
        # Expand to 2-instruction PC-relative AUIPC + ADDI placeholder
        return [f"__la_auipc {args[0]}, {args[1]}", f"__la_addi {args[0]}, {args[1]}"]
    if op == "li":
        rd = args[0]
        val = int(args[1], 0) & 0xFFFFFFFF
        signed_val = sext(val, 32)
        if -2048 <= signed_val <= 2047:
            return [f"addi {rd}, x0, {signed_val}"]
        upper = ((val + 0x800) >> 12) & 0xFFFFF
        lower = sext(val & 0xFFF, 12)
        if lower == 0:
            return [f"lui {rd}, {hex(upper)}"]
        return [f"lui {rd}, {hex(upper)}", f"addi {rd}, {rd}, {lower}"]
    return [line.strip()]


def parse_mem_operand(op_str: str):
    m = re.match(r"^\s*([+-]?(?:0x[0-9a-fA-F]+|\d+))\s*\(\s*(\w+)\s*\)\s*$", op_str)
    if not m:
        raise ValueError(f"Invalid memory operand: {op_str}")
    return int(m.group(1), 0), parse_reg(m.group(2))


def assemble(src_text: str):
    labels = {}
    instructions = []
    pc = 0

    for raw_line in src_text.splitlines():
        line = re.sub(r"(#|//).*$", "", raw_line).strip()
        if not line or line.startswith("."):
            continue
        while ":" in line:
            label, rest = line.split(":", 1)
            label = label.strip()
            if label:
                labels[label] = pc
            line = rest.strip()
        if not line or line.startswith("."):
            continue
        for inst_line in expand_pseudo(line):
            instructions.append((pc, inst_line))
            pc += 4

    R_OPS = {
        "add": (0b000, 0x00), "sub": (0b000, 0x20),
        "sll": (0b001, 0x00), "slt": (0b010, 0x00),
        "sltu": (0b011, 0x00), "xor": (0b100, 0x00),
        "srl": (0b101, 0x00), "sra": (0b101, 0x20),
        "or": (0b110, 0x00), "and": (0b111, 0x00),
    }
    I_ALU = {
        "addi": 0b000, "slti": 0b010, "sltiu": 0b011,
        "xori": 0b100, "ori": 0b110, "andi": 0b111,
    }
    I_SHIFT = {
        "slli": (0b001, 0x00), "srli": (0b101, 0x00), "srai": (0b101, 0x20),
    }
    LOADS = {"lb": 0b000, "lh": 0b001, "lw": 0b010, "lbu": 0b100, "lhu": 0b101}
    STORES = {"sb": 0b000, "sh": 0b001, "sw": 0b010}
    BRANCHES = {
        "beq": 0b000, "bne": 0b001, "blt": 0b100,
        "bge": 0b101, "bltu": 0b110, "bgeu": 0b111,
    }
    CSR_REG = {"csrrw": 0b001, "csrrs": 0b010, "csrrc": 0b011}
    CSR_IMM = {"csrrwi": 0b101, "csrrsi": 0b110, "csrrci": 0b111}

    words = []
    for pc, inst_line in instructions:
        m = re.match(r"^(\S+)\s*(.*)$", inst_line)
        op = m.group(1).lower()
        rest = m.group(2).strip()
        args = [a.strip() for a in rest.split(",")] if rest else []

        if op == "__la_auipc":
            rd = parse_reg(args[0])
            delta = labels[args[1]] - pc
            upper = ((delta + 0x800) >> 12) & 0xFFFFF
            word = encode_u(0b0010111, rd, upper)
        elif op == "__la_addi":
            rd = parse_reg(args[0])
            delta = labels[args[1]] - (pc - 4)
            lower = sext(delta & 0xFFF, 12)
            word = encode_i(0b0010011, rd, 0b000, rd, lower)
        elif op in R_OPS:
            f3, f7 = R_OPS[op]
            word = encode_r(0b0110011, parse_reg(args[0]), f3, parse_reg(args[1]), parse_reg(args[2]), f7)
        elif op in I_ALU:
            word = encode_i(0b0010011, parse_reg(args[0]), I_ALU[op], parse_reg(args[1]), parse_imm(args[2], labels, pc))
        elif op in I_SHIFT:
            f3, f7 = I_SHIFT[op]
            shamt = parse_imm(args[2], labels, pc) & 0x1F
            word = encode_i(0b0010011, parse_reg(args[0]), f3, parse_reg(args[1]), (f7 << 5) | shamt)
        elif op in LOADS:
            rd = parse_reg(args[0])
            imm, rs1 = parse_mem_operand(args[1])
            word = encode_i(0b0000011, rd, LOADS[op], rs1, imm)
        elif op in STORES:
            rs2 = parse_reg(args[0])
            imm, rs1 = parse_mem_operand(args[1])
            word = encode_s(0b0100011, STORES[op], rs1, rs2, imm)
        elif op in BRANCHES:
            word = encode_b(0b1100011, BRANCHES[op], parse_reg(args[0]), parse_reg(args[1]), parse_imm(args[2], labels, pc))
        elif op == "lui":
            word = encode_u(0b0110111, parse_reg(args[0]), int(args[1], 0))
        elif op == "auipc":
            word = encode_u(0b0010111, parse_reg(args[0]), int(args[1], 0))
        elif op == "jal":
            word = encode_j(0b1101111, parse_reg(args[0]), parse_imm(args[1], labels, pc))
        elif op == "jalr":
            if len(args) == 2 and "(" in args[1]:
                imm, rs1 = parse_mem_operand(args[1])
            else:
                rs1 = parse_reg(args[1])
                imm = parse_imm(args[2], labels, pc)
            word = encode_i(0b1100111, parse_reg(args[0]), 0b000, rs1, imm)
        elif op in CSR_REG:
            word = encode_i(0b1110011, parse_reg(args[0]), CSR_REG[op], parse_reg(args[2]), parse_csr(args[1]))
        elif op in CSR_IMM:
            uimm = int(args[2], 0) & 0x1F
            word = encode_i(0b1110011, parse_reg(args[0]), CSR_IMM[op], uimm, parse_csr(args[1]))
        elif op == "ecall":
            word = 0x00000073
        elif op == "ebreak":
            word = 0x00100073
        elif op == "mret":
            word = 0x30200073
        else:
            raise ValueError(f"Unsupported instruction at PC=0x{pc:04x}: {inst_line}")

        words.append((pc, word, inst_line))
    return words


def simulate(words, max_steps=5000):
    """Golden RV32I + Zicsr + Unified Memory + MMIO UART reference simulator."""
    ram = bytearray(MEM_BYTES)
    for pc, w, _ in words:
        for k in range(4):
            ram[pc + k] = (w >> (8 * k)) & 0xFF

    regs = [0] * 32
    csrs = {0x300: 0x1800, 0x305: 0, 0x340: 0, 0x341: 0, 0x342: 0, 0x343: 0, 0xB00: 0, 0xB02: 0}
    uart_out = []
    pc = 0

    for _ in range(max_steps):
        if pc >= MEM_BYTES:
            break
        w = ram[pc] | (ram[pc + 1] << 8) | (ram[pc + 2] << 16) | (ram[pc + 3] << 24)
        op = w & 0x7F
        rd = (w >> 7) & 0x1F
        f3 = (w >> 12) & 0x7
        rs1 = (w >> 15) & 0x1F
        rs2 = (w >> 20) & 0x1F
        f7 = (w >> 25) & 0x7F
        imm12 = (w >> 20) & 0xFFF

        next_pc = (pc + 4) & 0xFFFFFFFF
        v1 = regs[rs1] & 0xFFFFFFFF
        v2 = regs[rs2] & 0xFFFFFFFF

        if op == 0b0110011:  # OP
            if f3 == 0 and f7 == 0:      res = (v1 + v2) & 0xFFFFFFFF
            elif f3 == 0 and f7 == 0x20: res = (v1 - v2) & 0xFFFFFFFF
            elif f3 == 1:                res = (v1 << (v2 & 0x1F)) & 0xFFFFFFFF
            elif f3 == 2:                res = 1 if sext(v1, 32) < sext(v2, 32) else 0
            elif f3 == 3:                res = 1 if v1 < v2 else 0
            elif f3 == 4:                res = v1 ^ v2
            elif f3 == 5 and f7 == 0:    res = v1 >> (v2 & 0x1F)
            elif f3 == 5 and f7 == 0x20: res = (sext(v1, 32) >> (v2 & 0x1F)) & 0xFFFFFFFF
            elif f3 == 6:                res = v1 | v2
            elif f3 == 7:                res = v1 & v2
            regs[rd] = res
        elif op == 0b0010011:  # OP-IMM
            imm = sext(w >> 20, 12)
            shamt = (w >> 20) & 0x1F
            if f3 == 0:                  res = (v1 + imm) & 0xFFFFFFFF
            elif f3 == 1:                res = (v1 << shamt) & 0xFFFFFFFF
            elif f3 == 2:                res = 1 if sext(v1, 32) < imm else 0
            elif f3 == 3:                res = 1 if v1 < (imm & 0xFFFFFFFF) else 0
            elif f3 == 4:                res = v1 ^ (imm & 0xFFFFFFFF)
            elif f3 == 5 and f7 == 0:    res = v1 >> shamt
            elif f3 == 5 and f7 == 0x20: res = (sext(v1, 32) >> shamt) & 0xFFFFFFFF
            elif f3 == 6:                res = v1 | (imm & 0xFFFFFFFF)
            elif f3 == 7:                res = v1 & (imm & 0xFFFFFFFF)
            regs[rd] = res
        elif op == 0b0000011:  # LOAD
            addr = (v1 + sext(w >> 20, 12)) & 0xFFFFFFFF
            if addr < MEM_BYTES:
                if f3 == 0:   regs[rd] = sext(ram[addr], 8) & 0xFFFFFFFF
                elif f3 == 1: regs[rd] = sext(ram[addr] | (ram[addr + 1] << 8), 16) & 0xFFFFFFFF
                elif f3 == 2: regs[rd] = ram[addr] | (ram[addr + 1] << 8) | (ram[addr + 2] << 16) | (ram[addr + 3] << 24)
                elif f3 == 4: regs[rd] = ram[addr]
                elif f3 == 5: regs[rd] = ram[addr] | (ram[addr + 1] << 8)
            else:
                regs[rd] = 0
        elif op == 0b0100011:  # STORE
            imm = sext(((w >> 25) << 5) | ((w >> 7) & 0x1F), 12)
            addr = (v1 + imm) & 0xFFFFFFFF
            if addr == UART_ADDR:
                uart_out.append(chr(v2 & 0xFF))
            elif TEXT_END <= addr < MEM_BYTES:
                if f3 == 0:
                    ram[addr] = v2 & 0xFF
                elif f3 == 1:
                    ram[addr] = v2 & 0xFF
                    ram[addr + 1] = (v2 >> 8) & 0xFF
                elif f3 == 2:
                    for k in range(4):
                        ram[addr + k] = (v2 >> (8 * k)) & 0xFF
        elif op == 0b1100011:  # BRANCH
            imm = sext((((w >> 31) & 1) << 12) | (((w >> 7) & 1) << 11) | (((w >> 25) & 0x3F) << 5) | (((w >> 8) & 0xF) << 1), 13)
            cond = (
                (f3 == 0 and v1 == v2) or (f3 == 1 and v1 != v2)
                or (f3 == 4 and sext(v1, 32) < sext(v2, 32))
                or (f3 == 5 and sext(v1, 32) >= sext(v2, 32))
                or (f3 == 6 and v1 < v2) or (f3 == 7 and v1 >= v2)
            )
            if cond:
                next_pc = (pc + imm) & 0xFFFFFFFF
        elif op == 0b0110111:  # LUI
            regs[rd] = w & 0xFFFFF000
        elif op == 0b0010111:  # AUIPC
            regs[rd] = (pc + (w & 0xFFFFF000)) & 0xFFFFFFFF
        elif op == 0b1101111:  # JAL
            imm = sext((((w >> 31) & 1) << 20) | (((w >> 12) & 0xFF) << 12) | (((w >> 20) & 1) << 11) | (((w >> 21) & 0x3FF) << 1), 21)
            regs[rd] = next_pc
            next_pc = (pc + imm) & 0xFFFFFFFF
            if next_pc == pc:
                regs[0] = 0
                break
        elif op == 0b1100111:  # JALR
            imm = sext(w >> 20, 12)
            regs[rd] = next_pc
            next_pc = (v1 + imm) & 0xFFFFFFFE
        elif op == 0b1110011:  # SYSTEM (Zicsr + ECALL/EBREAK/MRET)
            if f3 == 0:
                if imm12 == 0x000:  # ECALL
                    csrs[0x341] = pc
                    csrs[0x342] = 11
                    csrs[0x343] = 0
                    next_pc = csrs[0x305]
                elif imm12 == 0x001:  # EBREAK
                    csrs[0x341] = pc
                    csrs[0x342] = 3
                    csrs[0x343] = pc
                    next_pc = csrs[0x305]
                elif imm12 == 0x302:  # MRET
                    next_pc = csrs[0x341]
            else:
                old_val = csrs.get(imm12, 0)
                wval = rs1 if (f3 & 4) else v1
                f3_lo = f3 & 3
                we = not ((f3_lo in (2, 3)) and rs1 == 0)
                if we and imm12 in csrs:
                    if f3_lo == 1:   new_val = wval
                    elif f3_lo == 2: new_val = old_val | wval
                    elif f3_lo == 3: new_val = old_val & (~wval & 0xFFFFFFFF)
                    if imm12 in (0x305, 0x341):
                        new_val &= 0xFFFFFFFC
                    csrs[imm12] = new_val
                regs[rd] = old_val

        csrs[0xB00] += 1
        csrs[0xB02] += 1
        regs[0] = 0
        pc = next_pc

    return regs, ram, csrs, "".join(uart_out)


def main():
    parser = argparse.ArgumentParser(description="RV32I + Zicsr Assembler & Golden Simulator")
    parser.add_argument("input", help="Input .s assembly file")
    parser.add_argument("-o", "--output", required=True, help="Output .hex file")
    parser.add_argument("--sim", action="store_true", help="Run golden SoC simulation")
    args = parser.parse_args()

    with open(args.input, "r", encoding="utf-8") as f:
        words = assemble(f.read())

    with open(args.output, "w", encoding="utf-8") as f:
        for _, word, _ in words:
            f.write(f"{word:08x}\n")

    print(f"Assembled {len(words)} instructions -> {args.output}")
    if args.sim:
        regs, ram, csrs, uart_str = simulate(words)
        if uart_str:
            print(f"UART Output: {uart_str!r}")
        print("Non-zero Golden Registers:")
        for i in range(32):
            if regs[i] != 0:
                print(f"  x{i:02d} = 0x{regs[i]:08x} ({sext(regs[i], 32)})")


if __name__ == "__main__":
    main()
