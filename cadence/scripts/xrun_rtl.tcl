#!/usr/bin/env tclsh
# xrun_rtl.tcl -- Xcelium RTL simulation + lint summary.
# Run from cadence/work after sourcing ../scripts/pdk_env.{sh,csh}:   tclsh ../scripts/xrun_rtl.tcl
# Output: cadence/work/xrun_rtl/{xrun_rtl.log,summary.txt}
set R $::env(SCL_REPO)
file delete -force xrun_rtl; file mkdir xrun_rtl; cd xrun_rtl
set cmd [list xrun -64bit -timescale 1ns/1ps -access +r -lintwarn \
  $R/tb/tb_pwm_ctrl.v $R/rtl/i2c_slave.v $R/rtl/pwm_ctrl_core.v -l xrun_rtl.log]
catch {exec {*}$cmd >@ stdout 2>@ stderr} err
set fh [open xrun_rtl.log]; set log [read $fh]; close $fh
set e [regexp -all -line {^\S*\*E[,:]} $log]
set w [regexp -all -line {^\S*\*W[,:]} $log]
set pass [expr {[string first "ALL TESTS PASSED" $log] >= 0 ? "PASS" : "FAIL"}]
set res ""; regexp -line {^RESULT.*$} $log res
set s "RTL: $pass  errors=$e warnings=$w  $res"
set o [open summary.txt w]; puts $o $s
foreach l [split $log \n] { if {[regexp {\*[WEF][,:]} $l]} { puts $o $l } }
close $o
puts "\n$s\n(see cadence/work/xrun_rtl/summary.txt)"
