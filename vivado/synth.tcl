# ============================================================================
# File: vivado/synth.tcl
# Description: Non-project batch synthesis & reporting script for RISC-V32bits
#              Targets Digilent Basys 3 (xc7a35tcpg236-1) @ 100 MHz by default
# Usage: vivado -mode batch -source vivado/synth.tcl
# ============================================================================

set part          [expr {[info exists ::env(VIVADO_PART)]       ? $::env(VIVADO_PART)       : "xc7a35tcpg236-1"}]
set clk_period_ns [expr {[info exists ::env(VIVADO_CLK_PERIOD)] ? $::env(VIVADO_CLK_PERIOD) : "10.000"}]

set rtl_srcs [list \
    "rtl/core/pc_reg.v" \
    "rtl/core/alu.v" \
    "rtl/core/regfile.v" \
    "rtl/core/imm_gen.v" \
    "rtl/core/control_unit.v" \
    "rtl/core/branch_unit.v" \
    "rtl/core/hazard_unit.v" \
    "rtl/core/csr.v" \
    "rtl/core/lsu.v" \
    "rtl/mem/unified_mem.v" \
    "rtl/periph/uart_sim.v" \
    "rtl/core/riscv32_top.v" \
]

read_verilog $rtl_srcs
set_property include_dirs [list "rtl/include"] [current_fileset]

synth_design -top riscv32_top -part $part

file mkdir vivado/reports

create_clock -name sys_clk -period $clk_period_ns [get_ports clk]

catch { report_utilization -file vivado/reports/utilization.rpt }
catch { report_utilization -hierarchical -hierarchical_depth 4 -file vivado/reports/utilization_hier.rpt }
catch { report_ram_utilization -file vivado/reports/ram_utilization.rpt }
catch { report_timing_summary -delay_type min_max -report_unconstrained -max_paths 10 -input_pins -routable_nets -file vivado/reports/timing_summary.rpt }
catch { report_timing -max_paths 5 -sort_by slack -path_type full_clock_expanded -file vivado/reports/timing_paths.rpt }
catch { report_clocks -file vivado/reports/clocks.rpt }
catch { check_timing -verbose -file vivado/reports/check_timing.rpt }
catch { report_high_fanout_nets -max_nets 15 -file vivado/reports/high_fanout.rpt }
catch { report_design_analysis -logic_level_distribution -complexity -file vivado/reports/design_analysis.rpt }
catch { report_drc -file vivado/reports/drc.rpt }
catch { report_methodology -file vivado/reports/methodology.rpt }
catch { report_power -file vivado/reports/power.rpt }

puts "RISC-V32bits Vivado synthesis and reporting completed for part $part."
