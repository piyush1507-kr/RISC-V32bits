# RISC-V32bits Development Roadmap

## Phase 1 — Core 5-Stage RV32I + Zicsr SoC (Completed)
- 5-stage pipelined RV32I datapath (`IF -> ID -> EX -> MEM -> WB`) with EX/MEM & MEM/WB forwarding, WB->ID register bypass, 1-cycle load-use stall, and branch/trap flushing
- **Zicsr & M-Mode Trap Controller (`rtl/core/csr.v`):** `CSRRW/S/C` (+ immediate variants), `ECALL`, `EBREAK`, `MRET`, `mstatus`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`, `mcycle`, `minstret`
- **Dedicated LSU (`rtl/core/lsu.v`):** Byte-lane alignment, 4-bit write strobes (`SB`/`SH`/`SW`), signed/unsigned load extraction (`LB`/`LBU`/`LH`/`LHU`/`LW`)
- **Unified Dual-Port Memory (`rtl/mem/unified_mem.v`):** 16 KiB RAM with hardware `.text` write-protection below `0x2000`
- **MMIO UART (`rtl/periph/uart_sim.v`):** Memory-mapped console output at `0x1000_0000`
- **Verification Suite:** Python RV32I+Zicsr assembler & golden simulator, 5 assembly benchmarks (`test_all`, `sum`, `fibonacci`, `bubble_sort`, `print`), 6 self-checking unit/SoC testbenches, and Vivado Artix-7 batch synthesis (`vivado/synth.tcl`)

## Phase 2 — FPGA Timing Closure & Real Hardware Peripherals (Next)
- Synchronous BRAM-friendly fetch/data stage alignment (`RAMB36E1` inference on Digilent Basys 3 `xc7a35tcpg236-1`)
- Synthesizable Hardware UART TX/RX (115200 baud) + `.xdc` pin constraints for Basys 3
- Illegal instruction & misaligned memory access traps (`rv32mi` compliance)
- 2-bit Dynamic Branch Predictor (BHT + BTB) to minimize taken-branch flush penalty

## Phase 3 — Performance Extensions & SoC Interconnect
- **RV32M Extension:** Hardware multiplier (`MUL`/`MULH`) and restoring/non-restoring divider (`DIV`/`REM`)
- **L1 I-Cache & D-Cache:** Direct-mapped / 2-way set-associative caches with `valid`/`ready` stall handshake
- **Bus Interconnect & Peripherals:** AXI4-Lite / Wishbone address decoder, hardware Timer (MTIME/MTIMECMP interrupts), GPIO, and SPI/VGA controller
