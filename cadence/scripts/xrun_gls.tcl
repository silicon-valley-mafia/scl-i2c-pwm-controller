#!/usr/bin/env tclsh
# xrun_gls.tcl -- Xcelium gate-level simulation of the routed netlist: zero-delay + SDF typ/min/max.
# Run from cadence/work after sourcing ../scripts/pdk_env.{sh,csh}:   tclsh ../scripts/xrun_gls.tcl
# Netlist/SDF from $SCL_RUN/results/routing (default runs/sig7 = same geometry as the submitted GDS).
# Output: cadence/work/xrun_gls/summary.txt + <mode>/<mode>.log
set R    $::env(SCL_REPO)
set RT   $::env(SCL_RUN)/results/routing
set CELL $::env(SCL_CELLS_V)
file delete -force xrun_gls; file mkdir xrun_gls; cd xrun_gls
# testbench instantiates pwm_ctrl_core with vector ports; rename the netlist module, flow/gls_wrap.v rebuilds the ports
set fh [open $RT/pwm_ctrl_rt_sim.v]; set net [read $fh]; close $fh
regsub -line {^module pwm_ctrl_core \(} $net {module pwm_ctrl_core_gate (} net
set fh [open gate.v w]; puts -nonewline $fh $net; close $fh
set sum [open summary.txt w]
proc gls {mode sdf args} {
  global R RT CELL sum
  file mkdir $mode; cd $mode
  if {$sdf ne ""} { file copy -force $RT/$sdf gls.sdf }
  set cmd [list xrun -64bit -timescale 1ns/1ps -access +r -sdf_verbose {*}$args \
    $CELL ../gate.v $R/flow/gls_wrap.v $R/tb/tb_pwm_ctrl.v -l $mode.log]
  catch {exec {*}$cmd >@ stdout 2>@ stderr}
  set fh [open $mode.log]; set log [read $fh]; close $fh
  set pass [expr {[string first "ALL TESTS PASSED" $log] >= 0 ? "PASS" : "FAIL"}]
  set res ""; regexp -line {^RESULT.*$} $log res
  set e  [regexp -all -line {^\S*\*E[,:]} $log]
  set w  [regexp -all -line {^\S*\*W[,:]} $log]
  set sw [regexp -all -nocase -line {SDF.*(warn|error)|\*W,SDF} $log]
  set tv [regexp -all -line {^\S*\*W,TCHECK|Timing violation} $log]
  set s "$mode: $pass  $res  sdf=[expr {$sdf eq {} ? {none} : $sdf}]  errors=$e warnings=$w sdf_msgs=$sw timing_viol=$tv"
  puts $sum $s; flush $sum; puts "\n$s"
  cd ..
}
gls zero_delay ""                  +define+functional -nospecify -notimingchecks
gls sdf_typ    pwm_ctrl_rt.sdf     +define+SDF_FILE -typdelays
gls sdf_min    pwm_ctrl_rt_min.sdf +define+SDF_FILE -mindelays
gls sdf_max    pwm_ctrl_rt_max.sdf +define+SDF_FILE -maxdelays
close $sum
puts "\n(see cadence/work/xrun_gls/summary.txt; push the <mode>.log of any FAIL)"
