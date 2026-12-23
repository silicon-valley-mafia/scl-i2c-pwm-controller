# Verification — what was checked and how

| Level | Check | Tool | Result (taped-out run sig5) |
|---|---|---|---|
| RTL | self-checking testbench `tb/tb_pwm_ctrl.v`, 53 checks | Icarus Verilog | 53 / 0 errors |
| Gate | same testbench on the routed netlist: zero delay + SDF typ / min / max | Icarus; repeated with Cadence Xcelium | 53 / 0 at all four |
| Timing | setup + hold at min / typ / max liberty corners, 10 MHz | OpenSTA (OpenROAD) | setup +62.224 ns (max), hold +0.546 ns (min) |
| Physical | detailed-route violations | OpenROAD | 0 |
| Physical | DRC on core, chip and final GDS | KLayout + SCL `cp8d_drc.drc` | 0 / 0 / 0 (final GDS also 0 with KLayout 0.30.5) |
| Physical | LVS on core, chip and final GDS | KLayout + SCL `lvs_os_scl_cp8d.lvs` | Netlists match × 3 |
| Physical | metal max width 25 µm (not in SCL's deck) | `flow/maxwidth.py` | 0 |
| Physical | antenna (estimate; SCL gives no limits) | `flow/antenna.drc` | 0 |
| Power | power at 10 MHz, worst IR drop | OpenROAD PDNSim | 16.1 mW, 2.73 mV |

## 1. RTL testbench
`tb/tb_pwm_ctrl.v` is a bit-banged I2C master at 400 kHz against the core at 10 MHz, with an open-drain
wired-AND SDA model. Every check prints `pass`/`FAIL` and the run ends with `ALL TESTS PASSED`.
The test list follows [`SPEC.md`](SPEC.md) §6:

| Test | What it proves |
|---|---|
| T1 | ID register reads 0xA5 — I2C read path works |
| T2 | wrong device address is NACKed |
| T3 | burst write 0x01–0x07 then burst read back — pointer auto-increment |
| T4 | duty 50 / 20 / 100 / 0 % measured over 10 periods |
| T5 | output inversion |
| T6 | complementary pairs never overlap; dead band is exactly DEADTIME+1 clocks |
| T7 | PERIOD change goes through the double buffer (no runt period) |
| T8 | fault: outputs low, latched, IRQ_N low, W1C clear, outputs resume |
| T9 | clear is refused while FAULT_N is still low |
| T10 | EN = 0 drives every output low |

Run it: `iverilog -g2005 -o /tmp/tb tb/tb_pwm_ctrl.v rtl/i2c_slave.v rtl/pwm_ctrl_core.v && vvp /tmp/tb`

## 2. Gate-level simulation
The routed netlist (`*_rt_sim.v`) is simulated with the kit's cell Verilog models and the same testbench
(`flow/gls_wrap.v` maps the gate netlist onto the testbench's port names). SDF from OpenSTA gives real cell
and wire delays at three corners. This catches anything synthesis changed in behaviour and any hold problem
at the fast corner.

## 3. Known limits and waivers (declared at submission)
- Kit wire-RC data are approximate, so STA numbers are indicative; 10 MHz was chosen with ~60 % slack.
- Clock-root transition 2.04 ns exceeds the library maximum 1.5 ns; setup and hold still pass everywhere.
- The `IPSH00` pad is compared as a black box in LVS (its kit layout has devices its CDL lacks); its pin
  connections are still checked.
- Off-grid coordinates exist only inside SCL-supplied cells (pads, frame, silicon-number block), used unchanged.

## 4. Post-silicon test plan
See [`SPEC.md`](SPEC.md) §7: ID read, register read-back, PWM frequency/duty on a scope, dead band with
DEADTIME = 9, fault shutdown and clear, then a CLK sweep to find the real maximum frequency.
