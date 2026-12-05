# Restyle — Design

**Date:** 2026-12-05
**Builds on:** `docs/superpowers/specs/2026-12-05-pages-v2-design.md` (three pages,
nine slots, units)
**Status:** The design was agreed with the owner in brainstorming, from their
reference image and browser mockups. Not yet built. The owner chose **auto
mode** for spec → plan → build → review, stopping only for merge and push, and
asked to continue in a fresh session. Next step: run spec self-review, then
`superpowers:writing-plans`.

Where this document and the earlier ones disagree, this one wins.

---

## 1. Intent

Give the three existing pages the look of the owner's reference image: icon
headers, gradient rules, an italic hero number with speed lines, coloured
labels, and a zone strip on HEART.

### Owner decisions (verbatim intent)

- **Keep configurable slots, and keep today's data sets and page shapes**
  (option "B"). The fields, defaults, the 9 slots, the ⚙ menu, units and
  recording do not change. No laps table and no time-in-zone page: those
  were in the reference image but are out of scope.
- **Italic big numbers, matching the mockup.**
- "Looks good" to the mockups, with one note: the HTML mockup had numbers
  overlapping sections. The app must never overlap. Fit is enforced by tests,
  as today.

### Success criteria

1. All three pages match §3, with no field, label or value overlapping any
   other element or region, proven by `FitTest`-style measurement on `venusq`.
2. The hero value (SKATE big slot, HEART band) uses the italic font whenever
   the value fits it, and falls back to the upright number fonts otherwise.
3. Release-build memory stays within budget. Measured: the italic font costs
   about 2.6 KB when loaded.
4. Nothing outside the visual layer changes behaviour. The existing suite
   (153 tests) still passes, updated only where it pins visual positions.

---

## 2. The italic hero font (measured 2026-12-05)

- **Source:** Roboto Condensed Italic, variable font, **ExtraBold Italic**
  instance, from the official Google Fonts repository:
  `https://github.com/google/fonts/raw/main/ofl/robotocondensed/RobotoCondensed-Italic%5Bwght%5D.ttf`
  - Licence: SIL Open Font License 1.1, which allows bundling.
  - `ofl/robotocondensed/OFL.txt` ships next to the generated font, under
    `resources/fonts/`.
  - The TTF itself is **not** committed; only the generated bitmap font is.
- **Glyphs:** `0123456789.:-` and space only, rendered at **92 px**. The line
  box is fitted to the digits (line height 73).
- **Generator:** `tools/make_bmfont.py` (Appendix A), standard library plus
  Pillow, run with `.venv/bin/python -I`. It writes `heroItalic.fnt`
  (BMFont text format) and `heroItalic.png` (sheet 633 × 73, RGBA).
  - Resource: `resources/fonts/fonts.xml` →
    `<font id="HeroItalic" filename="heroItalic.fnt" antialias="true"/>`.
  - Both builds need it, so it goes in the main `resources/`.
- **Measured on `venusq` (probe build, SDK 9.3.0):**

  | Check | Result |
  |---|---|
  | Compiles for `venusq` and `venusqm` at `-l 3` | Yes |
  | Memory after `loadResource` | 2,576 bytes |
  | `getFontHeight` | 73 (upright `FONT_NUMBER_THAI_HOT` is 75) |
  | `"199.8"` | 206 px (hero width 220: fits) |
  | `"24.3"` | 161 px |
  | `"10:00"` | 206 px |
  | `"0.0"` | 116 px |
  | `"--"` | 70 px |
  | `"9:59:59"` | **277 px: does not fit**, falls back to upright |

- **Hero font list** becomes `[HeroItalic, FONT_NUMBER_HOT, FONT_NUMBER_MEDIUM]`.
  `Fonts.pick` already picks the first font that fits. The italic font is
  loaded once (in `onLayout`), not per frame.
- DUO and footer values stay upright, as in the mockup.

---

## 3. Visual design

The colours are new `Theme` constants. Every gradient is drawn as solid colour
segments, because the screen is 16-bit with no alpha blending.

### 3.1 Header (all pages)

- **Left:** a page icon and the page title.
  - SKATE: an inline skate, cyan `0x2EC4D6`.
  - STATS: three bars, blue `0x3B9BF5`.
  - HEART: a heart, green `0x4CD964`.
- **Right:** a small GPS dot (radius about 4, coloured as now), then the
  elapsed time.
- PAUSED, AUTOPAUSE and low battery still replace the title text in their
  colours. The icon stays.
- Icons are small PNGs, about 18 × 18, generated reproducibly by a script
  (like `make_launcher_icon.py`), or drawn with `fillPolygon`/`fillCircle`.
  The plan picks whichever is cheaper in memory and code.

### 3.2 Gradient rules

A 2 px rule under the header, and one at the bottom of the top region.

| Page | Under the header | Bottom of the top region |
|---|---|---|
| SKATE | cyan → green `0x2ECC71` | cyan → yellow `0xF1C40F` |
| STATS | cyan → blue → orange `0xFF7A33` → yellow | the same |
| HEART | green → cyan | — (the band is the boundary) |

`Theme.blend(a, b, t)` is a pure function that interpolates RGB per channel and
is unit-tested. A rule is drawn as about 16 segments.

### 3.3 SKATE (HERO kind)

- **Hero value:** italic. It sits higher than today, with the unit line
  underneath (for example "KM/H"). A field with no unit shows its title in
  that line instead.
  - Exact y positions come from `LayoutGeometry` and are proven by tests:
    value above label, label above the rule, nothing overlapping.
- **Speed lines:** three tapered dark-teal bars (`0x0E5960`, darker toward the
  edge) on each side of the hero value, vertically centred on it. They are
  clipped so they never touch the value: their inner end stops at the value's
  measured left and right edges minus a gap.
