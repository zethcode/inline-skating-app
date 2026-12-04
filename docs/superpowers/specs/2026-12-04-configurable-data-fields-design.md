# Configurable Data Fields — Design

**Date:** 2026-12-04
**Builds on:** `docs/superpowers/specs/2026-12-04-views-first-prototype-design.md`
(the views-first addendum, including its §8), which amends
`docs/2026-08-28-inline-skating-app-design.md`.
**Status:** Approved in brainstorming, pending written-spec review

Where this document and the earlier ones disagree, this one wins. Everything it
does not name is unchanged.

---

## 1. Intent

Let the owner choose what each data-page slot shows, from a larger set of
fields, both on the watch and from the Garmin Connect phone app.

Real recording is out of scope. This work is built on fake data, like the views
prototype, so that the coming `LiveSource` is written once, against the full
field list.

### Success criteria

1. The two data pages keep their layout: one big slot and three small slots
   each, so 8 slots in all.
2. Each of the 8 slots can show any of the 19 fields in §3.
3. The choice can be edited on the watch, from the Start screen (§4), and in the
   Garmin Connect phone app. Both edit the same 8 settings.
4. Every field's widest value fits every slot without clipping, after the font
   steps down (§5.2). This is enforced by tests, not by eye.
5. A missing or invalid saved value never breaks a page: the slot falls back to
   its default.

### Non-goals

- Adding, removing, or reordering pages. There are always exactly two.
- Editing fields during a session. Settings open from the Start screen only.
- Any real sensor, recording, or FIT code.

---

## 2. Decisions taken in brainstorming

| Decision | Choice | Reason |
|---|---|---|
| How much control | Pick a field per slot (option A) | Matches Garmin's own data screens; no page management |
| Phone editing | Yes, via Connect IQ settings | Comes nearly free from the same properties |
| Where the watch menu opens | Start screen only | Nothing changes mid-skate; no conflict with in-session buttons |
| Storage | One property per slot, 8 in total | One source of truth; named dropdowns on the phone |
| HR zone | Included; adds the `UserProfile` permission | Needs the profile's HR zones |

The permission list in spec §1 and plan Global Constraints becomes:
`Positioning`, `FitContributor`, `Sensor`, `UserProfile`.

---

## 3. Fields

### 3.1 The 19 fields

IDs 0–7 already exist and keep their numbers. **IDs are stored in settings, so
they are frozen. New fields only ever take new IDs; a retired field leaves its
ID unused.** Renumbering would silently swap fields on the watch.

| ID | Field | Value | Source of the value |
|---|---|---|---|
| 0 | Speed | km/h or mph | Source |
| 1 | Distance | km or mi | Source |
| 2 | Heart rate | bpm | Source |
| 3 | Average speed | km/h or mph | Source |
| 4 | Push cadence | pushes/min | Source (phase 2) |
| 5 | Glide | % | Source (phase 2) |
| 6 | Push index | 0–100, never watts | Source (phase 2) |
| 7 | Balance L:R | `48:52` | Source (phase 2) |
| 8 | Max speed | km/h or mph | Source — `Activity.Info.maxSpeed` |
| 9 | Pace | `M:SS` per km or mi | Worked out from speed (§3.2) |
| 10 | Max HR | bpm | Source — `Activity.Info.maxHeartRate` |
| 11 | Average HR | bpm | Source — `Activity.Info.averageHeartRate` |
| 12 | HR zone | 0–5 | Source (§3.2) |
| 13 | Lap time | `M:SS` or `H:MM:SS` | AppModel (§3.3) |
| 14 | Lap distance | km or mi | AppModel (§3.3) |
| 15 | Lap average speed | km/h or mph | AppModel (§3.3) |
| 16 | Calories | kcal | Source — `Activity.Info.calories` |
| 17 | Time of day | `14:05` or `2:05` | Source — the watch clock |
| 18 | Max push cadence | pushes/min | Source (phase 2) |

"Source" means the `Source` contract from the addendum (§5.2). `FakeSource`
fills these fields now, and `LiveSource` will fill them later. Average HR was
already in the `Snapshot` for the summary; it now also becomes a field.

### 3.2 Value rules

- **Pace** is `M:SS` per km, or per mile when the watch uses statute units. It
  shows `--` below 0.5 m/s (stopped or near it) and when the pace would exceed
  59:59.
- **HR zone** comes from `UserProfile.getHeartRateZones(HR_ZONE_SPORT_GENERIC)`.
  That call returns six boundaries, from the zone-1 floor up to max HR. Below the
  zone-1 floor shows `0`: that is a real reading, not a missing value. At or
  above the top boundary shows `5`. No heart rate shows `--`. The newer
  `getHeartRateZones2` needs API 5.2.2, above the Venu Sq's 3.3.6, so it is not
  used.
