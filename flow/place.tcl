# place.tcl -- SCL placement_cp8d.tcl
source $::env(DESIGN_DIR)/flow/common.tcl
read_db $R/floorplan/${N}_pdn.odb
set_thread_count 2
global_placement -density $::env(PL_TARGET_DENSITY) -pad_left 1 -pad_right 1
detailed_placement
check_placement -verbose
write_def $R/placement/${N}_pl.def
write_db  $R/placement/${N}_pl.odb
