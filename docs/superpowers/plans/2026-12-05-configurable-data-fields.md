# Configurable Data Fields Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Grow the data pages from 8 to 19 fields, and let the owner choose what each of the 8 slots shows, from the watch (⚙ on the Start screen) or the Garmin Connect phone app. Still on fake data.

**Architecture:** Fields are numbered by frozen ids; the 8 slot choices are app properties that the watch menu and the phone edit alike, read through `FieldSettings`, which repairs any bad value. `AppModel` builds its pages from those settings and adds lap values. Each slot draws its value in the largest font that fits (`Fonts.pick`), and `FitTest` proves every field fits every slot.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0, strict typing (`-l 3`), `WatchUi.Menu2`, app properties and settings, `(:test)` unit tests run with `monkeydo -t`.

**Spec:** `docs/superpowers/specs/2026-12-04-configurable-data-fields-design.md` — §8 records measurements this plan depends on. It builds on `docs/superpowers/specs/2026-12-04-views-first-prototype-design.md` and `docs/2026-08-28-inline-skating-app-design.md`. Read the first two before starting.

**Pre-verified:** every code block was compiled at `-l 3` for `venusq` and `venusqm` under both jungle files, stage by stage, and each task's test count was confirmed on 2026-12-04 before the plan was written. A compile failure most likely means a transcription slip.

## Global Constraints

- Target devices: `venusqm` and `venusq`, 240 × 240. API level 3.3.6; `minApiLevel` 3.3.0. No API above 3.3.6 (so `getHeartRateZones2`, API 5.2.2, is out).
- Type check level **Strict** (`-l 3`) on every build.
- Permissions: `Positioning`, `FitContributor`, `Sensor`, `UserProfile`. Nothing else.
- **Field ids are frozen.** 0–7 keep their numbers; 8–18 are new. New fields only take new ids; nothing is ever renumbered.
- Unavailable values display as `--`, never `0`. HR zone 0 is a real reading and shows `0`.
- Push index is never labelled "Power" or "W".
- The 8 slot defaults are today's layout: Speed, Distance, Heart rate, Average speed / Push cadence, Glide, Push index, Balance L:R.
- Slot settings live in `resources/` (both builds); `FakeScenario`/`FakeTenX` stay in `resources-prototype/`.
- The menu opens from the Start screen only, never mid-session.
- No `ActivityRecording`, `Sensor`, or `FitContributor` call anywhere in this plan.
- Every helper in `tests/` lives in a `(:test)`-annotated module.

## Review Focus

1. **A bad or missing saved setting** (a phone edit, a value from a future version, a wrong type) must leave that slot on its default and every other slot as chosen. Pinned by `testInvalidValueFallsBackForThatSlotOnly` (Task 4).
2. **Any field in any slot** must render unclipped at its widest value. Pinned by `testEveryFieldFitsEverySlot` (Task 5) and `testEveryFieldInEverySlotRenders` (Task 5).
3. **Renumbering a field** would silently swap every saved layout. Pinned by `testFieldIdsAreFrozen` (Task 2).
4. **A settings change mid-session** must not rearrange the pages under a moving skater; pages change only when rebuilt from the Start screen. Pinned by `testModelPicksUpSettingsOnReload` (Task 4); the IDLE guard in `onSettingsChanged` is walkthrough §6 row 11.
5. **An accidental Reset** must need an explicit yes. Pinned by `testResetNeedsAnExplicitYes` (Task 6).

## Conventions used in every task

The simulator must be running for unit tests (`ciq-sim &`; check with `pgrep -x simulator`). Never kill it with `pkill -f` — the pattern can match your own shell; use `pgrep -x simulator | xargs -r kill`. Restart the simulator after any manual app launch before running tests again, or `monkeydo` may hang.

Unit tests always build from `prototype.jungle`:

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Success is `PASSED (passed=N, failed=0, errors=0)`; **`monkeydo -t` exits 1 even on success**. Equality uses `TestSupport.assertEq`. Test counts are cumulative; the suite starts this plan at 73.

**"Replace `path` entirely"** means overwrite the file with the block shown — these files already exist and the plan shows their full new content rather than a diff.

---

## File Structure

| File | Change | Task |
|---|---|---|
| `source/ui/Format.mc` | `pace`, `timeOfDay`, `lapTime` | 1 |
| `source/ui/HrZones.mc` | New: zone from HR and profile bounds | 1 |
| `source/ui/Snapshot.mc` | Nine new nullable fields | 2 |
| `source/ui/Fields.mc` | 19 ids; `value` takes `is24Hour`; `nameId`, `heroLabelId`, `slotLabelId`, `pickerOrder` | 2 |
| `resources/strings/strings.xml` | Field names and labels (2); settings titles (4); menu strings (6) | 2, 4, 6 |
| `source/ui/DataPageView.mc` | Per-page labels (2); font step-down (5) | 2, 5 |
| `source/ui/FakeSource.mc` | Fills every new source field | 3 |
| `source/AppModel.mc` | Lap values (3); pages from settings, `reloadPages` (4) | 3, 4 |
| `source/ui/FieldSettings.mc` | New: the 8 slot properties, validated | 4 |
| `source/ui/PageSpec.mc` | `Pages.fromSettings` replaces `Pages.all` | 4 |
| `resources/properties/properties.xml`, `resources/settings/settings.xml` | New: slot properties and phone dropdowns | 4 |
| `manifest.xml` | `UserProfile` permission | 4 |
| `source/ui/Style.mc` | `Fonts.heroList`, `slotList`, `pick` | 5 |
| `source/ui/LayoutGeometry.mc` | `heroMaxWidth`, `slotMaxWidth` (5); `Start` gear geometry (6) | 5, 6 |
| `source/ui/FieldMenus.mc` | New: the three menu levels and their delegates | 6 |
| `source/ui/StartView.mc`, `source/ui/Delegates.mc`, `source/ui/Navigator.mc`, `source/InlineSkateApp.mc` | ⚙, menu entry, page reload | 6 |
| `docs/prototype-walkthrough.md`, `README.md` | Data-fields checks and mention | 6 |

---

## Task 1: Pace, time of day, lap time, and HR zones

Pure value functions. Nothing calls them yet.

**Files:**
- Modify: `source/ui/Format.mc` (replace entirely)
- Create: `source/ui/HrZones.mc`
- Test: `tests/FieldValuesTest.mc`

**Interfaces:**
- Consumes: `Format.duration`, `Format.PLACEHOLDER` (existing)
- Produces:
  - `Format.pace(mps as Float?, statute as Boolean) as String` — `"M:SS"`; `--` below 0.5 m/s
  - `Format.timeOfDay(minutes as Number?, is24Hour as Boolean) as String`
  - `Format.lapTime(ms as Number?) as String` — `duration` under 10 h, else `"H:MM"`
  - `HrZones.zoneFor(hr as Number?, bounds as Array<Number>?) as Number?` — 0–5

- [ ] **Step 1: Write the failing tests**

`tests/FieldValuesTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testPaceMetricAndStatute(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.pace(10.0, false), "1:40");   // 100 s per km
    TestSupport.assertEq(Format.pace(10.0, true), "2:41");    // 160.9 s per mile
    TestSupport.assertEq(Format.pace(5.5, false), "3:02");    // 181.8 s per km
    return true;
}

(:test)
function testPaceWhenStoppedOrMissing(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.pace(null, false), Format.PLACEHOLDER);
    TestSupport.assertEq(Format.pace(0.0, false), Format.PLACEHOLDER);
    TestSupport.assertEq(Format.pace(0.49, false), Format.PLACEHOLDER);
    return true;
}

(:test)
function testSlowestPaceShown(logger as Test.Logger) as Boolean {
    // The 0.5 m/s floor is also the slowest pace that can ever appear.
    TestSupport.assertEq(Format.pace(0.5, false), "33:20");
    TestSupport.assertEq(Format.pace(0.5, true), "53:39");
    return true;
}

(:test)
function testTimeOfDay24Hour(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.timeOfDay(14 * 60 + 5, true), "14:05");
    TestSupport.assertEq(Format.timeOfDay(9 * 60 + 5, true), "09:05");
    TestSupport.assertEq(Format.timeOfDay(0, true), "00:00");
    TestSupport.assertEq(Format.timeOfDay(23 * 60 + 59, true), "23:59");
    return true;
}

(:test)
function testTimeOfDay12Hour(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.timeOfDay(0, false), "12:00");          // midnight
    TestSupport.assertEq(Format.timeOfDay(12 * 60, false), "12:00");    // noon
    TestSupport.assertEq(Format.timeOfDay(13 * 60 + 5, false), "1:05");
    TestSupport.assertEq(Format.timeOfDay(9 * 60 + 5, false), "9:05");
    TestSupport.assertEq(Format.timeOfDay(null, false), Format.PLACEHOLDER);
    return true;
}

(:test)
function testLapTime(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.lapTime(null), Format.PLACEHOLDER);
    TestSupport.assertEq(Format.lapTime(83000), "1:23");
    TestSupport.assertEq(Format.lapTime(35999000), "9:59:59");
    // Ten hours and over drops the seconds so it still fits a small slot.
    TestSupport.assertEq(Format.lapTime(36001000), "10:00");
    TestSupport.assertEq(Format.lapTime(37800000), "10:30");
    return true;
}

(:test)
function testHrZoneBoundaries(logger as Test.Logger) as Boolean {
    var bounds = [100, 120, 140, 160, 175, 195] as Array<Number>;
    TestSupport.assertEq(HrZones.zoneFor(99, bounds), 0);
    TestSupport.assertEq(HrZones.zoneFor(100, bounds), 1);
    TestSupport.assertEq(HrZones.zoneFor(119, bounds), 1);
    TestSupport.assertEq(HrZones.zoneFor(120, bounds), 2);
    TestSupport.assertEq(HrZones.zoneFor(140, bounds), 3);
    TestSupport.assertEq(HrZones.zoneFor(160, bounds), 4);
    TestSupport.assertEq(HrZones.zoneFor(175, bounds), 5);
    TestSupport.assertEq(HrZones.zoneFor(194, bounds), 5);
    TestSupport.assertEq(HrZones.zoneFor(230, bounds), 5);
    return true;
}

(:test)
function testHrZoneMissingInputs(logger as Test.Logger) as Boolean {
    var bounds = [100, 120, 140, 160, 175, 195] as Array<Number>;
    TestSupport.assertEq(HrZones.zoneFor(null, bounds), null);
    TestSupport.assertEq(HrZones.zoneFor(150, null), null);
    TestSupport.assertEq(HrZones.zoneFor(150, [100, 120] as Array<Number>), null);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `pace`, `timeOfDay`, `lapTime`, `HrZones`.

- [ ] **Step 3: Write the implementation**

Replace `source/ui/Format.mc` entirely:

```monkeyc
import Toybox.Lang;

// Value -> display string. Every "--" in the UI comes from here.
module Format {

    const PLACEHOLDER = "--";

    const MPS_TO_KPH = 3.6;
    const MPS_TO_MPH = 2.23694;
    const M_TO_KM    = 0.001;
    const M_TO_MILE  = 0.000621371;

    // At and above this value "%.2f" would print six characters ("100.00"),
    // which does not fit a footer cell on a 240 px screen (FitTest).
    const TWO_DECIMALS_BELOW = 99.995;

    const M_PER_KM   = 1000.0;
    const M_PER_MILE = 1609.344;

    // Below this speed pace is meaningless (stopped or nearly), so it shows
    // "--". It also caps the slowest pace shown at 53:39 per mile.
    const MIN_PACE_MPS = 0.5;

    // A lap of ten hours or more drops its seconds: "10:00:01" is 76 px even
    // in the smallest font and does not fit a small slot (FitTest).
    const LAP_SECONDS_BELOW_MS = 36000000;

    function duration(ms as Number?) as String {
        if (ms == null) { return PLACEHOLDER; }

        var total   = ms / 1000;
        var hours   = total / 3600;
        var minutes = (total % 3600) / 60;
        var seconds = total % 60;

        if (hours > 0) {
            return Lang.format("$1$:$2$:$3$", [
                hours.format("%d"), minutes.format("%02d"), seconds.format("%02d")
            ]);
        }
        return Lang.format("$1$:$2$", [
            minutes.format("%d"), seconds.format("%02d")
        ]);
    }

    function speed(mps as Float?, statute as Boolean) as String {
        if (mps == null) { return PLACEHOLDER; }
        var v = statute ? mps * MPS_TO_MPH : mps * MPS_TO_KPH;
        return v.format("%.1f");
    }

    function distance(m as Float?, statute as Boolean) as String {
        if (m == null) { return PLACEHOLDER; }
        var v = statute ? m * M_TO_MILE : m * M_TO_KM;
        if (v < TWO_DECIMALS_BELOW) {
            return v.format("%.2f");
        }
        return v.format("%.1f");
    }

    function integer(value as Number?) as String {
        if (value == null) { return PLACEHOLDER; }
        return value.format("%d");
    }

    // Symmetry is the left share in percent; 50 is balanced.
    // ":" is used because the number fonts are guaranteed to contain it.
    function balance(leftPct as Number?) as String {
        if (leftPct == null) { return PLACEHOLDER; }
        return leftPct.format("%d") + ":" + (100 - leftPct).format("%d");
    }

    // Minutes and seconds per km, or per mile when `statute`.
    function pace(mps as Float?, statute as Boolean) as String {
        if (mps == null || mps < MIN_PACE_MPS) { return PLACEHOLDER; }
        var perUnit = (statute ? M_PER_MILE : M_PER_KM) / mps;
        var total = (perUnit + 0.5).toNumber();
        return (total / 60).format("%d") + ":" + (total % 60).format("%02d");
    }

    // `minutes` since midnight. 24-hour pads the hour ("09:05"); 12-hour does
    // not ("9:05"). No AM/PM: the number fonts have no letters.
    function timeOfDay(minutes as Number?, is24Hour as Boolean) as String {
        if (minutes == null) { return PLACEHOLDER; }
        var hour = (minutes / 60) % 24;
        var minute = minutes % 60;
        if (is24Hour) {
            return hour.format("%02d") + ":" + minute.format("%02d");
        }
        var hour12 = hour % 12;
        if (hour12 == 0) { hour12 = 12; }
        return hour12.format("%d") + ":" + minute.format("%02d");
    }

    function lapTime(ms as Number?) as String {
        if (ms == null || ms < LAP_SECONDS_BELOW_MS) { return duration(ms); }
        var minutes = ms / 60000;
        return (minutes / 60).format("%d") + ":" + (minutes % 60).format("%02d");
    }
}
```

`source/ui/HrZones.mc`:

```monkeyc
import Toybox.Lang;

module HrZones {

    // `bounds` is UserProfile.getHeartRateZones(): six values, the zone-1
    // floor through max HR. Below the zone-1 floor is zone 0 — a real reading,
    // not a missing one. At or above the top bound is zone 5.
    function zoneFor(hr as Number?, bounds as Array<Number>?) as Number? {
        if (hr == null || bounds == null || bounds.size() < 6) { return null; }
        if (hr < bounds[0]) { return 0; }
        for (var zone = 1; zone <= 5; zone += 1) {
            if (hr < bounds[zone]) { return zone; }
        }
        return 5;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 81 tests`, `PASSED (passed=81, failed=0, errors=0)`.

- [ ] **Step 5: Commit**

```bash
git add source/ui/Format.mc source/ui/HrZones.mc tests/FieldValuesTest.mc
git commit -m "feat: pace, time of day, lap time, and HR zone formatting"
```

---

## Task 2: Nineteen fields and their labels

Adds ids 8–18, the new `Snapshot` values, and three labels per field, and moves every caller to the new API. `Fields.labelId` is replaced by `heroLabelId` and `slotLabelId`; `Fields.value` gains `is24Hour`.

**Files:**
- Modify: `source/ui/Snapshot.mc`, `source/ui/Fields.mc`, `resources/strings/strings.xml`, `source/ui/DataPageView.mc` (each replaced entirely)
- Modify: `tests/DisplayModelTest.mc`, `tests/FakeDataTest.mc`, `tests/FitTest.mc` (each replaced entirely)
- Test: `tests/FieldsTest.mc`

**Interfaces:**
- Consumes: Task 1's `Format` functions
- Produces:
  - `Snapshot` fields `maxSpeed` (Float?), `maxHeartRate`, `hrZone`, `calories`, `timeOfDayMin`, `maxPushCadence`, `lapElapsedMs` (Number?), `lapDistance`, `lapAvgSpeed` (Float?)
  - `Fields.MAX_SPEED`=8 … `Fields.MAX_PUSH_CADENCE`=18, `Fields.COUNT`=19
  - `Fields.value(id, s, statute as Boolean, is24Hour as Boolean) as String`
  - `Fields.nameId(id) as ResourceId`, `Fields.heroLabelId(id, statute) as ResourceId`, `Fields.slotLabelId(id) as ResourceId`, `Fields.pickerOrder() as Array<Number>`

- [ ] **Step 1: Write the failing tests**

`tests/FieldsTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
module FieldsFixtures {
    function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}

(:test)
function testFieldIdsAreFrozen(logger as Test.Logger) as Boolean {
    // Ids are stored in the slot settings. If this test fails, a field was
    // renumbered and every saved layout now shows the wrong data.
    var expected = [
        Fields.SPEED, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
        Fields.PUSH_CADENCE, Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE,
        Fields.MAX_SPEED, Fields.PACE, Fields.MAX_HR, Fields.AVG_HR,
        Fields.HR_ZONE, Fields.LAP_TIME, Fields.LAP_DISTANCE, Fields.LAP_AVG_SPEED,
        Fields.CALORIES, Fields.TIME_OF_DAY, Fields.MAX_PUSH_CADENCE
    ] as Array<Number>;
    for (var i = 0; i < expected.size(); i += 1) {
        TestSupport.assertEq(expected[i], i);
    }
    TestSupport.assertEq(Fields.COUNT, 19);
    // The names line up with the ids too.
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.SPEED)), "Speed");
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.BALANCE)), "Balance L:R");
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.MAX_SPEED)), "Max speed");
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.MAX_PUSH_CADENCE)), "Max push cadence");
    return true;
}

(:test)
function testPickerOrderHasEveryFieldOnce(logger as Test.Logger) as Boolean {
    var order = Fields.pickerOrder();
    TestSupport.assertEq(order.size(), Fields.COUNT);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        var seen = 0;
        for (var i = 0; i < order.size(); i += 1) {
            if (order[i] == id) { seen += 1; }
        }
        TestSupport.assertEq(seen, 1);
    }
    return true;
}

(:test)
function testEveryFieldHasThreeLabels(logger as Test.Logger) as Boolean {
    for (var id = 0; id < Fields.COUNT; id += 1) {
        Test.assert(FieldsFixtures.text(Fields.nameId(id)).length() > 0);
        Test.assert(FieldsFixtures.text(Fields.heroLabelId(id, false)).length() > 0);
        Test.assert(FieldsFixtures.text(Fields.heroLabelId(id, true)).length() > 0);
        Test.assert(FieldsFixtures.text(Fields.slotLabelId(id)).length() > 0);
    }
    return true;
}

(:test)
function testDistanceAndSpeedLabelsCarryUnits(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(FieldsFixtures.text(Fields.heroLabelId(Fields.SPEED, false)), "SPEED KM/H");
    TestSupport.assertEq(FieldsFixtures.text(Fields.heroLabelId(Fields.SPEED, true)), "SPEED MPH");
    TestSupport.assertEq(FieldsFixtures.text(Fields.heroLabelId(Fields.LAP_DISTANCE, true)), "LAP DISTANCE MI");
    TestSupport.assertEq(FieldsFixtures.text(Fields.heroLabelId(Fields.PACE, false)), "PACE /KM");
    return true;
}

(:test)
function testPushIndexIsNeverCalledPower(logger as Test.Logger) as Boolean {
    // Spec §7.3: a wrist accelerometer cannot measure watts.
    var labels = [
        FieldsFixtures.text(Fields.nameId(Fields.PUSH_INDEX)),
        FieldsFixtures.text(Fields.heroLabelId(Fields.PUSH_INDEX, false)),
        FieldsFixtures.text(Fields.slotLabelId(Fields.PUSH_INDEX))
    ] as Array<String>;
    for (var i = 0; i < labels.size(); i += 1) {
        TestSupport.assertEq(labels[i].toUpper().find("POWER"), null);
        TestSupport.assertEq(labels[i].find("W"), null);
    }
    return true;
}

(:test)
function testNewFieldValues(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.speed = 10.0;
    s.maxSpeed = 12.5;
    s.maxHeartRate = 181;
    s.avgHeartRate = 140;
    s.hrZone = 0;
    s.calories = 512;
    s.timeOfDayMin = 13 * 60 + 5;
    s.lapElapsedMs = 83000;
    s.lapDistance = 1500.0;
    s.lapAvgSpeed = 5.0;
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "45.0");
    TestSupport.assertEq(Fields.value(Fields.PACE, s, false, true), "1:40");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "181");
    TestSupport.assertEq(Fields.value(Fields.AVG_HR, s, false, true), "140");
    TestSupport.assertEq(Fields.value(Fields.HR_ZONE, s, false, true), "0");   // a real zone 0
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "512");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, true), "13:05");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, false), "1:05");
    TestSupport.assertEq(Fields.value(Fields.LAP_TIME, s, false, true), "1:23");
    TestSupport.assertEq(Fields.value(Fields.LAP_DISTANCE, s, false, true), "1.50");
    TestSupport.assertEq(Fields.value(Fields.LAP_AVG_SPEED, s, false, true), "18.0");
    TestSupport.assertEq(Fields.value(Fields.MAX_PUSH_CADENCE, s, false, true), Format.PLACEHOLDER);
    return true;
}

