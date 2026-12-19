# Makefile for 32-bit RISC-V (RV32I) Pipelined Processor

RTL_SRCS = \
	rtl/alu.v \
	rtl/regfile.v \
	rtl/imm_gen.v \
	rtl/control_unit.v \
	rtl/branch_unit.v \
	rtl/hazard_unit.v \
	rtl/inst_mem.v \
	rtl/data_mem.v \
	rtl/riscv32_top.v

TB_SRC   = tb/tb_riscv32.v
ASM_SRC  = programs/test_all.s
HEX_OUT  = programs/program.hex

.PHONY: all asm sim xsim clean

all: asm sim

asm:
	python scripts/rv32i_asm.py $(ASM_SRC) -o $(HEX_OUT) --sim

sim: asm
	iverilog -g2005 -I rtl -o riscv32.vvp $(RTL_SRCS) $(TB_SRC)
	vvp riscv32.vvp

xsim: asm
	xvlog -i rtl $(RTL_SRCS) $(TB_SRC)
	xelab -debug typical tb_riscv32 -s riscv32_sim
	xsim riscv32_sim -runall

clean:
	rm -rf riscv32.vvp riscv32.vcd xsim.dir *.log *.jou *.pb *.wdb
