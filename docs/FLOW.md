# Implementation flow — RTL to tape-out GDS

Everything runs from `flow/run_flow.sh` inside the OpenLane v1.0.2 container (Yosys + OpenROAD + KLayout).
The same script runs locally (`flow/run_local.sh`) and on GitHub Actions (`.github/workflows/flow.yml`).
The SCL PDK is never in this repo; point `SCL_KIT` at your own copy.

## 1. Running it
```bash
# local (docker or podman); results in runs/<tag>/
SCL_KIT=/path/to/folder/holding/SCL_CP8D_PDK_v1 \
  bash flow/run_local.sh <tag> "synth fp pdn place cts route sta gds drc lvs frame chip chipdrc chiplvs shots tapeout"
```
On Actions: *Run workflow* with `stages`, `tag` and optional `extra_env` (e.g. `SILICON_NO=OSxxxx SN_GDS=...`).
The Actions job needs a `KIT_PAT` secret that can read the kit; results are pushed to the maintainer's private
repo because they contain SCL cell layouts.

## 2. Stages
| Stage | Tool / script | What it does | Main outputs |
|---|---|---|---|
| `sim` | Icarus (host) | RTL testbench, must print `ALL TESTS PASSED` | `logs/sim.log` |
| `synth` | Yosys `flow/yosys.tcl` | synthesis to SCL CP8D standard cells | `results/synthesis/*.v`, `reports/synth_stat.txt` |
| `fp` | OpenROAD `flow/floorplan.tcl` | die/core area, rows, I/O pin placement (`flow/pins.tcl`, under the frame pads) | `results/floorplan/*.def` |
| `pdn` | `flow/pdn.tcl` | VDD/GROUND rings + straps on metal1/metal2 | `*_pdn.def` |
| `place` | `flow/place.tcl` | global + detailed placement, resizer repair (slew/cap/fanout) | `results/placement/` |
| `cts` | `flow/cts.tcl` | clock tree + post-CTS repair | `results/cts/` |
| `route` | `flow/route.tcl` | global + detailed routing on metal1/metal2 only | `results/routing/*_rt.def`, `*_rt.v` |
| `sta` | `flow/sta.tcl` | setup/hold at the typical corner, area | `reports/sta_*.rpt` |
| `gds` | KLayout + SCL `def2gds.py` | routed DEF → core GDS; Verilog → CDL netlist | `results/gds/` |
| `drc` / `lvs` | SCL KLayout decks | core DRC and LVS | `reports/klayout_drc*.txt`, `logs/lvs.log` |
| `frame` | `flow/frame_dump.py` | dumps the pad frame's pad instances (positions, cells) | `reports/frame_dump.txt` |
| `chip` | `flow/chip.py` | core into the SCL pad frame, pad swaps, metal2 signal straps, power hookup | `results/chip/*.gds`, `*.cdl` |
| `chipdrc` / `chiplvs` | SCL decks | full-chip DRC and LVS | `reports/chip_drc*`, `logs/chip_lvs.log` |
| `shots` | `flow/shots.py` | PNG pictures of every stage | `images/01..12_*.png` |
| `tapeout` | `flow/tapeout.py` | top cell → silicon number, inserts SCL's silicon-number block, bbox/grid checks, final DRC + LVS + MD5 + design-files zip | `tapeout/` |

Extra checks (add to `stages`): `equiv` (RTL vs routed netlist, Yosys), `stacorners` (min/typ/max STA +
SDF), `stawire` (STA with wire RC), `power` (power + IR drop), `antenna` (ratio estimate), `maxwidth`
(metal max-width rule that the SCL deck does not check), `gdscmp` (compare against a submitted GDS).
On Actions, `gls` (gate-level simulation, zero/typ/min/max SDF) and `drc030` (DRC with KLayout 0.30.x)
run on the host after the container stage.

## 3. Options (environment variables, see `flow/env.sh`)
| Variable | Default | Meaning |
|---|---|---|
| `SCL_KIT` | `/kit` | folder that contains `SCL_CP8D_PDK_v1/` |
| `PL_TARGET_DENSITY` | see env.sh | placement density; must be above the placed utilisation |
| `DIE_AREA` / `CORE_AREA` | fits the 3 mm frame opening | core block size in µm |
| `WIRE_RC` | `off` | use wire RC in STA (kit RC data are approximate) |
| `DUMMY_M3` | `0` | work-around for an OpenROAD 2-metal router crash (unused placeholder layer, never drawn) |
| `SILICON_NO`, `SN_GDS`, `SN_XY` | — | silicon number, its block GDS, optional block position (tape-out stage) |
| `LVS_BLANK` | `IPSH00` | pad cells compared as black boxes in chip LVS (kit IPSH00 layout/CDL mismatch) |

## 4. Chip assembly (what `chip.py` does)
1. Loads the SCL standard 3 mm frame (28 pad slots) and the routed core GDS at a fixed offset inside the
   frame opening.
2. Replaces the frame's placeholder pads in the used slots with the right pad cell per signal: Schmitt
   input (`IPSH00`), bidirectional open-drain (`BPT101`, SDA) and output (`OTPD02`).
3. Draws a straight metal2 strap from each pad's core-side pin down/up to the core pin placed below it
   (pins were placed in `fp` at the pad x positions, so straps are vertical).
4. Power: VDD metal1 sheets connect the frame VDD ring to the core ring top and bottom; GROUND goes from
   the `PVSS01` pad tab through metal1 and a via to the core ring on the left and right.
5. Writes the chip CDL (core netlist + pad instances) for LVS.

## 5. Tape-out stage (eChipHub procedure)
`tapeout.py` renames the top cell to the silicon number, inserts SCL's block **unchanged** (translation only)
at `SN_XY` or the first free spot it finds, checks the bounding box is exactly (0,0)–(3000,3000) µm and that
every shape the flow created is on the 0.005 µm grid, then re-runs SCL DRC and LVS on that final GDS and
writes the MD5 file and the design-files zip. The upload list is in [`TAPEOUT.md`](TAPEOUT.md).

## 6. Reading a run
- `runs/<tag>/console.log` — stage banners and summaries; `FLOW DONE` or `FLOW FAILED at <stage>` at the end.
- `runs/<tag>/logs/<stage>.log` — the full tool output of each stage.
- `runs/<tag>/exit_code` — 0 when every requested stage passed.
- Each change to the flow and what it did is recorded in [`TUNING_LOG.md`](TUNING_LOG.md).
