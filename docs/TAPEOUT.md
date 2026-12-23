# Tape-out package — eChipHub–SCL MPW Shuttle Program-I (CP8D 0.8 µm)

Portal window: **21–30 December 2026**. The procedure is in private `echip-portal/` (procedure docx, section 3).

## Files to upload
| # | Portal item | File produced by the `tapeout` stage | Notes |
|---|---|---|---|
| 1 | GDSII | `<SN>_I2CPWM_<ddmmyyyy>_v1.gds` | top cell = silicon number exactly; bbox (0,0)-(3000,3000) µm; 0.005 µm grid checked |
| 2 | DRC report | `<SN>_I2CPWM_<ddmmyyyy>_v1_drc.txt` | SCL `cp8d_drc.drc`, run on the final GDS; header + per-rule summary + log |
| 3 | MD5 checksum | `<SN>_I2CPWM_<ddmmyyyy>_v1_md5.txt` | `md5sum` of the GDS |
| 4 | Design / log files | `<SN>_I2CPWM_<ddmmyyyy>_v1_design_files.zip` | RTL, TB, SDC, flow scripts, netlists, DEF, reports, logs, pictures. No PDK files |
| 5 | Presentation | `<SN>_I2CPWM_v1.pptx` (`flow/make_ppt.py`) | port into the portal template when it is published |
| 6 | Tapeout submission form | filled on the portal, signed | answers below |
| – | Extra evidence | `_lvs.log`, `_assembly.txt`, `_layout.png` | LVS of the final GDS against the chip netlist |

## How the final package is produced
1. Fill the silicon-number requisition form on eChipHub → silicon number `OSxxxx` and its GDS block appear in the login.
2. Put the block GDS in private `echip-portal/` (e.g. `echip-portal/OSxxxx.gds`).
3. Dispatch the public workflow once with
   `extra_env: SILICON_NO=OSxxxx SN_GDS=echip-portal/OSxxxx.gds`
   (optionally `SN_XY=x,y` to fix the block position, `TAPEOUT_DATE=ddmmyyyy`).
4. Download `runs/<tag>/tapeout/` from the private repo and upload items 1–4.

What the `tapeout` stage does (`flow/tapeout.py`):
- renames the chip top cell `PWMCHIP` to the silicon number;
- inserts SCL's block **unchanged** (translation only) in a free area next to the SCL logo, ≥ 10 µm from every
  existing shape and ≥ 20 µm from the die edge, and fails if it would touch anything;
- checks bbox = (0,0)-(3000,3000) and that every coordinate is on the 0.005 µm grid;
- re-runs SCL DRC and LVS on the final GDS, writes the MD5 and the design-files zip.

## Tapeout form — draft answers
| Field | Answer |
|---|---|
| Design name | I2C Smart 4-channel PWM / H-bridge controller (`I2CPWM`) |
| Technology | SCL 0.8 µm CMOS, CP8D digital PDK (standard cells + CP8D I/O pads) |
| Die size | 3 mm × 3 mm, SCL standard 28-pad frame, 28-pin CoB DIP |
| Design type | Digital, synchronous, single clock |
| Supply | 5 V (core and I/O) |
| Clock | 10 MHz external (CLK pin); designed for 1–20 MHz |
| Gate count | 1057 standard cells, 195 flip-flops |
| Signal I/O | 12 (6 in, 1 bidir open-drain, 5 out) |
| Tools | Yosys 0.30, OpenROAD (OpenLane v1.0.2), KLayout with SCL CP8D DRC/LVS decks |
| DRC | 0 violations (SCL `cp8d_drc.drc`) |
| LVS | netlists match (SCL `lvs_os_scl_cp8d.lvs`; IPSH00 compared by pins — kit layout/CDL mismatch) |
| Application, objectives, test plan | see `SUBMISSION_INFO.md` |

## FINAL package — silicon number OS0012, run sig5 (2026-12-22)
Private `submission/OS0012/` (= `runs/sig5/tapeout/`, promoted 2026-12-22).
Full check list + waivers: `submission/OS0012/SIGNOFF.md`. Earlier package final2 (md5 04f26d86...) is SUPERSEDED
(8 metal max-width violations, rule 10.5.1) -- do not upload it.

| Upload | File | Check |
|---|---|---|
| GDSII | `OS0012_I2CPWM_22122026_v1.gds` (1,880,534 B) | top cell `OS0012`, bbox (0,0)-(3000,3000) um |
| DRC report | `OS0012_I2CPWM_22122026_v1_drc.txt` | SCL `cp8d_drc.drc` (KLayout 0.28.2): 0; re-run KLayout 0.30.5: 0 |
| MD5 | `OS0012_I2CPWM_22122026_v1_md5.txt` | `de97c3ea5f3e6ae92cc0e38a02bcd8ec` |
| Design files | `OS0012_I2CPWM_22122026_v1_design_files.zip` (no PDK files) | |
| Presentation | `OS0012_I2CPWM_22122026_v1_presentation.pptx` | port into the portal template if one is published |
| Extra | `extra/`: `_lvs.log` (Netlists match), `_assembly.txt`, `_layout.png`, KLayout 0.30.5 DRC, `CADENCE_SIDE_CHECKS.md` | |

Signoff (sig5, reproduced by sig7 -- geometry identical, only GDS timestamps differ): route 0 viol; DRC 0 core/chip/
tape-out; LVS match x3; antenna 0; max metal width 0; STA met min/typ/max (setup max +62.224 ns, hold min +0.546 ns @
10 MHz); GLS 53/0 zero/typ/min/max (Icarus and Xcelium); power 16.1 mW; worst IR drop 2.73 mV.
Waiver: clock-root slew 2.04 ns vs lib max_transition 1.5 ns (timing met with it included).

Silicon-number block: SCL `OS0012.gds` (270 x 60 um) inserted by translation only at origin **(2665, 100) um**,
bbox (2665,100)-(2935,160), bottom-right corner pocket, 15 um from every shape, 0 clashes at 5 um.
Coach-side comparison: all 152 shapes of the block top cell and its 3 character cells are identical to SCL's file.
Its top cell is stored as `OS0012_SILNO` because the chip top cell must itself be named `OS0012`.
The auto-placement search failed for this block size (final1); position given with `SN_XY`.
Grid: 2,030 of 52,085 coordinates off the 0.005 um grid, ALL in SCL-supplied geometry — 1,295 of them inside
SCL's own silicon-number block, the rest in pad cells and frame rings. Own geometry: 0.

## Known deviations to declare
- Clock-root slew 2.04 ns > lib max_transition 1.5 ns at clkbuf_0_clk (INVR05, strongest legal root; CDRI01 crashes CTS). Setup/hold met at all corners.
- The silicon-number block's own top cell is renamed `OS0012_SILNO` (name clash with the required chip top cell); its geometry is unchanged.
- The SCL pad cells and the standard 3 mm frame rings contain coordinates on a 0.001 µm grid. They are used unmodified
  as the procedure requires for the standard pad frames; every shape created by this design is on the 0.005 µm grid.
- IPSH00 pad internals are compared as a black box in LVS: the kit's IPSH00 layout contains devices its CDL
  does not; all its pin connections are checked. Unmodified SCL cell.
- Timing uses the kit's typical library; the kit RC data are approximate, so 10 MHz is set with ~65 % slack.
