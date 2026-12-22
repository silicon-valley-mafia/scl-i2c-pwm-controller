# SPEC — SCL I2C Smart PWM Controller (CP8D 0.8 µm)

## 1. Purpose
A small digital ASIC that lets any microcontroller drive LEDs, DC motors and H-bridges over a 2-wire I2C bus.
The chip generates four 8-bit PWM outputs on its own, inserts dead time between complementary outputs so an
H-bridge never shoots through, and shuts every output down in hardware when an external fault pin goes low.
This moves timing-critical and safety-critical work out of firmware. It targets the eChipHub–SCL MPW
Shuttle Program-I, CP8D (0.8 µm) node.

Application examples: LED dimming / RGB lighting, small DC fan and motor speed control, half/full H-bridge
gate driving (with an external gate driver), servo-style test signals in teaching labs.

## 2. Features
| Feature | Value |
|---|---|
| Host interface | I2C slave, 7-bit address 0x48–0x4B (2 address pins), up to 400 kHz |
| PWM channels | 4, 8-bit duty, shared timebase |
| PWM frequency | f_clk / ((PRESCALE+1)(PERIOD+1)); e.g. 10 MHz clk, PRESCALE 0, PERIOD 255 → 39.06 kHz |
| Duty update | double-buffered, takes effect at the next period wrap (glitch-free) |
| Complementary mode | pairs 0/1 and 2/3, independently selectable |
| Dead time | (DEADTIME+1) clock cycles on every transition, 0–255 programmable |
| Output inversion | global INV bit |
| Fault input | active-low FAULT_N, 2-FF synchronised, forces all outputs LOW within 3 clocks, latched |
| Fault recovery | write 1 to STATUS[0]; refused while FAULT_N is still low |
| Interrupt | IRQ_N low while a fault is latched |
| ID register | 0xA5 (post-fab bring-up check) |

## 3. Pin list (12 signal pins — fits the 12-I/O die option)
| Pin | Dir | Description | Pad cell (cp8d_pads_typ.lib) |
|---|---|---|---|
| CLK | in | system clock, 1–20 MHz | IPAD00 |
| RST_N | in | async active-low reset | IPSH00 (Schmitt) |
| SCL | in | I2C clock | IPSH00 (Schmitt) |
| SDA | bidir | I2C data, open-drain (pad drives 0 or tri-states) | BPT101: IO = CORE = sda_oen (active-low enable), CORE1 = sda_in |
| A0, A1 | in | I2C address select | IPAD00 |
| FAULT_N | in | external fault, active low | IPSH00 |
| PWM0–PWM3 | out | PWM outputs | OTPD02 (4 mA) |
| IRQ_N | out | fault latched indicator | OTPD01 |

## 4. Register map
| Addr | Name | Access | Reset | Description |
|---|---|---|---|---|
| 0x00 | CTRL | RW | 0x00 | [0] EN, [1] COMP01, [2] COMP23, [3] INV |
| 0x01 | PRESCALE | RW | 0x00 | tick every PRESCALE+1 clocks |
| 0x02 | PERIOD | RW | 0xFF | counter runs 0..PERIOD |
| 0x03–0x06 | DUTY0–3 | RW | 0x00 | output high while counter < DUTY; DUTY > PERIOD = 100 % |
| 0x07 | DEADTIME | RW | 0x00 | dead band = DEADTIME+1 clocks |
| 0x08 | STATUS | R/W1C | 0x00 | [0] FAULT_LATCHED (W1C), [1] FAULT_PIN, [2] RUNNING |
| 0x09 | ID | RO | 0xA5 | |
| 0x0A | COUNT | RO | — | live counter |

I2C transactions use a register pointer with auto-increment for burst access:
- write: `S, 0x49+W, ptr, d0, d1, …, P`
- read: `S, 0x49+W, ptr, Sr, 0x49+R, d0 (ACK), d1 …, (NACK), P`

## 5. Behaviour
- **Independent mode:** PWMn = (COUNT < DUTYn) when EN = 1.
- **Complementary mode (COMP01):** PWM0 follows channel 0 with its rising edge delayed by DEADTIME+1 clocks;
  PWM1 is the inverse of channel 0, also with its rising edge delayed. PWM0 and PWM1 are never high together.
  DUTY1 is ignored. Same for COMP23 with DUTY2.
- **Fault:** FAULT_N low → all PWM low (safe state is LOW regardless of INV), STATUS[0] set, IRQ_N low.
  Outputs stay low after FAULT_N returns high, until the host clears STATUS[0].
- **Disable:** EN = 0 stops and resets the counter and drives all outputs low (complementary low side included).

## 6. Verification plan (RTL, Icarus)
| Test | Checks |
|---|---|
| T1 | ID register reads 0xA5 |
| T2 | wrong device address is NACKed |
| T3 | burst write 0x01–0x07 then burst read back |
| T4 | duty 50 % / 20 % / 100 % / 0 % measured over 10 periods |
| T5 | output inversion |
| T6 | complementary pairs: zero overlap, dead band exactly DEADTIME+1 clocks |
| T7 | PERIOD change through the double buffer |
| T8 | fault shutdown, latch, IRQ_N, W1C clear, resume |
| T9 | clear refused while fault pin active |
| T10 | disable → outputs low |

## 7. Post-fabrication test plan
Equipment: Arduino Uno (or any 5 V MCU) as I2C master, a function generator or crystal oscillator for CLK,
an oscilloscope or logic analyser, 4.7 kΩ pull-ups on SDA/SCL, a 5 V supply.
1. Power-up, release RST_N, read ID (0xA5) → I2C and core alive.
2. Write/read all registers → register file and SDA pad.
3. Program PERIOD/DUTY, measure frequency and duty on the scope → timebase and comparators.
4. Enable COMP01 with DEADTIME = 9, measure the dead band (10 clocks) and confirm no overlap.
5. Pull FAULT_N low → all outputs low, IRQ_N low; release, clear STATUS → outputs resume.
6. Sweep CLK frequency upward to find the maximum working frequency (silicon speed characterisation).
7. Optional demo: drive an LED through a resistor and a small DC motor through an H-bridge module.

## 8. Implementation target
SCL CP8D 0.8 µm, 5 V, OpenLane 1 + SCL KLayout DRC/LVS decks, smallest die option that fits 12 signal pins.
Target clock 10 MHz (100 ns), which leaves wide margin against the PDK's approximate timing data.
