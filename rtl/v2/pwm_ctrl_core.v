// pwm_ctrl_core.v (v2, 2026-12-22) -- I2C-programmable 4-channel 8-bit PWM controller
// with complementary pairs, dead-time insertion and latched fault shutdown.
// Verilog-2001, synthesizable. Pads are instantiated outside this module.
//
// v2 vs v1 (rtl/pwm_ctrl_core.v, the sig5 tape-out netlist): TIMING ONLY, cycle-identical behaviour.
//   v1 critical path (max corner): pcnt==prescale -> cnt>=per_sh -> wrap -> buffer tree to ~48 loads.
//   v2 registers the two compares: tick_r = (pcnt==prescale), ge_r = (cnt>=per_sh) for the CURRENT
//   cycle, computed one cycle early from the next-state values (pcnt_n, prescale_n, cnt_n, per_n).
//   wrap = tick_r & ge_r is then a 2-input AND of two flops.
// v2.1 (2026-12-23): v2 routed (DUMMY_M3) but the new critical path was EN (ctrl[0], ~100 loads) -> load -> cnt_n/per_n
//   -> compare -> ge_r. The timebase now uses private registered copies computed from next-state values:
//   dis_t == ~en, load_a == load (drives the 32 duty shadow enables), nload_b == ~load (drives cnt_n/per_n,
//   i.e. the compare path). Opposite polarity keeps yosys from merging the two copies. Cycle-identical.
// v2.2 (2026-12-23): v2.1 critical path became cnt -> (cnt < d0_sh) -> deadtime_gen s!=s_d -> c[7:0] reset.
//   raw[3:0] is now a register computed from next-state values (en_n, cnt_n, dX_n), so deadtime_gen sees a flop.
//
// Register map (8-bit pointer, auto-increment):
//   0x00 CTRL      [0] EN  [1] COMP01  [2] COMP23  [3] INV (invert all outputs)
//   0x01 PRESCALE  counter tick every PRESCALE+1 clocks
//   0x02 PERIOD    counter counts 0..PERIOD  (PWM freq = fclk/((PRESCALE+1)(PERIOD+1)))
//   0x03 DUTY0     high while counter < DUTY (DUTY > PERIOD => 100 %)
//   0x04 DUTY1
//   0x05 DUTY2
//   0x06 DUTY3
//   0x07 DEADTIME  dead band = DEADTIME+1 clocks on every edge of a complementary pair
//   0x08 STATUS    [0] FAULT_LATCHED (write 1 to clear)  [1] FAULT_PIN  [2] RUNNING   (RO/W1C)
//   0x09 ID        0xA5 (RO)
//   0x0A COUNT     live counter value (RO)
// PERIOD/DUTY are double-buffered: new values take effect at the next counter wrap.
module pwm_ctrl_core (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [1:0] addr_sel,   // I2C address = 0x48 + addr_sel
    input  wire       scl_in,
    input  wire       sda_in,
    output wire       sda_oen,    // SDA pad enable, ACTIVE LOW: 0 = drive pad low, 1 = release (feeds BPT101 IO and CORE)
    input  wire       fault_n,    // active-low external fault
    output reg  [3:0] pwm,
    output wire       irq_n       // low while fault latched
);
    // ------------------------------------------------------------ I2C
    wire       sda_oe;            // 1 = pull SDA low
    assign sda_oen = ~sda_oe;     // BPT101: IO=1 tri-states, PAD=CORE when IO=0, so CORE=IO=~sda_oe drives 0
    wire [7:0] ra, wd;
    wire       we, rack;
    reg  [7:0] rd;
    i2c_slave u_i2c (
        .clk(clk), .rst_n(rst_n), .dev_addr({5'b10010, addr_sel}),
        .scl_in(scl_in), .sda_in(sda_in), .sda_oe(sda_oe),
        .reg_addr(ra), .wr_en(we), .wr_data(wd), .rd_data(rd), .rd_ack(rack));

    // ------------------------------------------------------------ registers
    reg [3:0] ctrl;
    reg [7:0] prescale, period, deadtime;
    reg [7:0] duty0, duty1, duty2, duty3;
    reg       flt_latch;
    reg [7:0] cnt;

    // fault synchroniser
    reg [1:0] flt_s;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) flt_s <= 2'b00; else flt_s <= {flt_s[0], ~fault_n};
    wire flt_act = flt_s[1];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctrl <= 4'd0; prescale <= 8'd0; period <= 8'hFF; deadtime <= 8'd0;
            duty0 <= 8'd0; duty1 <= 8'd0; duty2 <= 8'd0; duty3 <= 8'd0;
            flt_latch <= 1'b0;
        end else begin
            if (we) case (ra)
                8'h00: ctrl     <= wd[3:0];
                8'h01: prescale <= wd;
                8'h02: period   <= wd;
                8'h03: duty0    <= wd;
                8'h04: duty1    <= wd;
                8'h05: duty2    <= wd;
                8'h06: duty3    <= wd;
                8'h07: deadtime <= wd;
                default: ;
            endcase
            if (flt_act)                               flt_latch <= 1'b1;
            else if (we && ra == 8'h08 && wd[0])       flt_latch <= 1'b0;
        end
    end

    wire en = ctrl[0];
    always @(*) begin
        case (ra)
            8'h00: rd = {4'd0, ctrl};
            8'h01: rd = prescale;
            8'h02: rd = period;
            8'h03: rd = duty0;
            8'h04: rd = duty1;
            8'h05: rd = duty2;
            8'h06: rd = duty3;
            8'h07: rd = deadtime;
            8'h08: rd = {5'd0, en & ~flt_latch, flt_act, flt_latch};
            8'h09: rd = 8'hA5;
            8'h0A: rd = cnt;
            default: rd = 8'h00;
        endcase
    end

    // ------------------------------------------------------------ timebase
    reg [7:0] pcnt;
    reg [7:0] per_sh, d0_sh, d1_sh, d2_sh, d3_sh;
    reg       tick_r;              // == (pcnt == prescale) this cycle
    reg       ge_r;                // == (cnt  >= per_sh)  this cycle
    reg       dis_t;               // == ~en this cycle (timebase-private copy)
    reg       load_a;              // == load this cycle (shadow duty enables)
    reg       nload_b;             // == ~load this cycle (compare path)
    wire tick = tick_r;
    wire wrap = tick & ge_r;
    wire load = load_a;            // == ~en | wrap  (checked in lockstep)

    // next-state values (exactly what the registers below take on the next edge)
    wire       en_n       = (we && ra == 8'h00) ? wd[0] : ctrl[0];
    wire [7:0] prescale_n = (we && ra == 8'h01) ? wd : prescale;
    wire [7:0] pcnt_n = (dis_t | tick) ? 8'd0 : pcnt + 8'd1;
    wire [7:0] cnt_n  = nload_b ? (tick ? cnt + 8'd1 : cnt) : 8'd0;
    wire [7:0] per_n  = nload_b ? per_sh : period;
    // v2.3: compare against both candidates in parallel, the register-write decode only picks the result
    wire       wr_pre   = we && ra == 8'h01;
    wire       tick_wr  = (pcnt_n == wd);
    wire       tick_kp  = (pcnt_n == prescale);
    wire       tick_n = wr_pre ? tick_wr : tick_kp;   // == (pcnt_n == prescale_n)
    wire       ge_n   = (cnt_n >= per_n);
    wire       load_n = ~en_n | (tick_n & ge_n);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pcnt <= 8'd0; cnt <= 8'd0;
            per_sh <= 8'hFF; d0_sh <= 8'd0; d1_sh <= 8'd0; d2_sh <= 8'd0; d3_sh <= 8'd0;
            tick_r <= 1'b1;        // pcnt 0 == prescale 0
            ge_r   <= 1'b0;        // cnt 0 >= per_sh 0xFF is false
            dis_t  <= 1'b1;        // en = 0 after reset
            load_a <= 1'b1;        // load = ~en = 1
            nload_b <= 1'b0;
        end else begin
            pcnt <= pcnt_n; cnt <= cnt_n;
            per_sh <= per_n;
            if (load_a) begin
                d0_sh <= duty0; d1_sh <= duty1; d2_sh <= duty2; d3_sh <= duty3;
            end
            tick_r  <= tick_n;
            ge_r    <= ge_n;
            dis_t   <= ~en_n;
            load_a  <= load_n;
            nload_b <= ~load_n;
        end
    end

    // raw[i] == en & (cnt < dX_sh) this cycle, registered from the next-state values
    wire [7:0] d0_n = load_a ? duty0 : d0_sh;
    wire [7:0] d1_n = load_a ? duty1 : d1_sh;
    wire [7:0] d2_n = load_a ? duty2 : d2_sh;
    wire [7:0] d3_n = load_a ? duty3 : d3_sh;
    reg  [3:0] raw;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) raw <= 4'd0;   // en = 0 after reset
        else raw <= {en_n & (cnt_n < d3_n), en_n & (cnt_n < d2_n), en_n & (cnt_n < d1_n), en_n & (cnt_n < d0_n)};

    // ------------------------------------------------------------ dead-time
    wire h01, l01, h23, l23;
    deadtime_gen u_dt01 (.clk(clk), .rst_n(rst_n), .s(raw[0]), .dt(deadtime), .hi(h01), .lo(l01));
    deadtime_gen u_dt23 (.clk(clk), .rst_n(rst_n), .s(raw[2]), .dt(deadtime), .hi(h23), .lo(l23));

    reg [3:0] raw_d;   // match the 1-cycle latency of deadtime_gen for independent channels
    always @(posedge clk or negedge rst_n)
        if (!rst_n) raw_d <= 4'd0; else raw_d <= raw;

    wire [3:0] sel;
    assign sel[0] = ctrl[1] ? h01 : raw_d[0];
    assign sel[1] = ctrl[1] ? (en & l01) : raw_d[1];
    assign sel[2] = ctrl[2] ? h23 : raw_d[2];
    assign sel[3] = ctrl[2] ? (en & l23) : raw_d[3];

    // ------------------------------------------------------------ output stage
    // Fault safe state: all outputs LOW regardless of INV.
    always @(posedge clk or negedge rst_n)
        if (!rst_n) pwm <= 4'd0;
        else if (flt_latch || flt_act) pwm <= 4'd0;
        else pwm <= sel ^ {4{ctrl[3] & en}};

    assign irq_n = ~flt_latch;
endmodule

// Complementary pair with dead band of (dt+1) clocks on every transition.
module deadtime_gen (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       s,
    input  wire [7:0] dt,
    output reg        hi,
    output reg        lo
);
    reg       s_d;
    reg [7:0] c;
    wire      settled = (s == s_d) && (c >= dt);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin s_d <= 1'b0; c <= 8'hFF; hi <= 1'b0; lo <= 1'b0; end
        else begin
            s_d <= s;
            if (s != s_d)      c <= 8'd0;
            else if (c != 8'hFF) c <= c + 8'd1;
            hi <= s  & settled;
            lo <= ~s & settled;
        end
    end
endmodule