- **Time of day** uses the watch's own 12 or 24 hour setting
  (`System.getDeviceSettings().is24Hour`). There is no AM/PM, because the number
  fonts have no letters.
- **Max push cadence** shows `--` until phase 2, like the other technique
  metrics.

### 3.3 Lap values

`AppModel` already counts laps. On each accepted lap it records the elapsed
time and distance at that moment. After every fill, it sets:

- `lapElapsedMs` = elapsed − elapsed at lap start
- `lapDistance` = distance − distance at lap start
- `lapAvgSpeed` = lap distance ÷ lap time, or null when lap time is 0

Before the first lap, the lap is the whole session. When elapsed or distance is
null, the lap value that depends on it is null too. This does not depend on the
source, so `LiveSource` gets lap values for free.

### 3.4 Labels

Each field has three strings:

| String | Used in | Constraint |
|---|---|---|
| Name | Watch menu and phone dropdown ("Lap distance") | None |
| Big-slot label ("LAP DISTANCE KM") | Above the big value | Fits the screen width minus insets |
| Small-slot label ("LAP DST") | Above a small value | Must fit 70 px in `FONT_XTINY` |

The exact small-slot wording is settled by measurement during planning, as
"AVG" was. Speed-type big-slot labels carry the unit, as SPEED KM/H already
does.

---

## 4. Watch menu

It uses `WatchUi.Menu2` (API 3.0+), so it looks and scrolls like the watch's own
settings: swipe to scroll, tap to select.

```
Start screen
  └─ tap ⚙ (top-left)  — or hold the bottom button
      Data fields
        ├─ SKATE page        ›
        ├─ TECH page         ›
        └─ Reset to defaults
            <page>
              ├─ Big     <current field>   ›
              ├─ Left    <current field>   ›
              ├─ Middle  <current field>   ›
              └─ Right   <current field>   ›
                  <slot> — choose a field
                    ✓ <current>  … all 19, grouped
```

- Each row's sublabel shows the slot's current field.
- Choosing a field writes its property at once and returns to the page menu.
- The bottom button steps back one level; from the top level it returns to the
  Start screen.
- **Reset to defaults** asks for confirmation (`WatchUi.Confirmation`), then
  restores the defaults in §5.1.
- **The ⚙ tap target is the guaranteed way in.** Holding the bottom button is
  wired as well, through `onMenu`. But on the Start screen a short bottom press
  exits the app, and the views review flagged that a hold may arrive as a short
  press first. The walkthrough checks which one wins on the device; if the hold
  exits, it is removed.
- The same field may sit in two slots. This is allowed, not blocked.
- Picker order is grouped, and is independent of IDs: speed (Speed, Max speed,
  Average speed, Pace, Distance), heart rate (Heart rate, Max HR, Average HR, HR
  zone), laps (Lap time, Lap distance, Lap average speed), technique (Push
  cadence, Max push cadence, Glide, Push index, Balance L:R), other (Calories,
  Time of day).

---

## 5. Layout and storage

### 5.1 Settings

There are 8 `number` properties in the main `resources/` folder, because both
builds need them:

| Property | Default |
|---|---|
| `Page0Hero`, `Page0Slot0`, `Page0Slot1`, `Page0Slot2` | Speed, Distance, Heart rate, Average speed |
| `Page1Hero`, `Page1Slot0`, `Page1Slot1`, `Page1Slot2` | Push cadence, Glide, Push index, Balance L:R |

- `settings.xml` exposes all 8 as list settings (dropdowns) in the phone app,
  using the field names from §3.4.
- **Reading:** a missing property, a non-number, or an ID outside 0–18 falls back
  to that slot's default.
- **Applying:** changes from either the watch or the phone take effect the next
  time the pages are built, which happens on returning to the Start screen.
- The prototype-only `FakeScenario` and `FakeTenX` settings stay in
  `resources-prototype/`.
- `Pages.all()` stops being a constant. It builds the two `PageSpec`s from the
  8 settings, through a pure function that takes the 8 raw values, so it can be
  tested without touching properties.

### 5.2 Fonts step down to fit

A slot draws its value in the first font of its role's list that is wide enough
for the string:

| Slot | Font list, largest first |
|---|---|
| Big | `FONT_NUMBER_THAI_HOT` → `FONT_NUMBER_HOT` → `FONT_NUMBER_MEDIUM` |
| Small | `FONT_NUMBER_MILD` → `FONT_MEDIUM` |

The choice is a pure function of the string's width in each font and the slot
width. The view measures with `dc.getTextWidthInPixels`. That is a per-frame
cost at 1 Hz, accepted for 8 strings at most.

If a field's widest value does not fit even the smallest font, that is a build
failure in `FitTest`, not a runtime clip.

---

## 6. Architecture changes

