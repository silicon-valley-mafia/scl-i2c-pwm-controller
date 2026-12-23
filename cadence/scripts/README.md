# cadence/scripts -- side checks with commercial tools (NOT part of the tape-out flow)

Everything runs from `cadence/work`, after loading your Cadence tool environment:

```
cd ~/projects/scl-i2c-pwm-controller-private/cadence/work
source ../scripts/pdk_env.sh         # eda box shell is bash (pdk_env.csh only for tcsh)
                                     # prints every path; any MISSING -> set PDK_DL and re-source
tclsh ../scripts/xrun_rtl.tcl        # Xcelium RTL sim + lint      -> xrun_rtl/summary.txt
tclsh ../scripts/xrun_gls.tcl        # Xcelium GLS zero/typ/min/max -> xrun_gls/summary.txt
genus -files ../scripts/genus_syn.tcl -log genus/genus   # Genus, max corner -> genus/max/*.rpt
```

Variables set by pdk_env: SCL_REPO, PDK_DL, SCL_LIB_{TYP,MIN,MAX}, SCL_CELLS_V, RUN_TAG (default sig7), SCL_RUN.
Push back: xrun_rtl/, xrun_gls/summary.txt (+ any FAIL log), genus/max/*.rpt, genus/genus.log*.
The Genus netlist is for comparison only; adopting it would need the full signoff again.