(:test)
function testUnknownFieldIsPlaceholder(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.speed = 10.0;
    TestSupport.assertEq(Fields.value(Fields.COUNT, s, false, true), Format.PLACEHOLDER);
    TestSupport.assertEq(Fields.value(-1, s, false, true), Format.PLACEHOLDER);
    return true;
}
```

Replace `tests/DisplayModelTest.mc` entirely (its label tests move to `FieldsTest`):

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.Position;
import Toybox.WatchUi;

(:test)
function testNewSnapshotHasNoMeasurements(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    TestSupport.assertEq(s.state, SessionState.STATE_IDLE);
    TestSupport.assertEq(s.lapNumber, 0);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testClearMeasurementsKeepsStateAndLaps(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.state = SessionState.STATE_RECORDING;
    s.lapNumber = 3;
    s.heartRate = 150;
    s.speed = 6.0;
    s.clearMeasurements();
    TestSupport.assertEq(s.heartRate, null);
    TestSupport.assertEq(s.speed, null);
    TestSupport.assertEq(s.state, SessionState.STATE_RECORDING);
    TestSupport.assertEq(s.lapNumber, 3);
    return true;
}

(:test)
function testFieldValuesUseFormat(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.speed = 10.0;
    s.distance = 12840.0;
    s.heartRate = 148;
    s.symmetry = 48;
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "36.0");
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, true, true), "22.4");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "12.84");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "148");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false, true), "48:52");
    return true;
}

(:test)
function testPagesReferToValidFields(logger as Test.Logger) as Boolean {
    var pages = Pages.all();
    TestSupport.assertEq(pages.size(), 2);
    for (var p = 0; p < pages.size(); p += 1) {
        Test.assert(pages[p].hero >= 0 && pages[p].hero < Fields.COUNT);
        TestSupport.assertEq(pages[p].footer.size(), 3);
        for (var f = 0; f < 3; f += 1) {
            Test.assert(pages[p].footer[f] >= 0 && pages[p].footer[f] < Fields.COUNT);
        }
    }
    return true;
}

(:test)
function testHeaderModePriority(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.state = SessionState.STATE_RECORDING;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    s.batteryPct = 14;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_LOW_BATTERY);
    s.autoPaused = true;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_AUTO_PAUSED);
    s.state = SessionState.STATE_PAUSED;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAUSED);
    return true;
}

(:test)
function testBatteryThresholdIsBelowFifteen(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.batteryPct = 15;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    s.batteryPct = null;   // unknown battery is not a warning
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    return true;
}

(:test)
function testGpsColours(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Status.gpsColor(null), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_NOT_AVAILABLE), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_LAST_KNOWN), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_POOR), Theme.WARN);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_USABLE), Theme.GOOD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_GOOD), Theme.GOOD);
    return true;
}
```

Replace `tests/FakeDataTest.mc` entirely (`Fields.value` takes a fourth argument; the "normal has values" test checks the first eight fields until Task 3 extends the fake):

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.Position;

(:test)
module FakeFixtures {
    function snapshotIn(state as Number) as Snapshot {
        var s = new Snapshot();
        s.state = state;
        return s;
    }

    function fillTimes(source as FakeSource, s as Snapshot, times as Number) as Void {
        for (var i = 0; i < times; i += 1) {
            source.fill(s);
        }
    }
}

(:test)
function testFakeControllerFollowsTheTable(logger as Test.Logger) as Boolean {
    var c = new FakeController();
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    Test.assert(c.handle(SessionState.EV_PAUSE));
    Test.assert(c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    TestSupport.assertEq(c.getLastError(), null);
    return true;
}

(:test)
function testFakeControllerRefusalKeepsState(logger as Test.Logger) as Boolean {
    var c = new FakeController();
    Test.assert(!c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.handle(SessionState.EV_START));
    Test.assert(!c.handle(SessionState.EV_DISCARD));   // must pause first
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testBaseControllerRefusesAndExplains(logger as Test.Logger) as Boolean {
    // What the release build ships until SessionController exists.
    var c = new Controller();
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.getLastError() != null);
    return true;
}

(:test)
function testBaseSourceReportsNothing(logger as Test.Logger) as Boolean {
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    s.heartRate = 150;
    new Source().fill(s);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testElapsedAdvancesOnlyWhileRecording(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 0);
    s.state = SessionState.STATE_RECORDING;
    FakeFixtures.fillTimes(source, s, 3);
    TestSupport.assertEq(s.elapsedMs, 3000);
    s.state = SessionState.STATE_PAUSED;
    FakeFixtures.fillTimes(source, s, 2);
    TestSupport.assertEq(s.elapsedMs, 3000);
    s.state = SessionState.STATE_RECORDING;
    s.autoPaused = true;
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 3000);
    return true;
}

(:test)
function testTenXTimeScale(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 10);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 2);
    TestSupport.assertEq(s.elapsedMs, 20000);
    return true;
}

(:test)
function testNormalHasValuesWhileRecording(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 3);
    // The first eight fields; the next task extends the fake to the rest.
    for (var id = 0; id < Fields.MAX_SPEED; id += 1) {
        Test.assert(!Fields.value(id, s, false, true).equals(Format.PLACEHOLDER));
    }
    return true;
}

(:test)
function testIdleHasNoTechniqueValues(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.pushCadence, null);
    TestSupport.assertEq(s.symmetry, null);
    Test.assert(s.heartRate != null);
    return true;
}

(:test)
function testNullsLeavesEveryValueNull(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NULLS, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 3);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    TestSupport.assertEq(s.gpsQuality, null);
    TestSupport.assertEq(s.batteryPct, null);
    TestSupport.assertEq(s.avgHeartRate, null);
    TestSupport.assertEq(s.elapsedMs, 3000);   // the timer still runs
    return true;
}

(:test)
function testExtremesAreTheWidestValues(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.EXTREMES, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    source.fill(s);
    TestSupport.assertEq(Format.duration(s.elapsedMs), "10:00:01");
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "100.0");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "199");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false, true), "0:100");
    return true;
}

(:test)
function testLowBatteryScenario(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.LOW_BATTERY, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    source.fill(s);
    TestSupport.assertEq(s.batteryPct, 12);
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_LOW_BATTERY);
    return true;
}

(:test)
function testGpsLostAlternates(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.GPS_LOST, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    var sawGood = false;
    var sawLost = false;
    for (var i = 0; i < 30; i += 1) {
        source.fill(s);
        if (s.gpsQuality == Position.QUALITY_GOOD) { sawGood = true; }
        if (s.gpsQuality == Position.QUALITY_NOT_AVAILABLE) { sawLost = true; }
    }
    Test.assert(sawGood && sawLost);
    return true;
}

(:test)
function testNormalGpsAcquiresAfterFiveTicks(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_POOR);
    FakeFixtures.fillTimes(source, s, 5);
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_GOOD);
    return true;
}

(:test)
function testResetRestartsTheScript(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 4);
    source.reset(Scenario.NULLS, 1);
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 1000);
    TestSupport.assertEq(s.heartRate, null);
    return true;
}
```

Replace `tests/FitTest.mc` entirely (labels come from `heroLabelId`/`slotLabelId`; Task 5 rewrites it fully):

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.Graphics;
import Toybox.WatchUi;

// Font choices are decided by these tests, not by eye (addendum §3.1).
// Each test measures the widest string a real value can produce.

(:test)
module FitFixtures {

    const PADDING = 4;

    function dc() as Graphics.Dc {
        return new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    }

    function width(dc as Graphics.Dc, text as String, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(text, font);
    }

    function label(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}

(:test)
function testHeroFitsWidestValues(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var maxW = g.width - 2 * g.insetX - FitFixtures.PADDING;
    var widest = [Format.speed(55.5, false), Format.integer(199), Format.PLACEHOLDER] as Array<String>;
    for (var i = 0; i < widest.size(); i += 1) {
        var w = FitFixtures.width(dc, widest[i], Fonts.HERO);
        logger.debug("hero '" + widest[i] + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    var valueH = Graphics.getFontHeight(Fonts.HERO);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(g.heroValueY - valueH / 2 >= g.heroLabelY + labelH / 2);
    Test.assert(g.heroValueY + valueH / 2 <= g.heroBottom);
    return true;
}

(:test)
function testFooterFitsWidestValues(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var maxW = g.cellWidth - FitFixtures.PADDING;
    var widest = [
        Format.distance(100000.0, false), Format.distance(99990.0, false),
        Format.speed(55.5, false), Format.integer(199), Format.balance(0),
        Format.PLACEHOLDER
    ] as Array<String>;
    for (var i = 0; i < widest.size(); i += 1) {
        var w = FitFixtures.width(dc, widest[i], Fonts.FOOTER);
        logger.debug("footer '" + widest[i] + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    var valueH = Graphics.getFontHeight(Fonts.FOOTER);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(g.footerValueY - valueH / 2 >= g.footerLabelY + labelH / 2);
    Test.assert(g.footerValueY + valueH / 2 <= g.dotsY - FitFixtures.PADDING);
    return true;
}

(:test)
function testLabelsFit(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var pages = Pages.all();
    for (var p = 0; p < pages.size(); p += 1) {
        for (var u = 0; u < 2; u += 1) {
            var statute = u == 1;
            var heroLabel = FitFixtures.label(Fields.heroLabelId(pages[p].hero, statute));
            Test.assert(FitFixtures.width(dc, heroLabel, Fonts.LABEL) <= g.width - 2 * g.insetX);
            for (var f = 0; f < 3; f += 1) {
                var text = FitFixtures.label(Fields.slotLabelId(pages[p].footer[f]));
                var w = FitFixtures.width(dc, text, Fonts.LABEL);
                logger.debug("label '" + text + "' = " + w);
                Test.assert(w <= g.cellWidth - FitFixtures.PADDING);
            }
        }
    }
    return true;
}

(:test)
function testHeaderFitsTenHourTimerAndLongestTitle(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);   // "10:59:00"
    var timeLeft = g.headerTimeX - FitFixtures.width(dc, time, Fonts.HEADER);
    Test.assert(Graphics.getFontHeight(Fonts.HEADER) <= LayoutGeometry.HEADER_H);
    // Every possible left-side title must end before the timer starts.
    var titles = [
        FitFixtures.label(Rez.Strings.PageSkate),
        FitFixtures.label(Rez.Strings.PageTechnique),
        FitFixtures.label(Rez.Strings.HeaderPaused),
        FitFixtures.label(Rez.Strings.HeaderAutoPaused),
        FitFixtures.label(Rez.Strings.HeaderBattery) + " 14%"
    ] as Array<String>;
    for (var i = 0; i < titles.size(); i += 1) {
        var right = g.headerTitleX + FitFixtures.width(dc, titles[i], Fonts.LABEL);
        logger.debug("title '" + titles[i] + "' ends " + right + ", timer starts " + timeLeft);
        Test.assert(right + FitFixtures.PADDING <= timeLeft);
    }
    return true;
}

(:test)
function testPausedBandFitsTenHourTimer(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var p = new LayoutGeometry.Paused(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);
    Test.assert(FitFixtures.width(dc, time, Fonts.BIG_TIME) <= p.width - 2 * p.insetX);
    var timeH = Graphics.getFontHeight(Fonts.BIG_TIME);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(p.bandTimeY - timeH / 2 >= p.bandLabelY + labelH / 2);
    Test.assert(p.bandTimeY + timeH / 2 <= p.bandBottom);
    Test.assert(Graphics.getFontHeight(Fonts.MENU) <= p.rowHeight);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `MAX_SPEED`, `nameId`, `heroLabelId`, `slotLabelId`, `pickerOrder`, and the new snapshot fields.

- [ ] **Step 3: Write the strings**

Replace `resources/strings/strings.xml` entirely. Small-slot labels were measured to fit 70 px (spec §8):

```xml
<strings>
    <string id="AppName">Inline Skate</string>

    <!-- Labels still used by the Start, Paused and Summary screens -->
    <string id="LabelDistance">DIST</string>
    <string id="LabelHeartRate">HR</string>
    <string id="LabelAvgSpeed">AVG</string>

    <!-- Field names: watch menu and phone settings -->
    <string id="NameSpeed">Speed</string>
    <string id="NameDistance">Distance</string>
    <string id="NameHeartRate">Heart rate</string>
    <string id="NameAvgSpeed">Average speed</string>
    <string id="NamePushCadence">Push cadence</string>
    <string id="NameGlide">Glide</string>
    <string id="NamePushIndex">Push index</string>
    <string id="NameBalance">Balance L:R</string>
    <string id="NameMaxSpeed">Max speed</string>
    <string id="NamePace">Pace</string>
    <string id="NameMaxHr">Max HR</string>
    <string id="NameAvgHr">Average HR</string>
    <string id="NameHrZone">HR zone</string>
    <string id="NameLapTime">Lap time</string>
    <string id="NameLapDistance">Lap distance</string>
    <string id="NameLapAvgSpeed">Lap average speed</string>
    <string id="NameCalories">Calories</string>
    <string id="NameTimeOfDay">Time of day</string>
    <string id="NameMaxPushCadence">Max push cadence</string>

    <!-- Big-slot labels. Must fit the screen width (FitTest). -->
    <string id="HeroSpeedKph">SPEED KM/H</string>
    <string id="HeroSpeedMph">SPEED MPH</string>
    <string id="HeroDistanceKm">DISTANCE KM</string>
    <string id="HeroDistanceMi">DISTANCE MI</string>
    <string id="HeroHeartRate">HEART RATE</string>
    <string id="HeroAvgSpeedKph">AVG SPEED KM/H</string>
    <string id="HeroAvgSpeedMph">AVG SPEED MPH</string>
    <string id="HeroPushCadence">PUSHES/MIN</string>
    <string id="HeroGlide">GLIDE %</string>
    <string id="HeroPushIndex">PUSH INDEX</string>
    <string id="HeroBalance">BALANCE L:R</string>
    <string id="HeroMaxSpeedKph">MAX SPEED KM/H</string>
    <string id="HeroMaxSpeedMph">MAX SPEED MPH</string>
    <string id="HeroPaceKm">PACE /KM</string>
    <string id="HeroPaceMi">PACE /MI</string>
    <string id="HeroMaxHr">MAX HR</string>
    <string id="HeroAvgHr">AVG HR</string>
    <string id="HeroHrZone">HR ZONE</string>
    <string id="HeroLapTime">LAP TIME</string>
    <string id="HeroLapDistanceKm">LAP DISTANCE KM</string>
    <string id="HeroLapDistanceMi">LAP DISTANCE MI</string>
    <string id="HeroLapAvgSpeedKph">LAP AVG KM/H</string>
    <string id="HeroLapAvgSpeedMph">LAP AVG MPH</string>
    <string id="HeroCalories">CALORIES</string>
    <string id="HeroTimeOfDay">TIME OF DAY</string>
    <string id="HeroMaxPushCadence">MAX PUSHES/MIN</string>

    <!-- Small-slot labels. Must fit 70 px in FONT_XTINY (FitTest). -->
    <string id="SlotSpeed">SPEED</string>
    <string id="SlotDistance">DIST</string>
    <string id="SlotHeartRate">HR</string>
    <string id="SlotAvgSpeed">AVG</string>
    <string id="SlotPushCadence">CAD</string>
    <string id="SlotGlide">GLIDE</string>
    <string id="SlotPushIndex">PUSH</string>
    <string id="SlotBalance">L:R</string>
    <string id="SlotMaxSpeed">TOP</string>
    <string id="SlotPace">PACE</string>
    <string id="SlotMaxHr">TOP HR</string>
    <string id="SlotAvgHr">AVG HR</string>
    <string id="SlotHrZone">ZONE</string>
    <string id="SlotLapTime">LAP</string>
    <string id="SlotLapDistance">LAP D</string>
    <string id="SlotLapAvgSpeed">LAP SP</string>
    <string id="SlotCalories">KCAL</string>
    <string id="SlotTimeOfDay">CLOCK</string>
    <string id="SlotMaxPushCadence">PK CAD</string>

    <!-- Page titles and header states -->
    <string id="PageSkate">SKATE</string>
    <string id="PageTechnique">TECH</string>
    <string id="HeaderPaused">PAUSED</string>
    <string id="HeaderAutoPaused">AUTOPAUSE</string>
    <string id="HeaderBattery">BAT</string>
    <string id="LapBanner">LAP</string>

    <!-- Start screen -->
    <string id="StartTitle">INLINE SKATE</string>
    <string id="GpsSearching">GPS SEARCHING</string>
    <string id="GpsReady">GPS READY</string>
    <string id="GpsCanStart">ok to start now</string>
    <string id="StartHint">START</string>

    <!-- Paused and summary -->
    <string id="Resume">Resume</string>
    <string id="Save">Save</string>
    <string id="Discard">Discard</string>
    <string id="ConfirmDiscard">Discard activity?</string>
    <string id="Saved">SAVED</string>
    <string id="SummaryTime">TIME</string>
    <string id="SummaryAvgHr">AVG HR</string>
    <string id="SummaryAvgPush">AVG PUSH</string>
    <string id="UnitKm">km</string>
    <string id="UnitMi">mi</string>

    <!-- Shown by the release build until the real SessionController exists -->
    <string id="ErrNoRecorder">Recording not built yet</string>
</strings>
```

- [ ] **Step 4: Write the snapshot and fields**

Replace `source/ui/Snapshot.mc` entirely:

```monkeyc
import Toybox.Lang;

// Everything a view may draw. One instance, allocated once by AppModel,
// refilled in place every tick. A null measurement renders as "--".
class Snapshot {

    // Owned by AppModel, never by a Source.
    var state      as Number  = SessionState.STATE_IDLE;
    var autoPaused as Boolean = false;
    var lapNumber  as Number  = 0;

    // Measurements, filled by a Source. Units: ms, m/s, m, bpm, percent.
    var elapsedMs      as Number? = null;
    var speed          as Float?  = null;
    var distance       as Float?  = null;
    var heartRate      as Number? = null;
    var avgSpeed       as Float?  = null;
    var avgHeartRate   as Number? = null;
    var gpsQuality     as Number? = null;   // Position.QUALITY_* value
    var batteryPct     as Number? = null;
    var pushCadence    as Number? = null;   // pushes per minute
    var glideRatio     as Number? = null;   // percent
    var pushIndex      as Number? = null;   // 0-100 index, never watts
    var symmetry       as Number? = null;   // left share in percent, 50 balanced
    var avgPushCadence as Number? = null;
    var maxSpeed       as Float?  = null;
    var maxHeartRate   as Number? = null;
    var hrZone         as Number? = null;   // 0-5, see HrZones
    var calories       as Number? = null;   // kcal
    var timeOfDayMin   as Number? = null;   // minutes since midnight
    var maxPushCadence as Number? = null;

    // Filled by AppModel from elapsed and distance, not by a Source.
    var lapElapsedMs   as Number? = null;
    var lapDistance    as Float?  = null;
    var lapAvgSpeed    as Float?  = null;

    function initialize() {
    }

    function clearMeasurements() as Void {
        elapsedMs      = null;
        speed          = null;
        distance       = null;
        heartRate      = null;
        avgSpeed       = null;
        avgHeartRate   = null;
        gpsQuality     = null;
        batteryPct     = null;
        pushCadence    = null;
        glideRatio     = null;
        pushIndex      = null;
        symmetry       = null;
        avgPushCadence = null;
        maxSpeed       = null;
        maxHeartRate   = null;
        hrZone         = null;
        calories       = null;
        timeOfDayMin   = null;
        maxPushCadence = null;
        lapElapsedMs   = null;
        lapDistance    = null;
        lapAvgSpeed    = null;
    }
}
```

Replace `source/ui/Fields.mc` entirely:

```monkeyc
import Toybox.Lang;

// A field id names one displayable value. Ids are stored in the slot settings,
// so they are frozen: new fields take new ids, a retired field leaves its id
// unused, and nothing is ever renumbered (tests/FieldsTest.mc pins them).
module Fields {

    const SPEED            = 0;
    const DISTANCE         = 1;
    const HEART_RATE       = 2;
    const AVG_SPEED        = 3;
    const PUSH_CADENCE     = 4;
    const GLIDE            = 5;
    const PUSH_INDEX       = 6;
    const BALANCE          = 7;
    const MAX_SPEED        = 8;
    const PACE             = 9;
    const MAX_HR           = 10;
    const AVG_HR           = 11;
    const HR_ZONE          = 12;
    const LAP_TIME         = 13;
    const LAP_DISTANCE     = 14;
    const LAP_AVG_SPEED    = 15;
    const CALORIES         = 16;
    const TIME_OF_DAY      = 17;
    const MAX_PUSH_CADENCE = 18;
    const COUNT            = 19;

    function value(id as Number, s as Snapshot, statute as Boolean, is24Hour as Boolean) as String {
        if (id == SPEED)            { return Format.speed(s.speed, statute); }
        if (id == DISTANCE)         { return Format.distance(s.distance, statute); }
        if (id == HEART_RATE)       { return Format.integer(s.heartRate); }
        if (id == AVG_SPEED)        { return Format.speed(s.avgSpeed, statute); }
        if (id == PUSH_CADENCE)     { return Format.integer(s.pushCadence); }
        if (id == GLIDE)            { return Format.integer(s.glideRatio); }
        if (id == PUSH_INDEX)       { return Format.integer(s.pushIndex); }
        if (id == BALANCE)          { return Format.balance(s.symmetry); }
        if (id == MAX_SPEED)        { return Format.speed(s.maxSpeed, statute); }
        if (id == PACE)             { return Format.pace(s.speed, statute); }
        if (id == MAX_HR)           { return Format.integer(s.maxHeartRate); }
        if (id == AVG_HR)           { return Format.integer(s.avgHeartRate); }
        if (id == HR_ZONE)          { return Format.integer(s.hrZone); }
        if (id == LAP_TIME)         { return Format.lapTime(s.lapElapsedMs); }
        if (id == LAP_DISTANCE)     { return Format.distance(s.lapDistance, statute); }
        if (id == LAP_AVG_SPEED)    { return Format.speed(s.lapAvgSpeed, statute); }
        if (id == CALORIES)         { return Format.integer(s.calories); }
        if (id == TIME_OF_DAY)      { return Format.timeOfDay(s.timeOfDayMin, is24Hour); }
        if (id == MAX_PUSH_CADENCE) { return Format.integer(s.maxPushCadence); }
        return Format.PLACEHOLDER;
    }

    // Full name, for the watch menu and the phone settings.
    function nameId(id as Number) as ResourceId {
        return [
            Rez.Strings.NameSpeed, Rez.Strings.NameDistance, Rez.Strings.NameHeartRate,
            Rez.Strings.NameAvgSpeed, Rez.Strings.NamePushCadence, Rez.Strings.NameGlide,
            Rez.Strings.NamePushIndex, Rez.Strings.NameBalance, Rez.Strings.NameMaxSpeed,
            Rez.Strings.NamePace, Rez.Strings.NameMaxHr, Rez.Strings.NameAvgHr,
            Rez.Strings.NameHrZone, Rez.Strings.NameLapTime, Rez.Strings.NameLapDistance,
            Rez.Strings.NameLapAvgSpeed, Rez.Strings.NameCalories, Rez.Strings.NameTimeOfDay,
            Rez.Strings.NameMaxPushCadence
        ][id] as ResourceId;
    }

