# Pinout — 3 mm × 3 mm die, 28-pin DIP (CoB)

Die pads follow SCL's standard 3 mm frame (pads at 350 µm pitch, 28 pads). The package pin numbers
come from SCL's bonding diagram "Bonding Diagram & Device Drawing For 28 Pads die designs – 0.8 &
1.2 microns open source PDK" (portal zip, 27-11-2026). Bonding is one-to-one; the SCL logo marks the
bottom-left corner, next to die pad 1.

Pad cells are SCL CP8D library cells. Only the frame's signal pads are swapped (the frame guide allows
this); the power pads stay where and what they are.

| DIP pin | Die pad | Frame label | Pad cell | Signal | Dir |
|---|---|---|---|---|---|
| 12 | 1 | PAD1 | IPSH00 | CLK | in |
| 13 | 2 | PAD2 | IPSH00 | RST_N | in |
| 14 | 3 | PAD3 | IPSH00 | SCL | in |
| 15 | 4 | PAD4 | BPT101 | SDA (open-drain) | bidir |
| 16 | 5 | PAD5 | IPSH00 | A0 | in |
| 17 | 6 | PAD6 | IPSH00 | A1 | in |
| 18 | 7 | PAD7 | ASPAD00 | NC | – |
| 19 | 8 | PAD8 | SPAD00 | NC (tie to GND) | – |
| 20 | 9 | PAD9 | ASPAD00 | NC | – |
| 21 | 10 | – | PVSS01 | GND | power |
| 22 | 11 | PAD10 | SPAD00 | NC (tie to GND) | – |
| 23 | 12 | – | PVDD01 | VDD 5 V | power |
| 24 | 13 | PAD11 | ASPAD00 | NC | – |
| 25 | 14 | PAD12 | SPAD00 | NC (tie to GND) | – |
| 26 | 15 | PAD13 | ASPAD00 | NC | – |
| 27 | 16 | PAD14 | IPSH00 | FAULT_N | in |
| 28 | 17 | PAD15 | OTPD02 | IRQ_N | out |
| 1 | 18 | PAD16 | OTPD02 | PWM3 | out |
| 2 | 19 | PAD17 | OTPD02 | PWM2 | out |
| 3 | 20 | PAD18 | OTPD02 | PWM1 | out |
| 4 | 21 | PAD19 | OTPD02 | PWM0 | out |
| 5 | 22 | PAD20 | SPAD00 | NC (tie to GND) | – |
| 6 | 23 | PAD21 | ASPAD00 | NC | – |
| 7 | 24 | – | PVSS01 | GND | power |
| 8 | 25 | PAD22 | SPAD00 | NC (tie to GND) | – |
| 9 | 26 | – | PVDD01 | VDD 5 V | power |
| 10 | 27 | PAD23 | ASPAD00 | NC | – |
| 11 | 28 | PAD24 | SPAD00 | NC (tie to GND) | – |

Notes for the test board:
- Connect both VDD pins (9, 23) and both GND pins (7, 21).
- The unused SPAD00 pads are plain CMOS input buffers with nothing behind them. Tie their pins to GND
  so the buffers do not float. The ASPAD00 pads are a bond pad plus ESD only.
- SDA needs an external pull-up (the pad only pulls low). SCL is input-only (the chip never stretches the clock).
- Outputs: OTPD02, non-inverting, 4 mA.

Pad drive types are quoted from `cp8d_pads_typ.lib`: BPT101 PAD = CORE, tri-stated when IO = 1;
the core drives IO = CORE = `sda_oen`, so the pad pulls low when `sda_oen` = 0 and releases otherwise.
