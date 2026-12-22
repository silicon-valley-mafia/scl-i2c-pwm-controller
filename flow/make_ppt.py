#!/usr/bin/env python3
"""make_ppt.py <images_dir> <out.pptx> [silicon_no]
Design presentation for the eChipHub tape-out upload. Plain 16:9 layout; port the slides into the
portal's PPT template once it is published (content and pictures carry over unchanged)."""
import sys, os
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor

img_dir, out = sys.argv[1], sys.argv[2]
sn = sys.argv[3] if len(sys.argv) > 3 else "OSXXXX"
P = Presentation(); P.slide_width, P.slide_height = Inches(13.333), Inches(7.5)
BLANK = P.slide_layouts[6]
NAVY = RGBColor(0x1F, 0x3A, 0x5F); GREY = RGBColor(0x40, 0x40, 0x40)

def title(s, t, sub=None):
    tb = s.shapes.add_textbox(Inches(0.5), Inches(0.3), Inches(12.3), Inches(0.9)).text_frame
    tb.text = t; p = tb.paragraphs[0]; p.font.size = Pt(30); p.font.bold = True; p.font.color.rgb = NAVY
    if sub:
        q = tb.add_paragraph(); q.text = sub; q.font.size = Pt(16); q.font.color.rgb = GREY

def bullets(s, items, x=0.6, y=1.5, w=12.1, h=5.6, size=18):
    tf = s.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h)).text_frame; tf.word_wrap = True
    for i, it in enumerate(items):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        lvl = 1 if it.startswith("  ") else 0
        p.text = it.strip(); p.level = lvl; p.font.size = Pt(size - 3 * lvl); p.space_after = Pt(6)

def table(s, rows, x=0.6, y=1.5, w=12.1, size=14, colw=None):
    t = s.shapes.add_table(len(rows), len(rows[0]), Inches(x), Inches(y), Inches(w), Inches(0.4 * len(rows))).table
    for r, row in enumerate(rows):
        for c, v in enumerate(row):
            cell = t.cell(r, c); cell.text = str(v)
            for p in cell.text_frame.paragraphs:
                p.font.size = Pt(size); p.font.bold = (r == 0)
    if colw:
        for c, cw in enumerate(colw): t.columns[c].width = Inches(cw)

def pic(s, name, x, y, h=None, w=None):
    f = os.path.join(img_dir, name)
    if not os.path.exists(f): return False
    kw = {}
    if h: kw["height"] = Inches(h)
    if w: kw["width"] = Inches(w)
    s.shapes.add_picture(f, Inches(x), Inches(y), **kw); return True

def cap(s, text, x, y, w):
    tf = s.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(0.4)).text_frame
    tf.text = text; tf.paragraphs[0].font.size = Pt(12); tf.paragraphs[0].font.color.rgb = GREY

# 1 title
s = P.slides.add_slide(BLANK)
title(s, "I2C Smart 4-Channel PWM / H-Bridge Controller",
      "eChipHub–SCL MPW Shuttle Program-I  ·  SCL 0.8 µm CMOS (CP8D)  ·  Silicon No. %s" % sn)
bullets(s, ["Designer: Deepesh J (individual submission)",
            "Die: 3 mm × 3 mm, SCL standard 28-pad frame, 28-pin CoB DIP",
            "Flow: Yosys + OpenROAD (OpenLane 1) + KLayout with the SCL CP8D DRC / LVS decks",
            "Status: RTL sim 53/53 pass · route 0 violations · DRC 0 · LVS netlists match"], y=2.6)
pic(s, "07_chip.png", 9.3, 3.9, h=3.3)

# 2 problem / application
s = P.slides.add_slide(BLANK)
title(s, "Problem and intended application")
bullets(s, ["Microcontrollers driving motors, LEDs and power stages spend firmware time on PWM timing,",
            "  and an H-bridge shoots through if a firmware bug turns both switches on together.",
            "This chip moves that timing and safety logic into hardware, controlled over 2 I2C wires:",
            "  4 PWM outputs generated autonomously, glitch-free double-buffered updates",
            "  programmable dead time between complementary outputs (no shoot-through)",
            "  hardware fault pin forces every output LOW, latched, with an interrupt",
            "Uses: DC motor speed/direction via an H-bridge, LED dimming, fan control, teaching labs",
            "Testable with an Arduino and an oscilloscope only, no ATE"])