    // Label above a value in the big slot; distance and speed carry the unit.
    function heroLabelId(id as Number, statute as Boolean) as ResourceId {
        if (id == SPEED)         { return statute ? Rez.Strings.HeroSpeedMph : Rez.Strings.HeroSpeedKph; }
        if (id == DISTANCE)      { return statute ? Rez.Strings.HeroDistanceMi : Rez.Strings.HeroDistanceKm; }
        if (id == AVG_SPEED)     { return statute ? Rez.Strings.HeroAvgSpeedMph : Rez.Strings.HeroAvgSpeedKph; }
        if (id == MAX_SPEED)     { return statute ? Rez.Strings.HeroMaxSpeedMph : Rez.Strings.HeroMaxSpeedKph; }
        if (id == PACE)          { return statute ? Rez.Strings.HeroPaceMi : Rez.Strings.HeroPaceKm; }
        if (id == LAP_DISTANCE)  { return statute ? Rez.Strings.HeroLapDistanceMi : Rez.Strings.HeroLapDistanceKm; }
        if (id == LAP_AVG_SPEED) { return statute ? Rez.Strings.HeroLapAvgSpeedMph : Rez.Strings.HeroLapAvgSpeedKph; }
        return [
            Rez.Strings.HeroSpeedKph, Rez.Strings.HeroDistanceKm, Rez.Strings.HeroHeartRate,
            Rez.Strings.HeroAvgSpeedKph, Rez.Strings.HeroPushCadence, Rez.Strings.HeroGlide,
            Rez.Strings.HeroPushIndex, Rez.Strings.HeroBalance, Rez.Strings.HeroMaxSpeedKph,
            Rez.Strings.HeroPaceKm, Rez.Strings.HeroMaxHr, Rez.Strings.HeroAvgHr,
            Rez.Strings.HeroHrZone, Rez.Strings.HeroLapTime, Rez.Strings.HeroLapDistanceKm,
            Rez.Strings.HeroLapAvgSpeedKph, Rez.Strings.HeroCalories, Rez.Strings.HeroTimeOfDay,
            Rez.Strings.HeroMaxPushCadence
        ][id] as ResourceId;
    }

    // Short label above a value in a small slot (70 px).
    function slotLabelId(id as Number) as ResourceId {
        return [
            Rez.Strings.SlotSpeed, Rez.Strings.SlotDistance, Rez.Strings.SlotHeartRate,
            Rez.Strings.SlotAvgSpeed, Rez.Strings.SlotPushCadence, Rez.Strings.SlotGlide,
            Rez.Strings.SlotPushIndex, Rez.Strings.SlotBalance, Rez.Strings.SlotMaxSpeed,
            Rez.Strings.SlotPace, Rez.Strings.SlotMaxHr, Rez.Strings.SlotAvgHr,
            Rez.Strings.SlotHrZone, Rez.Strings.SlotLapTime, Rez.Strings.SlotLapDistance,
            Rez.Strings.SlotLapAvgSpeed, Rez.Strings.SlotCalories, Rez.Strings.SlotTimeOfDay,
            Rez.Strings.SlotMaxPushCadence
        ][id] as ResourceId;
    }

    // The order fields appear in the picker: grouped, independent of ids.
    function pickerOrder() as Array<Number> {
        return [
            SPEED, MAX_SPEED, AVG_SPEED, PACE, DISTANCE,
            HEART_RATE, MAX_HR, AVG_HR, HR_ZONE,
            LAP_TIME, LAP_DISTANCE, LAP_AVG_SPEED,
            PUSH_CADENCE, MAX_PUSH_CADENCE, GLIDE, PUSH_INDEX, BALANCE,
            CALORIES, TIME_OF_DAY
        ] as Array<Number>;
    }
}
```

- [ ] **Step 5: Move the data page to the new labels**

Replace `source/ui/DataPageView.mc` entirely:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Renders whichever PageSpec is current (addendum §3.1): header, hero value,
// three footer cells, page dots, and a brief LAP banner.
class DataPageView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _geo     as LayoutGeometry.Hero?;
    private var _statute as Boolean = false;
    private var _is24    as Boolean = true;

    // Loaded once in onLayout so onUpdate loads no resources.
    // Per page: the hero label, then the three slot labels.
    private var _labels      as Array<Array<String> > = [] as Array<Array<String> >;
    private var _titles      as Array<String> = [] as Array<String>;
    private var _paused      as String = "";
    private var _autoPaused  as String = "";
    private var _battery     as String = "";
    private var _lap         as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _geo = new LayoutGeometry.Hero(dc.getWidth(), dc.getHeight());
        var settings = System.getDeviceSettings();
        _statute = settings.distanceUnits == System.UNIT_STATUTE;
        _is24 = settings.is24Hour;

        _labels = [] as Array<Array<String> >;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            var page = _model.pages[p];
            var labels = [WatchUi.loadResource(Fields.heroLabelId(page.hero, _statute)) as String] as Array<String>;
            for (var i = 0; i < 3; i += 1) {
                labels.add(WatchUi.loadResource(Fields.slotLabelId(page.footer[i])) as String);
            }
            _labels.add(labels);
        }
        _titles = [] as Array<String>;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            _titles.add(WatchUi.loadResource(_model.pages[p].titleId) as String);
        }
        _paused     = WatchUi.loadResource(Rez.Strings.HeaderPaused) as String;
        _autoPaused = WatchUi.loadResource(Rez.Strings.HeaderAutoPaused) as String;
        _battery    = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
        _lap        = WatchUi.loadResource(Rez.Strings.LapBanner) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var s = _model.snapshot;
        var page = _model.currentPage();

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        _drawHeader(dc, g, s);
        _drawRules(dc, g);

        // Hero
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        var labels = _labels[_model.pageIndex];
        dc.drawText(g.centerX, g.heroLabelY, Fonts.LABEL, labels[0], CENTER);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.centerX, g.heroValueY, Fonts.HERO,
            Fields.value(page.hero, s, _statute, _is24), CENTER);

        // Footer
        for (var i = 0; i < 3; i += 1) {
            var id = page.footer[i];
            var x = g.cellCenterX(i);
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerLabelY, Fonts.LABEL, labels[i + 1], CENTER);
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerValueY, Fonts.FOOTER, Fields.value(id, s, _statute, _is24), CENTER);
        }

        _drawPageDots(dc, g);

        if (_model.lapBannerVisible(System.getTimer())) {
            dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, g.heroTop, g.width, 32);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(g.centerX, g.heroTop + 16, Fonts.MENU,
                _lap + " " + s.lapNumber.format("%d"), CENTER);
        }
    }

    private function _drawHeader(dc as Graphics.Dc, g as LayoutGeometry.Hero, s as Snapshot) as Void {
        dc.setColor(Status.gpsColor(s.gpsQuality), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(g.headerDotX, g.headerCenterY, 6);

        var mode = Status.headerMode(s);
        var title = _titles[_model.pageIndex];
        var color = Theme.VALUE;
        if (mode == Status.HEADER_PAUSED) {
            title = _paused;
            color = Theme.WARN;
        } else if (mode == Status.HEADER_AUTO_PAUSED) {
            title = _autoPaused;
            color = Theme.WARN;
        } else if (mode == Status.HEADER_LOW_BATTERY) {
            title = _battery + " " + Format.integer(s.batteryPct) + "%";
            color = Theme.BAD;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.headerTitleX, g.headerCenterY, Fonts.LABEL, title, LEFT);

        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.headerTimeX, g.headerCenterY, Fonts.HEADER,
            Format.duration(s.elapsedMs), RIGHT);
    }

    private function _drawRules(dc as Graphics.Dc, g as LayoutGeometry.Hero) as Void {
        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, LayoutGeometry.HEADER_H, g.width, LayoutGeometry.RULE_W);
        dc.fillRectangle(0, g.heroBottom, g.width, LayoutGeometry.RULE_W);
        var dividerH = g.dotsY - 8 - g.footerTop;
        dc.fillRectangle(g.cellLeft(1) - 1, g.footerTop, LayoutGeometry.RULE_W, dividerH);
        dc.fillRectangle(g.cellLeft(2) - 1, g.footerTop, LayoutGeometry.RULE_W, dividerH);
    }

    private function _drawPageDots(dc as Graphics.Dc, g as LayoutGeometry.Hero) as Void {
        var count = _model.pages.size();
        var x = g.centerX - (count - 1) * 6;
        for (var i = 0; i < count; i += 1) {
            dc.setColor(i == _model.pageIndex ? Theme.VALUE : Theme.DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + i * 12, g.dotsY, 3);
        }
    }
}
```

- [ ] **Step 6: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
monkeyc -f monkey.jungle -o bin/release.prg -y developer_key.der -d venusq -l 3 2>&1 | tail -1
```

Expected: `Ran 86 tests`, `PASSED (passed=86, failed=0, errors=0)`, then `BUILD SUCCESSFUL`.

- [ ] **Step 7: Commit**

```bash
git add source/ui/Snapshot.mc source/ui/Fields.mc source/ui/DataPageView.mc \
        resources/strings/strings.xml tests/FieldsTest.mc tests/DisplayModelTest.mc \
        tests/FakeDataTest.mc tests/FitTest.mc
git commit -m "feat: nineteen data fields with frozen ids and per-slot labels"
```

---

## Task 3: Fake values for the new fields, and lap values

`FakeSource` fills every new source field in every scenario, with `extremes` giving each its widest value. `AppModel` works out lap time, distance, and average speed from elapsed and distance, so a future `LiveSource` gets laps for free.

**Files:**
- Modify: `source/ui/FakeSource.mc`, `source/AppModel.mc` (each replaced entirely)
- Modify: `tests/FakeDataTest.mc`, `tests/AppModelTest.mc` (each replaced entirely)

**Interfaces:**
- Consumes: Task 1's `HrZones.zoneFor`; Task 2's `Snapshot` fields
- Produces: `AppModel` fills `lapElapsedMs`, `lapDistance`, `lapAvgSpeed` after every source fill; a lap restarts them

- [ ] **Step 1: Write the failing tests**

Replace `tests/FakeDataTest.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.Position;

(:test)
module FakeFixtures {
    function snapshotIn(state as Number) as Snapshot {
        var s = new Snapshot();
        s.state = state;
        return s;
    }

    function fillTimes(source as FakeSource, s as Snapshot, times as Number) as Void {
        for (var i = 0; i < times; i += 1) {
            source.fill(s);
        }
    }
}

(:test)
function testFakeControllerFollowsTheTable(logger as Test.Logger) as Boolean {
    var c = new FakeController();
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    Test.assert(c.handle(SessionState.EV_PAUSE));
    Test.assert(c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    TestSupport.assertEq(c.getLastError(), null);
    return true;
}

(:test)
function testFakeControllerRefusalKeepsState(logger as Test.Logger) as Boolean {
    var c = new FakeController();
    Test.assert(!c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.handle(SessionState.EV_START));
    Test.assert(!c.handle(SessionState.EV_DISCARD));   // must pause first
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testBaseControllerRefusesAndExplains(logger as Test.Logger) as Boolean {
    // What the release build ships until SessionController exists.
    var c = new Controller();
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.getLastError() != null);
    return true;
}

(:test)
function testBaseSourceReportsNothing(logger as Test.Logger) as Boolean {
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    s.heartRate = 150;
    new Source().fill(s);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testElapsedAdvancesOnlyWhileRecording(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 0);
    s.state = SessionState.STATE_RECORDING;
    FakeFixtures.fillTimes(source, s, 3);
    TestSupport.assertEq(s.elapsedMs, 3000);
    s.state = SessionState.STATE_PAUSED;
    FakeFixtures.fillTimes(source, s, 2);
    TestSupport.assertEq(s.elapsedMs, 3000);
    s.state = SessionState.STATE_RECORDING;
    s.autoPaused = true;
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 3000);
    return true;
}

(:test)
function testTenXTimeScale(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 10);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 2);
    TestSupport.assertEq(s.elapsedMs, 20000);
    return true;
}

(:test)
function testNormalHasValuesWhileRecording(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 3);
    // Lap values come from AppModel, not the source; everything else is filled.
    for (var id = 0; id < Fields.COUNT; id += 1) {
        if (id == Fields.LAP_TIME || id == Fields.LAP_DISTANCE || id == Fields.LAP_AVG_SPEED) {
            continue;
        }
        Test.assert(!Fields.value(id, s, false, true).equals(Format.PLACEHOLDER));
    }
    return true;
}

(:test)
function testIdleHasNoTechniqueValues(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.pushCadence, null);
    TestSupport.assertEq(s.symmetry, null);
    Test.assert(s.heartRate != null);
    return true;
}

(:test)
function testNullsLeavesEveryValueNull(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NULLS, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 3);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    TestSupport.assertEq(s.gpsQuality, null);
    TestSupport.assertEq(s.batteryPct, null);
    TestSupport.assertEq(s.avgHeartRate, null);
    TestSupport.assertEq(s.elapsedMs, 3000);   // the timer still runs
    return true;
}

(:test)
function testExtremesAreTheWidestValues(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.EXTREMES, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    source.fill(s);
    TestSupport.assertEq(Format.duration(s.elapsedMs), "10:00:01");
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "100.0");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "199");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false, true), "0:100");
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "199");
    TestSupport.assertEq(Fields.value(Fields.HR_ZONE, s, false, true), "5");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "9999");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, true), "23:59");
    TestSupport.assertEq(Fields.value(Fields.MAX_PUSH_CADENCE, s, false, true), "199");
    return true;
}

(:test)
function testLowBatteryScenario(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.LOW_BATTERY, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    source.fill(s);
    TestSupport.assertEq(s.batteryPct, 12);
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_LOW_BATTERY);
    return true;
}

(:test)
function testGpsLostAlternates(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.GPS_LOST, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    var sawGood = false;
    var sawLost = false;
    for (var i = 0; i < 30; i += 1) {
        source.fill(s);
        if (s.gpsQuality == Position.QUALITY_GOOD) { sawGood = true; }
        if (s.gpsQuality == Position.QUALITY_NOT_AVAILABLE) { sawLost = true; }
    }
    Test.assert(sawGood && sawLost);
    return true;
}

(:test)
function testNormalGpsAcquiresAfterFiveTicks(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_POOR);
    FakeFixtures.fillTimes(source, s, 5);
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_GOOD);
    return true;
}

(:test)
function testResetRestartsTheScript(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 4);
    source.reset(Scenario.NULLS, 1);
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 1000);
    TestSupport.assertEq(s.heartRate, null);
    return true;
}

(:test)
function testMaxesTrackAndHoldThroughPause(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 12);
    var topSpeed = s.maxSpeed;
    var topHr = s.maxHeartRate;
    Test.assert(topSpeed != null && (topSpeed as Float) >= 5.5);
    s.state = SessionState.STATE_PAUSED;
    FakeFixtures.fillTimes(source, s, 3);
    TestSupport.assertEq(s.maxSpeed, topSpeed);     // stopping does not lower a max
    TestSupport.assertEq(s.maxHeartRate, topHr);
    return true;
}

(:test)
function testIdleHasClockAndZoneButNoSessionTotals(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    Test.assert(s.timeOfDayMin != null);
    Test.assert(s.hrZone != null);
    TestSupport.assertEq(s.maxSpeed, null);
    TestSupport.assertEq(s.calories, null);
    TestSupport.assertEq(s.maxPushCadence, null);
    return true;
}
```

Replace `tests/AppModelTest.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
module ModelFixtures {
    function model() as AppModel {
        return new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    }

    // Reports a different value on every fill, whatever the state — like a
    // live source whose Activity.Info resets after session.save().
    class CountingSource extends Source {
        var fills as Number = 0;

        function initialize() {
            Source.initialize();
        }

        function fill(s as Snapshot) as Void {
            fills += 1;
            s.elapsedMs = fills * 1000;
        }
    }
}

(:test)
function testLapCountsOnlyAcceptedLaps(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    Test.assert(!m.send(SessionState.EV_LAP));          // refused in IDLE
    TestSupport.assertEq(m.snapshot.lapNumber, 0);
    Test.assert(m.send(SessionState.EV_START));
    Test.assert(m.send(SessionState.EV_LAP));
    Test.assert(m.send(SessionState.EV_LAP));
    TestSupport.assertEq(m.snapshot.lapNumber, 2);
    return true;
}

(:test)
function testPauseShowsMenuAndResumeHidesIt(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    Test.assert(!m.pausedMenuVisible);
    m.send(SessionState.EV_PAUSE);
    Test.assert(m.pausedMenuVisible);
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_PAUSED);
    m.send(SessionState.EV_RESUME);
    Test.assert(!m.pausedMenuVisible);
    return true;
}

(:test)
function testRefusedEventChangesNothing(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    Test.assert(!m.send(SessionState.EV_SAVE));         // must pause first
    TestSupport.assertEq(m.state(), SessionState.STATE_RECORDING);
    Test.assert(!m.pausedMenuVisible);
    return true;
}

(:test)
function testTickCopiesStateThenFills(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.tick();
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_RECORDING);
    TestSupport.assertEq(m.snapshot.elapsedMs, 1000);
    return true;
}

(:test)
function testPagesWrapBothWays(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    TestSupport.assertEq(m.pageIndex, 0);
    m.nextPage();
    TestSupport.assertEq(m.pageIndex, 1);
    m.nextPage();
    TestSupport.assertEq(m.pageIndex, 0);
    m.previousPage();
    TestSupport.assertEq(m.pageIndex, 1);
    TestSupport.assertEq(m.currentPage().hero, Fields.PUSH_CADENCE);
    return true;
}

(:test)
function testLapBannerLastsTwoSeconds(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    Test.assert(!m.lapBannerVisible(5000));
    m.markLap(1000);
    Test.assert(m.lapBannerVisible(1000));
    Test.assert(m.lapBannerVisible(2999));
    Test.assert(!m.lapBannerVisible(3000));
    return true;
}

(:test)
function testScreenForEveryState(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_START);
    m.send(SessionState.EV_START);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_DATA);
    m.send(SessionState.EV_PAUSE);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_PAUSED);
    m.pausedMenuVisible = false;                     // bottom button on Paused
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_DATA);
    m.send(SessionState.EV_SAVE);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_SUMMARY);
    return true;
}

(:test)
function testDiscardedMapsToStart(logger as Test.Logger) as Boolean {
    // The app exits right after a discard; if a frame is drawn first it must
    // not be the data page of a session that no longer exists.
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.send(SessionState.EV_PAUSE);
    m.send(SessionState.EV_DISCARD);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_START);
    return true;
}

(:test)
function testSavedSnapshotIsFrozen(logger as Test.Logger) as Boolean {
    // The summary must keep showing the session that was saved, even if the
    // source reports something else afterwards.
    var source = new ModelFixtures.CountingSource();
    var m = new AppModel(new FakeController(), source);
    m.send(SessionState.EV_START);
    m.tick();
    m.send(SessionState.EV_PAUSE);
    m.tick();
    var saved = m.snapshot.elapsedMs;
    m.send(SessionState.EV_SAVE);
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.elapsedMs, saved);
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_SAVED);
    return true;
}

(:test)
function testLapBeforeFirstLapIsTheWholeSession(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.tick();
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, m.snapshot.elapsedMs);
    TestSupport.assertEq(m.snapshot.lapDistance, m.snapshot.distance);
    Test.assert(m.snapshot.lapAvgSpeed != null);
    return true;
}

(:test)
function testLapRestartsAtEachLap(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.tick();
    m.tick();
    m.tick();
    var distanceAtLap = m.snapshot.distance as Float;
    m.send(SessionState.EV_LAP);
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 2000);
    var lapDistance = m.snapshot.lapDistance as Float;
    var expected = (m.snapshot.distance as Float) - distanceAtLap;
    Test.assert((lapDistance - expected).abs() < 0.001);
    m.send(SessionState.EV_LAP);
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 1000);
    return true;
}

(:test)
function testLapValuesFollowMissingInputs(logger as Test.Logger) as Boolean {
    // The nulls scenario still runs the timer but has no distance.
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NULLS, 1));
    m.send(SessionState.EV_START);
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 2000);
    TestSupport.assertEq(m.snapshot.lapDistance, null);
    TestSupport.assertEq(m.snapshot.lapAvgSpeed, null);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | grep -E "ERROR$|FAIL$|^(PASSED|FAILED)"
```

Expected: it compiles (the fields exist since Task 2) and the run reports `FAILED` — the new-field and lap tests error on assertions because nothing fills those fields yet.

- [ ] **Step 3: Write the implementation**

Replace `source/ui/FakeSource.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Application;
import Toybox.Position;

// Scenario ids; the values match resources-prototype/settings/settings.xml.
(:fake_data)
module Scenario {
    const NORMAL      = 0;
    const NULLS       = 1;
    const EXTREMES    = 2;
    const GPS_LOST    = 3;
    const LOW_BATTERY = 4;
}

// Prototype only: scripted, deterministic values. Each fill() is one tick.
// Time only advances while recording and not auto-paused, like the real
// timer (spec §6.4).
(:fake_data)
class FakeSource extends Source {

    const TEN_HOURS_MS     = 36000000;
    const CLOCK_START_MIN  = 14 * 60 + 5;    // the fake clock starts at 14:05
    const KCAL_PER_MIN     = 10;

    private var _scenario  as Number;
    private var _scale     as Number;
    private var _tick      as Number = 0;
    private var _elapsedMs as Number = 0;
    private var _distanceM as Float  = 0.0;
    private var _maxSpeed  as Float  = 0.0;
    private var _maxHr     as Number = 0;
    private var _maxPush   as Number = 0;

    // Reads the scenario chosen in the simulator's app-settings editor.
    static function fromProperties() as FakeSource {
        var source = new FakeSource(Scenario.NORMAL, 1);
        source.reload();
        return source;
    }

    function initialize(scenario as Number, timeScale as Number) {
        Source.initialize();
        _scenario = scenario;
        _scale = timeScale;
    }

    function reload() as Void {
        var scenario = Application.Properties.getValue("FakeScenario") as Number;
        var tenX = Application.Properties.getValue("FakeTenX") as Boolean;
        reset(scenario, tenX ? 10 : 1);
    }

    function reset(scenario as Number, timeScale as Number) as Void {
        _scenario  = scenario;
        _scale     = timeScale;
        _tick      = 0;
        _elapsedMs = 0;
        _distanceM = 0.0;
        _maxSpeed  = 0.0;
        _maxHr     = 0;
        _maxPush   = 0;
    }

