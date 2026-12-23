# pdk_env.csh -- SCL CP8D variables for the Cadence side checks (csh/tcsh).
# Usage:  cd <repo>/cadence/work ; source ../scripts/pdk_env.csh     (after your Cadence tool env)
# Override before sourcing if needed:  setenv PDK_DL /other/path/SCL_CP8D_PDK_v1   setenv RUN_TAG sig5
setenv SCL_REPO `cd ../.. && pwd`
if (! $?PDK_DL) setenv PDK_DL /home/eda/cadence/pdk/echip/new_download/SCL_CP8D_PDK_v1
setenv SCL_LIB_TYP `find "$PDK_DL" -name cp8d_core_typ.lib | head -1`
setenv SCL_LIB_MIN `find "$PDK_DL" -name cp8d_core_min.lib | head -1`
setenv SCL_LIB_MAX `find "$PDK_DL" -name cp8d_core_max.lib | head -1`
setenv SCL_CELLS_V `find "$PDK_DL" -path '*digital_cp8d/verilog/cp8d.v' | head -1`
if ("$SCL_CELLS_V" == "") setenv SCL_CELLS_V `find "$PDK_DL" -name cp8d.v | head -1`
if (! $?RUN_TAG) setenv RUN_TAG sig7
setenv SCL_RUN $SCL_REPO/runs/$RUN_TAG
foreach v (SCL_REPO PDK_DL SCL_LIB_TYP SCL_LIB_MIN SCL_LIB_MAX SCL_CELLS_V SCL_RUN)
  eval 'set val = $'$v
  if ("$val" != "" && -e "$val") then
    echo "$v = $val"
  else
    echo "$v MISSING ($val)"
  endif
end