# 3 features
s = P.slides.add_slide(BLANK)
title(s, "Functional objectives")
table(s, [["Feature", "Value"],
          ["Host interface", "I2C slave, address 0x48–0x4B (pins A0/A1), up to 400 kHz, auto-increment"],
          ["PWM channels", "4 × 8-bit duty, shared 8-bit period and 8-bit prescaler"],
          ["PWM frequency", "f_clk / ((PRESCALE+1)(PERIOD+1)); 10 MHz, 0, 255 → 39.06 kHz"],
          ["Complementary mode", "pairs 0/1 and 2/3, dead band = DEADTIME+1 clocks (0–255)"],
          ["Output invert", "global INV bit"],
          ["Fault input", "FAULT_N, 2-FF synchronised, all outputs LOW, latched, IRQ_N low"],
          ["Fault recovery", "write 1 to STATUS[0]; refused while FAULT_N is still low"],
          ["Bring-up", "ID register 0xA5, live counter readable"],
          ["Clock / supply", "10 MHz system clock target, 5 V"]], colw=[3.2, 8.9])

# 4 architecture / register map
s = P.slides.add_slide(BLANK)
title(s, "Architecture and register map")
bullets(s, ["I2C slave (SCL/SDA, open-drain SDA through the BPT101 pad)",
            "→ register file (11 registers, shadow + active copies)",
            "→ prescaler → 8-bit counter → 4 comparators",
            "→ dead-time units (pairs 0/1, 2/3) → invert → fault gate → pads",
            "FAULT_N → 2-FF sync → latch → IRQ_N"], w=5.6, size=16)
table(s, [["Addr", "Register", "Access"], ["0x00", "CTRL: EN, COMP01, COMP23, INV", "RW"],
          ["0x01", "PRESCALE", "RW"], ["0x02", "PERIOD (reset 0xFF)", "RW"], ["0x03–06", "DUTY0–3", "RW"],
          ["0x07", "DEADTIME", "RW"], ["0x08", "STATUS: fault latched / pin / running", "R/W1C"],
          ["0x09", "ID = 0xA5", "RO"], ["0x0A", "COUNT", "RO"]], x=6.5, w=6.3, size=13, colw=[1.0, 4.2, 1.1])

# 5 pinout
s = P.slides.add_slide(BLANK)
title(s, "Pinout — 28-pin DIP (SCL bonding diagram, one-to-one)")
table(s, [["DIP", "Signal", "Pad cell", "DIP", "Signal", "Pad cell"],
          ["12", "CLK", "IPSH00", "27", "FAULT_N", "IPSH00"],
          ["13", "RST_N", "IPSH00", "28", "IRQ_N", "OTPD02"],
          ["14", "SCL", "IPSH00", "1", "PWM3", "OTPD02"],
          ["15", "SDA (open-drain)", "BPT101", "2", "PWM2", "OTPD02"],
          ["16", "A0", "IPSH00", "3", "PWM1", "OTPD02"],
          ["17", "A1", "IPSH00", "4", "PWM0", "OTPD02"],
          ["9, 23", "VDD 5 V", "PVDD01", "7, 21", "GND", "PVSS01"]], size=14)
bullets(s, ["Unused SPAD00 input pads, DIP 5, 8, 11, 19, 22, 25: tie to GND · ASPAD00 pads, DIP 6, 10, 18, 20, 24, 26: NC",
            "SDA needs an external pull-up; outputs are 4 mA"], y=5.2, size=15)