    function fill(s as Snapshot) as Void {
        _tick += 1;
        var moving = s.state == SessionState.STATE_RECORDING && !s.autoPaused;
        if (moving) {
            _elapsedMs += 1000 * _scale;
        }

        s.clearMeasurements();
        if (_scenario == Scenario.EXTREMES) {
            _fillExtremes(s);
            return;
        }

        s.elapsedMs = _elapsedMs;
        if (_scenario == Scenario.NULLS) {
            return;
        }

        var speed = moving ? 5.5 + 0.1 * _wave(20) : 0.0;
        _distanceM += speed * _scale;
        s.speed      = speed;
        s.distance   = _distanceM;
        var hr = moving ? 135 + _wave(30) : 96;
        s.heartRate  = hr;
        s.hrZone     = HrZones.zoneFor(hr, _zones());
        s.timeOfDayMin = CLOCK_START_MIN + (_tick * _scale) / 60;
        s.gpsQuality = _gps();
        s.batteryPct = _scenario == Scenario.LOW_BATTERY ? 12 : 78;

        if (_elapsedMs > 0) {
            s.avgSpeed     = _distanceM / (_elapsedMs / 1000.0);
            s.avgHeartRate = 141;
        }

        if (s.state != SessionState.STATE_IDLE) {
            if (speed > _maxSpeed) { _maxSpeed = speed; }
            if (hr > _maxHr) { _maxHr = hr; }
            s.maxSpeed     = _maxSpeed;
            s.maxHeartRate = _maxHr;
            s.calories     = _elapsedMs / 60000 * KCAL_PER_MIN;

            var push = moving ? 52 + _wave(16) : 0;
            if (push > _maxPush) { _maxPush = push; }
            s.pushCadence    = push;
            s.maxPushCadence = _maxPush;
            s.glideRatio     = 60 + _wave(10);
            s.pushIndex      = 65 + _wave(12);
            s.symmetry       = 46 + _wave(8);
            s.avgPushCadence = 56;
        }
    }

    // The widest value every field can show; FitTest checks these fit.
    private function _fillExtremes(s as Snapshot) as Void {
        s.elapsedMs      = TEN_HOURS_MS + _elapsedMs;
        s.speed          = 55.5;        // 199.8 km/h
        s.distance       = 100000.0;    // 100.0 km
        s.heartRate      = 199;
        s.avgSpeed       = 55.5;
        s.avgHeartRate   = 199;
        s.gpsQuality     = Position.QUALITY_GOOD;
        s.batteryPct     = 100;
        s.pushCadence    = 199;
        s.glideRatio     = 100;
        s.pushIndex      = 100;
        s.symmetry       = 0;           // "0:100"
        s.avgPushCadence = 199;
        s.maxSpeed       = 55.5;
        s.maxHeartRate   = 199;
        s.hrZone         = 5;
        s.calories       = 9999;
        s.timeOfDayMin   = 23 * 60 + 59;
        s.maxPushCadence = 199;
    }

    // Plausible profile zones: the zone-1 floor through max HR.
    private function _zones() as Array<Number> {
        return [100, 120, 140, 160, 175, 195] as Array<Number>;
    }

    private function _gps() as Number {
        if (_scenario == Scenario.GPS_LOST) {
            return (_tick / 10) % 2 == 0 ? Position.QUALITY_GOOD : Position.QUALITY_NOT_AVAILABLE;
        }
        return _tick <= 5 ? Position.QUALITY_POOR : Position.QUALITY_GOOD;
    }

    // Triangle wave over `period` ticks: 0 up to period/2 and back.
    private function _wave(period as Number) as Number {
        var t = _tick % period;
        var half = period / 2;
        return t <= half ? t : period - t;
    }
}
```

Replace `source/AppModel.mc` entirely:

```monkeyc
import Toybox.Lang;

// The single owner of UI state: the snapshot, the current page, and whether
// the Paused menu is showing. Delegates change it only through send() and the
// page/menu methods; views only read it.
class AppModel {

    const LAP_BANNER_MS = 2000;

    var snapshot          as Snapshot;
    var pages             as Array<PageSpec>;
    var pageIndex         as Number  = 0;
    var pausedMenuVisible as Boolean = false;

    private var _controller     as Controller;
    private var _source         as Source;
    private var _lapBannerUntil as Number = 0;

    // Elapsed time and distance when the current lap began (spec §3.3).
    private var _lapStartMs as Number = 0;
    private var _lapStartM  as Float  = 0.0;

    function initialize(controller as Controller, source as Source) {
        _controller = controller;
        _source = source;
        snapshot = new Snapshot();
        snapshot.state = controller.getState();
        pages = Pages.all();
    }

    // Forwards an event to the controller. On success, updates what the
    // controller does not own: lap count and Paused-menu visibility.
    function send(event as Number) as Boolean {
        if (!_controller.handle(event)) {
            return false;
        }
        if (event == SessionState.EV_LAP) {
            snapshot.lapNumber += 1;
            var elapsed = snapshot.elapsedMs;
            var distance = snapshot.distance;
            _lapStartMs = elapsed == null ? 0 : elapsed;
            _lapStartM = distance == null ? 0.0 : distance;
        } else if (event == SessionState.EV_PAUSE) {
            pausedMenuVisible = true;
        } else if (event == SessionState.EV_RESUME) {
            pausedMenuVisible = false;
        }
        snapshot.state = _controller.getState();
        return true;
    }

    // Called once per second by the app timer. After a save or discard the
    // snapshot is frozen: the summary shows the session that was saved, not
    // whatever a live source reports once the session is gone.
    function tick() as Void {
        var state = _controller.getState();
        snapshot.state = state;
        if (state == SessionState.STATE_SAVED || state == SessionState.STATE_DISCARDED) {
            return;
        }
        _source.fill(snapshot);
        _fillLap();
    }

    // Lap values follow elapsed and distance; before the first lap the lap is
    // the whole session. A missing input leaves what depends on it null.
    private function _fillLap() as Void {
        var elapsed = snapshot.elapsedMs;
        var distance = snapshot.distance;
        var lapMs = elapsed == null ? null : elapsed - _lapStartMs;
        var lapM = distance == null ? null : distance - _lapStartM;
        snapshot.lapElapsedMs = lapMs;
        snapshot.lapDistance = lapM;
        snapshot.lapAvgSpeed = null;
        if (lapMs != null && lapM != null && lapMs > 0) {
            snapshot.lapAvgSpeed = lapM / (lapMs / 1000.0);
        }
    }

    function state() as Number {
        return _controller.getState();
    }

    function lastError() as String? {
        return _controller.getLastError();
    }

    function source() as Source {
        return _source;
    }

    function currentPage() as PageSpec {
        return pages[pageIndex];
    }

    function nextPage() as Void {
        pageIndex = (pageIndex + 1) % pages.size();
    }

    function previousPage() as Void {
        pageIndex = (pageIndex + pages.size() - 1) % pages.size();
    }

    // `nowMs` is System.getTimer(); passed in so tests control time.
    function markLap(nowMs as Number) as Void {
        _lapBannerUntil = nowMs + LAP_BANNER_MS;
    }

    function lapBannerVisible(nowMs as Number) as Boolean {
        return nowMs < _lapBannerUntil;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 91 tests`, `PASSED (passed=91, failed=0, errors=0)`.

- [ ] **Step 5: Commit**

```bash
git add source/ui/FakeSource.mc source/AppModel.mc tests/FakeDataTest.mc tests/AppModelTest.mc
git commit -m "feat: fake values for new fields and lap values in the model"
```

---

## Task 4: Slot settings, phone dropdowns, and the UserProfile permission

The 8 slot choices become app properties. `FieldSettings` reads them, repairing anything invalid per slot; `Pages.fromSettings` builds the pages; `AppModel.reloadPages` re-reads them. The phone dropdowns come from `settings.xml`.

**Files:**
- Create: `source/ui/FieldSettings.mc`, `resources/properties/properties.xml`, `resources/settings/settings.xml`
- Modify: `source/ui/PageSpec.mc`, `source/AppModel.mc`, `resources/strings/strings.xml` (each replaced entirely), `manifest.xml` (one line)
- Modify: `tests/FitTest.mc`, `tests/DisplayModelTest.mc` (each replaced entirely: `Pages.all()` → `Pages.fromSettings(FieldSettings.defaults())`)
- Test: `tests/FieldSettingsTest.mc`

**Interfaces:**
- Consumes: Task 2's `Fields.COUNT` and ids
- Produces:
  - `FieldSettings.SLOT_COUNT` = 8; `keys() as Array<String>`; `defaults() as Array<Number>`; `slotIds(raw as Array) as Array<Number>`; `read() as Array<Number>`; `write(slot as Number, fieldId as Number) as Void`; `resetDefaults() as Void`
  - `Pages.fromSettings(ids as Array<Number>) as Array<PageSpec>` (replaces `Pages.all`)
  - `AppModel.reloadPages() as Void`

- [ ] **Step 1: Write the failing tests**

`tests/FieldSettingsTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
module SettingsFixtures {
    function assertIds(actual as Array<Number>, expected as Array<Number>) as Void {
        TestSupport.assertEq(actual.size(), expected.size());
        for (var i = 0; i < expected.size(); i += 1) {
            TestSupport.assertEq(actual[i], expected[i]);
        }
    }
}

(:test)
function testEmptySettingsGiveDefaults(logger as Test.Logger) as Boolean {
    var raw = [null, null, null, null, null, null, null, null] as Array;
    SettingsFixtures.assertIds(FieldSettings.slotIds(raw), FieldSettings.defaults());
    SettingsFixtures.assertIds(FieldSettings.slotIds([] as Array), FieldSettings.defaults());
    return true;
}

(:test)
function testDefaultsAreTheOriginalLayout(logger as Test.Logger) as Boolean {
    SettingsFixtures.assertIds(FieldSettings.defaults(), [
        Fields.SPEED, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
        Fields.PUSH_CADENCE, Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE
    ] as Array<Number>);
    return true;
}

(:test)
function testInvalidValueFallsBackForThatSlotOnly(logger as Test.Logger) as Boolean {
    // A bad phone edit must never break a page.
    var raw = [Fields.PACE, 99, -1, "speed", null, Fields.MAX_PUSH_CADENCE, 2.5, Fields.HR_ZONE] as Array;
    SettingsFixtures.assertIds(FieldSettings.slotIds(raw), [
        Fields.PACE, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
        Fields.PUSH_CADENCE, Fields.MAX_PUSH_CADENCE, Fields.PUSH_INDEX, Fields.HR_ZONE
    ] as Array<Number>);
    return true;
}

(:test)
function testWriteReadAndReset(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    FieldSettings.write(1, Fields.PACE);
    FieldSettings.write(4, Fields.TIME_OF_DAY);
    var ids = FieldSettings.read();
    TestSupport.assertEq(ids[1], Fields.PACE);
    TestSupport.assertEq(ids[4], Fields.TIME_OF_DAY);
    TestSupport.assertEq(ids[0], Fields.SPEED);
    FieldSettings.resetDefaults();
    SettingsFixtures.assertIds(FieldSettings.read(), FieldSettings.defaults());
    return true;
}

(:test)
function testPagesFromSettings(logger as Test.Logger) as Boolean {
    var ids = [
        Fields.MAX_SPEED, Fields.PACE, Fields.LAP_TIME, Fields.CALORIES,
        Fields.HR_ZONE, Fields.AVG_HR, Fields.MAX_HR, Fields.TIME_OF_DAY
    ] as Array<Number>;
    var pages = Pages.fromSettings(ids);
    TestSupport.assertEq(pages.size(), 2);
    TestSupport.assertEq(pages[0].titleId, Rez.Strings.PageSkate);
    TestSupport.assertEq(pages[0].hero, Fields.MAX_SPEED);
    SettingsFixtures.assertIds(pages[0].footer, [Fields.PACE, Fields.LAP_TIME, Fields.CALORIES] as Array<Number>);
    TestSupport.assertEq(pages[1].titleId, Rez.Strings.PageTechnique);
    TestSupport.assertEq(pages[1].hero, Fields.HR_ZONE);
    SettingsFixtures.assertIds(pages[1].footer, [Fields.AVG_HR, Fields.MAX_HR, Fields.TIME_OF_DAY] as Array<Number>);
    return true;
}

(:test)
function testModelPicksUpSettingsOnReload(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    TestSupport.assertEq(m.pages[0].hero, Fields.SPEED);
    FieldSettings.write(0, Fields.MAX_SPEED);
    TestSupport.assertEq(m.pages[0].hero, Fields.SPEED);       // not until reloaded
    m.reloadPages();
    TestSupport.assertEq(m.pages[0].hero, Fields.MAX_SPEED);
    FieldSettings.resetDefaults();
    return true;
}
```

Replace `tests/DisplayModelTest.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.Position;
import Toybox.WatchUi;

(:test)
function testNewSnapshotHasNoMeasurements(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    TestSupport.assertEq(s.state, SessionState.STATE_IDLE);
    TestSupport.assertEq(s.lapNumber, 0);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testClearMeasurementsKeepsStateAndLaps(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.state = SessionState.STATE_RECORDING;
    s.lapNumber = 3;
    s.heartRate = 150;
    s.speed = 6.0;
    s.clearMeasurements();
    TestSupport.assertEq(s.heartRate, null);
    TestSupport.assertEq(s.speed, null);
    TestSupport.assertEq(s.state, SessionState.STATE_RECORDING);
    TestSupport.assertEq(s.lapNumber, 3);
    return true;
}

(:test)
function testFieldValuesUseFormat(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.speed = 10.0;
    s.distance = 12840.0;
    s.heartRate = 148;
    s.symmetry = 48;
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "36.0");
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, true, true), "22.4");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "12.84");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "148");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false, true), "48:52");
    return true;
}

(:test)
function testPagesReferToValidFields(logger as Test.Logger) as Boolean {
    var pages = Pages.fromSettings(FieldSettings.defaults());
    TestSupport.assertEq(pages.size(), 2);
    for (var p = 0; p < pages.size(); p += 1) {
        Test.assert(pages[p].hero >= 0 && pages[p].hero < Fields.COUNT);
        TestSupport.assertEq(pages[p].footer.size(), 3);
        for (var f = 0; f < 3; f += 1) {
            Test.assert(pages[p].footer[f] >= 0 && pages[p].footer[f] < Fields.COUNT);
        }
    }
    return true;
}

(:test)
function testHeaderModePriority(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.state = SessionState.STATE_RECORDING;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    s.batteryPct = 14;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_LOW_BATTERY);
    s.autoPaused = true;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_AUTO_PAUSED);
    s.state = SessionState.STATE_PAUSED;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAUSED);
    return true;
}

(:test)
function testBatteryThresholdIsBelowFifteen(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.batteryPct = 15;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    s.batteryPct = null;   // unknown battery is not a warning
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    return true;
}

(:test)
function testGpsColours(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Status.gpsColor(null), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_NOT_AVAILABLE), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_LAST_KNOWN), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_POOR), Theme.WARN);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_USABLE), Theme.GOOD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_GOOD), Theme.GOOD);
    return true;
}
```

Replace `tests/FitTest.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.Graphics;
import Toybox.WatchUi;

// Font choices are decided by these tests, not by eye (addendum §3.1).
// Each test measures the widest string a real value can produce.

(:test)
module FitFixtures {

    const PADDING = 4;

    function dc() as Graphics.Dc {
        return new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    }

    function width(dc as Graphics.Dc, text as String, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(text, font);
    }

