// i2c_slave.v -- oversampled I2C slave (7-bit address, auto-increment pointer)
// Verilog-2001, synthesizable. System clock must be >= 16x SCL frequency.
// Protocol: [S][ADDR+W][ACK][PTR][ACK][DATA][ACK]...[P]
//           [S][ADDR+W][ACK][PTR][ACK][Sr][ADDR+R][ACK][DATA][M-ACK]...[NACK][P]
module i2c_slave (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [6:0] dev_addr,
    input  wire       scl_in,
    input  wire       sda_in,
    output reg        sda_oe,      // 1 = pull SDA low
    output reg  [7:0] reg_addr,    // register pointer
    output reg        wr_en,       // 1-cycle write strobe
    output reg  [7:0] wr_data,
    input  wire [7:0] rd_data,     // data at reg_addr (combinational)
    output reg        rd_ack       // 1-cycle: byte at reg_addr was read (for read side effects)
);
    // 2-FF synchronisers + one history stage for edge detection
    reg [2:0] scl_s, sda_s;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin scl_s <= 3'b111; sda_s <= 3'b111; end
        else begin scl_s <= {scl_s[1:0], scl_in}; sda_s <= {sda_s[1:0], sda_in}; end

    wire scl      = scl_s[1];
    wire sda      = sda_s[1];
    wire scl_rise =  scl_s[1] & ~scl_s[2];
    wire scl_fall = ~scl_s[1] &  scl_s[2];
    wire start_c  =  scl_s[1] &  scl_s[2] & ~sda_s[1] &  sda_s[2];
    wire stop_c   =  scl_s[1] &  scl_s[2] &  sda_s[1] & ~sda_s[2];

    localparam S_IDLE = 3'd0, S_ADDR = 3'd1, S_ACKA = 3'd2, S_WR = 3'd3,
               S_ACKW = 3'd4, S_RD  = 3'd5, S_RACK = 3'd6;

    reg [2:0] state;
    reg [3:0] bitcnt;
    reg [7:0] shreg;
    reg       rw, first, ackclk, nack, inc_p;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; bitcnt <= 4'd0; shreg <= 8'd0; rw <= 1'b0;
            first <= 1'b0; ackclk <= 1'b0; nack <= 1'b0; sda_oe <= 1'b0; inc_p <= 1'b0;
            reg_addr <= 8'd0; wr_en <= 1'b0; wr_data <= 8'd0; rd_ack <= 1'b0;
        end else begin
            wr_en  <= 1'b0;
            rd_ack <= 1'b0;
            if (start_c) begin
                state <= S_ADDR; bitcnt <= 4'd0; sda_oe <= 1'b0; ackclk <= 1'b0;
            end else if (stop_c) begin
                state <= S_IDLE; sda_oe <= 1'b0;
            end else begin
                case (state)
                S_IDLE: sda_oe <= 1'b0;

                S_ADDR: begin
                    if (scl_rise) begin shreg <= {shreg[6:0], sda}; bitcnt <= bitcnt + 4'd1; end
                    if (scl_fall && bitcnt == 4'd8) begin
                        if (shreg[7:1] == dev_addr) begin
                            rw <= shreg[0]; sda_oe <= 1'b1; ackclk <= 1'b0; state <= S_ACKA;
                        end else state <= S_IDLE;
                    end
                end

                S_ACKA: begin
                    if (scl_rise) ackclk <= 1'b1;
                    if (scl_fall && ackclk) begin
                        bitcnt <= 4'd0;
                        if (rw) begin
                            shreg <= {rd_data[6:0], 1'b0}; sda_oe <= ~rd_data[7]; state <= S_RD;
                        end else begin
                            sda_oe <= 1'b0; first <= 1'b1; state <= S_WR;
                        end
                    end
                end

                S_WR: begin
                    if (scl_rise) begin shreg <= {shreg[6:0], sda}; bitcnt <= bitcnt + 4'd1; end
                    if (scl_fall && bitcnt == 4'd8) begin
                        if (first) begin
                            reg_addr <= shreg; first <= 1'b0;
                        end else begin
                            wr_en <= 1'b1; wr_data <= shreg; inc_p <= 1'b1;
                        end
                        sda_oe <= 1'b1; ackclk <= 1'b0; state <= S_ACKW;
                    end
                end

                S_ACKW: begin
                    if (scl_rise) ackclk <= 1'b1;
                    if (scl_fall && ackclk) begin
                        sda_oe <= 1'b0; bitcnt <= 4'd0; state <= S_WR;
                    end
                    // auto-increment after the write strobe has been consumed
                    if (scl_rise && inc_p) begin reg_addr <= reg_addr + 8'd1; inc_p <= 1'b0; end
                end

                S_RD: begin
                    if (scl_rise) bitcnt <= bitcnt + 4'd1;
                    if (scl_fall) begin
                        if (bitcnt == 4'd8) begin
                            sda_oe <= 1'b0; ackclk <= 1'b0; nack <= 1'b0; rd_ack <= 1'b1; state <= S_RACK;
                        end else begin
                            sda_oe <= ~shreg[7]; shreg <= {shreg[6:0], 1'b0};
                        end
                    end
                end

                S_RACK: begin
                    if (scl_rise) begin
                        ackclk <= 1'b1;
                        if (sda) nack <= 1'b1;
                        else     reg_addr <= reg_addr + 8'd1;
                    end
                    if (scl_fall && ackclk) begin
                        bitcnt <= 4'd0;
                        if (nack) begin sda_oe <= 1'b0; state <= S_IDLE; end
                        else begin
                            shreg <= {rd_data[6:0], 1'b0}; sda_oe <= ~rd_data[7]; state <= S_RD;
                        end
                    end
                end

                default: state <= S_IDLE;
                endcase
            end
        end
    end
endmodule
