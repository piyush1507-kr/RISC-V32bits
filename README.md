# RISC-V32bits — 32-Bit RISC-V (RV32I) 5-Stage Pipelined Processor

**Author:** Piyush Kumar

A clean, modular, synthesizable **32-bit RISC-V (`RV32I`) 5-Stage Pipelined Processor** written in Verilog-2005 (`IF -> ID -> EX -> MEM -> WB`), featuring full data forwarding, load-use hazard stalling, a dedicated Load-Store Unit (`lsu.v`), unified dual-port memory with hardware `.text` write-protection, a Python RV32I assembler & golden simulator, unit + core testbenches, and a Vivado Artix-7 (Basys 3) synthesis script.

---

## Architecture Overview

```text
+------+     +------+     +-----------+     +--------------------+     +------+
|  IF  | --> |  ID  | --> |    EX     | --> |        MEM         | --> |  WB  |
+------+     +------+     +-----------+     +--------------------+     +------+
 pc_reg      Control       Fwd Muxes         LSU (byte-lane +          WB Mux
 Unified     ImmGen        ALU + Branch      4-bit d_wstrb)            (ALU /
 Mem (A)     RegFile       Comparator        Unified Mem (B)            Mem /
                                             (.text write-prot)         PC+4)
                ^            ^    |                 |                     |
                |            |    +-----------------+---------------------+
                |            +---- EX/MEM & MEM/WB Forwarding
                +----------------- Load-Use Stall & Branch/Jump Flush (hazard_unit)
```

### Key Features
- **Full RV32I Base Integer ISA (37 instructions):**
  - R-Type & I-Type ALU (`ADD/SUB/SLL/SLT/SLTU/XOR/SRL/SRA/OR/AND` + immediates)
  - Loads & Stores (`LB/LH/LW/LBU/LHU`, `SB/SH/SW`) via dedicated byte-strobed **`lsu.v`**
  - Branches (`BEQ/BNE/BLT/BGE/BLTU/BGEU`), Jumps (`JAL/JALR`), Upper Immediates (`LUI/AUIPC`)
- **Unified Dual-Port Memory (`rtl/mem/unified_mem.v`):**
  - 16 KiB unified RAM with Port A (instruction fetch), Port B (4-bit byte-strobed data access), `+HEX=` runtime override, and **hardware `.text` write-protection** below `0x2000`
- **5-Stage Pipeline Hazard Handling (`rtl/core/hazard_unit.v`):**
  - EX/MEM -> EX & MEM/WB -> EX forwarding (including `JAL`/`JALR` `PC+4` and forwarded store data)
  - WB -> ID internal write-first register bypass
  - 1-cycle load-use stall bubble and automatic IF/ID + ID/EX flush on taken branches and jumps
- **FPGA Synthesis Ready (`vivado/synth.tcl`):**
  - Narrowed top-level debug I/O (40 pins, fits cleanly within Digilent Basys 3 `xc7a35tcpg236-1` 106 IOB limit) and batch Vivado synthesis/reporting script

---

## Memory Map

| Address Range | Size | Purpose |
| :--- | :--- | :--- |
| `0x0000_0000 – 0x0000_1FFF` | 8 KiB | `.text` — Instructions (hardware write-protected via `d_addr >= 0x2000`) |
| `0x0000_2000 – 0x0000_3FFF` | 8 KiB | `.data` / Stack — Read/Write byte-strobed data RAM |

---

## Repository Structure

```text
RISC-V32bits/
├── rtl/
│   ├── include/
│   │   └── rv32i_defs.vh      # RV32I opcodes, memory map & encodings
│   ├── core/
│   │   ├── pc_reg.v           # Program counter with stall & redirect
│   │   ├── alu.v              # 32-bit RV32I ALU
│   │   ├── regfile.v          # 32x32 register file (x0 = 0 + WB->ID bypass)
│   │   ├── imm_gen.v          # I, S, B, U, J immediate generator
│   │   ├── control_unit.v     # RV32I base instruction decoder
│   │   ├── branch_unit.v      # Signed/unsigned branch comparator
│   │   ├── hazard_unit.v      # Forwarding, load-use stall, and flush logic
│   │   ├── lsu.v              # Byte-lane shifter & 4-bit write-strobe LSU
│   │   └── riscv32_top.v      # 5-stage pipelined processor top module
│   └── mem/
│       └── unified_mem.v      # 16 KiB dual-port unified RAM (.text write-protected)
├── tb/
│   ├── tb_alu.v               # Unit testbench: ALU (10 ops)
│   ├── tb_regfile.v           # Unit testbench: RegFile (x0 + WB->ID bypass)
│   ├── tb_riscv32.v           # Full core testbench (test_all.hex)
│   └── tb_bubble_sort.v       # Full core testbench (8-element in-place sort)
├── programs/
│   ├── test_all.s / .hex      # Full RV32I + hazards + .text guard + Fib(10)
│   ├── sum.s / .hex           # Sum 1..20 = 210
│   ├── fibonacci.s / .hex     # Fib(0..12) stored in .data (Fib(12) = 144)
│   └── bubble_sort.s / .hex   # In-place 8-element Bubble Sort in .data
├── scripts/
│   └── rv32i_asm.py           # RV32I assembler & golden reference simulator
├── vivado/
│   └── synth.tcl              # Basys 3 (xc7a35tcpg236-1) batch synthesis script
├── docs/
│   └── roadmap.md             # Phased roadmap (BRAM timing closure, RV32M, caches)
└── Makefile
```

---

## Build, Simulation & Synthesis Commands

### 1. Assemble All 4 Programs & Run Python Golden Reference Simulation
```bash
make asm-all
# Or individually:
python scripts/rv32i_asm.py programs/test_all.s -o programs/test_all.hex --sim
```

### 2. Run Unit & Core Testbenches (Icarus Verilog)
```bash
make sim-all          # Runs tb_alu, tb_regfile, tb_riscv32, tb_bubble_sort
make sim-top          # Full RV32I + forwarding + load-use stall + .text protection test
make sim-sort         # Verify 8-element Bubble Sort in .data RAM
```

### 3. Xilinx Vivado Simulation (`xsim`) & Artix-7 Synthesis
```bash
make xsim             # Behavioral simulation with Vivado xsim
make vivado-synth     # Batch synthesis on Basys 3 (xc7a35tcpg236-1 @ 100 MHz)
```

---

## Roadmap

See [docs/roadmap.md](docs/roadmap.md) for upcoming phases (synchronous BRAM timing closure on Basys 3, 2-bit dynamic branch prediction, RV32M multiplier/divider, and L1 I/D caches).