    function label(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}

(:test)
function testHeroFitsWidestValues(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var maxW = g.width - 2 * g.insetX - FitFixtures.PADDING;
    var widest = [Format.speed(55.5, false), Format.integer(199), Format.PLACEHOLDER] as Array<String>;
    for (var i = 0; i < widest.size(); i += 1) {
        var w = FitFixtures.width(dc, widest[i], Fonts.HERO);
        logger.debug("hero '" + widest[i] + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    var valueH = Graphics.getFontHeight(Fonts.HERO);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(g.heroValueY - valueH / 2 >= g.heroLabelY + labelH / 2);
    Test.assert(g.heroValueY + valueH / 2 <= g.heroBottom);
    return true;
}

(:test)
function testFooterFitsWidestValues(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var maxW = g.cellWidth - FitFixtures.PADDING;
    var widest = [
        Format.distance(100000.0, false), Format.distance(99990.0, false),
        Format.speed(55.5, false), Format.integer(199), Format.balance(0),
        Format.PLACEHOLDER
    ] as Array<String>;
    for (var i = 0; i < widest.size(); i += 1) {
        var w = FitFixtures.width(dc, widest[i], Fonts.FOOTER);
        logger.debug("footer '" + widest[i] + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    var valueH = Graphics.getFontHeight(Fonts.FOOTER);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(g.footerValueY - valueH / 2 >= g.footerLabelY + labelH / 2);
    Test.assert(g.footerValueY + valueH / 2 <= g.dotsY - FitFixtures.PADDING);
    return true;
}

(:test)
function testLabelsFit(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var pages = Pages.fromSettings(FieldSettings.defaults());
    for (var p = 0; p < pages.size(); p += 1) {
        for (var u = 0; u < 2; u += 1) {
            var statute = u == 1;
            var heroLabel = FitFixtures.label(Fields.heroLabelId(pages[p].hero, statute));
            Test.assert(FitFixtures.width(dc, heroLabel, Fonts.LABEL) <= g.width - 2 * g.insetX);
            for (var f = 0; f < 3; f += 1) {
                var text = FitFixtures.label(Fields.slotLabelId(pages[p].footer[f]));
                var w = FitFixtures.width(dc, text, Fonts.LABEL);
                logger.debug("label '" + text + "' = " + w);
                Test.assert(w <= g.cellWidth - FitFixtures.PADDING);
            }
        }
    }
    return true;
}

(:test)
function testHeaderFitsTenHourTimerAndLongestTitle(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);   // "10:59:00"
    var timeLeft = g.headerTimeX - FitFixtures.width(dc, time, Fonts.HEADER);
    Test.assert(Graphics.getFontHeight(Fonts.HEADER) <= LayoutGeometry.HEADER_H);
    // Every possible left-side title must end before the timer starts.
    var titles = [
        FitFixtures.label(Rez.Strings.PageSkate),
        FitFixtures.label(Rez.Strings.PageTechnique),
        FitFixtures.label(Rez.Strings.HeaderPaused),
        FitFixtures.label(Rez.Strings.HeaderAutoPaused),
        FitFixtures.label(Rez.Strings.HeaderBattery) + " 14%"
    ] as Array<String>;
    for (var i = 0; i < titles.size(); i += 1) {
        var right = g.headerTitleX + FitFixtures.width(dc, titles[i], Fonts.LABEL);
        logger.debug("title '" + titles[i] + "' ends " + right + ", timer starts " + timeLeft);
        Test.assert(right + FitFixtures.PADDING <= timeLeft);
    }
    return true;
}

(:test)
function testPausedBandFitsTenHourTimer(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var p = new LayoutGeometry.Paused(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);
    Test.assert(FitFixtures.width(dc, time, Fonts.BIG_TIME) <= p.width - 2 * p.insetX);
    var timeH = Graphics.getFontHeight(Fonts.BIG_TIME);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(p.bandTimeY - timeH / 2 >= p.bandLabelY + labelH / 2);
    Test.assert(p.bandTimeY + timeH / 2 <= p.bandBottom);
    Test.assert(Graphics.getFontHeight(Fonts.MENU) <= p.rowHeight);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `FieldSettings`, `fromSettings`, `reloadPages`.

- [ ] **Step 3: Write the settings module and pages**

`source/ui/FieldSettings.mc`:

```monkeyc
import Toybox.Application;
import Toybox.Lang;

// The 8 slot choices, stored as app properties so the watch menu and the
// Garmin Connect phone settings edit the same values (spec §5.1).
// Slot order: page 0 big, left, middle, right; then page 1 the same.
module FieldSettings {

    const SLOT_COUNT = 8;

    function keys() as Array<String> {
        return [
            "Page0Hero", "Page0Slot0", "Page0Slot1", "Page0Slot2",
            "Page1Hero", "Page1Slot0", "Page1Slot1", "Page1Slot2"
        ] as Array<String>;
    }

    // Today's layout. Must match resources/properties/properties.xml.
    function defaults() as Array<Number> {
        return [
            Fields.SPEED, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
            Fields.PUSH_CADENCE, Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE
        ] as Array<Number>;
    }

    // Anything that is not a valid field id falls back to that slot's
    // default, so a bad edit can never break a page.
    function slotIds(raw as Array) as Array<Number> {
        var ids = defaults();
        for (var slot = 0; slot < SLOT_COUNT && slot < raw.size(); slot += 1) {
            var value = raw[slot];
            if (value instanceof Number && value >= 0 && value < Fields.COUNT) {
                ids[slot] = value;
            }
        }
        return ids;
    }

    function read() as Array<Number> {
        var names = keys();
        var raw = [] as Array;
        for (var slot = 0; slot < SLOT_COUNT; slot += 1) {
            raw.add(readRaw(names[slot]));
        }
        return slotIds(raw);
    }

    function readRaw(key as String) as Object? {
        try {
            return Application.Properties.getValue(key);
        } catch (e) {
            return null;
        }
    }

    function write(slot as Number, fieldId as Number) as Void {
        Application.Properties.setValue(keys()[slot], fieldId);
    }

    function resetDefaults() as Void {
        var names = keys();
        var ids = defaults();
        for (var slot = 0; slot < SLOT_COUNT; slot += 1) {
            Application.Properties.setValue(names[slot], ids[slot]);
        }
    }
}
```

Replace `source/ui/PageSpec.mc` entirely:

```monkeyc
import Toybox.Lang;

// One data page: a hero field and three footer fields, by Fields id.
class PageSpec {
    var titleId as ResourceId;
    var hero    as Number;
    var footer  as Array<Number>;

    function initialize(titleId as ResourceId, hero as Number, footer as Array<Number>) {
        self.titleId = titleId;
        self.hero = hero;
        self.footer = footer;
    }
}

module Pages {
    // Builds the two pages from the 8 slot ids (FieldSettings order).
    function fromSettings(ids as Array<Number>) as Array<PageSpec> {
        return [
            new PageSpec(Rez.Strings.PageSkate, ids[0], [ids[1], ids[2], ids[3]] as Array<Number>),
            new PageSpec(Rez.Strings.PageTechnique, ids[4], [ids[5], ids[6], ids[7]] as Array<Number>)
        ] as Array<PageSpec>;
    }
}
```

Replace `source/AppModel.mc` entirely:

```monkeyc
import Toybox.Lang;

// The single owner of UI state: the snapshot, the current page, and whether
// the Paused menu is showing. Delegates change it only through send() and the
// page/menu methods; views only read it.
class AppModel {

    const LAP_BANNER_MS = 2000;

    var snapshot          as Snapshot;
    var pages             as Array<PageSpec>;
    var pageIndex         as Number  = 0;
    var pausedMenuVisible as Boolean = false;

    private var _controller     as Controller;
    private var _source         as Source;
    private var _lapBannerUntil as Number = 0;

    // Elapsed time and distance when the current lap began (spec §3.3).
    private var _lapStartMs as Number = 0;
    private var _lapStartM  as Float  = 0.0;

    function initialize(controller as Controller, source as Source) {
        _controller = controller;
        _source = source;
        snapshot = new Snapshot();
        snapshot.state = controller.getState();
        pages = Pages.fromSettings(FieldSettings.read());
    }

    // Forwards an event to the controller. On success, updates what the
    // controller does not own: lap count and Paused-menu visibility.
    function send(event as Number) as Boolean {
        if (!_controller.handle(event)) {
            return false;
        }
        if (event == SessionState.EV_LAP) {
            snapshot.lapNumber += 1;
            var elapsed = snapshot.elapsedMs;
            var distance = snapshot.distance;
            _lapStartMs = elapsed == null ? 0 : elapsed;
            _lapStartM = distance == null ? 0.0 : distance;
        } else if (event == SessionState.EV_PAUSE) {
            pausedMenuVisible = true;
        } else if (event == SessionState.EV_RESUME) {
            pausedMenuVisible = false;
        }
        snapshot.state = _controller.getState();
        return true;
    }

    // Called once per second by the app timer. After a save or discard the
    // snapshot is frozen: the summary shows the session that was saved, not
    // whatever a live source reports once the session is gone.
    function tick() as Void {
        var state = _controller.getState();
        snapshot.state = state;
        if (state == SessionState.STATE_SAVED || state == SessionState.STATE_DISCARDED) {
            return;
        }
        _source.fill(snapshot);
        _fillLap();
    }

    // Lap values follow elapsed and distance; before the first lap the lap is
    // the whole session. A missing input leaves what depends on it null.
    private function _fillLap() as Void {
        var elapsed = snapshot.elapsedMs;
        var distance = snapshot.distance;
        var lapMs = elapsed == null ? null : elapsed - _lapStartMs;
        var lapM = distance == null ? null : distance - _lapStartM;
        snapshot.lapElapsedMs = lapMs;
        snapshot.lapDistance = lapM;
        snapshot.lapAvgSpeed = null;
        if (lapMs != null && lapM != null && lapMs > 0) {
            snapshot.lapAvgSpeed = lapM / (lapMs / 1000.0);
        }
    }

    function state() as Number {
        return _controller.getState();
    }

    function lastError() as String? {
        return _controller.getLastError();
    }

    function source() as Source {
        return _source;
    }

    // Re-reads the slot settings. Called when the Start screen shows, so a
    // change from the watch menu or the phone applies to the next session.
    function reloadPages() as Void {
        pages = Pages.fromSettings(FieldSettings.read());
    }

    function currentPage() as PageSpec {
        return pages[pageIndex];
    }

    function nextPage() as Void {
        pageIndex = (pageIndex + 1) % pages.size();
    }

    function previousPage() as Void {
        pageIndex = (pageIndex + pages.size() - 1) % pages.size();
    }

    // `nowMs` is System.getTimer(); passed in so tests control time.
    function markLap(nowMs as Number) as Void {
        _lapBannerUntil = nowMs + LAP_BANNER_MS;
    }

    function lapBannerVisible(nowMs as Number) as Boolean {
        return nowMs < _lapBannerUntil;
    }
}
```

- [ ] **Step 4: Write the properties, phone settings, and strings**

`resources/properties/properties.xml`:

```xml
<properties>
    <!-- Field ids per slot; defaults must match FieldSettings.defaults(). -->
    <property id="Page0Hero" type="number">0</property>
    <property id="Page0Slot0" type="number">1</property>
    <property id="Page0Slot1" type="number">2</property>
    <property id="Page0Slot2" type="number">3</property>
    <property id="Page1Hero" type="number">4</property>
    <property id="Page1Slot0" type="number">5</property>
    <property id="Page1Slot1" type="number">6</property>
    <property id="Page1Slot2" type="number">7</property>
</properties>
```

`resources/settings/settings.xml` (one dropdown per slot, entries in `Fields.pickerOrder()`):

```xml
<settings>
    <!-- One dropdown per slot, in Fields.pickerOrder(). -->
    <setting propertyKey="@Properties.Page0Hero" title="@Strings.SettingPage0Hero">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Page0Slot0" title="@Strings.SettingPage0Slot0">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Page0Slot1" title="@Strings.SettingPage0Slot1">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Page0Slot2" title="@Strings.SettingPage0Slot2">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Page1Hero" title="@Strings.SettingPage1Hero">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Page1Slot0" title="@Strings.SettingPage1Slot0">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Page1Slot1" title="@Strings.SettingPage1Slot1">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Page1Slot2" title="@Strings.SettingPage1Slot2">
        <settingConfig type="list">
            <listEntry value="0">@Strings.NameSpeed</listEntry>
            <listEntry value="8">@Strings.NameMaxSpeed</listEntry>
            <listEntry value="3">@Strings.NameAvgSpeed</listEntry>
            <listEntry value="9">@Strings.NamePace</listEntry>
            <listEntry value="1">@Strings.NameDistance</listEntry>
            <listEntry value="2">@Strings.NameHeartRate</listEntry>
            <listEntry value="10">@Strings.NameMaxHr</listEntry>
            <listEntry value="11">@Strings.NameAvgHr</listEntry>
            <listEntry value="12">@Strings.NameHrZone</listEntry>
            <listEntry value="13">@Strings.NameLapTime</listEntry>
            <listEntry value="14">@Strings.NameLapDistance</listEntry>
            <listEntry value="15">@Strings.NameLapAvgSpeed</listEntry>
            <listEntry value="4">@Strings.NamePushCadence</listEntry>
            <listEntry value="18">@Strings.NameMaxPushCadence</listEntry>
            <listEntry value="5">@Strings.NameGlide</listEntry>
            <listEntry value="6">@Strings.NamePushIndex</listEntry>
            <listEntry value="7">@Strings.NameBalance</listEntry>
            <listEntry value="16">@Strings.NameCalories</listEntry>
            <listEntry value="17">@Strings.NameTimeOfDay</listEntry>
        </settingConfig>
    </setting>
</settings>
```

Replace `resources/strings/strings.xml` entirely (adds the eight setting titles):

```xml
<strings>
    <string id="AppName">Inline Skate</string>

    <!-- Labels still used by the Start, Paused and Summary screens -->
    <string id="LabelDistance">DIST</string>
    <string id="LabelHeartRate">HR</string>
    <string id="LabelAvgSpeed">AVG</string>

    <!-- Field names: watch menu and phone settings -->
    <string id="NameSpeed">Speed</string>
    <string id="NameDistance">Distance</string>
    <string id="NameHeartRate">Heart rate</string>
    <string id="NameAvgSpeed">Average speed</string>
    <string id="NamePushCadence">Push cadence</string>
    <string id="NameGlide">Glide</string>
    <string id="NamePushIndex">Push index</string>
    <string id="NameBalance">Balance L:R</string>
    <string id="NameMaxSpeed">Max speed</string>
    <string id="NamePace">Pace</string>
    <string id="NameMaxHr">Max HR</string>
    <string id="NameAvgHr">Average HR</string>
    <string id="NameHrZone">HR zone</string>
    <string id="NameLapTime">Lap time</string>
    <string id="NameLapDistance">Lap distance</string>
    <string id="NameLapAvgSpeed">Lap average speed</string>
    <string id="NameCalories">Calories</string>
    <string id="NameTimeOfDay">Time of day</string>
    <string id="NameMaxPushCadence">Max push cadence</string>

    <!-- Big-slot labels. Must fit the screen width (FitTest). -->
    <string id="HeroSpeedKph">SPEED KM/H</string>
    <string id="HeroSpeedMph">SPEED MPH</string>
    <string id="HeroDistanceKm">DISTANCE KM</string>
    <string id="HeroDistanceMi">DISTANCE MI</string>
    <string id="HeroHeartRate">HEART RATE</string>
    <string id="HeroAvgSpeedKph">AVG SPEED KM/H</string>
    <string id="HeroAvgSpeedMph">AVG SPEED MPH</string>
    <string id="HeroPushCadence">PUSHES/MIN</string>
    <string id="HeroGlide">GLIDE %</string>
    <string id="HeroPushIndex">PUSH INDEX</string>
    <string id="HeroBalance">BALANCE L:R</string>
    <string id="HeroMaxSpeedKph">MAX SPEED KM/H</string>
    <string id="HeroMaxSpeedMph">MAX SPEED MPH</string>
    <string id="HeroPaceKm">PACE /KM</string>
    <string id="HeroPaceMi">PACE /MI</string>
    <string id="HeroMaxHr">MAX HR</string>
    <string id="HeroAvgHr">AVG HR</string>
    <string id="HeroHrZone">HR ZONE</string>
    <string id="HeroLapTime">LAP TIME</string>
    <string id="HeroLapDistanceKm">LAP DISTANCE KM</string>
    <string id="HeroLapDistanceMi">LAP DISTANCE MI</string>
    <string id="HeroLapAvgSpeedKph">LAP AVG KM/H</string>
    <string id="HeroLapAvgSpeedMph">LAP AVG MPH</string>
    <string id="HeroCalories">CALORIES</string>
    <string id="HeroTimeOfDay">TIME OF DAY</string>
    <string id="HeroMaxPushCadence">MAX PUSHES/MIN</string>

    <!-- Small-slot labels. Must fit 70 px in FONT_XTINY (FitTest). -->
    <string id="SlotSpeed">SPEED</string>
    <string id="SlotDistance">DIST</string>
    <string id="SlotHeartRate">HR</string>
    <string id="SlotAvgSpeed">AVG</string>
    <string id="SlotPushCadence">CAD</string>
    <string id="SlotGlide">GLIDE</string>
    <string id="SlotPushIndex">PUSH</string>
    <string id="SlotBalance">L:R</string>
    <string id="SlotMaxSpeed">TOP</string>
    <string id="SlotPace">PACE</string>
    <string id="SlotMaxHr">TOP HR</string>
    <string id="SlotAvgHr">AVG HR</string>
    <string id="SlotHrZone">ZONE</string>
    <string id="SlotLapTime">LAP</string>
    <string id="SlotLapDistance">LAP D</string>
    <string id="SlotLapAvgSpeed">LAP SP</string>
    <string id="SlotCalories">KCAL</string>
    <string id="SlotTimeOfDay">CLOCK</string>
    <string id="SlotMaxPushCadence">PK CAD</string>

    <!-- Page titles and header states -->
    <string id="PageSkate">SKATE</string>
    <string id="PageTechnique">TECH</string>
    <string id="HeaderPaused">PAUSED</string>
    <string id="HeaderAutoPaused">AUTOPAUSE</string>
    <string id="HeaderBattery">BAT</string>
    <string id="LapBanner">LAP</string>

    <!-- Start screen -->
    <string id="StartTitle">INLINE SKATE</string>
    <string id="GpsSearching">GPS SEARCHING</string>
    <string id="GpsReady">GPS READY</string>
    <string id="GpsCanStart">ok to start now</string>
    <string id="StartHint">START</string>

    <!-- Paused and summary -->
    <string id="Resume">Resume</string>
    <string id="Save">Save</string>
    <string id="Discard">Discard</string>
    <string id="ConfirmDiscard">Discard activity?</string>
    <string id="Saved">SAVED</string>
    <string id="SummaryTime">TIME</string>
    <string id="SummaryAvgHr">AVG HR</string>
    <string id="SummaryAvgPush">AVG PUSH</string>
    <string id="UnitKm">km</string>
    <string id="UnitMi">mi</string>

    <!-- Phone settings titles -->
    <string id="SettingPage0Hero">SKATE page - big</string>
    <string id="SettingPage0Slot0">SKATE page - left</string>
    <string id="SettingPage0Slot1">SKATE page - middle</string>
    <string id="SettingPage0Slot2">SKATE page - right</string>
    <string id="SettingPage1Hero">TECH page - big</string>
    <string id="SettingPage1Slot0">TECH page - left</string>
    <string id="SettingPage1Slot1">TECH page - middle</string>
    <string id="SettingPage1Slot2">TECH page - right</string>

    <!-- Shown by the release build until the real SessionController exists -->
    <string id="ErrNoRecorder">Recording not built yet</string>
</strings>
```

- [ ] **Step 5: Add the permission**

In `manifest.xml`, add this line inside `<iq:permissions>`, directly after the `Sensor` line. Edit in place — do not regenerate the manifest, which would change the app id:

```xml
            <iq:uses-permission id="UserProfile"/>
```

```bash
grep -c 'uses-permission' manifest.xml
```

Expected: `4`.

- [ ] **Step 6: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 97 tests`, `PASSED (passed=97, failed=0, errors=0)`.

- [ ] **Step 7: Confirm both builds carry the right settings**

```bash
monkeyc -f monkey.jungle    -o bin/release.prg -y developer_key.der -d venusq -l 3 | tail -1
monkeyc -f prototype.jungle -o bin/proto.prg   -y developer_key.der -d venusq -l 3 | tail -1
grep -o '"key" *: *"[A-Za-z0-9]*"' bin/release-settings.json | wc -l
grep -o '"key" *: *"[A-Za-z0-9]*"' bin/proto-settings.json | wc -l
```

Expected: two `BUILD SUCCESSFUL`, then `8` (the slot settings only) and `10` (plus `FakeScenario`, `FakeTenX`).

- [ ] **Step 8: Commit**

```bash
git add source/ui/FieldSettings.mc source/ui/PageSpec.mc source/AppModel.mc \
        resources/properties resources/settings resources/strings/strings.xml manifest.xml \
        tests/FieldSettingsTest.mc tests/DisplayModelTest.mc tests/FitTest.mc
git commit -m "feat: slot settings with phone dropdowns and validation"
```

---

## Task 5: Fonts step down so any field fits any slot

Each slot draws its value in the largest font of its list that fits. `FitTest` is rewritten to check all 19 fields at their widest in both slot sizes, both unit systems, and both clock formats; a render test draws every field in every slot under every scenario.

**Files:**
- Modify: `source/ui/Style.mc`, `source/ui/LayoutGeometry.mc`, `source/ui/DataPageView.mc` (each replaced entirely)
- Modify: `tests/LayoutGeometryTest.mc`, `tests/FitTest.mc`, `tests/RenderTest.mc` (each replaced entirely)

**Interfaces:**
- Consumes: Task 2's `Fields` API; Task 4's `Pages.fromSettings`
- Produces:
  - `Fonts.heroList() as Array<Graphics.FontType>`, `Fonts.slotList() as Array<Graphics.FontType>`
  - `Fonts.pick(dc, text as String, fonts as Array<Graphics.FontType>, maxWidth as Number) as Graphics.FontType?`
  - `LayoutGeometry.TEXT_PAD` = 4; `Hero.heroMaxWidth` (220 on 240 px), `Hero.slotMaxWidth` (70)
  - `Fonts.HERO` and `Fonts.FOOTER` are removed

- [ ] **Step 1: Write the failing tests**

Replace `tests/LayoutGeometryTest.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testHeroRegionsOn240(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Hero(240, 240);
    TestSupport.assertEq(g.centerX, 120);
    TestSupport.assertEq(g.headerCenterY, 19);
    TestSupport.assertEq(g.headerDotX, 16);
    TestSupport.assertEq(g.headerTitleX, 28);
    TestSupport.assertEq(g.headerTimeX, 226);
    TestSupport.assertEq(g.heroTop, 40);
    TestSupport.assertEq(g.heroBottom, 154);
    TestSupport.assertEq(g.heroLabelY, 54);
    TestSupport.assertEq(g.heroValueY, 116);
    TestSupport.assertEq(g.footerTop, 156);
    TestSupport.assertEq(g.footerLabelY, 171);
    TestSupport.assertEq(g.footerValueY, 206);
    TestSupport.assertEq(g.cellWidth, 74);
    TestSupport.assertEq(g.dotsY, 233);
    TestSupport.assertEq(g.heroMaxWidth, 220);
    TestSupport.assertEq(g.slotMaxWidth, 70);
    return true;
}

(:test)
function testFooterCellsOn240(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Hero(240, 240);
    TestSupport.assertEq(g.cellLeft(0), 8);
    TestSupport.assertEq(g.cellLeft(1), 82);
    TestSupport.assertEq(g.cellLeft(2), 156);
    TestSupport.assertEq(g.cellCenterX(0), 45);
    TestSupport.assertEq(g.cellCenterX(1), 119);
    TestSupport.assertEq(g.cellCenterX(2), 193);
    // The last cell ends inside the right corner inset.
    Test.assert(g.cellLeft(2) + g.cellWidth <= 240 - LayoutGeometry.CORNER_INSET);
    return true;
}

(:test)
function testHeroRegionsDoNotOverlapOn260(logger as Test.Logger) as Boolean {
    // Sanity only: a round 260 px target is not supported yet.
    var g = new LayoutGeometry.Hero(260, 260);
    Test.assert(g.heroTop > LayoutGeometry.HEADER_H);
    Test.assert(g.heroLabelY < g.heroValueY);
    Test.assert(g.heroValueY < g.heroBottom);
    Test.assert(g.heroBottom < g.footerTop);
    Test.assert(g.footerLabelY < g.footerValueY);
    Test.assert(g.footerValueY < g.dotsY);
    Test.assert(g.dotsY < 260);
    Test.assert(g.cellWidth > 0);
    return true;
}

(:test)
function testPausedRowsOn240(logger as Test.Logger) as Boolean {
    var p = new LayoutGeometry.Paused(240, 240);
    TestSupport.assertEq(p.bandBottom, 78);
    TestSupport.assertEq(p.rowHeight, 44);
    TestSupport.assertEq(p.rowTop(LayoutGeometry.ROW_RESUME), 78);
    TestSupport.assertEq(p.rowTop(LayoutGeometry.ROW_SAVE), 122);
    TestSupport.assertEq(p.rowTop(LayoutGeometry.ROW_DISCARD), 166);
    TestSupport.assertEq(p.footerTop, 210);
    TestSupport.assertEq(p.footerY, 225);
    return true;
}

(:test)
function testPausedRowHitTesting(logger as Test.Logger) as Boolean {
    var p = new LayoutGeometry.Paused(240, 240);
    TestSupport.assertEq(p.rowAt(10), null);    // band
    TestSupport.assertEq(p.rowAt(77), null);    // last band pixel
    TestSupport.assertEq(p.rowAt(78), LayoutGeometry.ROW_RESUME);
    TestSupport.assertEq(p.rowAt(121), LayoutGeometry.ROW_RESUME);
    TestSupport.assertEq(p.rowAt(122), LayoutGeometry.ROW_SAVE);
    TestSupport.assertEq(p.rowAt(165), LayoutGeometry.ROW_SAVE);
    TestSupport.assertEq(p.rowAt(166), LayoutGeometry.ROW_DISCARD);
    TestSupport.assertEq(p.rowAt(209), LayoutGeometry.ROW_DISCARD);
    TestSupport.assertEq(p.rowAt(210), null);   // footer
    TestSupport.assertEq(p.rowAt(239), null);
    return true;
}
```

Replace `tests/FitTest.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.Graphics;
import Toybox.WatchUi;

// Font choices are decided by these tests, not by eye (addendum §3.1).
// Each test measures the widest string a real value can produce.

(:test)
module FitFixtures {

    const PADDING = 4;

    function dc() as Graphics.Dc {
        return new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    }

    function width(dc as Graphics.Dc, text as String, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(text, font);
    }

    function label(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    // The widest value every field can produce, in two variants so both lap
    // formats and both clock hours are covered.
    function widest(lapMs as Number, clockMin as Number) as Snapshot {
        var s = new Snapshot();
        s.speed = 55.5;           s.maxSpeed = 55.5;      s.avgSpeed = 55.5;
        s.lapAvgSpeed = 55.5;     s.distance = 100000.0;  s.lapDistance = 100000.0;
        s.heartRate = 199;        s.maxHeartRate = 199;   s.avgHeartRate = 199;
        s.hrZone = 5;             s.calories = 9999;      s.timeOfDayMin = clockMin;
        s.pushCadence = 199;      s.maxPushCadence = 199; s.avgPushCadence = 199;
        s.glideRatio = 100;       s.pushIndex = 100;      s.symmetry = 0;
        s.lapElapsedMs = lapMs;
        return s;
    }

    // The slowest pace that can show: 33:20 /km, 53:39 /mi.
    function slowest() as Snapshot {
        var s = new Snapshot();
        s.speed = 0.5;
        return s;
    }

    function snapshots() as Array<Snapshot> {
        return [
            widest(35999000, 23 * 60 + 59),    // "9:59:59", "23:59" / "11:59"
            widest(36001000, 12 * 60 + 59),    // "10:00",   "12:59"
            slowest(),
            new Snapshot()                     // every value "--"
        ] as Array<Snapshot>;
    }
}

(:test)
function testEveryFieldFitsEverySlot(logger as Test.Logger) as Boolean {
    // Any field can be put in any slot, so every field's widest value must
    // fit both slot sizes after stepping down (configurable-fields §5.2).
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var snapshots = FitFixtures.snapshots();
    var heroFonts = Fonts.heroList();
    var slotFonts = Fonts.slotList();
    for (var id = 0; id < Fields.COUNT; id += 1) {
        for (var k = 0; k < snapshots.size(); k += 1) {
            for (var u = 0; u < 4; u += 1) {
                var text = Fields.value(id, snapshots[k], u % 2 == 1, u < 2);
                var heroFit = Fonts.pick(dc, text, heroFonts, g.heroMaxWidth) != null;
                var slotFit = Fonts.pick(dc, text, slotFonts, g.slotMaxWidth) != null;
                if (!heroFit || !slotFit) {
                    logger.debug("field " + id + " '" + text + "' hero=" + heroFit + " slot=" + slotFit);
                }
                Test.assert(heroFit && slotFit);
            }
        }
    }
    return true;
}

(:test)
function testFontsStepDown(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    // Short values keep the biggest font.
    TestSupport.assertEq(Fonts.pick(dc, "199.8", Fonts.heroList(), g.heroMaxWidth), Graphics.FONT_NUMBER_THAI_HOT);
    TestSupport.assertEq(Fonts.pick(dc, "100.0", Fonts.slotList(), g.slotMaxWidth), Graphics.FONT_NUMBER_MILD);
    // A long lap time steps down in a small slot.
    TestSupport.assertEq(Fonts.pick(dc, "9:59:59", Fonts.slotList(), g.slotMaxWidth), Graphics.FONT_MEDIUM);
    // Too wide for every font: the reason Format.lapTime drops seconds at 10 h.
    TestSupport.assertEq(Fonts.pick(dc, "10:00:01", Fonts.slotList(), g.slotMaxWidth), null);
    return true;
}

(:test)
function testEveryLabelFits(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        var slot = FitFixtures.label(Fields.slotLabelId(id));
        var w = FitFixtures.width(dc, slot, Fonts.LABEL);
        if (w > g.slotMaxWidth) { logger.debug("slot label '" + slot + "' = " + w); }
        Test.assert(w <= g.slotMaxWidth);
        for (var u = 0; u < 2; u += 1) {
            var hero = FitFixtures.label(Fields.heroLabelId(id, u == 1));
            Test.assert(FitFixtures.width(dc, hero, Fonts.LABEL) <= g.heroMaxWidth);
        }
    }
    return true;
}

(:test)
function testValuesSitBetweenLabelAndEdge(logger as Test.Logger) as Boolean {
    // Vertical fit for the largest font of each role; smaller fonts are shorter.
    var g = new LayoutGeometry.Hero(240, 240);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    var heroH = Graphics.getFontHeight(Fonts.heroList()[0]);
    Test.assert(g.heroValueY - heroH / 2 >= g.heroLabelY + labelH / 2);
    Test.assert(g.heroValueY + heroH / 2 <= g.heroBottom);
    var slotH = Graphics.getFontHeight(Fonts.slotList()[0]);
    Test.assert(g.footerValueY - slotH / 2 >= g.footerLabelY + labelH / 2);
    Test.assert(g.footerValueY + slotH / 2 <= g.dotsY - FitFixtures.PADDING);
    return true;
}

(:test)
function testHeaderFitsTenHourTimerAndLongestTitle(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);   // "10:59:00"
    var timeLeft = g.headerTimeX - FitFixtures.width(dc, time, Fonts.HEADER);
    Test.assert(Graphics.getFontHeight(Fonts.HEADER) <= LayoutGeometry.HEADER_H);
    // Every possible left-side title must end before the timer starts.
    var titles = [
        FitFixtures.label(Rez.Strings.PageSkate),
        FitFixtures.label(Rez.Strings.PageTechnique),
        FitFixtures.label(Rez.Strings.HeaderPaused),
        FitFixtures.label(Rez.Strings.HeaderAutoPaused),
        FitFixtures.label(Rez.Strings.HeaderBattery) + " 14%"
    ] as Array<String>;
    for (var i = 0; i < titles.size(); i += 1) {
        var right = g.headerTitleX + FitFixtures.width(dc, titles[i], Fonts.LABEL);
        logger.debug("title '" + titles[i] + "' ends " + right + ", timer starts " + timeLeft);
        Test.assert(right + FitFixtures.PADDING <= timeLeft);
    }
    return true;
}

(:test)
function testPausedBandFitsTenHourTimer(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var p = new LayoutGeometry.Paused(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);
    Test.assert(FitFixtures.width(dc, time, Fonts.BIG_TIME) <= p.width - 2 * p.insetX);
    var timeH = Graphics.getFontHeight(Fonts.BIG_TIME);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(p.bandTimeY - timeH / 2 >= p.bandLabelY + labelH / 2);
    Test.assert(p.bandTimeY + timeH / 2 <= p.bandBottom);
    Test.assert(Graphics.getFontHeight(Fonts.MENU) <= p.rowHeight);
    return true;
}
```

Replace `tests/RenderTest.mc` entirely:

```monkeyc
import Toybox.Graphics;
import Toybox.System;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Draws every screen, in every state it can appear in, under every fake-data
// scenario, onto an off-screen buffer. Catches the crash a null or an
// unexpected value would cause before anyone has to find it by hand.
(:test)
module RenderFixtures {

    function scenarios() as Array<Number> {
        return [
            Scenario.NORMAL, Scenario.NULLS, Scenario.EXTREMES,
            Scenario.GPS_LOST, Scenario.LOW_BATTERY
        ] as Array<Number>;
    }

    function draw(view as WatchUi.View, w as Number, h as Number) as Void {
        var dc = new Graphics.BufferedBitmap({:width => w, :height => h}).getDc();
        view.onLayout(dc);
        view.onUpdate(dc);
    }

    // A model that has been ticked a few times in `state`.
    function model(scenario as Number, events as Array<Number>) as AppModel {
        var m = new AppModel(new FakeController(), new FakeSource(scenario, 1));
        for (var i = 0; i < events.size(); i += 1) {
            m.send(events[i]);
        }
        for (var t = 0; t < 7; t += 1) {
            m.tick();
        }
        return m;
    }
}

(:test)
function testStartViewRendersEveryScenario(logger as Test.Logger) as Boolean {
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var m = RenderFixtures.model(all[i], [] as Array<Number>);
        RenderFixtures.draw(new StartView(m), 240, 240);
    }
    // The release build's controller always reports an error on the start screen.
    var release = new AppModel(new Controller(), new Source());
    release.tick();
    RenderFixtures.draw(new StartView(release), 240, 240);
    return true;
}

(:test)
function testDataPagesRenderEveryScenarioAndState(logger as Test.Logger) as Boolean {
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var recording = RenderFixtures.model(all[i], [SessionState.EV_START] as Array<Number>);
        var paused = RenderFixtures.model(all[i],
            [SessionState.EV_START, SessionState.EV_PAUSE] as Array<Number>);
        var models = [recording, paused] as Array<AppModel>;
        for (var m = 0; m < models.size(); m += 1) {
            for (var p = 0; p < models[m].pages.size(); p += 1) {
                models[m].pageIndex = p;
                RenderFixtures.draw(new DataPageView(models[m]), 240, 240);
            }
        }
        recording.snapshot.autoPaused = true;
        RenderFixtures.draw(new DataPageView(recording), 240, 240);
    }
    return true;
}

(:test)
function testLapBannerRenders(logger as Test.Logger) as Boolean {
    var m = RenderFixtures.model(Scenario.NORMAL,
        [SessionState.EV_START, SessionState.EV_LAP] as Array<Number>);
    m.markLap(System.getTimer());
    RenderFixtures.draw(new DataPageView(m), 240, 240);
    return true;
}

(:test)
function testPausedAndSummaryRenderEveryScenario(logger as Test.Logger) as Boolean {
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var paused = RenderFixtures.model(all[i],
            [SessionState.EV_START, SessionState.EV_PAUSE] as Array<Number>);
        RenderFixtures.draw(new PausedView(paused), 240, 240);
        var saved = RenderFixtures.model(all[i],
            [SessionState.EV_START, SessionState.EV_PAUSE, SessionState.EV_SAVE] as Array<Number>);
        RenderFixtures.draw(new SummaryView(saved), 240, 240);
    }
    return true;
}

(:test)
function testViewsRenderOn260(logger as Test.Logger) as Boolean {
    // Sanity for future devices; not a supported target.
    var m = RenderFixtures.model(Scenario.EXTREMES, [SessionState.EV_START] as Array<Number>);
    RenderFixtures.draw(new StartView(m), 260, 260);
    RenderFixtures.draw(new DataPageView(m), 260, 260);
    m.send(SessionState.EV_PAUSE);
    RenderFixtures.draw(new PausedView(m), 260, 260);
    RenderFixtures.draw(new SummaryView(m), 260, 260);
    return true;
}

(:test)
function testPausedViewHitTestNeedsLayout(logger as Test.Logger) as Boolean {
    var m = RenderFixtures.model(Scenario.NORMAL,
        [SessionState.EV_START, SessionState.EV_PAUSE] as Array<Number>);
    var v = new PausedView(m);
    TestSupport.assertEq(v.rowAt(100), null);            // before onLayout
    RenderFixtures.draw(v, 240, 240);
    TestSupport.assertEq(v.rowAt(100), LayoutGeometry.ROW_RESUME);
    TestSupport.assertEq(v.rowAt(190), LayoutGeometry.ROW_DISCARD);
    return true;
}

(:test)
function testEveryFieldInEverySlotRenders(logger as Test.Logger) as Boolean {
    // Any field may be placed anywhere; draw each one in all 8 slots under
    // every scenario. One bitmap is reused to keep test memory flat.
    var dc = new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var m = RenderFixtures.model(all[i], [SessionState.EV_START] as Array<Number>);
        for (var id = 0; id < Fields.COUNT; id += 1) {
            m.pages = Pages.fromSettings([id, id, id, id, id, id, id, id] as Array<Number>);
            for (var p = 0; p < m.pages.size(); p += 1) {
                m.pageIndex = p;
                var view = new DataPageView(m);
                view.onLayout(dc);
                view.onUpdate(dc);
            }
        }
    }
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `heroList`, `slotList`, `pick`, `heroMaxWidth`, `slotMaxWidth`.

- [ ] **Step 3: Write the implementation**

Replace `source/ui/Style.mc` entirely:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;

// Font roles. Sizes were chosen from measured venusq metrics and are
// guarded by tests/FitTest.mc: change a font here and FitTest says whether
// the widest real values still fit. Data-page values use heroList() and
// slotList() below, which step down to fit.
module Fonts {
    const BIG_TIME = Graphics.FONT_NUMBER_MEDIUM;    // 47 px tall
    const HEADER   = Graphics.FONT_MEDIUM;
    const MENU     = Graphics.FONT_MEDIUM;
    const LABEL    = Graphics.FONT_XTINY;

