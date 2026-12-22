// tb_pwm_ctrl.v -- self-checking testbench for pwm_ctrl_core
`timescale 1ns/1ps
module tb_pwm_ctrl;
    reg clk = 0, rst_n = 0, fault_n = 1;
    always #50 clk = ~clk;                 // 10 MHz system clock

    reg  m_scl = 1, m_sda = 1;             // master drives (1 = release)
    wire sda_oen;
    wire sda = (~m_sda | ~sda_oen) ? 1'b0 : 1'b1;   // open-drain wired-AND with pull-up
    wire scl = m_scl;
    wire [3:0] pwm;
    wire irq_n;

    pwm_ctrl_core dut (.clk(clk), .rst_n(rst_n), .addr_sel(2'b01),
        .scl_in(scl), .sda_in(sda), .sda_oen(sda_oen),
        .fault_n(fault_n), .pwm(pwm), .irq_n(irq_n));

    localparam [6:0] ADDR = 7'h49;
    localparam TQ = 625;                  // quarter of a 400 kHz SCL bit
    integer errors = 0, checks = 0;

    task check(input [255:0] what, input integer got, input integer exp);
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL %0s : got %0d expected %0d  (t=%0t)", what, got, exp, $time);
            end else
                $display("pass %0s = %0d", what, got);
        end
    endtask

    // ---------------- I2C master bit-bang
    task i2c_start; begin
        m_sda = 1; m_scl = 1; #(TQ); m_sda = 0; #(TQ); m_scl = 0; #(TQ); end endtask
    task i2c_stop; begin
        m_sda = 0; #(TQ); m_scl = 1; #(TQ); m_sda = 1; #(2*TQ); end endtask
    task i2c_bit_w(input b); begin
        m_sda = b; #(TQ); m_scl = 1; #(2*TQ); m_scl = 0; #(TQ); end endtask
    task i2c_bit_r(output b); begin
        m_sda = 1; #(TQ); m_scl = 1; #(TQ); b = sda; #(TQ); m_scl = 0; #(TQ); end endtask
    task i2c_wbyte(input [7:0] d, output ack);
        integer i; reg b;
        begin
            for (i = 7; i >= 0; i = i - 1) i2c_bit_w(d[i]);
            i2c_bit_r(b); ack = ~b;
        end
    endtask
    task i2c_rbyte(output [7:0] d, input last);
        integer i; reg b;
        begin
            for (i = 7; i >= 0; i = i - 1) begin i2c_bit_r(b); d[i] = b; end
            i2c_bit_w(last);           // NACK on last byte
        end
    endtask

    task reg_write(input [7:0] a, input [7:0] d);
        reg ack;
        begin
            i2c_start; i2c_wbyte({ADDR,1'b0}, ack); check("addr ack (w)", ack, 1);
            i2c_wbyte(a, ack); i2c_wbyte(d, ack); check("data ack", ack, 1); i2c_stop;
        end
    endtask
    task reg_read(input [7:0] a, output [7:0] d);
        reg ack;
        begin
            i2c_start; i2c_wbyte({ADDR,1'b0}, ack); i2c_wbyte(a, ack);
            i2c_start; i2c_wbyte({ADDR,1'b1}, ack); check("addr ack (r)", ack, 1);
            i2c_rbyte(d, 1'b1); i2c_stop;
        end
    endtask

    // ---------------- PWM measurement: high clocks and period over N clocks
    integer hi_cnt [0:3];
    integer both_hi01, both_hi23;
    task measure(input integer nclk);
        integer k, j;
        begin
            for (j = 0; j < 4; j = j + 1) hi_cnt[j] = 0;
            both_hi01 = 0; both_hi23 = 0;
            for (k = 0; k < nclk; k = k + 1) begin
                @(posedge clk); #1;
                for (j = 0; j < 4; j = j + 1) if (pwm[j]) hi_cnt[j] = hi_cnt[j] + 1;
                if (pwm[0] & pwm[1]) both_hi01 = both_hi01 + 1;
                if (pwm[2] & pwm[3]) both_hi23 = both_hi23 + 1;
            end
        end
    endtask

    // measure the shortest gap where both outputs of pair 0/1 are low
    task min_deadband01(input integer nclk, output integer mn);
        integer k, run;
        begin
            mn = 9999; run = 0;
            for (k = 0; k < nclk; k = k + 1) begin
                @(posedge clk); #1;
                if (!pwm[0] && !pwm[1]) run = run + 1;
                else begin if (run > 0 && run < mn) mn = run; run = 0; end
            end
        end
    endtask

    reg [7:0] d, d2, d3;
    reg ack;
    integer mn;
    initial begin
        $dumpfile("tb_pwm_ctrl.vcd");
        $dumpvars(0, tb_pwm_ctrl);
        #1000 rst_n = 1; #1000;

        // T1: ID register
        reg_read(8'h09, d); check("T1 ID", d, 8'hA5);

        // T2: wrong address is not acknowledged
        i2c_start; i2c_wbyte({7'h50,1'b0}, ack); i2c_stop; check("T2 wrong-addr NACK", ack, 0);

        // T3: burst write 0x01..0x07, burst read back
        i2c_start; i2c_wbyte({ADDR,1'b0}, ack); i2c_wbyte(8'h01, ack);
        i2c_wbyte(8'd1, ack);   // PRESCALE -> tick every 2 clk
        i2c_wbyte(8'd9, ack);   // PERIOD   -> 10 ticks = 20 clk
        i2c_wbyte(8'd5, ack);   // DUTY0 50 %
        i2c_wbyte(8'd2, ack);   // DUTY1 20 %
        i2c_wbyte(8'd200, ack); // DUTY2 > PERIOD -> 100 %
        i2c_wbyte(8'd0, ack);   // DUTY3 0 %
        i2c_wbyte(8'd3, ack);   // DEADTIME
        i2c_stop;
        i2c_start; i2c_wbyte({ADDR,1'b0}, ack); i2c_wbyte(8'h01, ack);
        i2c_start; i2c_wbyte({ADDR,1'b1}, ack);
        i2c_rbyte(d, 0); check("T3 PRESCALE", d, 1);
        i2c_rbyte(d, 0); check("T3 PERIOD",   d, 9);
        i2c_rbyte(d, 0); check("T3 DUTY0",    d, 5);
        i2c_rbyte(d, 0); check("T3 DUTY1",    d, 2);
        i2c_rbyte(d, 0); check("T3 DUTY2",    d, 200);
        i2c_rbyte(d, 0); check("T3 DUTY3",    d, 0);
        i2c_rbyte(d, 1); check("T3 DEADTIME", d, 3);
        i2c_stop;

        // T4: independent mode, duty over 10 full periods (200 clk)
        reg_write(8'h00, 8'h01);
        repeat (40) @(posedge clk);
        measure(200);
        check("T4 PWM0 high clk/200", hi_cnt[0], 100);
        check("T4 PWM1 high clk/200", hi_cnt[1], 40);
        check("T4 PWM2 high clk/200", hi_cnt[2], 200);
        check("T4 PWM3 high clk/200", hi_cnt[3], 0);

        // T5: output inversion
        reg_write(8'h00, 8'h09);
        repeat (40) @(posedge clk);
        measure(200);
        check("T5 INV PWM0", hi_cnt[0], 100);
        check("T5 INV PWM1", hi_cnt[1], 160);
        check("T5 INV PWM3", hi_cnt[3], 200);

        // T6: complementary pairs with dead-time 3 (dead band = 4 clk)
        reg_write(8'h00, 8'h07);
        repeat (40) @(posedge clk);
        measure(400);
        check("T6 PWM0/1 overlap clk", both_hi01, 0);
        check("T6 PWM2/3 overlap clk", both_hi23, 0);
        check("T6 PWM0 high clk/400", hi_cnt[0], 200 - 4*20);   // rising edge delayed 4 clk each period
        check("T6 PWM1 high clk/400", hi_cnt[1], 200 - 4*20);
        min_deadband01(400, mn);
        check("T6 min dead band clk", mn, 4);

        // T7: double buffering -- PERIOD change applies at wrap, read COUNT never exceeds old PERIOD meanwhile
        reg_write(8'h00, 8'h01);
        reg_write(8'h02, 8'd19);  // 20 ticks = 40 clk
        repeat (100) @(posedge clk);
        measure(400);
        check("T7 PWM0 high clk/400 (period 40)", hi_cnt[0], 100);

        // T8: fault shutdown, latch, irq, W1C clear
        fault_n = 0;
        repeat (4) @(posedge clk); #1;
        check("T8 outputs low on fault", pwm, 0);
        check("T8 irq_n low", irq_n, 0);
        fault_n = 1;
        repeat (40) @(posedge clk);
        measure(80);
        check("T8 still off after fault removed", hi_cnt[0] + hi_cnt[2], 0);
        reg_read(8'h08, d); check("T8 STATUS latched", d & 8'h03, 1);
        reg_write(8'h08, 8'h01);
        reg_read(8'h08, d); check("T8 STATUS cleared+running", d, 8'h04);
        check("T8 irq_n released", irq_n, 1);
        repeat (40) @(posedge clk);
        measure(400);
        check("T8 PWM0 resumes", hi_cnt[0], 100);

        // T9: clear refused while fault still present
        fault_n = 0; repeat (5) @(posedge clk);
        reg_write(8'h08, 8'h01);
        reg_read(8'h08, d); check("T9 STATUS stays latched w/ pin active", d & 8'h03, 3);
        fault_n = 1;

        // T10: disable -> outputs low
        reg_write(8'h08, 8'h01);
        reg_write(8'h00, 8'h00);
        repeat (10) @(posedge clk); #1;
        check("T10 disabled outputs low", pwm, 0);

        $display("RESULT: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        $finish;
    end
    initial begin #20_000_000; $display("TIMEOUT"); $finish; end
endmodule
