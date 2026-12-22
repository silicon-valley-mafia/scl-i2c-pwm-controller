#!/bin/bash
# run_flow.sh -- RTL -> GDS on SCL CP8D inside the OpenLane v1.0.2 container (openroad/yosys/klayout)
# STAGES: space-separated subset of "synth fp pdn place cts route sta gds drc lvs frame chip"
set -o pipefail
cd "$(dirname "$0")/.."
source flow/env.sh
STAGES=${STAGES:-"sim synth fp pdn place cts route sta gds drc lvs chip chipdrc chiplvs shots"}
mkdir -p $RUN_DIR/{logs,reports} $RUN_DIR/results/{synthesis,floorplan,placement,cts,routing,gds}
export PATH=/build/bin:$PATH
G=$RUN_DIR/results/gds
TOP=$DESIGN_TOP_CELL_NAME
st() { echo; echo "==================== $1 ===================="; }
fail() { echo "FLOW FAILED at $1"; exit 1; }
has() { [[ " $STAGES " == *" $1 "* ]]; }

if has sim && ! command -v iverilog >/dev/null; then st sim; echo "iverilog not in this image: RTL sim is run on the host (workflow step / run_local.sh)"; STAGES=${STAGES/sim/}; fi
if has sim; then st sim
  iverilog -g2005 -o /tmp/tb_pwm tb/tb_pwm_ctrl.v $RTL_FILES > $RUN_DIR/logs/sim.log 2>&1 && vvp /tmp/tb_pwm >> $RUN_DIR/logs/sim.log 2>&1
  tail -5 $RUN_DIR/logs/sim.log; grep -q "ALL TESTS PASSED" $RUN_DIR/logs/sim.log || fail sim
fi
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
CH=$RUN_DIR/results/chip
CTOP=$CHIP_TOP
read OXX OYY <<< "$CHIP_OFFSET"
if has chip; then st chip
  mkdir -p $CH
  cp $PADFRAME/klayout/lvs_cdl/io_pad_cp8d.cdl $CH/ && cp $G/$TOP.cdl $CH/
  klayout -b -r flow/chip.py -rd frame_gds=$PADFRAME/pad_frame_gds/frame3mmx3mm.gds \
     -rd pad_gds=$PADFRAME/klayout/gds/io_pad_cp8d.gds -rd pad_lef=$LIBDIR/lef/pads_cp8d.lef \
     -rd pad_cdl=$CH/io_pad_cp8d.cdl -rd core_gds=$G/$TOP.gds -rd core_def=$RUN_DIR/results/routing/${DESIGN_NAME}_rt.def \
     -rd core_cdl=$CH/$TOP.cdl -rd out_gds=$CH/$CTOP.gds -rd out_cdl=$CH/$CTOP.cdl -rd top=$CTOP -rd ox=$OXX -rd oy=$OYY \
     > $RUN_DIR/logs/chip.log 2>&1 || { tail -40 $RUN_DIR/logs/chip.log; fail chip; }
  cat $RUN_DIR/logs/chip.log | tee $RUN_DIR/reports/chip_assembly.txt; ls -l $CH
fi
if has chipdrc; then st chipdrc
  klayout -b -r $PDK_ROOT/$PDK/libs.tech/klayout/tech/drc/cp8d_drc.drc -rd input=$CH/$CTOP.gds -rd top_cell=$CTOP \
     -rd report1=$RUN_DIR/reports/chip_drc.lyrdb > $RUN_DIR/logs/chip_drc.log 2>&1 || { tail -30 $RUN_DIR/logs/chip_drc.log; fail chipdrc; }
  python3 flow/drc_summary.py $RUN_DIR/reports/chip_drc.lyrdb | tee $RUN_DIR/reports/chip_drc_summary.txt
