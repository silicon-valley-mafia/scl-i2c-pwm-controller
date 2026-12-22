# Results and status (2026-12-22, run c6)

Flow: Yosys 0.30 + OpenROAD + KLayout (OpenLane v1.0.2 container), run from this public repo's
Actions; kit cloned at runtime from the private SCL_0.8-um-PDK repo; outputs kept private.
RTL simulation runs on the runner host (Icarus is not in the OpenLane image).

## Core block `pwm_ctrl_core` — SIGNOFF CLEAN
| Check | Result |
|---|---|
| RTL simulation | 53 checks, 0 errors (Icarus 12.0) |
| Synthesis | 1057 cells (195 async-reset FFs: DFCL11 156, DFPR11 39) |
| Block size | 2380 × 2380 µm, core area 110 80 2270 2300 µm, 43 rows |
| Pins | placed under the frame pad pins (7 bottom, 6 top), metal2 |
| Detailed routing (metal1/metal2) | **0 violations** |
| Setup timing @ 10 MHz (100 ns) | worst slack **+64.83 ns**, TNS 0 |
| Hold timing | worst slack **+1.86 ns** |
| KLayout DRC (SCL cp8d_drc.drc) | **0 violations** |
| KLayout LVS (SCL lvs_os_scl_cp8d.lvs) | **"Congratulations! Netlists match."** |

Timing is indicative only: the SCL RC extraction data are known to be defective.

## Full chip `PWMCHIP` (3 mm SCL frame) — SIGNOFF CLEAN
| Check | Result |
|---|---|
| Die | 3000 × 3000 µm, SCL `frame3mmx3mm`, 28 pads |
| Pads | 12 frame signal pads swapped: 6 IPSH00 inputs, 1 BPT101 (SDA), 5 OTPD02 outputs; see PINOUT.md |
| Signal hookup | metal2 straps, pad pin → core pin directly below (13 nets) |
| Power hookup | VDD: metal1 sheets frame ring → core ring (top + bottom); GND: PVSS01 tab → metal1 → via → core ring (left + right) |
| KLayout DRC | **0 violations** |
| KLayout LVS | **"Congratulations! Netlists match."** (IPSH00 compared as a black box — see below) |

## Pictures (private `runs/c6/images/`)
01 floorplan+PDN · 02 placement · 03 CTS · 04 routed · 05 core GDS · 06 core corner ·
07 full chip · 08 chip corner · 09 SDA pad · 10 GND strap left · 11 GND strap right · 12 top outputs

## Flow fixes found on the way
- OpenLane image presets PDK_ROOT=/build/pdk → env.sh derives PDK_ROOT from SCL_KIT.
- Placement density must exceed the utilisation of the kept rows (0.45 rejected).
- 2-metal routing needed the full 3 mm-frame opening (2300 µm die: 1370+ violations; 2380 µm: 0).
- Core area x margin 110 µm keeps the PDN rings inside the block (80 put VDD at x = −26 µm, onto the pads).
- `place_pin -pin_size {2.5 6}` crashed the detailed router ("Error: cannot find layer") → default pin size.
- Cell CDL ends with parameterised resistor subckts (W='W' L='L') KLayout cannot parse → stripped copy;
  pad subckts are also dropped from it so they are not defined twice.
- Pad CDL calls its resistors as `XR1 a b RNW W=45u L=14.5u` → `flow/cdl_fix.py` rewrites them as resistor devices.
- verilog2spice repeats GROUND/VDD in the subckt header → deduplicated for the chip netlist.
- Kit defect: the IPSH00 pad layout contains devices its CDL lacks, so IPSH00 is compared by pins only
  (`LVS_BLANK`, default "IPSH00"); its connections to pads and core are still checked.

## Tape-out stage (run p1, 2026-12-22)
Full flow re-run end to end with the new `tapeout` stage: route 0 violations, setup +64.83 ns, hold +1.86 ns,
core DRC 0 / LVS match, chip DRC 0 / LVS match, final GDS (top cell renamed) DRC 0 / LVS match, bbox
(0,0)-(3000,3000), own geometry 100 % on the 0.005 µm grid. Upload set and checklist: `docs/TAPEOUT.md`.

## Remaining
Silicon number + block GDS from eChipHub → one run with `SILICON_NO`/`SN_GDS` → upload (portal open until 2026-12-30).
