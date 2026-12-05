# Pages v2 — STATS, HEART, and distance units — Design

**Date:** 2026-12-05
**Builds on:** `docs/superpowers/specs/2026-12-04-configurable-data-fields-design.md`
and `docs/superpowers/specs/2026-12-05-real-recording-design.md`
**Status:** Agreed with the owner in brainstorming (layout picked from browser
mockups); written and built in auto mode at the owner's request. Decisions
taken on the owner's behalf are in §6.

Where this document and the earlier ones disagree, this one wins.

---

## 1. Intent

The owner tried the data-fields menu in the simulator and asked for three
changes:

1. Make their chosen layout the default.
2. Give the second page a different shape: two values on top, three below.
3. Add a third page for heart rate and HR zone, colour-coded by zone.

They also asked for distance units as an app setting: km by default, with miles
as the alternative.

### Success criteria

1. There are three pages:
   - **SKATE** keeps its layout and uses the owner's defaults.
   - **STATS** shows two medium values over three small ones.
   - **HEART** is a fixed heart-rate page on a band coloured by HR zone.
2. Every STATS slot is configurable on the watch and in the phone app. The
   slot count goes from 8 to 9.
3. Distance units are an app setting. The default is km; miles is the other
   choice. It can be changed on the watch and in the phone app, and the watch's
   own unit setting is no longer consulted.
4. Every field still fits every slot, and the new STATS cells are included in
   that guarantee.

---

## 2. Pages

| # | Title | Kind | Default content |
|---|---|---|---|
| 1 | SKATE | HERO: 1 big + 3 small | Speed · Distance, Heart rate, Time of day |
| 2 | STATS | DUO: 2 medium + 3 small | Max speed, Pace · Average speed, Lap distance, Lap time |
| 3 | HEART | HEART: fixed | HR on a zone band · Average HR, Max HR |

**SKATE defaults are the owner's choices**, read from the simulator's settings
file on 2026-12-05: Speed; Distance, Heart rate, Time of day.

**STATS defaults:**
- Max speed and Pace are the owner's picks.
- Average speed, Lap distance and Lap time are the owner-approved
  suggestions, replacing Max HR and Average HR now that HEART shows those.

### 2.1 STATS (DUO)

- The top region (the old hero region) splits into two cells, each
  `(width − 2 × inset) / 2` wide: 112 px on venusq, giving 108 px for a value.
- Values step down through `NUMBER_HOT → NUMBER_MEDIUM → NUMBER_MILD`.
  `FitTest` proves every field's widest value fits.
- A cell's label is the field's big-slot label when that label fits 108 px,
  and its short small-slot label otherwise. For example, Max speed reads "TOP"
  and Pace reads "PACE /KM".
- The three bottom cells are unchanged.

### 2.2 HEART

- The top region fills with the current zone's colour:

  | Zone | Colour |
  |---|---|
  | No HR reading | `0x222222` |
  | Zone 0 (below zone 1) | `0x3A3A3A` |
  | 1 | `0x8E8E8E` grey |
  | 2 | `0x1E88E5` blue |
  | 3 | `0x43A047` green |
  | 4 | `0xFB8C00` orange |
  | 5 | `0xE53935` red |

- On the band, "ZONE n" sits over the heart rate. The text is black on zones
  1–5 and white on zone 0 or no reading, and it reads `--` with no HR.
- Below the band are two cells, Average HR and Max HR, using the short labels
  "AVG HR" and "TOP HR".
- HEART is fixed: it takes no slot settings and is not in the ⚙ menu.

### 2.3 Slots and settings

There are nine slot properties, in this order:

`Page0Hero, Page0Slot0, Page0Slot1, Page0Slot2, Page1Hero, Page1Hero2,
Page1Slot0, Page1Slot1, Page1Slot2`

- `Page1Hero2` (STATS top right) is new.
- Existing keys keep their names, so values saved before this change still
  read; a missing `Page1Hero2` reads as its default (Pace).
- The phone app gains one dropdown, and the STATS titles are renamed from
  "TECH".
- The ⚙ menu's STATS page lists five rows: Top left, Top right, Left, Middle,
  Right.

---

## 3. Distance units

- New property `DistanceUnits`: 0 = km (default), 1 = miles. Any other value
  reads as km.
- Phone app: a "Distance units" dropdown.
- ⚙ menu: a "Distance units" row shows the current choice; tapping it toggles.
- The data pages, Paused and Summary all read the app setting. The new choice
  applies from the next page shown, like every other setting.
- "Reset to defaults" resets data fields only; units stay as chosen.
- This replaces the original spec §10 rule ("units are not a setting; follow
  the watch"), at the owner's request.

---

## 4. Test isolation (found while building)

The unit-test build has the same app id as the prototype, so the simulator
gives both the same saved settings.

- A test that relied on the default layout without resetting it
  (`testPagesWrapBothWays`) failed once the owner had saved a layout.
- Shared model fixtures now reset the slot settings first.
- Running the tests resets the simulator's data-field settings to defaults.
  The README and walkthrough say so.

---

## 5. Testing

**Unit tests:**
- Units: `statuteFrom` for every input, the round-trip through the property,
  reset leaves units alone, and the menu row toggles and relabels.
- Geometry: the DUO cell width, centres and value line; every field fits a DUO
  cell after step-down; the DUO value sits between the label and the rule; the
  HEART band text fits.
- Zone colours and text colour for every zone, including null and nonsense
  values.
- Pages:
  - the defaults are the owner's layout;
  - three pages of the right kinds and contents;
  - HEART ignores the slot settings;
  - the slots per page;
  - the STATS menu has five rows with the right sublabels.
- Updated: 9-slot validation, page wrap across three pages, the root menu
  order, and every field rendered in every slot on all three pages; HEART is
  rendered at every zone.

**Walkthrough:** a new §8 covering the page order, defaults, HEART colours per
scenario, the units toggle, the five-row STATS menu, reset, and the nine phone
dropdowns.

---

## 6. Decisions taken on the owner's behalf

| Decision | Reason | Cost if wrong |
|---|---|---|
| Page 2 renamed STATS | It no longer shows technique metrics; the owner did not name it | A string change |
| DUO label rule (big label if it fits, else short) | Big labels like "MAX SPEED KM/H" are 166 px and do not fit 108 px | A third label set if "TOP" reads poorly |
| HEART is fixed, not configurable | It is a purpose-built view; YAGNI | Making it configurable later is additive |
| Zone 0 and no-HR bands are dark with white text | Distinguishes "below zone 1" from "no reading" without a sixth colour | Colour tweaks |
| Units toggle in the root ⚙ menu, not per page | One setting, one place | — |
| Reset keeps units | Units are a preference, not a data-field layout | One line to change |
| Tests reset the simulator's settings | The shared app id makes isolation impossible otherwise | The owner re-picks after running tests |
