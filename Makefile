# ============================================================================
# Makefile for RISC-V32bits (RV32I + Zicsr 5-Stage Pipelined SoC)
# ============================================================================

INC_DIR  = rtl/include
CORE_RTL = \
	rtl/core/pc_reg.v \
	rtl/core/alu.v \
	rtl/core/regfile.v \
	rtl/core/imm_gen.v \
	rtl/core/control_unit.v \
	rtl/core/branch_unit.v \
	rtl/core/hazard_unit.v \
	rtl/core/csr.v \
	rtl/core/lsu.v \
	rtl/mem/unified_mem.v \
	rtl/periph/uart_sim.v \
	rtl/core/riscv32_top.v

.PHONY: all asm-all sim-all sim-alu sim-regfile sim-csr sim-top sim-print sim-sort xsim vivado-synth clean

all: asm-all sim-all

asm-all:
	python scripts/rv32i_asm.py programs/test_all.s    -o programs/test_all.hex    --sim
	python scripts/rv32i_asm.py programs/sum.s         -o programs/sum.hex         --sim
	python scripts/rv32i_asm.py programs/fibonacci.s   -o programs/fibonacci.hex   --sim
	python scripts/rv32i_asm.py programs/bubble_sort.s -o programs/bubble_sort.hex --sim
	python scripts/rv32i_asm.py programs/print.s       -o programs/print.hex       --sim

sim-alu:
	iverilog -g2005 -I $(INC_DIR) -o sim_alu.vvp rtl/core/alu.v tb/tb_alu.v
	vvp sim_alu.vvp

sim-regfile:
	iverilog -g2005 -I $(INC_DIR) -o sim_rf.vvp rtl/core/regfile.v tb/tb_regfile.v
	vvp sim_rf.vvp

sim-csr:
	iverilog -g2005 -I $(INC_DIR) -o sim_csr.vvp rtl/core/csr.v tb/tb_csr.v
	vvp sim_csr.vvp

sim-top: asm-all
	iverilog -g2005 -I $(INC_DIR) -o sim_top.vvp $(CORE_RTL) tb/tb_riscv32.v
	vvp sim_top.vvp

sim-print: asm-all
	iverilog -g2005 -I $(INC_DIR) -o sim_print.vvp $(CORE_RTL) tb/tb_print.v
	vvp sim_print.vvp

sim-sort: asm-all
	iverilog -g2005 -I $(INC_DIR) -o sim_sort.vvp $(CORE_RTL) tb/tb_bubble_sort.v
	vvp sim_sort.vvp

sim-all: sim-alu sim-regfile sim-csr sim-top sim-print sim-sort

xsim: asm-all
	xvlog -i $(INC_DIR) $(CORE_RTL) tb/tb_riscv32.v
	xelab -debug typical tb_riscv32 -s riscv32_sim
	xsim riscv32_sim -runall

vivado-synth:
	vivado -mode batch -source vivado/synth.tcl

clean:
	rm -rf *.vvp *.vcd xsim.dir *.log *.jou *.pb *.wdb
