# RISC-V32bits Development Roadmap

## Phase 1 — Core 5-Stage RV32I Processor (Completed)
- 5-stage pipelined RV32I datapath (`IF -> ID -> EX -> MEM -> WB`) with EX/MEM & MEM/WB forwarding, WB->ID register bypass, 1-cycle load-use stall, and branch/jump flushing
- **Dedicated LSU (`rtl/core/lsu.v`):** Byte-lane alignment, 4-bit write strobes (`SB`/`SH`/`SW`), signed/unsigned load extraction (`LB`/`LBU`/`LH`/`LHU`/`LW`)
- **Unified Dual-Port Memory (`rtl/mem/unified_mem.v`):** 16 KiB RAM with hardware `.text` write-protection below `0x2000`
- **Verification Suite:** Python RV32I assembler & golden simulator, 4 assembly benchmarks (`test_all`, `sum`, `fibonacci`, `bubble_sort`), 4 self-checking unit/core testbenches, and Vivado Artix-7 batch synthesis (`vivado/synth.tcl`)

## Phase 2 — FPGA Timing Closure & Microarchitectural Upgrades (Next)
- Synchronous BRAM-friendly fetch/data stage alignment (`RAMB36E1` inference on Digilent Basys 3 `xc7a35tcpg236-1`)
- Basys 3 `.xdc` pin & timing constraints
- 2-bit Dynamic Branch Predictor (BHT + BTB) to minimize taken-branch flush penalty

## Phase 3 — Performance Extensions & Memory Hierarchy
- **RV32M Extension:** Hardware multiplier (`MUL`/`MULH`) and restoring/non-restoring divider (`DIV`/`REM`)
- **L1 I-Cache & D-Cache:** Direct-mapped / 2-way set-associative caches with `valid`/`ready` stall handshake
