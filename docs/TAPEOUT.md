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

## Provisional package — run p1 (2026-12-22), NOT FINAL (no silicon number yet)
Private `runs/p1/tapeout/`: `OSXXXX_I2CPWM_22122026_v1.gds` + `_drc.txt`, `_md5.txt`, `_design_files.zip`,
`_lvs.log`, `_layout.png`, `_presentation.pptx`.

| Check on the final GDS | Result |
|---|---|
| Top cell | `OSXXXX` (placeholder; becomes the issued number) |
| Bbox | (0,0)-(3000,3000) µm |
| SCL DRC | 0 violations |
| SCL LVS (final GDS vs chip netlist) | Congratulations! Netlists match |
| 0.005 µm grid, geometry made by this flow | 0 off-grid of 49 605 coordinates checked |
| 0.005 µm grid, SCL-supplied geometry | 735 off-grid, all inside SCL's own pad cells (BPT101, ASPAD00, IPSH00, SPAD00, PVDD01, OTPD02, PVSS01) and the frame3mmx3mm rings, kept exactly as delivered |
| Placement test with a dummy 116 × 40 µm block (run t1) | placed at (98,98) µm beside the SCL logo, 0 clashes, DRC 0, LVS match |

## Known deviations to declare
- The SCL pad cells and the standard 3 mm frame rings contain coordinates on a 0.001 µm grid (e.g. BPT101
  metal1 at x = 1.750, y = 245.949 µm). They are used unmodified as the procedure requires for the standard
  pad frames; every shape created by this design is on the 0.005 µm grid. Ask SCL if they want this confirmed.
- IPSH00 pad internals are compared as a black box in LVS: the kit's IPSH00 layout contains devices its CDL
  does not; all its pin connections are checked. Unmodified SCL cell.
- Timing uses the kit's typical library; the kit RC data are approximate, so 10 MHz is set with ~65 % slack.
