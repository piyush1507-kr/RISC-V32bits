# RISC-V32bits — 32-Bit RISC-V (RV32I) 5-Stage Pipelined Processor

**Author:** Piyush Kumar

A clean, modular, synthesizable **32-bit RISC-V (RV32I)** 5-stage pipelined processor written in Verilog-2005 (`IF -> ID -> EX -> MEM -> WB`), complete with full data forwarding, load-use hazard stalling, branch/jump flushing, byte-addressable data memory, a Python RV32I assembler & golden ISA simulator, and a self-checking testbench.

---

## Architecture Overview

```
+------+     +------+     +------+     +-------+     +------+
|  IF  | --> |  ID  | --> |  EX  | --> |  MEM  | --> |  WB  |
+------+     +------+     +------+     +-------+     +------+
  PC          RegFile      ALU          DataMem       Mux -> RegFile
  InstMem     ImmGen       BranchUnit   (LB/LH/LW     (ALU / Mem / PC+4)
              CtrlUnit     Fwd Muxes     SB/SH/SW)
                 ^            ^   |         |            |
                 |            |   +---------+------------+
                 |            +--- EX/MEM & MEM/WB Forwarding
                 +---------------- Load-Use Stall & Branch Flush (Hazard Unit)
```

### Key Features
- **Full RV32I Base Integer ISA (37 instructions):**
  - **R-Type ALU:** `ADD`, `SUB`, `SLL`, `SLT`, `SLTU`, `XOR`, `SRL`, `SRA`, `OR`, `AND`
  - **I-Type ALU:** `ADDI`, `SLTI`, `SLTIU`, `XORI`, `ORI`, `ANDI`, `SLLI`, `SRLI`, `SRAI`
  - **Loads:** `LB`, `LH`, `LW`, `LBU`, `LHU` (little-endian with sign/zero extension)
  - **Stores:** `SB`, `SH`, `SW` (byte/halfword/word write enables)
  - **Branches:** `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`
  - **Jumps:** `JAL`, `JALR`
  - **Upper Immediates:** `LUI`, `AUIPC`
- **Hazard Handling (`rtl/hazard_unit.v`):**
  - **EX/MEM -> EX** and **MEM/WB -> EX** forwarding paths (including `JAL`/`JALR` link values and forwarded `SW`/`SH`/`SB` store data).
  - **WB -> ID** internal register-file write-first bypass.
  - **Load-Use Hazard Detection:** Inserts a 1-cycle stall bubble only when a `LOAD` in EX feeds a dependent instruction in ID.
  - **Control Hazard Resolution:** Branches and jumps resolve in EX and automatically flush `IF/ID` and `ID/EX`.

---

## Directory Structure

```text
RISC-V32bits/
├── rtl/
│   ├── rv32i_defs.vh      # Opcodes, funct3, ALU & forwarding encodings
│   ├── alu.v              # 32-bit RV32I ALU
│   ├── regfile.v          # 32x32 register file (x0 = 0 + WB->ID bypass)
│   ├── imm_gen.v          # Immediate generator (I, S, B, U, J formats)
│   ├── control_unit.v     # Main instruction & ALU decoder
│   ├── branch_unit.v      # Signed/unsigned branch comparator
│   ├── hazard_unit.v      # Forwarding, load-use stall, and flush logic
│   ├── inst_mem.v         # Parameterized word-aligned instruction ROM
│   ├── data_mem.v         # Little-endian byte-addressable RAM
│   └── riscv32_top.v      # 5-stage pipelined CPU top module
├── tb/
│   └── tb_riscv32.v       # Self-checking Verilog testbench (dumps VCD)
├── programs/
│   ├── test_all.s         # Full RV32I + hazard + Fibonacci(10) test suite
│   └── program.hex        # Assembled machine code loaded via $readmemh
├── scripts/
│   └── rv32i_asm.py       # Python RV32I assembler & golden ISA simulator
├── Makefile               # Build & simulation targets (iverilog / Vivado xsim)
└── README.md
```

---

## Quick Start

### 1. Assemble & Run Golden Reference Check
```bash
python scripts/rv32i_asm.py programs/test_all.s -o programs/program.hex --sim
```

### 2. Simulate with Icarus Verilog
```bash
make sim
# Or directly:
iverilog -g2005 -I rtl -o riscv32.vvp rtl/*.v tb/tb_riscv32.v
vvp riscv32.vvp
```

### 3. Simulate with Xilinx Vivado (`xsim`)
```bash
make xsim
```
Or open Vivado, add all files in `rtl/` as Design Sources, `tb/tb_riscv32.v` as Simulation Source, add `programs/program.hex`, and run Behavioral Simulation.

---

## Verification Summary (`programs/test_all.s`)

The bundled self-checking assembly test exercises:
1. Back-to-back R-type / I-type ALU operations with **EX->EX** and **MEM->EX** forwarding.
2. `x0` hardwired-zero immutability.
3. `SW`/`LW` followed immediately by a dependent `ADD` (**load-use stall** check).
4. Sub-word memory operations (`SB`, `SH`, `LB`, `LBU`, `LHU`) verifying little-endian layout and sign/zero extension.
5. Taken branches (`BEQ`, `BNE`, `BLT`, `BGEU`) verifying **pipeline flush** of wrong-path instructions.
6. Subroutine call & return via `JAL` / `JALR`.
7. Iterative **Fibonacci(10) = 55** stored in `x15`, ending with sentinel `x31 = 0xCAFEBABE`.
