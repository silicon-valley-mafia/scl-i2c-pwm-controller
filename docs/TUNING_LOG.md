# Tuning log — every change, why, and what it did

Every change to the flow, constraints or RTL is recorded here: the symptom that triggered it, what was changed,
the measured effect, and the lesson. Newest last. This file is the learning record of the project; nothing gets
changed without a line here.

Run tags (`c2`, `p1`, `sig5`, …) are flow runs; their full outputs are kept privately. Clock target throughout:
100 ns (10 MHz). "Slack" = setup slack at the max corner unless stated. MHz = 1000 / (100 − slack).
PDK numbers (library limits, layer RC) are deliberately not quoted here; the SCL kit is licensed.

## Phase 1 — bring-up, RTL to routed core (2026-12-22, ~04:30–06:00 UTC)

| # | Run | Change (file) | Why (symptom) | Effect | Lesson |
|---|---|---|---|---|---|
| 1 | — | RTL v1 + self-checking TB, 53 checks (`rtl/`, `tb/`) | starting point | 53/53 pass | write the checker before the flow |
| 2 | — | `PDK_ROOT` forced in `env.sh` | OpenLane container presets its own `PDK_ROOT`; flow silently picked the wrong kit | correct kit used | never trust an inherited env var for the PDK path |
| 3 | — | kit taken from a clone of the PDK repo (`SCL_KIT`), not copied files | copied files drift from the kit | one source, portable flow | reference the kit, never copy it |
| 4 | — | die = full 3 mm frame opening, `PL_TARGET_DENSITY` 0.50 (`env.sh`) | only 2 metal layers: routing needs room | routes clean | on a 2-metal process spread the cells; density is a routability knob |
| 5 | — | alternating-row deletion in `floorplan.tcl` | 32 µm-tall cells overlapped on adjacent rows | legal placement | read the cell height before trusting default rows |
| 6 | c2 | default IO pin size (`pins.tcl`) | detailed route crashed with large custom metal2 pins | route OK | oversized pins break the router on a 2-layer stack |
| 7 | — | `report_design_area` via `redirect_file` (`sta.tcl`) | `>` redirection not valid in OpenROAD Tcl | area report written | tool Tcl ≠ shell |
| 8 | — | LVS: provide the pad/core CDL next to the design CDL; strip 5 parameterised resistor subckts (`run_flow.sh`) | KLayout LVS could not parse the kit CDL | LVS runs | kit files can have defects; work around in a temp copy, never edit the kit |

## Phase 2 — chip in the pad frame (06:00–07:30)

| # | Run | Change | Why | Effect | Lesson |
|---|---|---|---|---|---|
| 9 | — | `sda_oen` (active-low enable) for the bidirectional pad BPT101 (RTL + `chip.py`) | pad enable polarity is inverted vs a normal `oe` | I2C SDA drives correctly in sim | read the pad datasheet for enable polarity |
| 10 | — | `chip.py`: frame + pad swap + core straps; chip DRC/LVS stages | need a full 3 × 3 mm chip, not just the core | chip DRC 0 | assemble and check the chip, not only the block |
| 11 | — | drop pad subckts from the filtered core library (ASPAD00 defined twice) | LVS redefinition error | chip LVS runs | dedupe netlists before LVS |
| 12 | — | `cdl_fix.py`: pad RNW/RPP parameter subckt calls → resistor devices | LVS mismatch on pad resistors | chip LVS progresses | |
| 13 | — | chip LVS: dedupe core pins, one net spelling, IPSH00 compared as black box (pins only) | kit IPSH00 layout has devices its CDL lacks | Netlists match; declared as a deviation | when the kit is inconsistent, black-box and declare it |
| 14 | — | chip power straps snapped to the 0.005 µm grid (`chip.py`) | off-grid own geometry | own geometry 0 off-grid | SCL pad cells themselves are off-grid: report own vs kit separately |
| 15 | — | `tapeout` stage: silicon-number top cell, block insert, final DRC/LVS, md5, design zip (`tapeout.py`) | portal package must be reproducible | p1 package built (placeholder number) | automate the package; manual steps get missed |
| 16 | p1 | grid check split into kit vs own geometry; checks in the DRC report header | reviewers need to see what is ours | clear report | |

