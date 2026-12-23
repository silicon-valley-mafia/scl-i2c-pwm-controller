# genus_syn.tcl -- Genus comparison synthesis (SIDE CHECK ONLY; the taped-out netlist is yosys/OpenROAD sig5).
# Run from cadence/work after sourcing ../scripts/pdk_env.{sh,csh}:
#   genus -files ../scripts/genus_syn.tcl -log genus/genus          (worst-case corner = max lib)
#   setenv CORNER typ  (or export CORNER=typ) before it for the typ lib
# Output: cadence/work/genus/<corner>/*.rpt + pwm_ctrl_genus.v
set R $::env(SCL_REPO)
set C [expr {[info exists ::env(CORNER)] ? $::env(CORNER) : "max"}]
set LIB [expr {$C eq "typ" ? $::env(SCL_LIB_TYP) : ($C eq "min" ? $::env(SCL_LIB_MIN) : $::env(SCL_LIB_MAX))}]
set OUT [file normalize genus/$C]; file mkdir $OUT
set_db init_lib_search_path [file dirname $LIB]
set_db library [file tail $LIB]
set_db information_level 7
# same dont_use as the OpenROAD flow (clock drivers, delay, tristate, transmission gate)
foreach c {CDRI00 CDRI01 DELY00 TBUF00 TBUF01 TINV00 TINV01 TRAN00} {
  catch { set_db [get_db lib_cells */$c] .dont_use true }
}
read_hdl -v2001 [list $R/rtl/i2c_slave.v $R/rtl/pwm_ctrl_core.v]
elaborate pwm_ctrl_core
check_design -unresolved > $OUT/check_design_elab.rpt
read_sdc $R/flow/pwm_ctrl.sdc
report_timing -lint > $OUT/timing_lint.rpt
set_db syn_generic_effort high
set_db syn_map_effort high
set_db syn_opt_effort high
syn_generic
syn_map
syn_opt
check_design -all    > $OUT/check_design.rpt
report_qor           > $OUT/qor.rpt
report_area          > $OUT/area.rpt
report_gates         > $OUT/gates.rpt
report_timing -nworst 5 > $OUT/timing.rpt
report_power         > $OUT/power.rpt
report_messages -all > $OUT/messages.rpt
write_hdl > $OUT/pwm_ctrl_genus.v
write_sdc > $OUT/pwm_ctrl_genus.sdc
puts "GENUS DONE -- reports in $OUT"
exit