fi
if has chiplvs; then st chiplvs
  # pad netlist with its W='W' resistor subckts turned into RNW/RPP.. resistor devices the deck extracts
  python3 flow/cdl_fix.py $PADFRAME/klayout/lvs_cdl/io_pad_cp8d.cdl > $CH/io_pad_cp8d.cdl 2> $RUN_DIR/logs/cdl_fix.log; cat $RUN_DIR/logs/cdl_fix.log
  # stdcell views only: drop W/L-parameterised subckts and every pad subckt that io_pad_cp8d.cdl defines (no redefinition)
  awk 'BEGIN{IGNORECASE=1} FNR==NR{ if (tolower($1)==".subckt") pad[toupper($2)]=1; next }
       tolower($1)==".subckt" && ((toupper($2) in pad) || / [WL]=/){s=1} !s{print} s&&tolower($1)==".ends"{s=0}' \
      $CH/io_pad_cp8d.cdl $LIBDIR/cdl/core_iolib_cp8d.cdl > $CH/core_iolib_cp8d.cdl
  # LVS_BLANK: pad cells compared as black boxes (pins only). IPSH00's own layout carries devices its kit CDL lacks
  # (kit defect, seen in run c5), so its internals can't match; its pin connections are still checked.
  sed "/^#=== COMPARE/i $(for c in ${LVS_BLANK-IPSH00}; do printf 'blank_circuit(\"%s\")\\n' $c; done)" \
      $PDK_ROOT/$PDK/libs.tech/klayout/tech/lvs/lvs_os_scl_cp8d.lvs > /tmp/chip_lvs.lvs
  grep -n "blank_circuit" /tmp/chip_lvs.lvs
  ( cd $CH && klayout -b -r /tmp/chip_lvs.lvs -rd input=$CH/$CTOP.gds -rd top_cell=$CTOP \
     -rd schematic1=$CH/$CTOP.cdl -rd target_netlist1=$CH/${CTOP}_extracted.cir -rd report=$RUN_DIR/reports/chip_lvs.lvsdb ) > $RUN_DIR/logs/chip_lvs.log 2>&1
  echo "chip lvs exit $?"; grep -iE "match|mismatch|congrat|error|don.t" $RUN_DIR/logs/chip_lvs.log | tail -20
fi
rm -f $CH/io_pad_cp8d.cdl $CH/core_iolib_cp8d.cdl      # kit files are never kept in run outputs
if has shots; then st shots
  IM=$RUN_DIR/images; mkdir -p $IM
  LYP=$(ls $PDK_ROOT/$PDK/libs.tech/klayout/tech/*.lyp 2>/dev/null | head -1)
  LEFS=$(ls $TECHLEF $LIBDIR/lef/*.lef 2>/dev/null | grep -v pads | tr '\n' ':')
  R=$RUN_DIR/results
  # DEF stages are first streamed to GDS with SCL def2gds.py (real cell layouts), then rendered like any GDS
  shot() { local in=$1
    case $in in *.def) klayout -b -zz -rd in_def=$in -rd out_gds=/tmp/shot_$2.gds -r $SCL_SCRIPTS/def2gds.py >> $RUN_DIR/logs/shots.log 2>&1; in=/tmp/shot_$2.gds;; esac
    klayout -b -r flow/shots.py -rd inp=$in -rd out=$IM/$2.png -rd lyp=$LYP -rd lefs=$LEFS -rd box=$3 >> $RUN_DIR/logs/shots.log 2>&1 && echo "image $2" || echo "image $2 FAILED"; }
  shot $R/floorplan/${DESIGN_NAME}_pdn.def 01_floorplan_pdn ""
  shot $R/placement/${DESIGN_NAME}_pl.def  02_placement ""
  shot $R/cts/${DESIGN_NAME}_cts.def       03_cts ""
  shot $R/routing/${DESIGN_NAME}_rt.def    04_routed ""
  shot $G/$TOP.gds                         05_core_gds ""
  shot $G/$TOP.gds                         06_core_gds_corner "0,0,400,400"
  if [ -f $CH/$CTOP.gds ]; then
    shot $CH/$CTOP.gds 07_chip ""
    shot $CH/$CTOP.gds 08_chip_corner_bl "0,0,900,900"
    shot $CH/$CTOP.gds 09_chip_sda_pad "1350,150,1750,450"
    shot $CH/$CTOP.gds 10_chip_gnd_left "200,1700,500,1980"
    shot $CH/$CTOP.gds 11_chip_gnd_right "2500,1000,2800,1220"
    shot $CH/$CTOP.gds 12_chip_top_outputs "300,2550,1350,3000"
  fi
  ls -l $IM
fi
echo "FLOW DONE"
