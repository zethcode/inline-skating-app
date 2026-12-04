# Views-First Prototype — Design Addendum

**Date:** 2026-12-04
**Amends:** `docs/2026-08-28-inline-skating-app-design.md` (§6.2, §6.3, §9) and
`docs/superpowers/plans/2026-08-28-inline-skating-v1.md` (Tasks 3, 5, 9)
**Status:** Approved in brainstorming, pending written-spec review

The original spec remains the binding authority for everything this addendum
does not name. Where the two disagree, this addendum wins.

---

## 1. Intent

Build and tune every screen of the app in the simulator, driven by fake data,
**before** the recording logic exists, so that layout, legibility, and button
flow are settled by looking at them rather than by reasoning about them.

The prototype is not a throwaway. The views, layout geometry, page abstraction,
and state table are the shipping code. Exactly two classes are prototype-only —
`FakeSource` and `FakeController` — and they are compiled out of every release
build.

### Success criteria

1. All six screens (§3) render under every fake-data scenario (§5.3) on both
   `venusqm` and `venusq`, with no clipped text and `--` (never `0`) for absent
   values.
2. Every row of the input table (§4.2) behaves as specified in the simulator.
3. A release build from `monkey.jungle` contains no `FakeSource` or
   `FakeController` symbol.
4. The owner has worn the prototype build and judged the hero layout legible
   outdoors at arm's length.

### Non-goals

- Any `ActivityRecording`, `Sensor`, or `FitContributor` call. The prototype
  records nothing.
- User-configurable pages or fields. Two fixed pages.
- Round-screen support. `LayoutGeometry` is tested once against 260 × 260 for
  sanity only.

---

## 2. Prior art (researched 2026-12-04)

