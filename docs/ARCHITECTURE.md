# Architecture — I2C Smart PWM Controller

How the RTL in `rtl/` is built, block by block. For *what* the chip does (features, register map, pins)
see [`SPEC.md`](SPEC.md); for the pad numbering see [`PINOUT.md`](PINOUT.md).

## 1. Block diagram

```
            +----------------------------- pwm_ctrl_core ------------------------------+
 SCL  ----->| 2-FF sync -> i2c_slave FSM --reg_addr/wr_en/wr_data--> register file      |
 SDA  <---->|      (open-drain: sda_oen)  <------------- rd_data mux ------------      |
 A0,A1 ---->| dev_addr = 0x48 + {A1,A0}                     |                          |
            |                                               v                          |
            |      prescaler (pcnt) -> tick -> 8-bit counter (cnt) -> 4 comparators   |
            |                         shadow PERIOD/DUTY (loaded at wrap)    | raw[3:0] |
            |                                                             v           |
            |                 deadtime_gen x2 (pairs 0/1, 2/3)  /  1-cycle delay      |
            |                                                             | sel[3:0]  |
 FAULT_N -->| 2-FF sync -> fault latch ----------------------> output stage (INV,    |--> PWM0..3
            |                               |                  fault -> all LOW)     |
            |                               +----------------------------------------|--> IRQ_N
 CLK,RST_N->| single clock domain, async active-low reset on every flip-flop          |
            +-------------------------------------------------------------------------+
```

| Module | File | Job |
|---|---|---|
| `pwm_ctrl_core` | `rtl/pwm_ctrl_core.v` | top of the core: registers, timebase, comparators, output stage, fault logic |
| `i2c_slave` | `rtl/i2c_slave.v` | oversampled I2C slave with an auto-incrementing register pointer |
| `deadtime_gen` | `rtl/pwm_ctrl_core.v` | turns one PWM signal into a high/low pair with a dead band |

Pads are **not** inside the core. The chip-level wrapper (pad ring) is assembled from the routed core by
`flow/chip.py`, which drops the core into the SCL standard pad frame and swaps the frame's placeholder
pads for real input/output/bidirectional pads.

## 2. Clocking and reset
- One clock (`clk`, 10 MHz nominal, designed for 1–20 MHz). Every flip-flop is on it.
- `rst_n` is an **asynchronous, active-low** reset on every flip-flop (synthesis maps them to the kit's
  `DFCL11` / `DFPR11` async-reset cells). It comes in through a Schmitt-trigger pad.
- All asynchronous inputs (SCL, SDA, FAULT_N) pass through a 2-flip-flop synchroniser before any logic
  uses them. A0/A1 are static straps and are used directly.

## 3. I2C slave (`i2c_slave`)
The slave does **not** clock on SCL. It samples SCL and SDA with the system clock, so the system clock
must be at least 16× the SCL rate (10 MHz vs 400 kHz = 25×).

- **Edge/condition detect**: a 3-stage shift register per line gives synchronised level + previous level;
  from them come `scl_rise`, `scl_fall`, START (SDA falls while SCL high) and STOP (SDA rises while SCL high).
  START and STOP override every state.
- **FSM states**: `IDLE → ADDR → ACKA → (WR ⇄ ACKW) | (RD ⇄ RACK)`.
  - `ADDR`: shift 8 bits on `scl_rise`; on the 8th `scl_fall` compare the 7-bit address. Match → drive
    ACK, else go back to IDLE (the master sees a NACK).
  - `WR`: the **first** byte after the address is the register pointer; every later byte produces a
    1-cycle `wr_en` strobe with `wr_data`, then the pointer increments (after the strobe is consumed).
  - `RD`: the byte at `reg_addr` is loaded MSB-first into the shift register; SDA is driven only for
    0 bits (open drain). After each master ACK the pointer increments; a NACK ends the read.
- **Open-drain SDA**: the FSM produces `sda_oe` (1 = pull low). The core exports `sda_oen = ~sda_oe`,
  which feeds the bidirectional pad's enable: 0 = drive the pad low, 1 = release it to the pull-up.

## 4. Register file
Nine writable/readable bytes (`CTRL`, `PRESCALE`, `PERIOD`, `DUTY0..3`, `DEADTIME`) plus `STATUS`, `ID`
and `COUNT`. Writes happen on the `wr_en` strobe; reads are a combinational mux on `reg_addr` that the
I2C slave samples when it starts a byte.

`STATUS[0]` (fault latched) is **write-1-to-clear**, and the clear is ignored while the synchronised
fault pin is still active (the set has priority).

## 5. Timebase
```
pcnt : 0 .. PRESCALE   -> tick when pcnt == PRESCALE
cnt  : 0 .. PERIOD     -> advances on tick, wraps to 0 when tick && cnt >= PERIOD
```
- PWM frequency = f_clk / ((PRESCALE+1)(PERIOD+1)).
- **Double buffering**: PERIOD and DUTY0..3 have shadow copies (`per_sh`, `d0_sh..d3_sh`) that load only
  at the wrap. A host can rewrite any value mid-period without producing a runt pulse.
- With `EN = 0` both counters are held at 0 and the shadows track the live registers, so the first
  period after enabling already uses the programmed values.
- Comparator: `raw[n] = EN & (cnt < DUTYn_shadow)`. DUTY > PERIOD gives 100 %, DUTY = 0 gives 0 %.

## 6. Dead-time generator (`deadtime_gen`)
One instance per complementary pair (0/1 and 2/3), fed by the pair's even channel.
- It remembers the previous input (`s_d`) and counts clocks since the last change (`c`, saturating).
- `settled = (s == s_d) && (c >= DEADTIME)`.
- `hi = s & settled`, `lo = ~s & settled`. Both are 0 during the first DEADTIME+1 clocks after **any**
  edge, so the high-side and low-side drives can never be on together.
- It has one clock of latency, so independent channels go through a matching 1-cycle delay (`raw_d`)
  before the output mux. Switching a pair between independent and complementary mode therefore does not
  shift its timing.

## 7. Output stage and fault path
```
sel[n]  = complementary ? (hi/lo of the pair) : raw_d[n]
pwm[n] <= (fault latched || fault active) ? 0 : sel[n] ^ (INV & EN)
```
- The outputs are registered, so the pads see clean, glitch-free edges.
- **Fault**: FAULT_N low → 2-FF synchroniser → `flt_act`. From the pin edge to all outputs low is at most
  3 clocks (2 synchroniser + 1 output register). `flt_act` also sets `flt_latch`, which keeps the outputs
  low after the pin recovers until the host writes 1 to `STATUS[0]`.
- The safe state is LOW regardless of `INV`. `IRQ_N = ~flt_latch`.

## 8. Size and speed (taped-out netlist)
1057 synthesised cells, 195 flip-flops. At 10 MHz the worst setup slack is +62.224 ns (max corner) and
the worst hold slack +0.546 ns (min corner); the critical path and the timing experiments are in
[`TIMING_OPT.md`](TIMING_OPT.md).
