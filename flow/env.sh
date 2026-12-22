# env.sh -- design + PDK settings for the CP8D flow (sourced by run_flow.sh)
# SCL_KIT = root of a silicon-valley-mafia/SCL_0.8-um-PDK clone (contains SCL_CP8D_PDK_v1/).
# Same layout as SCL's own download, so on W0 point it at the folder holding SCL_CP8D_PDK_v1.
# PDK_ROOT is always derived here (the OpenLane container presets PDK_ROOT=/build/pdk; sclenv/cadence set it too).
export SCL_KIT=${SCL_KIT:-/kit}
[ -d "$SCL_KIT/SCL_CP8D_PDK_v1" ] || { echo "SCL_KIT=$SCL_KIT has no SCL_CP8D_PDK_v1/"; exit 2; }
export PDK_ROOT=$SCL_KIT/SCL_CP8D_PDK_v1/digital_cp8d/my_dtech_cp8d/Open_Source_SCL_0.8micron_PDK_digital/open_source_scl_cp8d/open_pdks
export PADFRAME=$SCL_KIT/SCL_CP8D_PDK_v1/PadFrame_cp8d/Padframe_database
export SCL_SCRIPTS=$PDK_ROOT/scl_cp8d/libs.ref/digital_cp8d/project_scl_cp8d/sample_project_files_cp8d/5_klayout/script
export PDK=scl_cp8d
export LIBDIR=$PDK_ROOT/$PDK/libs.ref/digital_cp8d
export TECHLEF=$PDK_ROOT/$PDK/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef
export DESIGN_DIR=$PWD
export DESIGN_NAME=pwm_ctrl
export DESIGN_TOP_CELL_NAME=${DESIGN_TOP_CELL_NAME:-pwm_ctrl_core}
export RUN_DIR=${RUN_DIR:-$PWD/runs/RUN}
export CLOCK_PERIOD=100          # ns (10 MHz target)
export PLACE_SITE=CORE
export PL_TARGET_DENSITY=${PL_TARGET_DENSITY:-0.50}   # min legal ~0.47 at this die; low = spread for 2-layer routing
# core block: sits inside the 3 mm frame opening (304.9 .. 2695.1)
export DIE_AREA="${DIE_AREA:-0 0 2380 2380}"     # opening is 2390.2 um
export CORE_AREA="${CORE_AREA:-110 80 2270 2300}"   # x margin 110 keeps the pdn rings inside the 2380 die (80 put VDD at x=-26)
export CHIP_OFFSET="${CHIP_OFFSET:-310 310}"          # core block origin inside the 3 mm frame opening
export CHIP_TOP="${CHIP_TOP:-PWMCHIP}"               # becomes the silicon number (e.g. OS00xx) at tape-out
export RTL_FILES="rtl/i2c_slave.v rtl/pwm_ctrl_core.v"
