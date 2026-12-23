# scl-i2c-pwm-controller

I2C-controlled 4-channel PWM / H-bridge controller with dead-time and fault input, taken RTL to GDSII on the
**SCL CP8D 0.8 µm** open PDK for the eChipHub–SCL MPW Shuttle Program-I (silicon number OS0012, 3 mm × 3 mm,
28-pad frame). Fully open-source flow: Yosys + OpenROAD (OpenLane v1.0.2 image) + KLayout + Icarus Verilog.

Everything needed to reproduce the results is here **except the PDK**, which is licensed by SCL and is never
committed to this repo. Get it from eChipHub (`SCL_CP8D_PDK_v1`).

## Documentation
| Doc | Read it for |
|---|---|
| [`docs/SPEC.md`](docs/SPEC.md) | features, register map, I2C protocol, pins, test plans |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | how the RTL works: I2C FSM, timebase, dead-time, fault path |
| [`docs/PINOUT.md`](docs/PINOUT.md) | pad numbers and pad cells |
| [`docs/FLOW.md`](docs/FLOW.md) | every flow stage, options, chip assembly, reading a run |
| [`docs/VERIFICATION.md`](docs/VERIFICATION.md) | testbench, gate-level sim, STA, DRC/LVS, waivers |
| [`docs/RESULTS.md`](docs/RESULTS.md) / [`docs/TAPEOUT.md`](docs/TAPEOUT.md) | signoff numbers, upload set |
| [`docs/TIMING_OPT.md`](docs/TIMING_OPT.md) | timing study |
| [`docs/TUNING_LOG.md`](docs/TUNING_LOG.md) | every change and its effect |

## Repository
| Path | Contents |
|---|---|
| `rtl/` | `i2c_slave.v`, `pwm_ctrl_core.v` (taped-out version). `rtl/v2/` = timing experiments (not taped out) |
| `tb/` | `tb_pwm_ctrl.v`, self-checking testbench (53 checks) |
| `flow/` | full flow: `run_flow.sh` (stages), `env.sh` (paths, die, options), OpenROAD/Yosys/KLayout scripts, SDC |
| `cadence/scripts/` | optional side checks with Xcelium / Genus (not part of the tape-out flow) |
| `docs/` | spec, pinout, results, tape-out notes, timing study |
| `.github/workflows/flow.yml` | the same flow on GitHub Actions (needs the maintainer's private kit secret) |

## Reproduce
Needs: Linux with docker or podman, ~8 GB RAM, Icarus Verilog for RTL simulation.
```bash
git clone https://github.com/silicon-valley-mafia/scl-i2c-pwm-controller.git
cd scl-i2c-pwm-controller
# RTL simulation (expect "ALL TESTS PASSED")
iverilog -g2005 -o /tmp/tb tb/tb_pwm_ctrl.v rtl/i2c_slave.v rtl/pwm_ctrl_core.v && vvp /tmp/tb
# RTL -> routed core -> chip in the SCL 3 mm pad frame, with DRC + LVS (SCL KLayout decks from the kit)
SCL_KIT=/path/to/folder/holding/SCL_CP8D_PDK_v1 \
  bash flow/run_local.sh r1 "synth fp pdn place cts route sta gds drc lvs frame chip chipdrc chiplvs"
```
Results land in `runs/r1/` (`console.log`, `logs/`, `reports/`, `results/`). The `tapeout` stage also needs the
silicon-number block GDS that SCL issues per project: `EXTRA_ENV="SILICON_NO=OSxxxx SN_GDS=path/OSxxxx.gds"`.

Extra check stages: `equiv stacorners stawire power antenna maxwidth gdscmp` (see `flow/run_flow.sh`).
Options are environment variables documented in `flow/env.sh` (e.g. `WIRE_RC=on`, `DUMMY_M3=1`).

## Results (taped-out version)
DRC 0, LVS match (core, chip, final GDS); STA met at min/typ/max at 10 MHz (setup +62.2 ns, max corner);
gate-level sim 53/53 at zero/typ/min/max delay. Details: `docs/RESULTS.md`, `docs/TAPEOUT.md`, `docs/TIMING_OPT.md`.

## Not in this repo
SCL PDK files (liberty, LEF, cell GDS, DRC/LVS decks), the SCL-issued silicon-number block, and the final GDS
(it contains SCL cell layouts). Those stay with the licensee.

## Tuning log
Every flow/RTL change — what was tuned, why, and what it did to DRC, timing, slew, cells and power — is in
[`docs/TUNING_LOG.md`](docs/TUNING_LOG.md). Every new change adds a row there.
