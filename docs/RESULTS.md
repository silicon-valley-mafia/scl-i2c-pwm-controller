# Results and status (2026-12-22)

| Stage | Status | Evidence |
|---|---|---|
| RTL simulation | ✅ 53/53 checks pass | Icarus, `tb/tb_pwm_ctrl.v` |
| Synthesis (Yosys → CP8D typ) | ✅ 1044 cells, area 3022.16 (lib units) | async-reset FFs map to DFCL11 ×156 / DFPR11 ×39 |
| Floorplan | ✅ 41 rows kept (alternating-row deletion) | 2300 µm die, run r3 |
| PDN | ✅ metal1 rails + m1/m2 ring | run r3 |
| Placement | ✅ at density 0.65 (0.45 rejected: min 0.51 at 2300 µm die) | run r3 |
| CTS + fillers | ✅ | run r3 |
| Global route | ✅ 16.7 % usage, 0 overflow | run r3 |
| Detailed route | ⏳ converging (3502 → 1581 → 1486 → 1370 violations by iteration 3) when the CI job was cancelled | run r3 |
| STA / GDS / DRC / LVS / pad frame | ⏳ not reached | — |

## Synthesised cell mix
ADNR00 35, AND200 16, AND300 11, AND400 3, AND500 2, AOI400 58, DFCL11 156,
DFPR11 39, INVR00 184, MX2100 133, NND200 129, NND300 24, NND400 10, NND500 7,
NOR200 89, NOR300 19, NOR400 2, OAI400 35, OR2100 22, OR3100 8, OR4100 1,
ORND00 25, XNR200 30, XOR200 6.

## Next run settings
Die enlarged to the full 3 mm-frame opening (2380 µm die, core 80–2300) and
density lowered to 0.50 so the 2-metal router has more room. Run with
`bash flow/run_local.sh <tag>` on a machine with the licensed kit, or via the
private CI workflow when Actions minutes are available.
