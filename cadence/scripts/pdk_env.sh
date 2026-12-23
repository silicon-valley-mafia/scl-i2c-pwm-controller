# pdk_env.sh -- SCL CP8D variables for the Cadence side checks (bash/sh).
# Usage:  cd <repo>/cadence/work ; source ../scripts/pdk_env.sh      (after your Cadence tool env)
# Override before sourcing if needed:  export PDK_DL=/other/path/SCL_CP8D_PDK_v1   export RUN_TAG=sig5
export SCL_REPO=$(cd ../.. && pwd)
export PDK_DL=${PDK_DL:-/home/eda/cadence/pdk/echip/new_download/SCL_CP8D_PDK_v1}
_f() { find "$PDK_DL" -name "$1" 2>/dev/null | head -1; }
export SCL_LIB_TYP=$(_f cp8d_core_typ.lib)
export SCL_LIB_MIN=$(_f cp8d_core_min.lib)
export SCL_LIB_MAX=$(_f cp8d_core_max.lib)
export SCL_CELLS_V=$(find "$PDK_DL" -path '*digital_cp8d/verilog/cp8d.v' 2>/dev/null | head -1)
[ -n "$SCL_CELLS_V" ] || export SCL_CELLS_V=$(_f cp8d.v)
export RUN_TAG=${RUN_TAG:-sig7}
export SCL_RUN=$SCL_REPO/runs/$RUN_TAG
unset -f _f
for v in SCL_REPO PDK_DL SCL_LIB_TYP SCL_LIB_MIN SCL_LIB_MAX SCL_CELLS_V SCL_RUN; do
  eval "val=\$$v"; if [ -n "$val" ] && [ -e "$val" ]; then echo "$v = $val"; else echo "$v MISSING ($val)"; fi
done
