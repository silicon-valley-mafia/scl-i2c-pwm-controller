# env.sh -- design + PDK settings for the CP8D flow (sourced by run_flow.sh)
export PDK_ROOT=$PWD/pdk          # always the repo copy (the container presets /build/pdk)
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
export CORE_AREA="${CORE_AREA:-80 80 2300 2300}"
export RTL_FILES="rtl/i2c_slave.v rtl/pwm_ctrl_core.v"