    // A value steps down this list until it fits (configurable-fields §5.2).
    function heroList() as Array<Graphics.FontType> {
        return [
            Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM
        ] as Array<Graphics.FontType>;
    }

    function slotList() as Array<Graphics.FontType> {
        return [Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM] as Array<Graphics.FontType>;
    }

    // The first font in `fonts` that draws `text` within `maxWidth`, or null
    // when none does. FitTest proves null never happens for a real value.
    function pick(dc as Graphics.Dc, text as String, fonts as Array<Graphics.FontType>,
            maxWidth as Number) as Graphics.FontType? {
        for (var i = 0; i < fonts.size(); i += 1) {
            if (dc.getTextWidthInPixels(text, fonts[i]) <= maxWidth) {
                return fonts[i];
            }
        }
        return null;
    }
}

// Colours. Maximum contrast on black; no thin or dim text for values.
module Theme {
    const VALUE     = Graphics.COLOR_WHITE;
    const LABEL     = 0xAAAAAA;
    const RULE      = 0x333333;
    const DIM       = 0x555555;
    const GOOD      = 0x2ECC40;
    const WARN      = 0xFFAA00;
    const BAD       = 0xFF3B30;
    const PAUSED_BG = 0x3A2A00;
}
```

Replace `source/ui/LayoutGeometry.mc` entirely:

```monkeyc
import Toybox.Lang;

// The only place that knows pixel positions. Everything is derived from the
// screen size so a new device is a jungle entry, not a view rewrite.
module LayoutGeometry {

    const HEADER_H       = 38;   // header strip height
    const RULE_W         = 2;    // divider thickness
    const CORNER_INSET   = 8;    // clears the Venu Sq's rounded corners
    const HERO_SHARE_PCT = 57;   // hero's share of the space below the header
    const TEXT_PAD       = 4;    // breathing room inside a value's region

    // Data pages: header, hero, three-cell footer, page dots.
    class Hero {
        var width         as Number;
        var height        as Number;
        var centerX       as Number;
        var insetX        as Number;
        var headerCenterY as Number;
        var headerDotX    as Number;
        var headerTitleX  as Number;
        var headerTimeX   as Number;
        var heroTop       as Number;
        var heroBottom    as Number;
        var heroLabelY    as Number;
        var heroValueY    as Number;
        var footerTop     as Number;
        var footerLabelY  as Number;
        var footerValueY  as Number;
        var cellWidth     as Number;
        var dotsY         as Number;
        var heroMaxWidth  as Number;   // widest a big-slot value may draw
        var slotMaxWidth  as Number;   // widest a small-slot value may draw

        function initialize(w as Number, h as Number) {
            width  = w;
            height = h;
            centerX = w / 2;
            insetX  = CORNER_INSET;
            headerCenterY = HEADER_H / 2;
            headerDotX    = insetX + 8;
            headerTitleX  = insetX + 20;
            headerTimeX   = w - insetX - 6;   // right-justified

            heroTop    = HEADER_H + RULE_W;
            var heroH  = (h - heroTop) * HERO_SHARE_PCT / 100;
            heroBottom = heroTop + heroH;
            heroLabelY = heroTop + heroH / 8;
            heroValueY = heroTop + heroH * 2 / 3;

            footerTop = heroBottom + RULE_W;
            var footerH  = h - footerTop;
            footerLabelY = footerTop + footerH * 18 / 100;
            footerValueY = footerTop + footerH * 60 / 100;
            cellWidth    = (w - 2 * insetX) / 3;
            dotsY        = h - 7;
            heroMaxWidth = w - 2 * insetX - TEXT_PAD;
            slotMaxWidth = cellWidth - TEXT_PAD;
        }

        // Left edge of footer cell `i` (0..2); cells 1 and 2 have a divider here.
        function cellLeft(i as Number) as Number {
            return insetX + cellWidth * i;
        }

        function cellCenterX(i as Number) as Number {
            return cellLeft(i) + cellWidth / 2;
        }
    }

    const ROW_RESUME  = 0;
    const ROW_SAVE    = 1;
    const ROW_DISCARD = 2;

    // Paused screen: amber band, three tappable rows, one footer line.
    class Paused {
        var width      as Number;
        var insetX     as Number;
        var bandBottom as Number;
        var bandLabelY as Number;
        var bandTimeY  as Number;
        var rowHeight  as Number;
        var footerTop  as Number;
        var footerY    as Number;

        function initialize(w as Number, h as Number) {
            width      = w;
            insetX     = CORNER_INSET;
            bandBottom = h * 78 / 240;
            bandLabelY = bandBottom * 19 / 100;
            bandTimeY  = bandBottom * 67 / 100;
            rowHeight  = h * 44 / 240;
            footerTop  = bandBottom + 3 * rowHeight;
            footerY    = footerTop + (h - footerTop) / 2;
        }

        function rowTop(row as Number) as Number {
            return bandBottom + rowHeight * row;
        }

        function rowCenterY(row as Number) as Number {
            return rowTop(row) + rowHeight / 2;
        }