# 6 verification
s = P.slides.add_slide(BLANK)
title(s, "Pre-silicon verification")
table(s, [["Check", "Result"],
          ["RTL self-checking testbench (Icarus)", "53 checks, 0 errors"],
          ["Synthesis (CP8D typ)", "1057 cells, 195 flip-flops"],
          ["Detailed routing (metal1/metal2)", "0 violations"],
          ["Setup @ 10 MHz", "worst slack +64.83 ns, TNS 0"],
          ["Hold", "worst slack +1.86 ns"],
          ["Core DRC / LVS (SCL decks)", "0 violations / netlists match"],
          ["Full-chip DRC / LVS (SCL decks)", "0 violations / netlists match"]], colw=[6.0, 6.1])
bullets(s, ["Timing is indicative: the kit's RC data are approximate; silicon will be swept for f_max."], y=5.4, size=15)

# 7-9 layout pictures
for name_l, cap_l, name_r, cap_r, t in [
        ("01_floorplan_pdn.png", "Floorplan + power rings", "02_placement.png", "Placement", "Physical design: floorplan and placement"),
        ("03_cts.png", "Clock tree", "04_routed.png", "Routed (metal1/metal2)", "Physical design: CTS and routing"),
        ("07_chip.png", "Full chip, 3 mm frame", "08_chip_corner_bl.png", "Bottom-left corner, logo = pad 1", "Full chip layout")]:
    s = P.slides.add_slide(BLANK); title(s, t)
    pic(s, name_l, 0.7, 1.3, h=5.4); cap(s, cap_l, 0.7, 6.8, 5.5)
    pic(s, name_r, 7.0, 1.3, h=5.4); cap(s, cap_r, 7.0, 6.8, 5.5)
s = P.slides.add_slide(BLANK); title(s, "Pad connections")
pic(s, "09_chip_sda_pad.png", 0.5, 1.4, w=4.0); cap(s, "SDA pad (BPT101) strap", 0.5, 6.8, 4)
pic(s, "10_chip_gnd_left.png", 4.7, 1.4, w=4.0); cap(s, "GND strap, left", 4.7, 6.8, 4)
pic(s, "12_chip_top_outputs.png", 8.9, 1.4, w=4.0); cap(s, "Top-edge outputs", 8.9, 6.8, 4)
if os.path.exists(os.path.join(img_dir, "13_tapeout_full.png")):
    s = P.slides.add_slide(BLANK); title(s, "Tape-out GDS — top cell %s" % sn)
    pic(s, "13_tapeout_full.png", 0.7, 1.3, h=5.4); cap(s, "Final GDS, bbox (0,0)–(3000,3000) µm", 0.7, 6.8, 5.5)
    pic(s, "14_silicon_no_block.png", 7.0, 1.3, h=5.4); cap(s, "Silicon-number block placement", 7.0, 6.8, 5.5)

# post-fab test
s = P.slides.add_slide(BLANK)
title(s, "Post-fabrication test plan", "5 V supply · 10 MHz oscillator · Arduino as I2C master · oscilloscope")
table(s, [["Step", "Action", "Pass criterion"],
          ["P1", "Power-up, IDD in reset", "no short, current in expected range"],
          ["P2", "I2C scan", "ACK at 0x48 + {A1,A0}"],
          ["P3", "Read ID (0x09)", "0xA5"],
          ["P4", "Write / read all registers", "values read back"],
          ["P5", "Program PERIOD/DUTY, EN", "f and duty match the formula"],
          ["P6", "COMP01 + DEADTIME = 9", "10-clock dead band, no overlap"],
          ["P7", "Pull FAULT_N low", "all PWM low, IRQ_N low, STATUS[0] = 1"],
          ["P8", "Clear while held / after release", "refused / cleared, outputs resume"],
          ["P9", "Sweep CLK upward", "report max working frequency"]], y=1.6, size=13, colw=[0.9, 4.8, 6.4])

# summary
s = P.slides.add_slide(BLANK)
title(s, "Summary")
bullets(s, ["Complete RTL-to-GDSII on SCL CP8D 0.8 µm with open tools and the SCL signoff decks",
            "Signoff clean: DRC 0, LVS match (core and full chip), timing met at 10 MHz",
            "Useful, low-risk test chip: verifiable with an Arduino + scope; yields CP8D speed data",
            "All design sources, scripts, logs and reports supplied in the design-files zip"])
P.save(out); print("wrote", out, len(P.slides), "slides")