Result p1: route 0 violations, setup +64.83 ns, hold +1.86 ns, DRC 0 and LVS match (core, chip, final GDS).

## Phase 3 — silicon number + tape-out (07:45–08:40)

| # | Run | Change | Why | Effect | Lesson |
|---|---|---|---|---|---|
| 17 | final1 | real silicon-number block (270 × 60 µm) inserted | block issued by SCL | FAILED: "no free area" | the dummy (116 × 40) test hid a size-dependent bug |
| 18 | final2 | explicit block position `SN_XY=2665,100` | auto-search missed a corner pocket that does fit (15 µm halo) | placed, DRC 0, LVS match | when automation fails, a measured manual value is fine; record it |
| 19 | final3/4 | raster fallback in the placement search (`tapeout.py`) | fix the auto-search for big blocks | final4 auto-placed, 0 clash | fix the tool after unblocking the deliverable |
| 20 | final4 | DRC re-run with KLayout 0.30.5 (the version SCL lists) | flow image has 0.28.2 | 0 violations | check with the foundry's stated tool version |

## Phase 4 — closing signoff gaps (08:40–12:20)

Audit found un-run checks: gate-level sim, equivalence, multi-corner STA, antenna, max metal width, power/IR.

| # | Run | Change | Why | Effect | Lesson |
|---|---|---|---|---|---|
| 21 | sig1 | new stages: GLS (zero/min/typ/max SDF), equiv, stacorners, power, antenna, maxwidth, gdscmp | signoff gaps | GLS pass; stacorners crashed | "flow done" ≠ signoff done; list every check |
| 22 | sig1 | `sta_corners.tcl`: `report_checks -corner` only | `report_worst_slack -corner` unsupported in this OpenROAD | corners run | check tool version support |
| 23 | sig1 | `gdscmp.py` (KLayout LayoutDiff) | GDS md5 changes every run (timestamps) | proves "same layout" | compare geometry, not md5 |
| 24 | sig2 | `antenna.drc` (our ratio-ladder estimate) | kit ships no antenna rules | 0 above ladder | when a rule deck is missing, estimate and declare |
| 25 | sig2 | `maxwidth.py` (max metal width rule from the PDK doc) | rule not in the SCL DRC deck | found 8 violations in the submitted GDS | the foundry DRC deck is not the whole rule book |
| 26 | sig3 | PDN ring 30 → 20 µm (`pdn.tcl`); chip VDD sheets → 20 µm fingers with 4 µm gaps (`chip.py`) | max-width violations (#25) | maxwidth 0, DRC 0 | wide power metal must be slotted/fingered |
| 27 | sig3 | clock root INVR00 → INVR04 (`cts.tcl`) | clock-root slew far above the library limit (weakest inverter drove 16 loads) | slew improved, still over | size the clock root |
| 28 | sig3 | `power.tcl` sets layer R in memory | PDNSim: no metal R in the DB (PSM-0035) | IR drop reported (~2.8 mV) | kit LEF lacks R; supply it at run time |
| 29 | sig3 | `equiv.tcl`: BMC 60, no `-verify`, temporal induction, verdict parsed | BMC 150 timed out and aborted yosys | bounded proof only; GLS is the functional evidence | a timeout must not kill the tool; parse the verdict |
| 30 | sig4 | `place.tcl`: read SDC + `repair_design` (BUFF00); CTS root INVR05, buf list INVR02–05, `repair_clock_nets` + post-CTS `repair_design`, wire RC set to an estimated value | data-net slew violations (flow had NO repair at all) | **made it unroutable**: 1453 buffers, ~62k route violations | repair against the same RC model the signoff uses |
| 31 | sig5 | wire RC for repair = 0, no margins (`wire_rc.tcl`) | #30 over-buffered against an invented RC | 49 buffers, all data slew gone, route 0, DRC 0, LVS ×3, GLS ×4 pass, setup +62.224 ns, hold +0.546 ns | **sig5 = the taped-out version** |
| 32 | sig6 | CTS root = CDRI01 (dedicated clock driver) | try to remove the last clock-root slew | OpenROAD segfault in CTS characterisation | reverted to INVR05; root slew 2.04 ns waived (timing met) |
| 33 | sig7 | rerun of sig5 + equiv + KLayout 0.30.5 DRC | reproducibility | geometry identical to sig5 | |

## Phase 5 — timing study, wire delay off vs on (12-22 14:10 → 12-23 01:20)

| # | Run | Change | Why | Effect (reg2reg, max corner, off / on) | Lesson |
|---|---|---|---|---|---|
| 34 | sig7w2 | `WIRE_RC=on/off` + `stawire` stage (`wire_rc.tcl`, `sta_wire.tcl`) | measure wire delay | 26.5 / 19.5 MHz (baseline) | wire RC costs ~25 % Fmax at the slow corner |
| 35 | opt_off..3 | `OPT=1`: `repair_timing` to a 25/15/12 ns target (`opt_timing.tcl`) | push Fmax with tools | ≤ +0.7 ns, 27.0 MHz best, wire-on unchanged | the library has one weak buffer: tool sizing is exhausted |
| 36 | opt_on | OPT with wire RC on | | placement/route hung, cancelled | never combine OPT with WIRE_RC=on |
| 37 | v2_* | RTL v2: tick / ge registered one cycle early from next-state values | critical path = prescale compare → period compare → wrap → 7-deep buffer tree | route crashed "cannot find layer" | — |
| 38 | v2_drt, v2_d52, v2_nomx | explicit routing layers; density 0.52; no MX2100 | chase the crash | all still crashed | elimination tests: the crash is not the cells or density |
| 39 | v2_dm3 | `DUMMY_M3=1`: unused dummy metal3 in a run-local tech LEF, stripped after route (`env.sh`, `run_flow.sh`, `rt_clean.tcl`) | OpenROAD router bug on 2-metal techs (asks for layer top+1, exits) | routes; DRC 0, LVS match; but 24.3 / 15.6 MHz (worse) | read the tool source when an error makes no sense |
| 40 | v21_dm3 | RTL v2.1: private registered copies of enable/load for the timebase | v2 path: enable bit with ~100 loads | 24.9 / 18.1 MHz | moving a register moves the critical path |
| 41 | v22_dm3 | RTL v2.2: duty compare registered from next-state | path: compare → dead-time counter reset | 24.5 / 18.6 MHz | |
| 42 | v23_dm3 | RTL v2.3: prescale compare in parallel, write decode selects | path: register-write decode → prescale compare | 22.9 / 17.3 MHz | run-to-run placement noise (~1–2 MHz) now exceeds the gain: stop |

Verdict: v1 (sig5) stays the fastest. All v2.x were cycle-identical to v1 (lockstep), DRC 0, LVS match.
Side finding: CTS sometimes builds an odd number of inverter levels (all flops on the inverted clock); harmless inside,
but it halves the IO timing window. sig5 is even. Check on every new run.

## Phase 6 — publishing (12-23)

| # | Run | Change | Why | Effect |
|---|---|---|---|---|
| 43 | — | code moved to the public repo; Actions run the public code | anyone can clone and reproduce | — |
| 44 | — | `DUMMY_M3` dummy layer uses synthetic values | no PDK numbers in a public file | — |
| 45 | pub1 | full rebuild from public sources | prove reproducibility | layout IDENTICAL to the submission (gdscmp) |
| 46 | — | `make_ppt.py` rebuilt into the 5 sections of the eChipHub Field-5 mail; numbers updated p1 → sig5; Xcelium cross-check, waivers, roadmap added; title picture resized | portal template not downloadable; old deck had p1 slack/hold | 21 slides, 0 shapes off-slide (geometric check) | the deck is generated, so a number change is one edit + rebuild |

## How to add an entry
One row per change: run tag, file(s) changed, the symptom with its number, the measured effect with its number,
and the lesson. Failed and reverted attempts are recorded too; they are most of the learning.
