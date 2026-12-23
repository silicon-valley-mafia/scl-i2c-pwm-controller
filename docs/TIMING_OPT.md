# Timing optimisation study (2026-12-22/23)

Goal (Deepesh): run wire delay ON and OFF, improve critical-path delay.
Clock 100 ns (10 MHz operating), uncertainty 1 ns, IO delay 20 ns, 0.5 pF output load.
Wire ON = estimated R 4.12e-5 kohm/um, C 1.2e-4 pF/um on placement Steiner wires. MHz = 1000/(100 - slack).

## Results, reg2reg (the core's own limit), max corner

| Run | RTL | Wire OFF slack / MHz | Wire ON slack / MHz | DRC | LVS |
|---|---|---|---|---|---|
| sig7w2 | v1 (= sig5 RTL) | 62.224 / 26.5 | 48.805 / 19.5 | 0 | match |
| v2_dm3 | v2 registered tick/ge | 58.887 / 24.3 | 35.758 / 15.6 | 0 | match |
| v21_dm3 | v2.1 private load/dis copies | 59.891 / 24.9 | 44.707 / 18.1 | 0 | match |
| v22_dm3 | v2.2 registered compare (raw) | 59.128 / 24.5 | 46.302 / 18.6 | 0 | match |
| v23_dm3 | v2.3 parallel prescale compare | 56.359 / 22.9 | 42.089 / 17.3 | 0 | match |

All v2.x runs: lockstep vs v1 every cycle, 0 mismatch.

## What was tried
- `OPT=1` (repair_timing): no gain. The library has a single weak buffer (BUFF00), nothing to upsize to.
- `OPT=1` + `WIRE_RC=on`: placement hangs to the 5 h timeout. Never combine.
- RTL restructuring (v2, v2.1, v2.2): each fix moved the critical path, none beat v1.
  - v2: config-bit EN fanout (~100 loads) into the compare.
  - v2.1: compare -> deadtime counter reset.
  - v2.2: I2C reg_addr decode -> period write mux -> wrap compare -> `load` flop. Cycle-exact
    next-state logic pulls register-write decode into the timebase path; removing it needs a
    one-cycle write latency, which breaks cycle equivalence with v1.

## Tool findings worth keeping
- OpenROAD 41a51eaf detailed router, 2-metal tech: `frTechObject::getLayer` prints
  "Error: cannot find layer" and exits when a worker asks for metal2+1. Geometry-triggered.
  Workaround `DUMMY_M3=1`: run-local tech LEF with unused via2/metal3, routing stays metal1-metal2,
  then `rt_clean.tcl` re-imports the DEF on the original tech (RCX segfaults on 3 metals). Metal3 = 0 um.
- Inverter clock tree (`cts.tcl`, kit INVR05 tree): the number of inverter levels can come out ODD
  (v22_dm3: all flops on `clk'`). Internally harmless, but IO paths become half-cycle
  (v22 all-path slack fell to ~15-21 ns). sig5 is even (`clocked by clk`). Check this on any new run.

v2.3 made it worse: run-to-run placement/CTS variation (~1-2 MHz) now exceeds what RTL tweaks buy.
v23 also got an odd-depth (inverted) clock tree.

## Verdict
v1 RTL (sig5) is the fastest version: 19.5 MHz wire ON / 26.5 MHz wire OFF at the max corner,
about 2x margin over the 10 MHz operating point. Keep sig5 for the OS0012 upload.
