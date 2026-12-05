# Restyle — Design

**Date:** 2026-12-05
**Builds on:** `docs/superpowers/specs/2026-12-05-pages-v2-design.md` (three pages,
nine slots, units)
**Status:** The design was agreed with the owner in brainstorming, from their
reference image and browser mockups. Self-reviewed on 2026-12-05 against
measurements on `venusq` (§6 lists what the review settled on the owner's
behalf). The owner chose **auto mode** for spec → plan → build → review,
stopping only for merge and push.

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
   (153 tests) still passes, updated only where it pins visual positions or
   the labels this restyle replaces.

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
  (BMFont text format) and `heroItalic.png` (sheet 633 × 73, RGBA), and
  prints how far the ink leans past the glyph advances: **1 px left, 3 px
  right**. `Fonts.HERO_INK_LEFT` and `Fonts.HERO_INK_RIGHT` record those
  numbers. They are not visible to `getTextWidthInPixels`, so the speed-line
  gap (§3.3) must exceed them, which a test asserts.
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
  | `"9:59:59"` | **277 px: does not fit**, falls back to upright (`FONT_NUMBER_HOT`: 132 px) |

  Other heights measured on `venusq`: `FONT_XTINY` (and `FONT_MEDIUM`) 26,
  `FONT_NUMBER_MILD` 35, `FONT_NUMBER_MEDIUM` 47, `FONT_NUMBER_HOT` 57.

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
- **Right:** a small GPS dot (radius 3, coloured as now), then the elapsed
  time. The time is right-aligned at `w − inset − 4`; the dot sits 3 px left
  of the time's measured width, so it follows the time as it grows.
- PAUSED, AUTOPAUSE and low battery still replace the title text in their
  colours. The icon stays.
- **Icons are drawn** with `fillPolygon`, `fillCircle` and `fillRectangle`
  inside a 14 × 14 box at the left inset; the title starts 4 px after it.
  Drawing costs no resource memory and takes the page colour from `Theme`.
- Fit, measured: the widest title, "AUTOPAUSE" (114 px), ends at x = 140;
  with a 10-hour timer ("10:59:00", 76 px) the dot starts at x = 143. The
  header test proves title + 3 px ≤ dot for every title.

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
  underneath:
  - Speed shows its unit alone ("KM/H" / "MPH"), as in the mockup.
  - Any other field with a unit shows its title and unit ("AVG SPEED KM/H",
    "HEART BPM"), so the four speed fields stay distinguishable.
  - A field with no unit shows its title ("LAP TIME").
  - Positions on 240 × 240, from `LayoutGeometry`: value centred at y = 81
    (box 45–118), unit line at y = 133 (box 120–146), rule at 154. Tests
    prove value above line, line above the rule, nothing overlapping.
- **Speed lines:** three tapered dark-teal bars on each side of the hero
  value, centred on it at offsets −16, 0 and +16 px.
  - Each bar is four solid steps, 4 → 1 px tall (the middle bar 5 → 2),
    from `0x0E5960` at the inner end to `0x06282B` at the screen edge.
  - The middle bar runs from the inset to the inner end; the outer bars are
    a third shorter, starting further in.
  - The inner end stops **6 px** short of the value's measured edge on each
    side (more than the 3 px ink overhang). A side shorter than 8 px is not
    drawn, so "199.8" (206 px wide) shows no lines.
- **Footer:** three cells. The value sits on top; the short slot label
  underneath is coloured by field kind (§3.6). On 240 × 240 the value is
  centred at y = 179 (box 162–197, in `FONT_NUMBER_MILD`) and the label at
  y = 210 (box 197–223), clear of the page dots (230–236).
- **Dividers:** yellow `0xF1C40F`.

### 3.4 STATS (DUO kind)

- **Top cells:** value (upright, `duoList` as today), then the field's title,
  then its unit on a third line (for example `33.1` / `MAX SPEED` / `KM/H`).
  A field with no unit has no third line, and the value and title are
  centred instead.
  - Positions on 240 × 240: with a unit, value 70 (box 42–99), title 112
    (99–125), unit 138 (125–151); without, value 83 (55–112) and title 125
    (112–138). The region is 40–154.
  - This replaces the DUO label rule from pages-v2 §6, so "TOP" becomes
    "MAX SPEED".