- **Footer:** three cells. The value sits on top; the short slot label
  underneath is coloured by field kind (§3.6).
- **Dividers:** yellow `0xF1C40F`.

### 3.4 STATS (DUO kind)

- **Top cells:** value (upright), then the field's title, then its unit on a
  third line (for example `33.1` / `MAX SPEED` / `KM/H`). A field with no unit
  has no third line, and the value and title are centred instead.
  - Needs per field: a **title** (uppercase, ≤ 108 px in `FONT_XTINY`,
    measured) and a **unit** string, which may be empty and follows the unit
    setting.
  - This replaces the DUO label rule from pages-v2 §6, so "TOP" becomes
    "MAX SPEED".
- **Top divider:** orange.
- **Footer:** as on SKATE.

### 3.5 HEART

- **Band:** unchanged. Zone colour, "ZONE n", and the heart rate, now in the
  italic hero font.
- **Zone strip:** a 6 px strip directly under the band, with five equal
  segments in the zone colours. The current zone's segment is outlined in
  white. Zone 0 or no reading: no outline.
- **Footer:** Average HR and Max HR. The labels are red, with a small heart
  icon left of each label (the cells are 112 px wide).

### 3.6 Field accent colours (small-slot labels)

| Kind | Fields | Colour |
|---|---|---|
| Speed and distance | Speed, Distance, Avg speed, Max speed, Pace | cyan `0x2EC4D6` |
| Heart | Heart rate, Max HR, Avg HR, HR zone | red `0xFF4D5E` |
| Time | Time of day | yellow `0xF1C40F` |
| Laps | Lap time, Lap distance, Lap avg speed | blue `0x3B9BF5` |
| Energy | Calories | orange `0xFF7A33` |
| Technique | Push cadence, Max push cadence, Glide, Push index, Balance | purple `0xB388FF` |

`Fields.accentColor(id) as Number` is pure and tested for every id.

---

## 4. What does not change

Fields and their ids, the nine slots and their defaults, page kinds and
shapes, the ⚙ menu, phone settings, distance units, the layout migration,
recording, live data, the fake data, and release isolation.

---

## 5. Testing

**Unit tests:**
- `Theme.blend` at t = 0, 0.5 and 1.
- `Fields.accentColor` for every id.
- The DUO title and unit for every field, both unit systems: the title fits
  108 px and the unit fits the cell.
- **Fit:**
  - every field's widest value in the hero, through the new font list;
  - italic chosen for `"199.8"`, upright fallback for `"9:59:59"`;
  - the new hero, unit-line and speed-line geometry never overlap;
  - the header icon, title and time never overlap at a 10 h timer;
  - the HEART zone strip sits between the band and the footer.
- **Render:** every page with every field in every slot, under every scenario
  (as today); HEART at every zone.
- **Memory:** release-build peak on `venusq` noted in the walkthrough.

**Walkthrough:** a new section comparing each page with the reference image.

---

## Appendix A — `tools/make_bmfont.py` (as used in the probe)

```python
"""Render a digits-only BMFont (.fnt text + .png) from a TTF for Connect IQ.
Usage: make_bmfont.py FONT.ttf OUT_DIR NAME PIXEL_SIZE [VARIATION_NAME]"""
import sys
from PIL import Image, ImageDraw, ImageFont

ttf, out_dir, name, size = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
variation = sys.argv[5].encode() if len(sys.argv) > 5 else None
chars = "0123456789.:- "
font = ImageFont.truetype(ttf, size)
if variation:
    font.set_variation_by_name(variation)
pad = 2
# Fit the line box to the digits so VCENTER centres on what is drawn.
top = min(font.getbbox(c)[1] for c in "0123456789")
bottom = max(font.getbbox(c)[3] for c in "0123456789")
line_h = bottom - top + pad * 2
ascent = line_h
glyphs = []
for ch in chars:
    l, t, r, b = font.getbbox(ch)
    adv = round(font.getlength(ch))
    w = max(1, r - l) + pad * 2
    h = max(1, b - t) + pad * 2
    glyphs.append((ch, l, t, w, h, adv))
sheet_w = sum(g[3] for g in glyphs) + len(glyphs)
sheet_h = max(g[4] for g in glyphs)
img = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)
x = 0
lines = []
for ch, l, t, w, h, adv in glyphs:
    draw.text((x + pad - l, pad - t), ch, font=font, fill=(255, 255, 255, 255))
    lines.append(f"char id={ord(ch)} x={x} y=0 width={w} height={h} xoffset={l - pad} yoffset={t - top} xadvance={adv} page=0 chnl=15")
    x += w + 1
img.save(f"{out_dir}/{name}.png")
with open(f"{out_dir}/{name}.fnt", "w") as f:
    f.write(f'info face="{name}" size={size} bold=1 italic=1 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1\n')
    f.write(f"common lineHeight={line_h} base={ascent} scaleW={sheet_w} scaleH={sheet_h} pages=1 packed=0\n")
    f.write(f'page id=0 file="{name}.png"\n')
    f.write(f"chars count={len(glyphs)}\n")
    f.write("\n".join(lines) + "\n")
print(f"{name}: size {size}, line {line_h}, sheet {sheet_w}x{sheet_h}")
```

Invocation used:

```bash
.venv/bin/python -I tools/make_bmfont.py RobotoCondensed-Italic.ttf resources/fonts heroItalic 92 "ExtraBold Italic"
```

Download the TTF into a fresh scratch directory, not the repo, and pass its
path. Note: `"9:59:59"` overflows the 220 px hero width; that is expected,
and the font list falls back to upright.