        // Which row a tap at `y` hit, or null for the band and footer.
        function rowAt(y as Number) as Number? {
            if (y < bandBottom || y >= footerTop) { return null; }
            return (y - bandBottom) / rowHeight;
        }
    }
}
```

Replace `source/ui/DataPageView.mc` entirely:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Renders whichever PageSpec is current (addendum §3.1): header, hero value,
// three footer cells, page dots, and a brief LAP banner.
class DataPageView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _geo     as LayoutGeometry.Hero?;
    private var _statute as Boolean = false;
    private var _is24    as Boolean = true;
    private var _heroFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;
    private var _slotFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;

    // Loaded once in onLayout so onUpdate loads no resources.
    // Per page: the hero label, then the three slot labels.
    private var _labels      as Array<Array<String> > = [] as Array<Array<String> >;
    private var _titles      as Array<String> = [] as Array<String>;
    private var _paused      as String = "";
    private var _autoPaused  as String = "";
    private var _battery     as String = "";
    private var _lap         as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _geo = new LayoutGeometry.Hero(dc.getWidth(), dc.getHeight());
        var settings = System.getDeviceSettings();
        _statute = settings.distanceUnits == System.UNIT_STATUTE;
        _is24 = settings.is24Hour;
        _heroFonts = Fonts.heroList();
        _slotFonts = Fonts.slotList();

        _labels = [] as Array<Array<String> >;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            var page = _model.pages[p];
            var labels = [WatchUi.loadResource(Fields.heroLabelId(page.hero, _statute)) as String] as Array<String>;
            for (var i = 0; i < 3; i += 1) {
                labels.add(WatchUi.loadResource(Fields.slotLabelId(page.footer[i])) as String);
            }
            _labels.add(labels);
        }
        _titles = [] as Array<String>;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            _titles.add(WatchUi.loadResource(_model.pages[p].titleId) as String);
        }
        _paused     = WatchUi.loadResource(Rez.Strings.HeaderPaused) as String;
        _autoPaused = WatchUi.loadResource(Rez.Strings.HeaderAutoPaused) as String;
        _battery    = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
        _lap        = WatchUi.loadResource(Rez.Strings.LapBanner) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var s = _model.snapshot;
        var page = _model.currentPage();

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        _drawHeader(dc, g, s);
        _drawRules(dc, g);

        // Hero
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        var labels = _labels[_model.pageIndex];
        dc.drawText(g.centerX, g.heroLabelY, Fonts.LABEL, labels[0], CENTER);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        var heroText = Fields.value(page.hero, s, _statute, _is24);
        dc.drawText(g.centerX, g.heroValueY, _fit(dc, heroText, _heroFonts, g.heroMaxWidth),
            heroText, CENTER);

        // Footer
        for (var i = 0; i < 3; i += 1) {
            var id = page.footer[i];
            var x = g.cellCenterX(i);
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerLabelY, Fonts.LABEL, labels[i + 1], CENTER);
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            var text = Fields.value(id, s, _statute, _is24);
            dc.drawText(x, g.footerValueY, _fit(dc, text, _slotFonts, g.slotMaxWidth), text, CENTER);
        }

        _drawPageDots(dc, g);

        if (_model.lapBannerVisible(System.getTimer())) {
            dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, g.heroTop, g.width, 32);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(g.centerX, g.heroTop + 16, Fonts.MENU,
                _lap + " " + s.lapNumber.format("%d"), CENTER);
        }
    }

    // Largest font that fits; FitTest guarantees one always does, so the
    // smallest is only a defensive fallback.
    private function _fit(dc as Graphics.Dc, text as String,
            fonts as Array<Graphics.FontType>, maxWidth as Number) as Graphics.FontType {
        var font = Fonts.pick(dc, text, fonts, maxWidth);
        return font == null ? fonts[fonts.size() - 1] : font;
    }

    private function _drawHeader(dc as Graphics.Dc, g as LayoutGeometry.Hero, s as Snapshot) as Void {
        dc.setColor(Status.gpsColor(s.gpsQuality), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(g.headerDotX, g.headerCenterY, 6);

        var mode = Status.headerMode(s);
        var title = _titles[_model.pageIndex];
        var color = Theme.VALUE;
        if (mode == Status.HEADER_PAUSED) {
            title = _paused;
            color = Theme.WARN;
        } else if (mode == Status.HEADER_AUTO_PAUSED) {
            title = _autoPaused;
            color = Theme.WARN;
        } else if (mode == Status.HEADER_LOW_BATTERY) {
            title = _battery + " " + Format.integer(s.batteryPct) + "%";
            color = Theme.BAD;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.headerTitleX, g.headerCenterY, Fonts.LABEL, title, LEFT);

        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.headerTimeX, g.headerCenterY, Fonts.HEADER,
            Format.duration(s.elapsedMs), RIGHT);
    }

    private function _drawRules(dc as Graphics.Dc, g as LayoutGeometry.Hero) as Void {
        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, LayoutGeometry.HEADER_H, g.width, LayoutGeometry.RULE_W);
        dc.fillRectangle(0, g.heroBottom, g.width, LayoutGeometry.RULE_W);
        var dividerH = g.dotsY - 8 - g.footerTop;
        dc.fillRectangle(g.cellLeft(1) - 1, g.footerTop, LayoutGeometry.RULE_W, dividerH);
        dc.fillRectangle(g.cellLeft(2) - 1, g.footerTop, LayoutGeometry.RULE_W, dividerH);
    }

    private function _drawPageDots(dc as Graphics.Dc, g as LayoutGeometry.Hero) as Void {
        var count = _model.pages.size();
        var x = g.centerX - (count - 1) * 6;
        for (var i = 0; i < count; i += 1) {
            dc.setColor(i == _model.pageIndex ? Theme.VALUE : Theme.DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + i * 12, g.dotsY, 3);
        }
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 99 tests`, `PASSED (passed=99, failed=0, errors=0)`. If `testEveryFieldFitsEverySlot` fails, its `DEBUG` line names the field and string; fix the string (a shorter label, or a format rule like `lapTime`'s), never widen a region past the corner inset.

- [ ] **Step 5: Run the suite on the Music edition**

```bash
monkeyc -f prototype.jungle -o bin/test-m.prg -y developer_key.der -d venusqm -l 3 --unit-test
timeout 150 monkeydo bin/test-m.prg venusqm -t 2>&1 | tail -1
```

Expected: `PASSED (passed=99, failed=0, errors=0)`.

- [ ] **Step 6: Commit**

```bash
git add source/ui/Style.mc source/ui/LayoutGeometry.mc source/ui/DataPageView.mc \
        tests/LayoutGeometryTest.mc tests/FitTest.mc tests/RenderTest.mc
git commit -m "feat: fonts step down so any field fits any slot"
```

---

## Task 6: The watch menu and the ⚙

The Start screen gets a ⚙ (top-left) that opens Data fields → page → slot → field picker; holding the bottom button opens it too. Choosing saves immediately. Pages reload whenever the Start screen shows, and on a phone edit while idle.

**Files:**
- Create: `source/ui/FieldMenus.mc`
- Modify: `source/ui/LayoutGeometry.mc`, `source/ui/StartView.mc`, `source/ui/Delegates.mc`, `source/ui/Navigator.mc`, `source/InlineSkateApp.mc`, `resources/strings/strings.xml`, `docs/prototype-walkthrough.md`, `README.md` (each replaced entirely)
- Modify: `tests/DelegateTest.mc` (replaced entirely: `StartDelegate` now takes the view)
- Test: `tests/MenuTest.mc`

**Interfaces:**
- Consumes: Task 4's `FieldSettings`, `AppModel.reloadPages`; Task 2's `Fields.nameId`, `pickerOrder`
- Produces:
  - `FieldMenus.ROOT_PAGE0|ROOT_PAGE1|ROOT_RESET` = 0..2; `root()`, `page(p as Number)`, `picker(slot as Number)` → `WatchUi.Menu2`; `choose(slot, fieldId, row as WatchUi.MenuItem?) as Void`; `name(fieldId) as String`
  - Classes `FieldRootDelegate`, `FieldPageDelegate`, `FieldPickerDelegate(slot, row)`, `ResetConfirmDelegate`
  - `class LayoutGeometry.Start(w, h)` — `gearX`, `gearY`, `gearRadius`, `gearHit(x, y) as Boolean`
  - `StartView.gearHit(x, y) as Boolean`; `StartView.onShow` reloads pages
  - `StartDelegate.initialize(model as AppModel, view as StartView)`

- [ ] **Step 1: Write the failing tests**

`tests/MenuTest.mc`:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// The watch menu's content and its effect on the saved slots. Opening and
// popping the menu views is covered by the simulator walkthrough.
(:test)
module MenuFixtures {
    function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function item(menu as WatchUi.Menu2, index as Number) as WatchUi.MenuItem {
        return menu.getItem(index) as WatchUi.MenuItem;
    }
}

(:test)
function testRootMenuHasBothPagesAndReset(logger as Test.Logger) as Boolean {
    var menu = FieldMenus.root();
    TestSupport.assertEq(MenuFixtures.item(menu, 0).getId(), FieldMenus.ROOT_PAGE0);
    TestSupport.assertEq(MenuFixtures.item(menu, 1).getId(), FieldMenus.ROOT_PAGE1);
    TestSupport.assertEq(MenuFixtures.item(menu, 2).getId(), FieldMenus.ROOT_RESET);
    TestSupport.assertEq(menu.getItem(3), null);
    return true;
}

(:test)
function testPageMenuShowsEachSlotsCurrentField(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var skate = FieldMenus.page(0);
    TestSupport.assertEq(MenuFixtures.item(skate, 0).getId(), 0);
    TestSupport.assertEq(MenuFixtures.item(skate, 0).getSubLabel(), "Speed");
    TestSupport.assertEq(MenuFixtures.item(skate, 3).getSubLabel(), "Average speed");
    var tech = FieldMenus.page(1);
    TestSupport.assertEq(MenuFixtures.item(tech, 0).getId(), 4);
    TestSupport.assertEq(MenuFixtures.item(tech, 0).getSubLabel(), "Push cadence");
    TestSupport.assertEq(tech.getItem(4), null);
    return true;
}

(:test)
function testPickerListsEveryFieldAndMarksTheCurrentOne(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var picker = FieldMenus.picker(1);            // SKATE left: Distance
    var order = Fields.pickerOrder();
    var current = MenuFixtures.text(Rez.Strings.MenuCurrent);
    for (var i = 0; i < order.size(); i += 1) {
        var item = MenuFixtures.item(picker, i);
        TestSupport.assertEq(item.getId(), order[i]);
        if (order[i] == Fields.DISTANCE) {
            TestSupport.assertEq(item.getSubLabel(), current);
        } else {
            TestSupport.assertEq(item.getSubLabel(), null);
        }
    }
    TestSupport.assertEq(picker.getItem(order.size()), null);
    return true;
}

(:test)
function testChoosingAFieldSavesItAndUpdatesTheRow(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var row = MenuFixtures.item(FieldMenus.page(0), 1);
    FieldMenus.choose(1, Fields.PACE, row);
    TestSupport.assertEq(FieldSettings.read()[1], Fields.PACE);
    TestSupport.assertEq(row.getSubLabel(), "Pace");
    TestSupport.assertEq(FieldSettings.read()[0], Fields.SPEED);   // other slots untouched
    FieldSettings.resetDefaults();
    return true;
}

(:test)
function testResetNeedsAnExplicitYes(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    FieldSettings.write(0, Fields.PACE);
    var confirm = new ResetConfirmDelegate();
    confirm.onResponse(WatchUi.CONFIRM_NO);
    TestSupport.assertEq(FieldSettings.read()[0], Fields.PACE);
    confirm.onResponse(WatchUi.CONFIRM_YES);
    TestSupport.assertEq(FieldSettings.read()[0], Fields.SPEED);
    return true;
}

(:test)
function testGearHitArea(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Start(240, 240);
    TestSupport.assertEq(g.gearX, 30);
    TestSupport.assertEq(g.gearY, 55);
    Test.assert(g.gearHit(30, 55));
    Test.assert(g.gearHit(0, 0));
    Test.assert(!g.gearHit(200, 55));     // the START hint side
    Test.assert(!g.gearHit(30, 150));     // the middle of the screen
    return true;
}

(:test)
function testStartViewGearNeedsLayout(logger as Test.Logger) as Boolean {
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    var view = new StartView(m);
    Test.assert(!view.gearHit(30, 55));   // before onLayout
    view.onLayout(new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc());
    Test.assert(view.gearHit(30, 55));
    return true;
}
```

Replace `tests/DelegateTest.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Input paths that must never lose a session. Only paths that do not switch
// views are exercised here; view switching and taps are covered by the
// simulator walkthrough (docs/prototype-walkthrough.md), because the SDK does
// not let tests construct KeyEvent or ClickEvent.
(:test)
module DelegateFixtures {
    function recording() as AppModel {
        var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
        m.send(SessionState.EV_START);
        return m;
    }
}

(:test)
function testBottomButtonWhileRecordingLapsAndNeverExits(logger as Test.Logger) as Boolean {
    var m = DelegateFixtures.recording();
    var d = new DataDelegate(m);
    Test.assert(d.handleKey(WatchUi.KEY_ESC));   // consumed
    TestSupport.assertEq(m.snapshot.lapNumber, 1);
    TestSupport.assertEq(m.state(), SessionState.STATE_RECORDING);
    Test.assert(d.onBack());                                        // also consumed
    return true;
}

(:test)
function testHoldBottomDoesNothingMidSession(logger as Test.Logger) as Boolean {
    var m = DelegateFixtures.recording();
    Test.assert(new DataDelegate(m).onMenu());
    TestSupport.assertEq(m.state(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testDiscardNeedsAnExplicitYes(logger as Test.Logger) as Boolean {
    var m = DelegateFixtures.recording();
    m.send(SessionState.EV_PAUSE);
    var d = new DiscardConfirmDelegate(m);
    Test.assert(d.onResponse(WatchUi.CONFIRM_NO));
    TestSupport.assertEq(m.state(), SessionState.STATE_PAUSED);   // session intact
    return true;
}

(:test)
function testStartScreenBottomButtonExitsOnlyWithoutSession(logger as Test.Logger) as Boolean {
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    // Not consumed: the framework's default back behaviour exits the app.
    Test.assert(!new StartDelegate(m, new StartView(m)).handleKey(WatchUi.KEY_ESC));
    TestSupport.assertEq(m.state(), SessionState.STATE_IDLE);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `FieldMenus`, `ResetConfirmDelegate`, `LayoutGeometry.Start`, `gearHit`, `MenuCurrent`.

- [ ] **Step 3: Write the strings and the menus**

Replace `resources/strings/strings.xml` entirely (adds the menu strings):

```xml
<strings>
    <string id="AppName">Inline Skate</string>

    <!-- Labels still used by the Start, Paused and Summary screens -->
    <string id="LabelDistance">DIST</string>
    <string id="LabelHeartRate">HR</string>
    <string id="LabelAvgSpeed">AVG</string>

    <!-- Field names: watch menu and phone settings -->
    <string id="NameSpeed">Speed</string>
    <string id="NameDistance">Distance</string>
    <string id="NameHeartRate">Heart rate</string>
    <string id="NameAvgSpeed">Average speed</string>
    <string id="NamePushCadence">Push cadence</string>
    <string id="NameGlide">Glide</string>
    <string id="NamePushIndex">Push index</string>
    <string id="NameBalance">Balance L:R</string>
    <string id="NameMaxSpeed">Max speed</string>
    <string id="NamePace">Pace</string>
    <string id="NameMaxHr">Max HR</string>
    <string id="NameAvgHr">Average HR</string>
    <string id="NameHrZone">HR zone</string>
    <string id="NameLapTime">Lap time</string>
    <string id="NameLapDistance">Lap distance</string>
    <string id="NameLapAvgSpeed">Lap average speed</string>
    <string id="NameCalories">Calories</string>
    <string id="NameTimeOfDay">Time of day</string>
    <string id="NameMaxPushCadence">Max push cadence</string>

    <!-- Big-slot labels. Must fit the screen width (FitTest). -->
    <string id="HeroSpeedKph">SPEED KM/H</string>
    <string id="HeroSpeedMph">SPEED MPH</string>
    <string id="HeroDistanceKm">DISTANCE KM</string>
    <string id="HeroDistanceMi">DISTANCE MI</string>
    <string id="HeroHeartRate">HEART RATE</string>
    <string id="HeroAvgSpeedKph">AVG SPEED KM/H</string>
    <string id="HeroAvgSpeedMph">AVG SPEED MPH</string>
    <string id="HeroPushCadence">PUSHES/MIN</string>
    <string id="HeroGlide">GLIDE %</string>
    <string id="HeroPushIndex">PUSH INDEX</string>
    <string id="HeroBalance">BALANCE L:R</string>
    <string id="HeroMaxSpeedKph">MAX SPEED KM/H</string>
    <string id="HeroMaxSpeedMph">MAX SPEED MPH</string>
    <string id="HeroPaceKm">PACE /KM</string>
    <string id="HeroPaceMi">PACE /MI</string>
    <string id="HeroMaxHr">MAX HR</string>
    <string id="HeroAvgHr">AVG HR</string>
    <string id="HeroHrZone">HR ZONE</string>
    <string id="HeroLapTime">LAP TIME</string>
    <string id="HeroLapDistanceKm">LAP DISTANCE KM</string>
    <string id="HeroLapDistanceMi">LAP DISTANCE MI</string>
    <string id="HeroLapAvgSpeedKph">LAP AVG KM/H</string>
    <string id="HeroLapAvgSpeedMph">LAP AVG MPH</string>
    <string id="HeroCalories">CALORIES</string>
    <string id="HeroTimeOfDay">TIME OF DAY</string>
    <string id="HeroMaxPushCadence">MAX PUSHES/MIN</string>

    <!-- Small-slot labels. Must fit 70 px in FONT_XTINY (FitTest). -->
    <string id="SlotSpeed">SPEED</string>
    <string id="SlotDistance">DIST</string>
    <string id="SlotHeartRate">HR</string>
    <string id="SlotAvgSpeed">AVG</string>
    <string id="SlotPushCadence">CAD</string>
    <string id="SlotGlide">GLIDE</string>
    <string id="SlotPushIndex">PUSH</string>
    <string id="SlotBalance">L:R</string>
    <string id="SlotMaxSpeed">TOP</string>
    <string id="SlotPace">PACE</string>
    <string id="SlotMaxHr">TOP HR</string>
    <string id="SlotAvgHr">AVG HR</string>
    <string id="SlotHrZone">ZONE</string>
    <string id="SlotLapTime">LAP</string>
    <string id="SlotLapDistance">LAP D</string>
    <string id="SlotLapAvgSpeed">LAP SP</string>
    <string id="SlotCalories">KCAL</string>
    <string id="SlotTimeOfDay">CLOCK</string>
    <string id="SlotMaxPushCadence">PK CAD</string>

    <!-- Page titles and header states -->
    <string id="PageSkate">SKATE</string>
    <string id="PageTechnique">TECH</string>
    <string id="HeaderPaused">PAUSED</string>
    <string id="HeaderAutoPaused">AUTOPAUSE</string>
    <string id="HeaderBattery">BAT</string>
    <string id="LapBanner">LAP</string>

    <!-- Start screen -->
    <string id="StartTitle">INLINE SKATE</string>
    <string id="GpsSearching">GPS SEARCHING</string>
    <string id="GpsReady">GPS READY</string>
    <string id="GpsCanStart">ok to start now</string>
    <string id="StartHint">START</string>

    <!-- Paused and summary -->
    <string id="Resume">Resume</string>
    <string id="Save">Save</string>
    <string id="Discard">Discard</string>
    <string id="ConfirmDiscard">Discard activity?</string>
    <string id="Saved">SAVED</string>
    <string id="SummaryTime">TIME</string>
    <string id="SummaryAvgHr">AVG HR</string>
    <string id="SummaryAvgPush">AVG PUSH</string>
    <string id="UnitKm">km</string>
    <string id="UnitMi">mi</string>

    <!-- Watch "Data fields" menu -->
    <string id="MenuDataFields">Data fields</string>
    <string id="MenuReset">Reset to defaults</string>
    <string id="MenuChooseField">Choose a field</string>
    <string id="MenuCurrent">current</string>
    <string id="MenuSlotBig">Big</string>
    <string id="MenuSlotLeft">Left</string>
    <string id="MenuSlotMiddle">Middle</string>
    <string id="MenuSlotRight">Right</string>
    <string id="ConfirmReset">Reset data fields?</string>

    <!-- Phone settings titles -->
    <string id="SettingPage0Hero">SKATE page - big</string>
    <string id="SettingPage0Slot0">SKATE page - left</string>
    <string id="SettingPage0Slot1">SKATE page - middle</string>
    <string id="SettingPage0Slot2">SKATE page - right</string>
    <string id="SettingPage1Hero">TECH page - big</string>
    <string id="SettingPage1Slot0">TECH page - left</string>
    <string id="SettingPage1Slot1">TECH page - middle</string>
    <string id="SettingPage1Slot2">TECH page - right</string>

    <!-- Shown by the release build until the real SessionController exists -->
    <string id="ErrNoRecorder">Recording not built yet</string>
</strings>
```

`source/ui/FieldMenus.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.WatchUi;

// The on-watch "Data fields" menu (configurable-fields §4): root, one menu per
// page, one picker per slot. Built from Menu2 so it scrolls like the watch's
// own settings. Opened only from the Start screen.
module FieldMenus {

    const ROOT_PAGE0 = 0;
    const ROOT_PAGE1 = 1;
    const ROOT_RESET = 2;

    function root() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.MenuDataFields});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.PageSkate, null, ROOT_PAGE0, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.PageTechnique, null, ROOT_PAGE1, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.MenuReset, null, ROOT_RESET, null));
        return menu;
    }

    // Page `p` owns slots p*4 .. p*4+3 (FieldSettings order). Each row's
    // id is its slot; its sublabel names the field in it now.
    function page(p as Number) as WatchUi.Menu2 {
        var ids = FieldSettings.read();
        var menu = new WatchUi.Menu2({:title => p == 0 ? Rez.Strings.PageSkate : Rez.Strings.PageTechnique});
        var slotNames = [
            Rez.Strings.MenuSlotBig, Rez.Strings.MenuSlotLeft,
            Rez.Strings.MenuSlotMiddle, Rez.Strings.MenuSlotRight
        ] as Array<ResourceId>;
        for (var i = 0; i < 4; i += 1) {
            var slot = p * 4 + i;
            menu.addItem(new WatchUi.MenuItem(slotNames[i], name(ids[slot]), slot, null));
        }
        return menu;
    }

    // Every field in picker order; the one in `slot` now is marked and focused.
    function picker(slot as Number) as WatchUi.Menu2 {
        var current = FieldSettings.read()[slot];
        var marker = WatchUi.loadResource(Rez.Strings.MenuCurrent) as String;
        var menu = new WatchUi.Menu2({:title => Rez.Strings.MenuChooseField});
        var order = Fields.pickerOrder();
        for (var i = 0; i < order.size(); i += 1) {
            var id = order[i];
            menu.addItem(new WatchUi.MenuItem(Fields.nameId(id), id == current ? marker : null, id, null));
        }
        menu.setFocus(order.indexOf(current));
        return menu;
    }

    // Saves the choice and refreshes the page-menu row it came from.
    function choose(slot as Number, fieldId as Number, row as WatchUi.MenuItem?) as Void {
        FieldSettings.write(slot, fieldId);
        if (row != null) {
            row.setSubLabel(name(fieldId));
        }
    }

    function name(fieldId as Number) as String {
        return WatchUi.loadResource(Fields.nameId(fieldId)) as String;
    }
}

class FieldRootDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Number;
        if (id == FieldMenus.ROOT_RESET) {
            var prompt = WatchUi.loadResource(Rez.Strings.ConfirmReset) as String;
            WatchUi.pushView(new WatchUi.Confirmation(prompt), new ResetConfirmDelegate(),
                WatchUi.SLIDE_IMMEDIATE);
            return;
        }
        WatchUi.pushView(FieldMenus.page(id), new FieldPageDelegate(), WatchUi.SLIDE_LEFT);
    }
}

class FieldPageDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var slot = item.getId() as Number;
        WatchUi.pushView(FieldMenus.picker(slot), new FieldPickerDelegate(slot, item),
            WatchUi.SLIDE_LEFT);
    }
}

class FieldPickerDelegate extends WatchUi.Menu2InputDelegate {

    private var _slot as Number;
    private var _row  as WatchUi.MenuItem;

    function initialize(slot as Number, row as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _slot = slot;
        _row = row;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        FieldMenus.choose(_slot, item.getId() as Number, _row);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// Only an explicit "yes" resets; "no" or a dismissal changes nothing.
class ResetConfirmDelegate extends WatchUi.ConfirmationDelegate {

    function initialize() {
        ConfirmationDelegate.initialize();
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            FieldSettings.resetDefaults();
        }
        return true;
    }
}
```

- [ ] **Step 4: Add the gear geometry and draw the ⚙**

Replace `source/ui/LayoutGeometry.mc` entirely:

```monkeyc
import Toybox.Lang;

// The only place that knows pixel positions. Everything is derived from the
// screen size so a new device is a jungle entry, not a view rewrite.
module LayoutGeometry {

    const HEADER_H       = 38;   // header strip height
    const RULE_W         = 2;    // divider thickness
    const CORNER_INSET   = 8;    // clears the Venu Sq's rounded corners
    const HERO_SHARE_PCT = 57;   // hero's share of the space below the header
    const TEXT_PAD       = 4;    // breathing room inside a value's region

    // Data pages: header, hero, three-cell footer, page dots.
    class Hero {
        var width         as Number;
        var height        as Number;
        var centerX       as Number;
        var insetX        as Number;
        var headerCenterY as Number;
        var headerDotX    as Number;
        var headerTitleX  as Number;
        var headerTimeX   as Number;
        var heroTop       as Number;
        var heroBottom    as Number;
        var heroLabelY    as Number;
        var heroValueY    as Number;
        var footerTop     as Number;
        var footerLabelY  as Number;
        var footerValueY  as Number;
        var cellWidth     as Number;
        var dotsY         as Number;
        var heroMaxWidth  as Number;   // widest a big-slot value may draw
        var slotMaxWidth  as Number;   // widest a small-slot value may draw

        function initialize(w as Number, h as Number) {
            width  = w;
            height = h;
            centerX = w / 2;
            insetX  = CORNER_INSET;
            headerCenterY = HEADER_H / 2;
            headerDotX    = insetX + 8;
            headerTitleX  = insetX + 20;
            headerTimeX   = w - insetX - 6;   // right-justified

            heroTop    = HEADER_H + RULE_W;
            var heroH  = (h - heroTop) * HERO_SHARE_PCT / 100;
            heroBottom = heroTop + heroH;
            heroLabelY = heroTop + heroH / 8;
            heroValueY = heroTop + heroH * 2 / 3;

            footerTop = heroBottom + RULE_W;
            var footerH  = h - footerTop;
            footerLabelY = footerTop + footerH * 18 / 100;
            footerValueY = footerTop + footerH * 60 / 100;
            cellWidth    = (w - 2 * insetX) / 3;
            dotsY        = h - 7;
            heroMaxWidth = w - 2 * insetX - TEXT_PAD;
            slotMaxWidth = cellWidth - TEXT_PAD;
        }

        // Left edge of footer cell `i` (0..2); cells 1 and 2 have a divider here.
        function cellLeft(i as Number) as Number {
            return insetX + cellWidth * i;
        }

        function cellCenterX(i as Number) as Number {
            return cellLeft(i) + cellWidth / 2;
        }
    }

    // Start screen: the settings gear, top-left, level with the START hint.
    class Start {
        var gearX      as Number;
        var gearY      as Number;
        var gearRadius as Number = 11;
        private var _hitRight  as Number;
        private var _hitBottom as Number;

        function initialize(w as Number, h as Number) {
            gearX = CORNER_INSET + 22;
            gearY = h * 23 / 100;
            // A generous corner target: a sweaty finger needs room.
            _hitRight = w * 35 / 100;
            _hitBottom = h * 42 / 100;
        }

        function gearHit(x as Number, y as Number) as Boolean {
            return x < _hitRight && y < _hitBottom;
        }
    }

    const ROW_RESUME  = 0;
    const ROW_SAVE    = 1;
    const ROW_DISCARD = 2;

    // Paused screen: amber band, three tappable rows, one footer line.
    class Paused {
        var width      as Number;
        var insetX     as Number;
        var bandBottom as Number;
        var bandLabelY as Number;
        var bandTimeY  as Number;
        var rowHeight  as Number;
        var footerTop  as Number;
        var footerY    as Number;

        function initialize(w as Number, h as Number) {
            width      = w;
            insetX     = CORNER_INSET;
            bandBottom = h * 78 / 240;
            bandLabelY = bandBottom * 19 / 100;
            bandTimeY  = bandBottom * 67 / 100;
            rowHeight  = h * 44 / 240;
            footerTop  = bandBottom + 3 * rowHeight;
            footerY    = footerTop + (h - footerTop) / 2;
        }

        function rowTop(row as Number) as Number {
            return bandBottom + rowHeight * row;
        }

        function rowCenterY(row as Number) as Number {
            return rowTop(row) + rowHeight / 2;
        }

        // Which row a tap at `y` hit, or null for the band and footer.
        function rowAt(y as Number) as Number? {
            if (y < bandBottom || y >= footerTop) { return null; }
            return (y - bandBottom) / rowHeight;
        }
    }
}
```

Replace `source/ui/StartView.mc` entirely:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// IDLE screen: GPS state, HR and battery, and a START hint beside the top
// button. Starting before a GPS fix is allowed (spec §11).
class StartView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model as AppModel;
    private var _geo   as LayoutGeometry.Start?;
    private var _w     as Number = 0;
    private var _h     as Number = 0;

    private var _title     as String = "";
    private var _searching as String = "";
    private var _ready     as String = "";
    private var _canStart  as String = "";
    private var _hint      as String = "";
    private var _hr        as String = "";
    private var _battery   as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _geo = new LayoutGeometry.Start(_w, _h);
        _title     = WatchUi.loadResource(Rez.Strings.StartTitle) as String;
        _searching = WatchUi.loadResource(Rez.Strings.GpsSearching) as String;
        _ready     = WatchUi.loadResource(Rez.Strings.GpsReady) as String;
        _canStart  = WatchUi.loadResource(Rez.Strings.GpsCanStart) as String;
        _hint      = WatchUi.loadResource(Rez.Strings.StartHint) as String;
        _hr        = WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String;
        _battery   = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
    }

    // Each return to the Start screen picks up field changes made in the
    // watch menu or the phone app (configurable-fields §5.1).
    function onShow() as Void {
        _model.reloadPages();
    }

    // For StartDelegate's tap handling; false until laid out.
    function gearHit(x as Number, y as Number) as Boolean {
        var g = _geo;
        return g != null && g.gearHit(x, y);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = _model.snapshot;
        var cx = _w / 2;
        var inset = LayoutGeometry.CORNER_INSET;

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        // START hint, level with the top button on the right edge.
        var hintY = _h * 23 / 100;
        dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_w - inset - 16, hintY, Fonts.LABEL, _hint, RIGHT);
        dc.fillPolygon([
            [_w - inset - 10, hintY - 6],
            [_w - inset - 2, hintY],
            [_w - inset - 10, hintY + 6]
        ] as Array<[Numeric, Numeric]>);

        _drawGear(dc);

        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, _h * 37 / 100, Fonts.LABEL, _title, CENTER);

        var ready = Status.gpsReady(s.gpsQuality);
        dc.setColor(Status.gpsColor(s.gpsQuality), Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, _h * 52 / 100, Fonts.MENU, ready ? _ready : _searching, CENTER);
        if (!ready) {
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, _h * 63 / 100, Fonts.LABEL, _canStart, CENTER);
        }

        var bat = s.batteryPct;
        var batText = bat == null ? Format.PLACEHOLDER : bat.format("%d") + "%";
        dc.setColor(bat != null && bat < Status.LOW_BATTERY_PCT ? Theme.BAD : Theme.VALUE,
            Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, _h * 77 / 100, Fonts.LABEL,
            _hr + " " + Format.integer(s.heartRate) + "   " + _battery + " " + batText, CENTER);

        var error = _model.lastError();
        if (error != null) {
            dc.setColor(Theme.BAD, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, _h * 89 / 100, Fonts.LABEL, error, CENTER);
        }
    }

    // A simple cog: a ring with four teeth, drawn so no icon resource is needed.
    private function _drawGear(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var x = g.gearX;
        var y = g.gearY;
        var r = g.gearRadius;
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 3, y - r - 3, 6, 2 * r + 6);
        dc.fillRectangle(x - r - 3, y - 3, 2 * r + 6, 6);
        dc.fillCircle(x, y, r);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r / 2);
    }
}
```

- [ ] **Step 5: Wire the input and the reloads**

Replace `source/ui/Delegates.mc` entirely:

```monkeyc
import Toybox.Attention;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Input per screen, exactly as addendum §4.2. Physical keys are read in
// onKey so a screen tap can never be mistaken for the top button. Every
// delegate that exists while a session exists consumes the bottom button,
// so it can never exit the app mid-session.

