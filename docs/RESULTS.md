# Results and status (2026-12-22, run p2)

Flow: Yosys 0.30 + OpenROAD + KLayout (OpenLane v1.0.2 container), run from this public repo's
Actions; kit cloned at runtime from the private SCL_0.8-um-PDK repo; outputs kept private.

## Core block `pwm_ctrl_core` — SIGNOFF CLEAN
| Check | Result |
|---|---|
| RTL simulation | 53/53 self-checks pass (Icarus) |
| Synthesis | 1044 cells (195 async-reset FFs: DFCL11 156, DFPR11 39) |
| Block size | 2380 × 2380 µm die, core 80–2300 µm, 43 rows, 51 % utilisation |
| Detailed routing (metal1/metal2) | **0 violations**, 433 239 µm wire |
| Setup timing @ 10 MHz (100 ns) | worst slack **+64.67 ns**, TNS 0 |
| Hold timing | worst slack **+1.86 ns** |
| KLayout DRC (SCL cp8d_drc.drc) | **0 violations** |
| KLayout LVS (SCL lvs_os_scl_cp8d.lvs) | **"Congratulations! Netlists match."** |

Timing is indicative only: the SCL RC extraction data are known to be defective.

## Flow fixes found on the way
- OpenLane image presets PDK_ROOT=/build/pdk → env.sh derives PDK_ROOT from SCL_KIT.
- Placement density must exceed the utilisation of the kept rows (0.45 rejected).
- 2-metal routing needed the full 3 mm-frame opening (2300 µm die: 1370+ violations; 2380 µm: 0).
- `report_design_area` does not accept `>`; use sta::redirect_file_begin/end.
- The generated CDL `.include`s the cell CDL relatively; that CDL ends with 5 parameterised
  resistor subckts (W='W' L='L') KLayout cannot parse — a stripped temp copy is used for LVS.

## Remaining
Pad-frame integration in the SCL 3 mm frame (12 signal pads), chip-level DRC/LVS, submission.
