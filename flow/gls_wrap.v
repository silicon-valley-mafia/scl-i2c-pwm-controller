`timescale 1ns/1ps
// gls_wrap.v -- gate-level simulation adaptor (our file, not part of the kit).
// The testbench instantiates pwm_ctrl_core with vector ports; the routed netlist has split scalar
// ports (yosys splitnets -ports). The workflow renames the netlist module to pwm_ctrl_core_gate and
// this wrapper re-creates the RTL port list around it, so tb/tb_pwm_ctrl.v runs unchanged.
// +define+SDF_FILE: back-annotate gls.sdf (copied into the run directory by the workflow) onto the gates.
module pwm_ctrl_core (
    input        clk,
    input        rst_n,
    input  [1:0] addr_sel,
    input        scl_in,
    input        sda_in,
    output       sda_oen,
    input        fault_n,
    output [3:0] pwm,
    output       irq_n
);
    pwm_ctrl_core_gate g (
        .clk(clk), .rst_n(rst_n),
        .\addr_sel[0] (addr_sel[0]), .\addr_sel[1] (addr_sel[1]),
        .scl_in(scl_in), .sda_in(sda_in), .sda_oen(sda_oen), .fault_n(fault_n),
        .\pwm[0] (pwm[0]), .\pwm[1] (pwm[1]), .\pwm[2] (pwm[2]), .\pwm[3] (pwm[3]),
        .irq_n(irq_n));
`ifdef SDF_FILE
    initial $sdf_annotate("gls.sdf", g);
`endif
endmodule