class StartDelegate extends WatchUi.BehaviorDelegate {

    private var _model as AppModel;
    private var _view  as StartView;

    function initialize(model as AppModel, view as StartView) {
        BehaviorDelegate.initialize();
        _model = model;
        _view = view;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        return handleKey(evt.getKey());
    }

    // Public so tests can drive it: the SDK does not let tests build a KeyEvent.
    function handleKey(key as WatchUi.Key) as Boolean {
        if (key == WatchUi.KEY_ENTER) {
            if (_model.send(SessionState.EV_START)) {
                Navigator.show(_model);
            } else {
                WatchUi.requestUpdate();   // StartView shows lastError()
            }
            return true;
        }
        // Bottom button falls through to onBack: no session yet, so exit.
        return false;
    }

    // Tapping the gear opens the Data fields menu; anything else does nothing.
    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var xy = evt.getCoordinates();
        if (_view.gearHit(xy[0], xy[1])) {
            _openFieldMenu();
        }
        return true;
    }

    // Holding the bottom button. The ⚙ tap is the guaranteed way in; whether a
    // hold reaches here before a short press exits is a walkthrough check.
    function onMenu() as Boolean {
        _openFieldMenu();
        return true;
    }

    private function _openFieldMenu() as Void {
        WatchUi.pushView(FieldMenus.root(), new FieldRootDelegate(), WatchUi.SLIDE_UP);
    }
}

class DataDelegate extends WatchUi.BehaviorDelegate {

    private var _model as AppModel;

    function initialize(model as AppModel) {
        BehaviorDelegate.initialize();
        _model = model;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        return handleKey(evt.getKey());
    }

    function handleKey(key as WatchUi.Key) as Boolean {
        var state = _model.state();

        if (key == WatchUi.KEY_ENTER) {
            if (state == SessionState.STATE_RECORDING) {
                _model.send(SessionState.EV_PAUSE);
            } else if (state == SessionState.STATE_PAUSED) {
                _model.send(SessionState.EV_RESUME);
            }
            Navigator.show(_model);
            return true;
        }

        if (key == WatchUi.KEY_ESC) {
            if (state == SessionState.STATE_RECORDING) {
                if (_model.send(SessionState.EV_LAP)) {
                    _model.markLap(System.getTimer());
                    if (Attention has :vibrate) {
                        Attention.vibrate([new Attention.VibeProfile(75, 250)]);
                    }
                }
                WatchUi.requestUpdate();
            } else if (state == SessionState.STATE_PAUSED) {
                _model.pausedMenuVisible = true;
                Navigator.show(_model);
            }
            return true;
        }
        return false;
    }

    function onNextPage() as Boolean {
        _model.nextPage();
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() as Boolean {
        _model.previousPage();
        WatchUi.requestUpdate();
        return true;
    }

    function onBack() as Boolean { return true; }
    function onMenu() as Boolean { return true; }
    function onTap(evt as WatchUi.ClickEvent) as Boolean { return true; }
}

class PausedDelegate extends WatchUi.BehaviorDelegate {

    private var _model as AppModel;
    private var _view  as PausedView;

    function initialize(model as AppModel, view as PausedView) {
        BehaviorDelegate.initialize();
        _model = model;
        _view = view;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        return handleKey(evt.getKey());
    }

    function handleKey(key as WatchUi.Key) as Boolean {
        if (key == WatchUi.KEY_ENTER) {
            _resume();
            return true;
        }
        if (key == WatchUi.KEY_ESC) {
            // Back to the data pages, still paused.
            _model.pausedMenuVisible = false;
            Navigator.show(_model);
            return true;
        }
        return false;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var row = _view.rowAt(evt.getCoordinates()[1]);
        if (row == LayoutGeometry.ROW_RESUME) {
            _resume();
        } else if (row == LayoutGeometry.ROW_SAVE) {
            if (_model.send(SessionState.EV_SAVE)) {
                Navigator.show(_model);
            }
        } else if (row == LayoutGeometry.ROW_DISCARD) {
            var prompt = WatchUi.loadResource(Rez.Strings.ConfirmDiscard) as String;
            WatchUi.pushView(new WatchUi.Confirmation(prompt),
                new DiscardConfirmDelegate(_model), WatchUi.SLIDE_IMMEDIATE);
        }
        return true;
    }

    function onBack() as Boolean { return true; }
    function onMenu() as Boolean { return true; }
    function onNextPage() as Boolean { return true; }
    function onPreviousPage() as Boolean { return true; }

    private function _resume() as Void {
        _model.send(SessionState.EV_RESUME);
        Navigator.show(_model);
    }
}

// Only an explicit "yes" discards. "No", a dismissal, or a timeout pops back
// to the Paused screen with the session intact.
class DiscardConfirmDelegate extends WatchUi.ConfirmationDelegate {

    private var _model as AppModel;

    function initialize(model as AppModel) {
        ConfirmationDelegate.initialize();
        _model = model;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES && _model.send(SessionState.EV_DISCARD)) {
            System.exit();
        }
        return true;
    }
}

class SummaryDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        System.exit();
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        System.exit();
    }
}
```

Replace `source/ui/Navigator.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.WatchUi;

// The only place that knows which screen belongs to which state. Uses
// switchToView so the view stack never grows; the Discard confirmation is the
// one pushed view.
module Navigator {

    const SCREEN_START   = 0;
    const SCREEN_DATA    = 1;
    const SCREEN_PAUSED  = 2;
    const SCREEN_SUMMARY = 3;

    function screenFor(model as AppModel) as Number {
        var state = model.state();
        if (state == SessionState.STATE_RECORDING) { return SCREEN_DATA; }
        if (state == SessionState.STATE_PAUSED) {
            return model.pausedMenuVisible ? SCREEN_PAUSED : SCREEN_DATA;
        }
        if (state == SessionState.STATE_SAVED) { return SCREEN_SUMMARY; }
        return SCREEN_START;
    }

    function build(model as AppModel) as [WatchUi.Views, WatchUi.InputDelegates] {
        var screen = screenFor(model);
        if (screen == SCREEN_DATA) {
            return [new DataPageView(model), new DataDelegate(model)];
        }
        if (screen == SCREEN_PAUSED) {
            var view = new PausedView(model);
            return [view, new PausedDelegate(model, view)];
        }
        if (screen == SCREEN_SUMMARY) {
            return [new SummaryView(model), new SummaryDelegate()];
        }
        var start = new StartView(model);
        return [start, new StartDelegate(model, start)];
    }

    function show(model as AppModel) as Void {
        var pair = build(model);
        WatchUi.switchToView(pair[0], pair[1], WatchUi.SLIDE_IMMEDIATE);
    }
}
```

Replace `source/InlineSkateApp.mc` entirely:

```monkeyc
import Toybox.Application;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// AppBase lifecycle only: build the model, run the 1 Hz tick, hand the first
// screen to Navigator.
class InlineSkateApp extends Application.AppBase {

    private var _model as AppModel?;
    private var _timer as Timer.Timer?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        var model = new AppModel(makeController(), makeSource());
        model.tick();
        _model = model;

        var timer = new Timer.Timer();
        timer.start(method(:onTick), 1000, true);
        _timer = timer;
    }

    function onStop(state as Dictionary?) as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
        }
    }

    function onTick() as Void {
        var model = _model;
        if (model != null) {
            model.tick();
        }
        WatchUi.requestUpdate();
    }

    function onSettingsChanged() as Void {
        var model = _model;
        if (model != null) {
            reloadSource(model.source());
            // A phone edit to the data fields applies before the next session,
            // never in the middle of one.
            if (model.state() == SessionState.STATE_IDLE) {
                model.reloadPages();
            }
        }
        WatchUi.requestUpdate();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return Navigator.build(_model as AppModel);
    }
}

// Exactly one of each pair survives compilation: monkey.jungle excludes
// :fake_data, prototype.jungle excludes :live (addendum §5.4).

(:fake_data)
function makeController() as Controller {
    return new FakeController();
}

(:fake_data)
function makeSource() as Source {
    return FakeSource.fromProperties();
}

(:fake_data)
function reloadSource(source as Source) as Void {
    (source as FakeSource).reload();
}

(:live)
function makeController() as Controller {
    return new Controller();
}

(:live)
function makeSource() as Source {
    return new Source();
}

(:live)
function reloadSource(source as Source) as Void {
}
```

- [ ] **Step 6: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 106 tests`, `PASSED (passed=106, failed=0, errors=0)`.

- [ ] **Step 7: Build four ways and check release isolation**

```bash
for j in monkey prototype; do
  for d in venusq venusqm; do
    echo "== $j $d"
    monkeyc -f $j.jungle -o bin/$j-$d.prg -y developer_key.der -d $d -l 3 2>&1 | tail -2
  done
done
./tools/check-release-isolation.sh
```

Expected: four `BUILD SUCCESSFUL` with no warnings, then `Release isolation OK`.

- [ ] **Step 8: Update the walkthrough and README**

Replace `docs/prototype-walkthrough.md` entirely (adds §6, Data fields):

````markdown
# Views-First Prototype — Walkthrough Checklist

Spec: `docs/superpowers/specs/2026-12-04-views-first-prototype-design.md`.
Run this before calling the views phase done, and again after any view change.

## Setup

```bash
ciq-sim &                                   # simulator wrapper from the setup guide
monkeyc -f prototype.jungle -o bin/proto.prg -y developer_key.der -d venusq -l 3
monkeydo bin/proto.prg venusq
```

Change scenarios from the simulator menu: **File → Edit Persistent Storage →
Edit Application.Properties data**, set `FakeScenario` (0 normal, 1 nulls,
2 extremes, 3 gps-lost, 4 low-battery) and `FakeTenX`, then save. The app's
`onSettingsChanged` reloads the script; if the screen does not change within a
second, relaunch with `monkeydo`.

Simulator controls on Venu Sq: the upper right button is START (`KEY_ENTER`),
the lower right button is BACK (`KEY_ESC`), holding BACK is MENU. Click the
screen to tap; drag vertically to swipe.

## 1. Screens × scenarios — do on `venusq`, then repeat on `venusqm`

For every cell: nothing clipped, nothing overlapping, `--` where a value is
missing and never `0` in its place.

| Screen | normal | nulls | extremes | gps-lost | low-battery |
|---|---|---|---|---|---|
| Start | [ ] | [ ] | [ ] | [ ] | [ ] |
| Data page — SKATE | [ ] | [ ] | [ ] | [ ] | [ ] |
| Data page — TECH | [ ] | [ ] | [ ] | [ ] | [ ] |
| Data page while paused | [ ] | [ ] | [ ] | [ ] | [ ] |
| Paused | [ ] | [ ] | [ ] | [ ] | [ ] |
| Discard confirm | [ ] | — | — | — | — |
| Saved summary | [ ] | [ ] | [ ] | [ ] | [ ] |

Scenario-specific things to see:
- **normal:** Start screen GPS goes amber "GPS SEARCHING" → green "GPS READY" after ~5 s.
- **nulls:** every value cell shows `--`; the timer still runs; the GPS dot is red.
- **extremes:** timer `10:00:xx`, hero `199.8`, footer `100.0`, `199`, `0:100` — all fully visible.
- **gps-lost:** header dot alternates green and red every 10 s; recording continues.
- **low-battery:** header shows `BAT 12%` in red; Start screen battery text is red.

## 2. Input table — addendum §4.2

| # | Screen | Action | Expected | ✓ |
|---|---|---|---|---|
| 1 | Start | START | Data page, timer running | [ ] |
| 2 | Start | BACK | App exits | [ ] |
| 3 | Data | Swipe up / down | Page changes; dots follow; wraps both ways | [ ] |
| 4 | Data | BACK | Vibrates; green "LAP n" banner for ~2 s; n counts up | [ ] |
| 5 | Data | Tap screen | Nothing happens | [ ] |
| 6 | Data | Hold BACK | Nothing happens; app does not exit | [ ] |
| 7 | Data | START | Paused screen; timer frozen | [ ] |
| 8 | Paused | START | Data page; timer resumes from the frozen value | [ ] |
| 9 | Paused | Tap Resume | Same as #8 | [ ] |
| 10 | Paused | BACK | Data page with amber PAUSED header; timer still frozen | [ ] |
| 11 | Data (paused) | BACK | Back to Paused screen | [ ] |
| 12 | Data (paused) | START | Resumes recording | [ ] |
| 13 | Paused | Tap Discard → No | Back on Paused; session intact | [ ] |
| 14 | Paused | Tap Discard → Yes | App exits | [ ] |
| 15 | Paused | Tap Save | Saved summary with the session's values | [ ] |
| 16 | Summary | Any button or tap | App exits | [ ] |
| 17 | Paused | Tap the PAUSED band or footer line | Nothing happens | [ ] |

## 3. Memory — on `venusq` only (the 128 KB device)

With the prototype recording on a data page, open **File → View Memory** in the
simulator and record:

| Screen | Current | Peak | Date |
|---|---|---|---|
| Data page (normal, recording 1 min) | | | |
| Paused | | | |

Spec §4 budgets ≤ 30 KB for UI and framework overhead. Fake data adds a little
that the release build does not carry, so treat the figure as an upper bound.

## 4. Release build

```bash
./tools/check-release-isolation.sh
```

Expected: `Release isolation OK`. The release build shows "Recording not built
yet" in red on its Start screen and refuses to start; that is correct until the
real `SessionController` exists.

## 5. On the wrist (prototype build, not for real skating)

- [ ] Hero speed readable at arm's length outdoors in direct sun, while walking.
- [ ] Footer values readable at a glance.
- [ ] Paused-screen rows hittable first time with a damp finger.
- [ ] Top and bottom buttons do what §2 says without looking at the watch.

## 6. Data fields — configurable-fields spec §4–§5

| # | Action | Expected | ✓ |
|---|---|---|---|
| 1 | Start screen: tap ⚙ (top-left) | "Data fields" menu opens | [ ] |
| 2 | Start screen: hold BACK | Menu opens. **Record if the app exits instead** — then remove the hold (spec §4) | [ ] |
| 3 | Data fields → SKATE page | Four rows (Big, Left, Middle, Right), each showing its current field | [ ] |
| 4 | Pick Big → choose Max speed | Back on the page menu; Big row now reads "Max speed" | [ ] |
| 5 | BACK out to Start, press START | SKATE page shows MAX SPEED KM/H in the big slot | [ ] |
| 6 | Put Lap time in a small slot, scenario `extremes` | Value shows `10:00` (no seconds), not clipped | [ ] |
| 7 | Put Time of day in a slot; switch the watch between 12 h and 24 h | `14:05` / `2:05` style follows the watch | [ ] |
| 8 | Change a slot in the simulator's app-settings editor (stands in for the phone) while on Start | Next session shows the change | [ ] |
| 9 | Data fields → Reset to defaults → No | Nothing changes | [ ] |
| 10 | Reset to defaults → Yes | Original layout restored | [ ] |
| 11 | During a session | No way into the menu; hold BACK does nothing | [ ] |

Signed off by: ______  Date: ______
````

Replace `README.md` entirely (one status line and one controls row):

````markdown
# inline-skating-app

A Connect IQ watch app that records inline skating on a Garmin **Venu Sq Music**,
which has no native inline skating activity. Built for personal use.

Beyond speed, distance, and heart rate, the goal is technique metrics from the
wrist accelerometer: push cadence, glide ratio, a push index, and left/right
balance.

## Status

- **Done:** all screens, running in the simulator on fake data. These are the
  Start screen, the SKATE and TECH data pages, Paused (Resume / Save / Discard),
  the discard confirmation, and the saved summary.
- **Done:** choose what each data-page slot shows, from 19 fields (speed, pace,
  max speed, HR, HR zone, lap time, calories, time of day, technique metrics, and
  more). Change them on the watch (⚙ on the Start screen) or in the Garmin
  Connect phone app.
- **Not yet:** real recording, sensors, and FIT output. A release build shows
  "Recording not built yet" and won't start.

Targets: `venusqm` (Venu Sq Music) and `venusq` (Venu Sq).

## Setup

You need:

- **Java 17**
- **The Connect IQ SDK** (9.2 or later) with the Venu Sq / Venu Sq Music device
  profiles, from the SDK Manager
- **A developer key** at `developer_key.der` in the repo root. It is gitignored;
  never commit it.

Full instructions, including the WSL notes, are in
[docs/development-setup.md](docs/development-setup.md).

## Run it

There are two builds:

| Jungle file | What you get |
|---|---|
| `prototype.jungle` | The app driven by fake data, for trying out the screens |
| `monkey.jungle` | The release build, with no fake data compiled in |

Start the simulator (`connectiq`; on this WSL setup, `ciq-sim`), then:

```bash
monkeyc -f prototype.jungle -o bin/proto.prg -y developer_key.der -d venusq -l 3
monkeydo bin/proto.prg venusq
```

To switch fake-data scenarios (normal, nulls, extremes, gps-lost, low-battery),
use the simulator's settings editor. Details are in
[docs/prototype-walkthrough.md](docs/prototype-walkthrough.md).

**Controls:**

| Control | Action |
|---|---|
| Top button | Start, pause, resume |
| Bottom button | Lap |
| Swipe | Change data page |
| Tap (on the Paused screen) | Resume, Save, Discard |
| Tap ⚙ (on the Start screen) | Choose data fields |

## Test

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t
```

Look for `PASSED (...)` at the end. `monkeydo -t` exits with status 1 even when
every test passes.

To confirm no fake-data code reaches a release build:

```bash
./tools/check-release-isolation.sh
```

## Put it on the watch

Build for the Music edition:

```bash
monkeyc -f prototype.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

Then connect the watch by USB, copy `bin/app.prg` to `GARMIN/APPS/`, and eject.
The prototype records nothing, so don't use it for a real skate.

## Project layout

```
source/      app code: session state, views, delegates, fake data
tests/       unit tests (run in the simulator)
resources/   strings and the launcher icon
resources-prototype/   settings that only the prototype build includes
tools/       icon generator, release isolation check
docs/        design spec, setup guide, walkthrough, plans
```

## Docs

- [Design spec](docs/2026-08-28-inline-skating-app-design.md) and the
  [views-first addendum](docs/superpowers/specs/2026-12-04-views-first-prototype-design.md)
- [Development setup](docs/development-setup.md)
- [Prototype walkthrough checklist](docs/prototype-walkthrough.md)
````

- [ ] **Step 9: Commit**

```bash
git add source/ui/FieldMenus.mc source/ui/LayoutGeometry.mc source/ui/StartView.mc \
        source/ui/Delegates.mc source/ui/Navigator.mc source/InlineSkateApp.mc \
        resources/strings/strings.xml tests/MenuTest.mc tests/DelegateTest.mc \
        docs/prototype-walkthrough.md README.md
git commit -m "feat: on-watch data fields menu from the Start screen"
```

---

## Task 7: Walkthrough (human)

Not agent-executable: it needs the simulator's touch and button input.

- [ ] **Step 1:** Work through `docs/prototype-walkthrough.md` §6 on `venusq`. Record in row 2 whether holding BACK on the Start screen opens the menu or exits the app.
- [ ] **Step 2:** If the hold exits the app, remove `onMenu` from `StartDelegate` (the ⚙ stays the way in) and commit that as its own change.
- [ ] **Step 3:** Commit the updated checklist.

```bash
git add docs/prototype-walkthrough.md
git commit -m "docs: data fields walkthrough results"
```

---

## What this plan deliberately does not cover

- Real data for any field — `LiveSource` comes with the real-recording plan, which reads `Activity.Info.maxSpeed`, `maxHeartRate`, `averageHeartRate`, `calories`, the clock, and `UserProfile.getHeartRateZones(HR_ZONE_SPORT_GENERIC)` into the fields built here.
- More than two pages, or editing during a session.
- Phase-2 technique values; their fields show `--` in a real build.