- **Titles and units** (titles measured ≤ 108 px in `FONT_XTINY`; the hero
  line uses the same strings):

  | Field | Title | Unit (km / miles) |
  |---|---|---|
  | Speed | SPEED | KM/H / MPH |
  | Distance | DISTANCE | KM / MI |
  | Heart rate | HEART | BPM |
  | Average speed | AVG SPEED | KM/H / MPH |
  | Push cadence | CADENCE | PUSH/MIN |
  | Glide | GLIDE | % |
  | Push index | PUSH IDX | — |
  | Balance | BALANCE | L:R |
  | Max speed | MAX SPEED | KM/H / MPH |
  | Pace | PACE | MIN/KM / MIN/MI |
  | Max HR | MAX HR | BPM |
  | Average HR | AVG HR | BPM |
  | HR zone | HR ZONE | — |
  | Lap time | LAP TIME | — |
  | Lap distance | LAP DIST | KM / MI |
  | Lap average speed | LAP AVG | KM/H / MPH |
  | Calories | CALORIES | KCAL |
  | Time of day | CLOCK | — |
  | Max push cadence | MAX CAD | PUSH/MIN |

  "HEART RATE" (115 px), "PUSH INDEX" (114), "TIME OF DAY" (119), "MAX
  CADENCE" (136) and "LAP DISTANCE" (136) were measured too wide.
- **Top divider:** orange.
- **Footer:** as on SKATE.

### 3.5 HEART

- **Band:** unchanged (40–154). Zone colour, "ZONE n", and the heart rate,
  now in the italic hero font (box 80–153).
- **Zone strip:** a 6 px strip directly under the band (154–160), where the
  rule would be, with five equal segments in the zone colours, 2 px apart,
  across the inset width. The current zone's segment is outlined in white.
  Zone 0 or no reading: no outline. The footer values start at 162, below it.
- **Footer:** Average HR and Max HR, laid out like the other footers. The
  labels are red, with a small heart icon (10 px) 3 px left of each label;
  icon and label are centred together in the 112 px cell.
- **Footer divider:** the existing grey rule, so the zone colours stay the
  only colour on the page besides red labels.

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
recording, live data, the fake data, and release isolation. The page dots
and the LAP banner stay as they are; the banner is a two-second overlay on
the top region and is the one thing drawn over other content on purpose.

The big-slot labels (`Hero*` strings and `Fields.heroLabelId`) are replaced
by the title and unit strings above and are removed.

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

## 6. Decisions taken in self-review (owner's behalf)

| Decision | Reason | Cost if wrong |
|---|---|---|
| Hero line: Speed shows its unit alone; other fields show title + unit | "KM/H" alone cannot tell speed, average, max and lap average apart | One branch in the view |
| Titles shortened: HEART, PUSH IDX, CLOCK, MAX CAD, LAP DIST | The full names measured wider than 108 px | String changes |
| Icons drawn, not bitmaps | No resource memory; colours from `Theme`; reused for the HEART footer hearts | Art could be finer as PNGs |
| Header icon 14 px, GPS dot radius 3, time at `w − inset − 4` | "AUTOPAUSE" with a 10-hour timer must fit; this leaves exactly 3 px | A shorter status word |
| Speed lines skipped when a side would be under 8 px | A stub reads as a smudge, and never touching the value matters more | — |
| HEART footer divider stays grey | The page's colour comes from the zones | A colour constant |
| `Hero*` labels removed | Nothing uses them after the restyle | — |

## Appendix A — `tools/make_bmfont.py`

The probe's generator, extended in self-review to print the ink overhang.
The plan carries the final file.

Invocation:

```bash
.venv/bin/python -I tools/make_bmfont.py /path/to/RobotoCondensed-Italic.ttf resources/fonts heroItalic 92 "ExtraBold Italic"
# heroItalic: size 92, line 73, sheet 633x73, overhang left 1 right 3
```

Download the TTF into a fresh scratch directory, not the repo, and pass its
path. Note: `"9:59:59"` overflows the 220 px hero width; that is expected,
and the font list falls back to upright.
