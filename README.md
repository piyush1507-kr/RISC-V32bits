# RISC-V32bits — 32-Bit RISC-V (RV32I + Zicsr) 5-Stage Pipelined SoC

**Author:** Piyush Kumar

A clean, modular, synthesizable **32-bit RISC-V (`RV32I + Zicsr`) 5-Stage Pipelined SoC** written in Verilog-2005 (`IF -> ID -> EX -> MEM -> WB`), featuring full data forwarding, load-use hazard stalling, Machine-mode traps (`ECALL`/`EBREAK`/`MRET`), a dedicated Load-Store Unit (`lsu.v`), unified dual-port memory with hardware `.text` write-protection, an MMIO UART console, a Python RV32I+Zicsr assembler & golden simulator, unit + SoC testbenches, and a Vivado Artix-7 (Basys 3) synthesis script.

---

## Architecture Overview

```text
+------+     +------+     +-----------+     +--------------------+     +------+
|  IF  | --> |  ID  | --> |    EX     | --> |        MEM         | --> |  WB  |
+------+     +------+     +-----------+     +--------------------+     +------+
 pc_reg      Control       Fwd Muxes         LSU (byte-lane +          WB Mux
 Unified     ImmGen        ALU + Branch      4-bit d_wstrb)            (ALU /
 Mem (A)     RegFile       CSR / Traps       Unified Mem (B)            Mem /
                           (Zicsr/ECALL)     MMIO UART (0x10000000)     PC+4)
                ^            ^    |                 |                     |
                |            |    +-----------------+---------------------+
                |            +---- EX/MEM & MEM/WB Forwarding
                +----------------- Load-Use Stall & Branch/Trap Flush (hazard_unit)
```

### Key Features
- **Full RV32I Base Integer ISA (37 instructions):**
  - R-Type & I-Type ALU (`ADD/SUB/SLL/SLT/SLTU/XOR/SRL/SRA/OR/AND` + immediates)
  - Loads & Stores (`LB/LH/LW/LBU/LHU`, `SB/SH/SW`) via dedicated byte-strobed **`lsu.v`**
  - Branches (`BEQ/BNE/BLT/BGE/BLTU/BGEU`), Jumps (`JAL/JALR`), Upper Immediates (`LUI/AUIPC`)
