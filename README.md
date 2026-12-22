# scl-i2c-pwm-controller

An I2C-controlled, multi-channel PWM / LED-motor controller ASIC, designed for India's **SCL CP8D 0.8 µm** process and targeted at the **eChipHub–SCL MPW Shuttle Program-I** (design submission deadline 30 Dec 2026).

## Problem
Lighting, fans and small motors need stable PWM signals. Generating them in microcontroller software costs CPU time and jitters when the MCU is busy. This chip produces the PWM in hardware: the host only writes duty-cycle and frequency registers over a 2-wire I2C bus.

## Planned features (draft, to be fixed in `docs/SPEC.md`)
- I2C slave interface with a register map
- Multiple PWM channels with independent 8-bit duty cycle and a shared programmable frequency
- Dead-time insertion for H-bridge motor drive
- Fault input that forces all outputs off

## Post-fabrication test
An Arduino or ESP32 writes the registers; a scope or logic analyser checks frequency, duty cycle and dead-time. Live demo on LEDs and a small motor.

## Layout
| Folder | Contents |
|---|---|
| `docs/` | Spec, register map, test plan |
| `rtl/` | Verilog RTL |
| `tb/` | Testbenches |
| `model/` | Python reference model |
| `results/` | Simulation results, flow reports (no PDK files) |

Physical design and PDK-derived files live in a separate private repository. No SCL PDK `.lib`, `.lef`, tech or DRC/LVS deck files are committed here.