| Project | Relevance |
|---|---|
| [SK8TRACK](https://forums.garmin.com/developer/connect-iq/f/showcase/444210/sk8track-inline-skating-free) | Closest peer: 2 pages × 4 fields + lap overview; saves as Inline Skating and Connect/Strava classify it correctly. Validates the sport-constant approach. |
| [F3b Inline Skating+](https://apps.garmin.com/en-GB/apps/d9c59377-1142-4a0e-8831-ce42d48dbd66) | Paid incumbent (100K+ downloads). No public screen detail. |
| [Skating Pro](https://apps.garmin.com/pl-PL/apps/cea740c8-57f8-4fbc-a32b-efc48ee964bc) | Cadence shown only above 60 spm; auto-lap, auto-pause, dark mode. |
| [calugj/anysport](https://github.com/calugj/anysport) | Best open-source view reference: separate summary view, GPS banner, native START/BACK mapping. **GPL-3.0 — read for ideas, copy no code.** |
| [Forum: cadence in inline skating](https://forums.garmin.com/developer/connect-iq/i/bug-reports/cadence-for-inline-skating) | `currentCadence` reported null under `SPORT_INLINE_SKATING`. Supports computing push cadence ourselves (spec §7.1). |

Two findings changed this design: native Garmin activities stop via a
Resume / Save / Discard pause screen (adopted, §4), and no peer exposes a
technique page — the mocked page in §3 is the differentiator.

---

## 3. Screens

All screens are 240 × 240, black background, white numerals, drawn in code with
coordinates from `LayoutGeometry`.

| # | Screen | Content |
|---|---|---|
| 1 | **Start** | App title; GPS state (amber "searching — ok to start" → green "ready"); current HR; battery %; a "START ▸" hint beside the top button. |
| 2 | **Main data page** | Hero layout (§3.1): **speed** hero; distance, HR, average speed in the footer. |
| 3 | **Technique page** | Hero layout: **push cadence** hero; glide %, push index, L·R symmetry in the footer. All mocked until phase 2. |
| 4 | **Paused** | Amber "PAUSED" band with frozen elapsed time; three tap rows — Resume (green), Save, Discard (red); a footer line with distance and average speed. |
| 5 | **Discard confirm** | Built-in `WatchUi.Confirmation` with the existing `ConfirmDiscard` string. |
| 6 | **Saved summary** | "✓ SAVED"; time, distance, average speed, average HR, average push cadence (`--` until phase 2). |

### 3.1 Hero layout

Chosen over the spec's 2 × 2 grid so the primary value can be read in one glance
mid-stride.

| Region | Vertical extent (240 px) | Content |
|---|---|---|
| Header | 0 – 38 | Status dot + page name or "GPS" (left); elapsed time (right) |
| Hero | 40 – 154 | Label with units; one value in the largest `NUMBER_*` font that fits |
| Footer | 156 – 240 | Three equal cells, each label over value |

A page indicator (one dot per page) sits at the bottom centre. Footer cells are
inset from the left and right edges far enough to clear the Venu Sq's rounded
corners; the inset is a named constant in `LayoutGeometry`, not a literal in the
view.

Font choice is decided by a fit test (§6), not by eye: the hero uses the largest
numeric font in which the widest `extremes` value fits the hero width minus
padding; footer cells likewise. Fonts remain resources per spec §5.4.

The metric "push index" is labelled **PUSH IDX**, never "Power" or "W"
(spec §7.3).

---

## 4. Input flow

### 4.1 State machine — replaces spec §6.2

`STOPPED_PENDING` is removed. `PAUSED` is now the decision state: save and
discard are reachable only from it.

| From | Event | To | Side effect (real controller; the fake performs none) |
|---|---|---|---|
| IDLE | start | RECORDING | create + start session, enable pipeline |
| RECORDING | pause | PAUSED | `session.stop()` |
| PAUSED | resume | RECORDING | `session.start()` |
| RECORDING | lap | RECORDING | `session.addLap()` |
| PAUSED | save | SAVED | disable pipeline, write aggregates, `session.save()` |
| PAUSED | discard | DISCARDED | disable pipeline, `session.discard()` — only after confirmation |

Every other (state, event) pair returns null and is rejected. Auto-pause remains
a flag inside RECORDING (plan Task 11); it never shows the Paused screen and
never offers save or discard.

### 4.2 Input map — replaces spec §6.3

| Screen | Top button | Bottom button | Swipe | Tap |
|---|---|---|---|---|
| Start (IDLE) | Start | Exit app | — | — |
| Data pages (RECORDING) | Pause → Paused screen | Lap: vibrate + "LAP n" banner for 2 s | Next / previous page | — |
| Paused | Resume | Back to data pages, still paused | — | Resume / Save / Discard rows |
| Data pages (PAUSED) | Resume | Back to Paused screen | Next / previous page | — |
| Discard confirm | System Confirmation: No → Paused; Yes → discard and exit | | | |
| Saved summary | Exit | Exit | — | Exit |

The bottom button never exits the app while a session exists. Spec §11's
"save in `onStop`" rule still covers the app being killed.

Touch reaches the three Paused rows only — Resume, Save, Discard (§3). None is
destructive on its own: Resume and Save keep the data, and Discard requires the
confirmation. Spec §6.3's rule that
touch is never safety-critical therefore holds.

---

## 5. Architecture

### 5.1 Modules

Fits inside spec §5.1. **New** marks files this addendum introduces.

```
source/
  InlineSkateApp.mc        selects Live or Fake source and controller by annotation
  session/
    SessionState.mc        table from §4.1                        (amends plan T3)
    FakeController.mc      new · (:fake_data) · applies SessionState.next only
  ui/
    Snapshot.mc            new · single reused object, every field nullable
    FakeSource.mc          new · (:fake_data) · scripted values, scenarios §5.3
    Format.mc              plan T4, unchanged
    LayoutGeometry.mc      hero layout from §3.1                  (amends plan T5)
    PageSpec.mc            new · {heroField, footerFields[3]}; MAIN, TECHNIQUE
    DataPageView.mc        renders any PageSpec                   (replaces plan T9 MainView)
    StartView.mc           new
    PausedView.mc          new
    SummaryView.mc         new
    Delegates.mc           one delegate per screen, per §4.2      (replaces plan T9 MainDelegate)
    Navigator.mc           new · state → view via switchToView
```

### 5.2 Contracts

**`Snapshot`** — fields: `state`, `autoPaused`, `elapsedMs`, `speed`,
`distance`, `heartRate`, `avgSpeed`, `avgHeartRate`, `gpsQuality`,
`batteryPct`, `lapNumber`, `pushCadence`, `glideRatio`, `pushIndex`,
`symmetry`, `avgPushCadence`. Every numeric field is nullable; null renders as
`--`. Allocated once in `InlineSkateApp`; never reallocated.

**Source** — `fill(snapshot as Snapshot) as Void`. `FakeSource` now;
`LiveSource` (reading `Activity.getActivityInfo()` and `SensorPipeline`) later.

**Controller** — `handle(event as Number) as Boolean`, `getState() as Number`,
`getLastError() as String?`. This is plan Task 8's `SessionController` interface
unchanged; `FakeController` implements the same three methods.

**`PageSpec`** — a hero field id and three footer field ids. `DataPageView`
maps a field id to a label resource, a `Snapshot` getter, and a `Format`
function. Adding a page is adding a `PageSpec`; adding a phase-2 metric is adding
a field id.

**`Navigator`** — the only place that knows which view belongs to which state.
Uses `WatchUi.switchToView` so the view stack never grows; only the current
screen is resident. The Discard confirmation is the one pushed view.

### 5.3 Data flow and fakes

A 1 Hz `Timer` calls `source.fill(snapshot)` then `WatchUi.requestUpdate()`.
Views read the snapshot and nothing else. Delegates call only
`controller.handle(event)` and then `Navigator`.

`FakeSource` scenarios, chosen by an app setting editable in the simulator:

| Scenario | Purpose |
|---|---|
| `normal` | Plausibly varying values; 1× or 10× time scale |
| `nulls` | No HR, no GPS, no metrics — every value cell shows `--` |
| `extremes` | `10:00:00+`, HR 199, 100.00 km, three-digit speed — fit check |
| `gps-lost` | GPS indicator transitions |
| `low-battery` | Battery below 15% warning |

### 5.4 Build isolation

- `monkey.jungle` (release): `excludeAnnotations = debug_capture;fake_data`
- `prototype.jungle`: `excludeAnnotations = debug_capture;live`

`InlineSkateApp` defines `makeSource()` and `makeController()` twice each, once
under `(:fake_data)` and once under `(:live)`. Forgetting a flag therefore
yields a release build, never a fake one. Until the live implementations exist,
the `(:live)` factories return objects that leave every snapshot field null, so
the release build still compiles and shows dashes.

### 5.5 Memory

Per spec §4: one `Snapshot`; geometry computed in `onLayout`; label strings
loaded once per view in `onLayout`; `onUpdate` allocates nothing except the
value strings it draws. The first real
measurement of spec §4's UI budget (≤ 30 KB) is taken here, on `venusq`.

---

## 6. Testing

**Unit tests** (`(:test)`, test-first):
- `SessionState`: every row of §4.1, and representative rejections — save from
  RECORDING, discard from IDLE, pause from PAUSED, any event from SAVED or
  DISCARDED.
- `LayoutGeometry`: 240 × 240 coordinates; hero and footer never overlap the
  header; footer inset clears the corner constant; 260 × 260 produces positive,
  non-overlapping regions.
- Fit: the widest `extremes` strings fit their regions at the chosen fonts, via
  `dc.getTextWidthInPixels` under the simulator test runner.
- `FakeSource`: each scenario yields what it claims (e.g. `nulls` leaves every
  nullable field null).

**Simulator walkthrough:** every screen × every scenario on `venusqm` and
`venusq`; every row of §4.2; memory profile on `venusq` with a data page shown.

**On-wrist:** sideloaded prototype build; hero layout read outdoors at arm's
length while walking; Paused-screen tap targets usable with a damp finger.

**Release isolation:** build from `monkey.jungle` and confirm neither
`FakeSource` nor `FakeController` appears in the build output.

---

## 7. Effect on the v1 plan

| Plan task | Change |
|---|---|
| T1 | Prototype needs its scaffold (`manifest.xml`, `monkey.jungle`, app entry) first; add `prototype.jungle` and `fake_data` exclusion. Sideload remains human-only. |
| T3 | Transition table per §4.1; `STOPPED_PENDING` removed. |
| T4 | Unchanged. |
| T5 | `Grid` replaced by hero geometry per §3.1. |
| T8 | Interface unchanged; `stop` event removed; save/discard accepted from PAUSED. |
| T9 | Replaced by §5.1's view, page, delegate, and navigator modules. |
| T10, T11 | Unchanged in substance; T11's MainView edits retarget `DataPageView`. |

The prototype work runs before T7, T8, T10, and T11; they then implement
`LiveSource` and the real controller against the contracts in §5.2.

---

## 8. Refinements found while planning (2026-12-04)

Every item below was measured or compiled against SDK 9.3.0 on `venusq` and
`venusqm` while writing the implementation plan. Where it differs from §1–§7,
this section wins.

**Structure**
- `source/AppModel.mc` owns the snapshot, current page, Paused-menu
  visibility, lap count, and lap-banner timing. Delegates call
  `model.send(event)`, which forwards to the controller (§5.3's "delegates call
  only `controller.handle`" becomes "only `model.send`").
- `Controller` and `Source` are base classes. Their own implementations are the
  release build's `(:live)` objects from §5.4: `Controller` refuses to start and
  reports "Recording not built yet"; `Source` reports nothing.
- Small pure modules carry logic out of views: `Fields` (field id → value and
  label), `Status` (header mode, GPS colour), `Style.mc` (`Fonts`, `Theme`).
- Delegates expose `handleKey(key)`, called by `onKey`, because the SDK does not
  let tests construct a `KeyEvent` or `ClickEvent`.
- Prototype-only resources live in `resources-prototype/`, so the release build
  carries no fake-data setting.

**Measured on `venusq` (they decide §3.1's fonts)**

| Role | Font | Height | Widest real value |
|---|---|---|---|
| Hero | `FONT_NUMBER_THAI_HOT` | 75 px | "199.8" = 131 px of 220 |
| Footer | `FONT_NUMBER_MILD` | 35 px | "100.0" = 63 px of 70 |
| Paused timer | `FONT_NUMBER_MEDIUM` | 47 px | "10:59:00" fits 224 |

- `FONT_XTINY` through `FONT_MEDIUM` are the same 26 px Roboto face on this
  device, so labels are not small. Footer labels must fit 70 px: they are
  DIST, HR, AVG, GLIDE, PUSH, L:R ("AVG SPD" measured 82 px).
- Distances of 100 or more show one decimal: "100.00" measured 77 px and does
  not fit a footer cell.
- Symmetry renders as "48:52" — ":" is guaranteed in the number fonts, "·" is not.
- The auto-pause header reads AUTOPAUSE: "AUTO PAUSE" ended 1 px short of the
  required gap before a ten-hour timer.

**Toolchain**
- Under `-l 3`, `Test.assertEqual` rejects nullable arguments, so tests use a
  `TestSupport.assertEq` helper. The 2026-08-28 v1 plan's tests call
  `Test.assertEqual` on `Number?` values and will not compile as written.
- Test helpers live in `(:test)`-annotated modules; unannotated helpers in
  `tests/` would ship in release builds, because `tests` is on the source path.
- Unit tests build only from `prototype.jungle`, since they use the fakes.
- `monkeydo … -t` exits with status 1 even when every test passes; success is
  the `PASSED (…)` line.
- Class names appear in `*.prg.debug.xml`, which makes release isolation a
  scripted grep with the prototype build as a control.
