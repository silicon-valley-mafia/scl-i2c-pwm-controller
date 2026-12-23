`timescale 1ns/1ps
// lockstep_wrap.v -- v1 (tape-out RTL) vs v2 RTL lockstep check under the unchanged testbench.
// The workflow copies rtl/pwm_ctrl_core.v -> *_v1 and rtl/v2/pwm_ctrl_core.v -> *_v2 (sed renames
// pwm_ctrl_core/deadtime_gen), then compiles this wrapper as pwm_ctrl_core. Outputs come from v2;
// every output of both is compared just before each rising clock edge.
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
    wire       o1_sda, o1_irq; wire [3:0] o1_pwm;
    pwm_ctrl_core_v1 v1 (.clk(clk), .rst_n(rst_n), .addr_sel(addr_sel), .scl_in(scl_in), .sda_in(sda_in),
                         .sda_oen(o1_sda), .fault_n(fault_n), .pwm(o1_pwm), .irq_n(o1_irq));
    pwm_ctrl_core_v2 v2 (.clk(clk), .rst_n(rst_n), .addr_sel(addr_sel), .scl_in(scl_in), .sda_in(sda_in),
                         .sda_oen(sda_oen), .fault_n(fault_n), .pwm(pwm), .irq_n(irq_n));
    integer checks = 0, mism = 0;
    always @(negedge clk) if (rst_n) begin
        checks = checks + 1;
        if (checks == 1) $display("LOCKSTEP ARMED");
        if (checks % 100000 == 0) $display("LOCKSTEP checks=%0d mismatches=%0d", checks, mism);
        if ({o1_sda, o1_irq, o1_pwm} !== {sda_oen, irq_n, pwm} || v1.cnt !== v2.cnt) begin
            mism = mism + 1;
            if (mism <= 10) $display("LOCKSTEP MISMATCH t=%0t v1 sda=%b irq=%b pwm=%b cnt=%h | v2 sda=%b irq=%b pwm=%b cnt=%h",
                $time, o1_sda, o1_irq, o1_pwm, v1.cnt, sda_oen, irq_n, pwm, v2.cnt);
        end
    end
    // internal timebase must also agree (tick/wrap are what v2 changed)
    always @(negedge clk) if (rst_n && v2.en && (v1.tick !== v2.tick || v1.wrap !== v2.wrap)) begin
        mism = mism + 1;
        if (mism <= 10) $display("LOCKSTEP MISMATCH t=%0t tick %b/%b wrap %b/%b", $time, v1.tick, v2.tick, v1.wrap, v2.wrap);
    end
    // v2.1 registered timebase copies must equal their v1 definitions every cycle (en=0 included)
    always @(negedge clk) if (rst_n && (v2.load !== (~v1.ctrl[0] | v1.wrap) || v2.nload_b !== ~v2.load
                                       || v2.dis_t !== ~v1.ctrl[0] || v2.raw !== v1.raw)) begin
        mism = mism + 1;
        if (mism <= 10) $display("LOCKSTEP MISMATCH t=%0t load %b/%b nload %b dis %b", $time,
                                 (~v1.ctrl[0] | v1.wrap), v2.load, v2.nload_b, v2.dis_t);
    end
endmodule