- **Zicsr & Machine-Mode Traps (`rtl/core/csr.v`):**
  - `CSRRW`, `CSRRS`, `CSRRC`, `CSRRWI`, `CSRRSI`, `CSRRCI` (with spec-compliant read-only protection when `rs1 == x0`)
  - `ECALL`, `EBREAK`, `MRET` trap entry/return with `mstatus`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`, `mcycle`, and `minstret`
- **Unified Dual-Port Memory (`rtl/mem/unified_mem.v`):**
  - 16 KiB unified RAM with Port A (instruction fetch), Port B (4-bit byte-strobed data access), `+HEX=` runtime override, and **hardware `.text` write-protection** below `0x2000`
- **MMIO UART Peripheral (`rtl/periph/uart_sim.v`):**
  - Writes to `0x1000_0000` stream ASCII characters to console (demonstrated by `programs/print.s` printing `"Hello World\n"` inside an `ECALL` trap handler!)
- **5-Stage Pipeline Hazard Handling (`rtl/core/hazard_unit.v`):**
  - EX/MEM -> EX & MEM/WB -> EX forwarding (including `JAL`/`JALR` `PC+4`, CSR read values, and forwarded store data)
  - WB -> ID internal write-first register bypass
  - 1-cycle load-use stall bubble and automatic IF/ID + ID/EX flush on branches, jumps, `ECALL`/`EBREAK`, and `MRET`
- **FPGA Synthesis Ready (`vivado/synth.tcl`):**
  - Narrowed top-level debug I/O (< 50 pins, fits cleanly within Digilent Basys 3 `xc7a35tcpg236-1` 106 IOB limit) and batch Vivado synthesis/reporting script

---

## Memory Map

| Address Range | Size | Purpose |
| :--- | :--- | :--- |
| `0x0000_0000 – 0x0000_1FFF` | 8 KiB | `.text` — Instructions (hardware write-protected via `d_addr >= 0x2000`) |
| `0x0000_2000 – 0x0000_3FFF` | 8 KiB | `.data` / Stack — Read/Write byte-strobed data RAM |
| `0x1000_0000` | MMIO | UART TX Console (`SB` writes ASCII byte to `uart_sim` / `uart_tx_byte`) |

---

## Repository Structure

```text
RISC-V32bits/
├── rtl/
│   ├── include/
│   │   └── rv32i_defs.vh      # Opcodes, CSR addresses, memory map & encodings
│   ├── core/
│   │   ├── pc_reg.v           # Program counter with stall & redirect
│   │   ├── alu.v              # 32-bit RV32I ALU
│   │   ├── regfile.v          # 32x32 register file (x0 = 0 + WB->ID bypass)
│   │   ├── imm_gen.v          # I, S, B, U, J immediate generator
│   │   ├── control_unit.v     # RV32I + Zicsr + M-mode trap decoder
│   │   ├── branch_unit.v      # Signed/unsigned branch comparator
│   │   ├── hazard_unit.v      # Forwarding, load-use stall, and flush logic
│   │   ├── csr.v              # Zicsr & M-mode trap controller
│   │   ├── lsu.v              # Byte-lane shifter & 4-bit write-strobe LSU
│   │   └── riscv32_top.v      # 5-stage pipelined SoC top module
│   ├── mem/
│   │   └── unified_mem.v      # 16 KiB dual-port unified RAM (.text write-protected)
│   └── periph/
│       └── uart_sim.v         # MMIO UART TX console for simulation
├── tb/
│   ├── tb_alu.v               # Unit testbench: ALU (10 ops)
│   ├── tb_regfile.v           # Unit testbench: RegFile (x0 + WB->ID bypass)
│   ├── tb_csr.v               # Unit testbench: Zicsr & ECALL/MRET traps
│   ├── tb_riscv32.v           # Full SoC testbench (test_all.hex)
│   ├── tb_print.v             # Full SoC testbench (ECALL -> UART "Hello World")
│   └── tb_bubble_sort.v       # Full SoC testbench (8-element in-place sort)
├── programs/
│   ├── test_all.s / .hex      # Full RV32I + Zicsr + hazards + .text guard + Fib(10)
│   ├── sum.s / .hex           # Sum 1..20 = 210
│   ├── fibonacci.s / .hex     # Fib(0..12) stored in .data (Fib(12) = 144)
│   ├── bubble_sort.s / .hex   # In-place 8-element Bubble Sort in .data
│   └── print.s / .hex         # Prints "Hello World\n" via ECALL trap -> UART MMIO
├── scripts/
│   └── rv32i_asm.py           # RV32I + Zicsr assembler & golden SoC simulator
├── vivado/
│   └── synth.tcl              # Basys 3 (xc7a35tcpg236-1) batch synthesis script
├── docs/
│   └── roadmap.md             # Phased roadmap (FPGA timing closure, RV32M, caches)
└── Makefile
```

---

## Build, Simulation & Synthesis Commands

### 1. Assemble All 5 Programs & Run Python Golden Reference Simulation
```bash
make asm-all
# Or individually:
python scripts/rv32i_asm.py programs/print.s -o programs/print.hex --sim
```

### 2. Run Unit & SoC Testbenches (Icarus Verilog)
```bash
make sim-all          # Runs tb_alu, tb_regfile, tb_csr, tb_riscv32, tb_print, tb_bubble_sort
make sim-print        # Watch "Hello World" printed via ECALL -> MMIO UART
make sim-sort         # Verify 8-element Bubble Sort in .data RAM
```

### 3. Xilinx Vivado Simulation (`xsim`) & Artix-7 Synthesis
```bash
make xsim             # Behavioral simulation with Vivado xsim
make vivado-synth     # Batch synthesis on Basys 3 (xc7a35tcpg236-1 @ 100 MHz)
```

---

## Roadmap

See [docs/roadmap.md](docs/roadmap.md) for upcoming phases (synchronous BRAM timing closure, hardware UART + `.xdc` constraints on Basys 3, RV32M multiplier/divider, and L1 I/D caches).