| Module | Change |
|---|---|
| `Snapshot` | New nullable fields: `maxSpeed`, `maxHeartRate`, `hrZone`, `calories`, `timeOfDayMin` (minutes since midnight), `maxPushCadence`, `lapElapsedMs`, `lapDistance`, `lapAvgSpeed`. `clearMeasurements()` covers all of them. |
| `Format` | `pace(mps, statute)`, `timeOfDay(minutes, is24Hour)` |
| `Fields` | IDs 8–18; `COUNT` = 19; `nameId`, `heroLabelId`, `slotLabelId` replace `labelId`; `value` gains an `is24Hour` argument; `pickerOrder()` |
| `HrZones` (new, pure) | `zoneFor(hr as Number?, bounds as Array<Number>?) as Number?` |
| `FieldSettings` (new) | `slotIds(raw as Array) as Array<Number>`: applies defaults and validation; reads and writes properties |
| `Pages` | `fromSettings(ids as Array<Number>) as Array<PageSpec>` |
| `AppModel` | Lap-start bookkeeping and lap values (§3.3); rebuilds pages on request |
| `FakeSource` | Fills every new Source field in every scenario; `extremes` gives each field its widest value |
| `LayoutGeometry` / `Fonts` | Font lists per slot role; pure `fitFont(widths, maxWidth)` |
| `DataPageView` | Uses the font step-down and the new labels |
| `StartView` / `StartDelegate` | ⚙ target and its hit-test; `onMenu` opens the menu |
| `FieldMenus` (new) | The three `Menu2` levels and their delegates |
| `manifest.xml` | Adds the `UserProfile` permission |

The release build's base `Source` still reports nothing, so all 19 fields show
`--` there.

---

## 7. Testing

**Unit tests:**
- `Format.pace` at speed, at 0, just under 0.5 m/s, and past 59:59, in both
  units.
- `Format.timeOfDay` in 24-hour and 12-hour, including midnight and noon.
- `HrZones.zoneFor` below zone 1, on each boundary, above max, with null HR, and
  with null bounds.
- Lap values: before any lap, after one lap, after two laps, and with null
  elapsed or distance.
- `FieldSettings.slotIds`: defaults when empty; an out-of-range value, a
  negative value, and a wrong type each fall back for that slot only.
- **The ID freeze:** a table test pins every ID to its field, so a renumbering
  fails.
- `pickerOrder()` contains every ID exactly once.

**Fit tests:** the widest value of each of the 19 fields in both slot roles,
after step-down; every small-slot label within 70 px; every big-slot label
within the screen width.

**Render tests:** both pages with every field in every slot, under all five
scenarios; the menu root, a page menu, and the picker built without error.

**Walkthrough additions** (`docs/prototype-walkthrough.md`):
- Open the menu with ⚙, and by holding the bottom button. Record whether the
  hold exits the app.
- Change a slot on the watch and see it on the data page.
- Change a slot in the phone app (or the simulator's app-settings editor) and
  see it on the next Start screen.
- Reset to defaults: confirm restores; cancel changes nothing.

---

## 8. Refinements found while planning (2026-12-04)

Measured or compiled on `venusq` with SDK 9.3.0. Where these differ from §1–§7,
this section wins.

- **Small-slot labels** (each within 70 px in `FONT_XTINY`): SPEED, DIST, HR,
  AVG, CAD (push cadence), GLIDE, PUSH, L:R, TOP (max speed), PACE, TOP HR (70),
  AVG HR (70), ZONE, LAP, LAP D, LAP SP (67), KCAL, CLOCK (64), PK CAD (70).
  "MAX HR" (74), "LAP DIST" (85), "LAP AVG" (81) and "TOP CAD" (83) were too wide.
- **Lap time of 10 hours or more drops its seconds** (`10:00`). `10:00:01` is
  76 px even in the smallest slot font; `9:59:59` steps down and fits (65 px).
- **Pace has no 59:59 cut-off.** The 0.5 m/s floor already caps the slowest pace
  shown at 33:20 /km and 53:39 /mi, so a separate check could never fire.
- **Font step-down** is `Fonts.pick(dc, text, fonts, maxWidth)`, which measures
  with the real `Dc`. `FitTest` calls the same function, so the test checks
  exactly what the view draws. It replaces §6's separate pure `fitFont`.
- `LayoutGeometry.Hero` gains `heroMaxWidth` (220) and `slotMaxWidth` (70);
  `LayoutGeometry.Start` holds the ⚙ position and its corner hit area.
- `StartDelegate` takes the `StartView`, so a tap can ask whether it hit the ⚙.
- A phone edit applies immediately on the Start screen (`onSettingsChanged`
  reloads the pages while IDLE), and otherwise at the next Start screen.
- `Array.lastIndexOf` does not exist at API 3.3; tests count occurrences instead.
