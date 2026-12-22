// pwm_ctrl_core.v -- I2C-programmable 4-channel 8-bit PWM controller
// with complementary pairs, dead-time insertion and latched fault shutdown.
// Verilog-2001, synthesizable. Pads are instantiated outside this module.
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
    wire tick = (pcnt == prescale);
    wire wrap = tick && (cnt >= per_sh);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pcnt <= 8'd0; cnt <= 8'd0;
            per_sh <= 8'hFF; d0_sh <= 8'd0; d1_sh <= 8'd0; d2_sh <= 8'd0; d3_sh <= 8'd0;
        end else if (!en) begin
            pcnt <= 8'd0; cnt <= 8'd0;
            per_sh <= period; d0_sh <= duty0; d1_sh <= duty1; d2_sh <= duty2; d3_sh <= duty3;
        end else begin
            pcnt <= tick ? 8'd0 : pcnt + 8'd1;
            if (wrap) begin
                cnt <= 8'd0;
                per_sh <= period; d0_sh <= duty0; d1_sh <= duty1; d2_sh <= duty2; d3_sh <= duty3;
            end else if (tick)
                cnt <= cnt + 8'd1;
        end
    end

    wire [3:0] raw;
    assign raw[0] = en & (cnt < d0_sh);
    assign raw[1] = en & (cnt < d1_sh);
    assign raw[2] = en & (cnt < d2_sh);
    assign raw[3] = en & (cnt < d3_sh);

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
