# cts.tcl -- SCL cts_cp8d.tcl (INVR00 root, INVR01..04 buffers) + fillers
source $::env(DESIGN_DIR)/flow/common.tcl
read_db $R/placement/${N}_pl.odb
read_sdc $::env(DESIGN_DIR)/flow/pwm_ctrl.sdc
set_propagated_clock [all_clocks]
clock_tree_synthesis -root_buf INVR00 -buf_list "INVR01 INVR02 INVR03 INVR04" -sink_clustering_enable
repair_clock_nets
detailed_placement
filler_placement -prefix FILLER [list FILLER1 FILLER2 FILLER3 FILLER4 FILLER5 FILLER6]
check_placement
write_def $R/cts/${N}_cts.def
write_db  $R/cts/${N}_cts.odb
