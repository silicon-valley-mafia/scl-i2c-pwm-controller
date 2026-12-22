#!/bin/bash
# run_flow.sh -- RTL -> GDS on SCL CP8D inside the OpenLane v1.0.2 container (openroad/yosys/klayout)
# STAGES: space-separated subset of "synth fp pdn place cts route sta gds drc lvs frame chip"
set -o pipefail
cd "$(dirname "$0")/.."
source flow/env.sh
STAGES=${STAGES:-"synth fp pdn place cts route sta gds drc lvs frame"}
mkdir -p $RUN_DIR/{logs,reports} $RUN_DIR/results/{synthesis,floorplan,placement,cts,routing,gds}
export PATH=/build/bin:$PATH
G=$RUN_DIR/results/gds
TOP=$DESIGN_TOP_CELL_NAME
st() { echo; echo "==================== $1 ===================="; }
fail() { echo "FLOW FAILED at $1"; exit 1; }
has() { [[ " $STAGES " == *" $1 "* ]]; }

has synth && { st synth; yosys -c flow/yosys.tcl > $RUN_DIR/logs/synth.log 2>&1 || { tail -40 $RUN_DIR/logs/synth.log; fail synth; }
  tail -60 $RUN_DIR/reports/synth_stat.txt; }
for s in fp:floorplan pdn:pdn place:place cts:cts route:route sta:sta; do
  k=${s%%:*}; f=${s##*:}
  has $k || continue
  st $k
  openroad -exit flow/$f.tcl > $RUN_DIR/logs/$f.log 2>&1 || { tail -60 $RUN_DIR/logs/$f.log; fail $k; }
  grep -E "rows kept|Total wire|violations|DRC|WNS|wns|tns|Placement Analysis|utilization|Error|ERROR" $RUN_DIR/logs/$f.log | tail -25
done
if has sta; then cat $RUN_DIR/reports/sta_wns.rpt $RUN_DIR/reports/area.rpt; head -70 $RUN_DIR/reports/sta_setup.rpt; fi

if has gds; then st gds
  python3 $SCL_SCRIPTS/verilog2spice.py -spice $LIBDIR/cdl/core_iolib_cp8d.cdl \
     -verilog $RUN_DIR/results/routing/${DESIGN_NAME}_rt_pwr.v -output $G/$TOP.cdl \
     -pos_pwr VDD -neg_pwr GROUND -delimiter > $RUN_DIR/logs/cdl.log 2>&1 || { cat $RUN_DIR/logs/cdl.log; fail cdl; }
  klayout -b -zz -rd in_def=$RUN_DIR/results/routing/${DESIGN_NAME}_rt.def -rd out_gds=$G/$TOP.gds \
     -r $SCL_SCRIPTS/def2gds.py > $RUN_DIR/logs/gds.log 2>&1 || { cat $RUN_DIR/logs/gds.log; fail gds; }
  tail -3 $RUN_DIR/logs/gds.log; ls -l $G
fi
GDSIN=${GDSIN:-$G/$TOP.gds}
CDLIN=${CDLIN:-$G/$TOP.cdl}
if has drc; then st drc
  klayout -b -r $PDK_ROOT/$PDK/libs.tech/klayout/tech/drc/cp8d_drc.drc -rd input=$GDSIN -rd top_cell=$TOP \
     -rd report1=$RUN_DIR/reports/klayout_drc.lyrdb > $RUN_DIR/logs/drc.log 2>&1 || { tail -30 $RUN_DIR/logs/drc.log; fail drc; }
  python3 flow/drc_summary.py $RUN_DIR/reports/klayout_drc.lyrdb | tee $RUN_DIR/reports/klayout_drc_summary.txt
fi
if has lvs; then st lvs
  # the generated CDL does `.include core_iolib_cp8d.cdl` relative to itself: provide it, then remove the kit copy
  # (temp copy minus the parameterised R/C model subckts W='W' L='L' that KLayout's CDL reader rejects; unused by digital cells)
  awk 'BEGIN{IGNORECASE=1} /^\.subckt .* [WL]=/{s=1} !s{print} s&&/^\.ends/{s=0}' \
      $LIBDIR/cdl/core_iolib_cp8d.cdl > $(dirname $CDLIN)/core_iolib_cp8d.cdl
  ( cd $G && klayout -b -r $PDK_ROOT/$PDK/libs.tech/klayout/tech/lvs/lvs_os_scl_cp8d.lvs -rd input=$GDSIN -rd top_cell=$TOP \
     -rd schematic1=$CDLIN -rd target_netlist1=$G/${TOP}_extracted.cir -rd report=$RUN_DIR/reports/lvs.lvsdb ) > $RUN_DIR/logs/lvs.log 2>&1
  echo "lvs exit $?"; rm -f $(dirname $CDLIN)/core_iolib_cp8d.cdl; grep -iE "match|mismatch|congrat|error|don.t" $RUN_DIR/logs/lvs.log | tail -15
fi
if has frame; then st frame
  klayout -b -r flow/frame_dump.py -rd gds=$PADFRAME/pad_frame_gds/frame3mmx3mm.gds > $RUN_DIR/reports/frame3mm_dump.txt 2>&1
  head -150 $RUN_DIR/reports/frame3mm_dump.txt
fi
if has chip; then st chip
  bash flow/chip.sh || fail chip
fi
echo "FLOW DONE"
