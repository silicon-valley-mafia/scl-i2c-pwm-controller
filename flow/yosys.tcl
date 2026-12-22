# yosys.tcl -- CP8D synthesis (based on SCL 3_src/yosys_script.tcl, multi-file RTL)
set lib $::env(LIBDIR)/lib/cp8d_core_typ.lib
yosys read_liberty -lib $lib
foreach f $::env(RTL_FILES) { yosys read_verilog $f }
yosys hierarchy -check -top $::env(DESIGN_TOP_CELL_NAME)
yosys synth -top $::env(DESIGN_TOP_CELL_NAME) -flatten
yosys dfflegalize -cell {$_DFF_PN0_} 01 -cell {$_DFF_PN1_} 01 -cell {$_DFF_P_} 01
yosys dfflibmap -liberty $lib
yosys abc -liberty $lib
yosys opt_clean -purge
yosys setundef -zero
yosys hilomap -hicell VDDCON TIEHI -locell VSSCON TIELO
yosys splitnets -ports
yosys opt_clean -purge
yosys tee -o $::env(RUN_DIR)/reports/synth_stat.txt stat -liberty $lib
yosys check
yosys write_verilog -noattr -noexpr -nohex -nodec $::env(RUN_DIR)/results/synthesis/$::env(DESIGN_NAME)_sys.v
