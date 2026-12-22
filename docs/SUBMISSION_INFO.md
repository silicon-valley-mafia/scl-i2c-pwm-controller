# eChipHub–SCL MPW Shuttle Program-I — design information

Draft answers for the "additional technical information" form (intended application,
functional objective, post-fabrication testing). Edit before pasting.

| Field | Value |
|---|---|
| Design name | `pwm_ctrl` — I2C Smart 4-channel PWM / H-bridge controller |
| Technology | SCL 0.8 µm CMOS (CP8D), digital standard cells + CP8D I/O pads |
| Die / frame | SCL 3 mm × 3 mm pad frame, 12 signal pads + frame power pads |
| Supply / clock | 5 V core and I/O; 10 MHz system clock (external) |
| Size | ~1044 standard cells, 195 flip-flops (Yosys, CP8D typ lib) |

## 1. Intended application
A small peripheral chip that lets any microcontroller drive motors, LEDs and power
stages over two I2C wires:
- DC-motor speed/direction control through an external H-bridge (complementary
  outputs with programmable dead time prevent shoot-through);
- LED dimming, fan speed control, simple power-converter gate timing;
- teaching and lab use: an indigenous, fully documented PWM peripheral whose
  behaviour can be checked with an Arduino and an oscilloscope.

## 2. Functional objective
- I2C slave (standard/fast mode, 100–400 kHz), address 0x48–0x4B set by pins A0/A1,
  auto-incrementing register pointer.
- Four PWM channels sharing one 8-bit counter: 8-bit prescaler, 8-bit period,
  8-bit duty per channel, double-buffered (glitch-free updates at period wrap).
- Complementary pair modes (PWM0/1, PWM2/3) with dead band of DEADTIME+1 clocks;
  global output invert.
- Hardware fault input `FAULT_N`: forces all outputs LOW within two clocks,
  latches a status bit, raises `IRQ_N`; the latch can only be cleared once the
  fault pin is released.
- Readable ID register (0xA5) and live counter value for test.

## 3. Pin list (12 signals)
CLK, RST_N, SCL, SDA (open-drain, bidirectional pad), A0, A1, FAULT_N, PWM0–PWM3, IRQ_N.

## 4. Pre-silicon verification
- Self-checking RTL testbench (`tb/tb_pwm_ctrl.v`): 53 checks — I2C write/read,
  auto-increment, ID, duty/period accuracy, double buffering, complementary mode,
  dead time, invert, fault response and latch clearing. Result: 53/53 pass (Icarus).
- Synthesis to CP8D cells, place, CTS and routing with OpenROAD; KLayout DRC/LVS
  with the SCL CP8D decks (see `docs/RESULTS.md`).

## 5. Post-fabrication test plan
Equipment: 5 V bench supply, 10 MHz oscillator (or MCU clock output), Arduino
Uno/ESP32 as I2C master, 2-channel oscilloscope or logic analyser.

| Step | Action | Pass criterion |
|---|---|---|
| P1 | Power-up, measure IDD at reset | within expected range, no short |
| P2 | I2C scan | ACK at 0x48 + {A1,A0} |
| P3 | Read ID (reg 0x09) | 0xA5 |
| P4 | Write/read all registers | values read back |
| P5 | Program PERIOD/DUTY, enable | PWM frequency = fclk / ((PRESCALE+1)(PERIOD+1)), duty = DUTY/(PERIOD+1) |
| P6 | Complementary mode + DEADTIME | measured dead band = (DT+1)/fclk on both edges |
| P7 | Pull FAULT_N low | all PWM low ≤ 2 clocks, IRQ_N low, STATUS[0] = 1 |
| P8 | Clear status while fault held / released | refused / cleared |
| P9 | Sweep fclk upward | report max working frequency (silicon timing data for CP8D) |

All tests need only I2C and a scope; no special ATE.
