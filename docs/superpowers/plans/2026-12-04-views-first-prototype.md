# Views-First Prototype Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every screen of the inline skating app — Start, two data pages, Paused, Discard confirm, Saved summary — running in the Connect IQ simulator on scripted fake data, with the shipping views, layout, state table, and input flow, and with the fakes compiled out of release builds.

**Architecture:** Views read one reused `Snapshot` and nothing else. A `Source` fills it once per second and a `Controller` owns the session state; the prototype plugs in `FakeSource` and `FakeController`, and the real recording code later replaces them behind the same base classes without touching a view. `AppModel` sits between delegates and the controller; `Navigator` maps state to screen. Two jungle files choose fake or live implementations at compile time via annotations.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0 (compiler on `PATH`), simulator via `~/.local/bin/ciq-sim`, strict type checking (`-l 3`), `(:test)` unit tests run with `monkeydo -t`, Python 3 standard library for the icon generator.

**Spec:** `docs/superpowers/specs/2026-12-04-views-first-prototype-design.md` (the addendum — §8 records measurements this plan depends on), which amends `docs/2026-08-28-inline-skating-app-design.md`. Read both before starting.

**Pre-verified:** every code block in this plan was compiled at `-l 3` for `venusq` and `venusqm` under both jungle files and the full suite passed (72/72) on both devices on 2026-12-04, before the plan was written. If something fails to compile, suspect a transcription slip before suspecting the design.

## Global Constraints

- Target devices: `venusqm` (Venu Sq Music) and `venusq` only. Both 240 × 240 rectangular. API level 3.3.6; `minApiLevel` 3.3.0.
- Type check level **Strict** (`-l 3`) on every build.
- **Never lose a recording.** Save is the default path; discard is always confirmed; no error path silently drops data.
- Unavailable values display as `--`, never as `0`. A real zero renders as a number.
- Push power is an index, never watts. Never label it "Power" or "W".
- Permissions: `Positioning`, `FitContributor`, `Sensor`. Nothing else.
- No API above level 3.3.6. No System 6/7/8 features.
- Developer key (`developer_key`, `*.pem`, `*.der`) never enters the repo.
- Prototype-only code carries `(:fake_data)`; release-only code carries `(:live)`. `monkey.jungle` excludes `fake_data`; `prototype.jungle` excludes `live`.
- No `ActivityRecording`, `Sensor`, or `FitContributor` call anywhere in this plan.
- Every helper in `tests/` lives in a `(:test)`-annotated module. Unannotated code in `tests/` ships in release builds.
- Touch never performs a destructive action on its own (spec §6.3, addendum §4.2).

## Review Focus

The inputs and conditions most likely to hurt a person using this, which the spec implies but does not spell out. Each is pinned by a test in the task named.

1. **The widest real values** — a ten-hour session, 100 km, a three-digit speed or HR — must render unclipped. Pinned by `FitTest` (Task 5) and the `extremes` render test (Task 8).
2. **Missing data** — no HR strap reading, no GPS fix, no metrics yet — must show `--`, not `0` and not a crash. Pinned by `testNullsLeavesEveryValueNull` (Task 6) and the `nulls` render tests (Task 8).
3. **The bottom button mid-session** must never exit the app, or a session is lost with one press. Pinned by `testBottomButtonWhileRecordingLapsAndNeverExits` and `testHoldBottomDoesNothingMidSession` (Task 9).
4. **A dismissed or refused Discard dialog** must leave the session intact. Pinned by `testDiscardNeedsAnExplicitYes` (Task 9).
5. **A Save or Discard attempted while still recording** (a stray event from any path) must be refused, so ending a session always goes through the Paused screen. Pinned by `testRecordingRefusesSaveDiscardResumeStart` (Task 2) and `testRefusedEventChangesNothing` (Task 7).

## Conventions used in every task

**Simulator.** Unit tests run inside the simulator. Start it once per session and leave it running:

```bash
ciq-sim &
```

**Unit tests** always build from `prototype.jungle` (they use the fakes) and run on `venusq`, the binding 128 KB device:

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Success is the line `PASSED (passed=N, failed=0, errors=0)`. **`monkeydo -t` exits with status 1 even when every test passes** — read the line, not the exit code. A "verify it fails" step in Monkey C usually means the compile fails on an undefined symbol; that is the expected red.

**Assertions.** Under `-l 3`, `Test.assertEqual` rejects nullable arguments. Use `TestSupport.assertEq(actual, expected)` (created in Task 1) for equality, and `Test.assert(...)` for booleans.

**Test counts** are cumulative across the suite: each task states the total `Ran N tests` you should see.

---

## File Structure

| File | Responsibility | Task |
|---|---|---|
| `manifest.xml` | App identity, permissions, min API, devices | 1 |
| `monkey.jungle` | Release build; excludes `debug_capture` and `fake_data` | 1 |
| `prototype.jungle` | Prototype build; adds `resources-prototype`; excludes `debug_capture` and `live` | 1 |
| `tools/make_launcher_icon.py` | Writes the 36 × 36 launcher PNG with the standard library | 1 |
| `resources/strings/strings.xml` | Every user-visible string | 1 |
| `resources/drawables/*` | Launcher icon | 1 |
| `resources-prototype/strings/strings.xml` | Fake-data setting labels (prototype only) | 1 |
| `resources-prototype/properties/properties.xml`, `settings/settings.xml` | Scenario and 10× settings (prototype only) | 6 |
| `tests/TestSupport.mc` | `assertEq` that accepts nullable values | 1 |
| `source/InlineSkateApp.mc` | AppBase lifecycle; the `(:fake_data)`/`(:live)` factory pairs | 1, 9 |
| `source/session/SessionState.mc` | Native-flow transition table | 2 |
| `source/ui/Format.mc` | Value → string; every `--` | 3 |
| `source/ui/Snapshot.mc` | The one object views read | 4 |
| `source/ui/Style.mc` | `Fonts` and `Theme` | 4 |
| `source/ui/Fields.mc` | Field id → value string and label | 4 |
| `source/ui/Status.mc` | Header mode and GPS colour decisions | 4 |
| `source/ui/PageSpec.mc` | `PageSpec` and the two pages | 4 |
| `source/ui/LayoutGeometry.mc` | Every pixel coordinate | 5 |
| `source/session/Controller.mc` | Controller contract; release's refusing controller | 6 |
| `source/ui/Source.mc` | Source contract; release's empty source | 6 |
| `source/session/FakeController.mc` | `(:fake_data)` — walks the table, records nothing | 6 |
| `source/ui/FakeSource.mc` | `(:fake_data)` — scripted values and five scenarios | 6 |
| `source/AppModel.mc` | UI state; the only path from delegates to the controller | 7 |
| `source/ui/Navigator.mc` | State → screen; builds and switches views | 7, 9 |
| `source/ui/DataPageView.mc`, `StartView.mc`, `PausedView.mc`, `SummaryView.mc` | The screens | 8 |
| `source/ui/Delegates.mc` | Input per screen | 9 |
| `tools/check-release-isolation.sh` | Proves no fake symbol reaches a release build | 10 |
| `docs/prototype-walkthrough.md` | Manual checklist: screens × scenarios, inputs, memory, wrist | 10 |

---

## Task 1: Project skeleton building under both jungles

No test cycle of its own: the deliverable is a project that builds four ways (two jungles × two devices), launches in the simulator, and can run unit tests. Everything after depends on it.

**Files:**
- Create: `manifest.xml`, `monkey.jungle`, `prototype.jungle`, `tools/make_launcher_icon.py`, `resources/strings/strings.xml`, `resources/drawables/drawables.xml`, `resources/drawables/launcher_icon.png` (generated), `resources-prototype/strings/strings.xml`, `source/InlineSkateApp.mc`, `tests/TestSupport.mc`
- Delete: `tests/.gitkeep`

**Interfaces:**
- Consumes: nothing
- Produces:
  - `TestSupport.assertEq(actual as Object?, expected as Object?) as Void`
  - Every `Rez.Strings.*` id used by later tasks (all defined here)
  - Build commands used by every later task

- [ ] **Step 1: Confirm the toolchain**

```bash
monkeyc --version
ls developer_key.der
git check-ignore developer_key developer_key.der developer_key.pem
```

Expected: `Connect IQ Compiler version: 9.3.0`; the key file exists; all three key files are reported as ignored. If any key file is not ignored, stop and fix `.gitignore` first.

- [ ] **Step 2: Write `manifest.xml`**

Generate the application id first:

```bash
python3 -c "import uuid; print(uuid.uuid4().hex)"
```

Then write the manifest, replacing `PASTE_GENERATED_ID_HERE` with that 32-character value:

```xml
<?xml version="1.0"?>
<iq:manifest xmlns:iq="http://www.garmin.com/xml/connectiq" version="3">
    <iq:application
        entry="InlineSkateApp"
        id="PASTE_GENERATED_ID_HERE"
        launcherIcon="@Drawables.LauncherIcon"
        name="@Strings.AppName"
        minApiLevel="3.3.0"
        type="watch-app">
        <iq:products>
            <iq:product id="venusqm"/>
            <iq:product id="venusq"/>
        </iq:products>
        <iq:permissions>
            <iq:uses-permission id="Positioning"/>
            <iq:uses-permission id="FitContributor"/>
            <iq:uses-permission id="Sensor"/>
        </iq:permissions>
        <iq:languages>
            <iq:language>eng</iq:language>
        </iq:languages>
    </iq:application>
</iq:manifest>
```

- [ ] **Step 3: Write both jungle files**

`monkey.jungle`:

```text
project.manifest = manifest.xml

base.sourcePath = source;tests

# Release build: no raw sensor logging, no fake data.
base.excludeAnnotations = debug_capture;fake_data
```

`prototype.jungle`:

```text
project.manifest = manifest.xml

base.sourcePath = source;tests
base.resourcePath = resources;resources-prototype

# Prototype build: fake data in, live data out. Never sideload for real skating.
base.excludeAnnotations = debug_capture;live
```

- [ ] **Step 4: Generate the launcher icon**

`tools/make_launcher_icon.py`:

```python
"""Write the 36 x 36 launcher icon as a PNG using only the standard library.

Usage: python3 -I tools/make_launcher_icon.py resources/drawables/launcher_icon.png
"""
import struct
import sys
import zlib

SIZE = 36
GREEN = (46, 204, 64, 255)
BLACK = (0, 0, 0, 255)
CLEAR = (0, 0, 0, 0)


def pixel(x, y):
    dx, dy = x - 17.5, y - 17.5
    r2 = dx * dx + dy * dy
    inside = r2 <= 17 * 17
    ring = inside and r2 >= 13 * 13
    wheel = abs(y - 24) <= 3 and any((x - c) ** 2 + (y - 24) ** 2 <= 9 for c in (10, 18, 26))
    boot = 9 <= x <= 25 and 9 <= y <= 19 and not (x > 17 and y < 14)
    if ring or wheel or boot:
        return GREEN
    return BLACK if inside else CLEAR


def chunk(kind, data):
    crc = zlib.crc32(kind + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", crc)


def main(path):
    rows = b"".join(
        b"\x00" + b"".join(bytes(pixel(x, y)) for x in range(SIZE)) for y in range(SIZE)
    )
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(rows, 9))
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png)


if __name__ == "__main__":
    main(sys.argv[1])
```

```bash
mkdir -p resources/drawables
python3 -I tools/make_launcher_icon.py resources/drawables/launcher_icon.png
file resources/drawables/launcher_icon.png
```

Expected: `PNG image data, 36 x 36, 8-bit/color RGBA`.

`resources/drawables/drawables.xml`:

```xml
<drawables>
    <bitmap id="LauncherIcon" filename="launcher_icon.png"/>
</drawables>
```

- [ ] **Step 5: Write the string resources**

Every string the plan uses is defined now so later tasks never edit this file. Footer labels are deliberately short: on `venusq` the label font is 26 px Roboto and a footer cell is 70 px (spec §8).

`resources/strings/strings.xml`:

```xml
<strings>
    <string id="AppName">Inline Skate</string>

    <!-- Field labels. Footer labels must fit a 70 px cell in FONT_XTINY (FitTest). -->
    <string id="LabelSpeedKph">SPEED KM/H</string>
    <string id="LabelSpeedMph">SPEED MPH</string>
    <string id="LabelDistance">DIST</string>
    <string id="LabelHeartRate">HR</string>
    <string id="LabelAvgSpeed">AVG</string>
    <string id="LabelPushCadence">PUSHES/MIN</string>
    <string id="LabelGlide">GLIDE</string>
    <string id="LabelPushIndex">PUSH</string>
    <string id="LabelBalance">L:R</string>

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

`resources-prototype/strings/strings.xml` (it must exist now, because `prototype.jungle` names the directory):

```xml
<strings>
    <string id="ScenarioTitle">Fake data scenario</string>
    <string id="ScenarioNormal">normal</string>
    <string id="ScenarioNulls">nulls</string>
    <string id="ScenarioExtremes">extremes</string>
    <string id="ScenarioGpsLost">gps-lost</string>
    <string id="ScenarioLowBattery">low-battery</string>
    <string id="TenXTitle">Run time at 10x</string>
</strings>
```

- [ ] **Step 6: Write the skeleton app and the test helper**

`source/InlineSkateApp.mc`:

```monkeyc
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Graphics;

// Skeleton only. Task 9 replaces this file with the real lifecycle.
class InlineSkateApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new BootView()];
    }
}

class BootView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_MEDIUM,
            "Inline Skate", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
```

`tests/TestSupport.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

// Helpers for tests. The module is (:test)-annotated so none of it reaches
// a release build, even though `tests` is on the source path.
(:test)
module TestSupport {

    // Test.assertEqual rejects nullable arguments under -l 3; this accepts them.
    function assertEq(actual as Object?, expected as Object?) as Void {
        if (actual == null || expected == null) {
            Test.assertMessage(actual == expected,
                "expected " + expected + " but got " + actual);
            return;
        }
        Test.assertEqualMessage(actual as Object, expected as Object,
            "expected " + expected + " but got " + actual);
    }
}
```

```bash
git rm -q tests/.gitkeep
```

- [ ] **Step 7: Build all four combinations**

```bash
for j in monkey prototype; do
  for d in venusq venusqm; do
    echo "== $j $d"
    monkeyc -f $j.jungle -o bin/$j-$d.prg -y developer_key.der -d $d -l 3 2>&1 | tail -3
  done
done
```

Expected: four `BUILD SUCCESSFUL`, no warnings.

- [ ] **Step 8: Launch in the simulator**

```bash
ciq-sim &
monkeydo bin/prototype-venusq.prg venusq
```

Expected: "Inline Skate" centred on a 240 × 240 screen. Close the app from the simulator when done.

- [ ] **Step 9: Commit**

```bash
git add manifest.xml monkey.jungle prototype.jungle tools/make_launcher_icon.py \
        resources resources-prototype source tests
git commit -m "feat: project skeleton with release and prototype jungles"
```

---

## Task 2: SessionState — the native-flow transition table

Pure. Replaces the 2026-08-28 plan's Task 3: `STOPPED_PENDING` and `EV_STOP` are gone; save and discard come only from `PAUSED` (addendum §4.1).

**Files:**
- Create: `source/session/SessionState.mc`
- Test: `tests/SessionStateTest.mc`

**Interfaces:**
- Consumes: `TestSupport.assertEq` (Task 1)
- Produces:
  - `SessionState.STATE_IDLE|RECORDING|PAUSED|SAVED|DISCARDED` = 0..4 as `Number`
  - `SessionState.EV_START|PAUSE|RESUME|LAP|SAVE|DISCARD` = 0..5 as `Number`
  - `SessionState.next(state as Number, event as Number) as Number?` — null when refused
  - `SessionState.isActive(state as Number) as Boolean`

- [ ] **Step 1: Write the failing tests**

`tests/SessionStateTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
module SessionStateFixtures {
    function allEvents() as Array<Number> {
    return [
        SessionState.EV_START, SessionState.EV_PAUSE, SessionState.EV_RESUME,
        SessionState.EV_LAP, SessionState.EV_SAVE, SessionState.EV_DISCARD
    ] as Array<Number>;
    }
}

(:test)
function testStartFromIdle(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_IDLE, SessionState.EV_START),
        SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testIdleAcceptsOnlyStart(logger as Test.Logger) as Boolean {
    var events = SessionStateFixtures.allEvents();
    for (var i = 0; i < events.size(); i += 1) {
        if (events[i] != SessionState.EV_START) {
            TestSupport.assertEq(SessionState.next(SessionState.STATE_IDLE, events[i]), null);
        }
    }
    return true;
}

(:test)
function testPauseResumeCycle(logger as Test.Logger) as Boolean {
    var s = SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_PAUSE);
    TestSupport.assertEq(s, SessionState.STATE_PAUSED);
    s = SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_RESUME);
    TestSupport.assertEq(s, SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testLapKeepsRecording(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_LAP),
        SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testSaveAndDiscardFromPaused(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_SAVE),
        SessionState.STATE_SAVED);
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_DISCARD),
        SessionState.STATE_DISCARDED);
    return true;
}

(:test)
function testRecordingRefusesSaveDiscardResumeStart(logger as Test.Logger) as Boolean {
    // Ending a session must go through the Paused screen.
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_SAVE), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_DISCARD), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_RESUME), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_START), null);
    return true;
}

(:test)
function testPausedRefusesPauseLapStart(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_PAUSE), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_LAP), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_START), null);
    return true;
}

(:test)
function testTerminalStatesAcceptNothing(logger as Test.Logger) as Boolean {
    var events = SessionStateFixtures.allEvents();
    for (var i = 0; i < events.size(); i += 1) {
        TestSupport.assertEq(SessionState.next(SessionState.STATE_SAVED, events[i]), null);
        TestSupport.assertEq(SessionState.next(SessionState.STATE_DISCARDED, events[i]), null);
    }
    return true;
}

(:test)
function testIsActive(logger as Test.Logger) as Boolean {
    Test.assert(SessionState.isActive(SessionState.STATE_RECORDING));
    Test.assert(SessionState.isActive(SessionState.STATE_PAUSED));
    Test.assert(!SessionState.isActive(SessionState.STATE_IDLE));
    Test.assert(!SessionState.isActive(SessionState.STATE_SAVED));
    Test.assert(!SessionState.isActive(SessionState.STATE_DISCARDED));
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with an undefined-symbol error for `SessionState`.

- [ ] **Step 3: Write the implementation**

`source/session/SessionState.mc`:

```monkeyc
import Toybox.Lang;

// Native Garmin flow (addendum §4.1). PAUSED is the decision state:
// save and discard are reachable only from it.
module SessionState {

    const STATE_IDLE      = 0;
    const STATE_RECORDING = 1;
    const STATE_PAUSED    = 2;
    const STATE_SAVED     = 3;
    const STATE_DISCARDED = 4;

    const EV_START   = 0;
    const EV_PAUSE   = 1;
    const EV_RESUME  = 2;
    const EV_LAP     = 3;
    const EV_SAVE    = 4;
    const EV_DISCARD = 5;

    // Returns the state resulting from applying `event` to `state`,
    // or null when the transition is not permitted.
    function next(state as Number, event as Number) as Number? {
        if (state == STATE_IDLE) {
            if (event == EV_START) { return STATE_RECORDING; }
            return null;
        }
        if (state == STATE_RECORDING) {
            if (event == EV_PAUSE) { return STATE_PAUSED; }
            if (event == EV_LAP)   { return STATE_RECORDING; }
            return null;
        }
        if (state == STATE_PAUSED) {
            if (event == EV_RESUME)  { return STATE_RECORDING; }
            if (event == EV_SAVE)    { return STATE_SAVED; }
            if (event == EV_DISCARD) { return STATE_DISCARDED; }
            return null;
        }
        // SAVED and DISCARDED are terminal.
        return null;
    }

    function isActive(state as Number) as Boolean {
        return state == STATE_RECORDING || state == STATE_PAUSED;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 9 tests` and `PASSED (passed=9, failed=0, errors=0)`.

- [ ] **Step 5: Commit**

```bash
git add source/session/SessionState.mc tests/SessionStateTest.mc
git commit -m "feat: native-flow session state table"
```

---

## Task 3: Format — display strings, units, and the 100 km rule

Pure. The 2026-08-28 plan's Task 4 plus three changes measured in spec §8: distances of 100 or more drop to one decimal, `balance()` renders symmetry as `48:52`, and tests use `TestSupport.assertEq`.

**Files:**
- Create: `source/ui/Format.mc`
- Test: `tests/FormatTest.mc`

**Interfaces:**
- Consumes: nothing
- Produces:
  - `Format.PLACEHOLDER as String` = `"--"`
  - `Format.duration(ms as Number?) as String` — `"M:SS"` or `"H:MM:SS"`
  - `Format.speed(mps as Float?, statute as Boolean) as String` — one decimal, km/h or mph
  - `Format.distance(m as Float?, statute as Boolean) as String` — two decimals below 99.995, else one
  - `Format.integer(value as Number?) as String`
  - `Format.balance(leftPct as Number?) as String` — `"L:R"`

- [ ] **Step 1: Write the failing tests**

`tests/FormatTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testDurationUnderAnHour(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(2537000), "42:17");
    return true;
}

(:test)
function testDurationOverAnHour(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(3723000), "1:02:03");
    return true;
}

(:test)
function testDurationTenHours(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(36000000), "10:00:00");
    return true;
}

(:test)
function testDurationZero(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(0), "0:00");
    return true;
}

(:test)
function testNullsBecomePlaceholder(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(null), Format.PLACEHOLDER);
    Test.assertEqual(Format.speed(null, false), Format.PLACEHOLDER);
    Test.assertEqual(Format.distance(null, false), Format.PLACEHOLDER);
    Test.assertEqual(Format.integer(null), Format.PLACEHOLDER);
    Test.assertEqual(Format.balance(null), Format.PLACEHOLDER);
    return true;
}

(:test)
function testSpeedMetric(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.speed(10.0, false), "36.0");   // 10 m/s = 36.0 km/h
    Test.assertEqual(Format.speed(55.5, false), "199.8");  // the "extremes" value
    return true;
}

(:test)
function testSpeedStatute(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.speed(10.0, true), "22.4");    // 10 m/s = 22.4 mph
    return true;
}

(:test)
function testDistanceMetric(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.distance(12840.0, false), "12.84");
    Test.assertEqual(Format.distance(99990.0, false), "99.99");
    return true;
}

(:test)
function testDistanceDropsToOneDecimalAtOneHundred(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.distance(99999.0, false), "100.0");
    Test.assertEqual(Format.distance(100000.0, false), "100.0");
    Test.assertEqual(Format.distance(123456.0, false), "123.5");
    return true;
}

(:test)
function testDistanceStatute(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.distance(12840.0, true), "7.98");     // 12840 m = 7.98 mi
    Test.assertEqual(Format.distance(160934.0, true), "100.0");   // 100 mi
    return true;
}

(:test)
function testBalance(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.balance(48), "48:52");
    Test.assertEqual(Format.balance(50), "50:50");
    Test.assertEqual(Format.balance(0), "0:100");
    return true;
}

(:test)
function testZeroIsNotPlaceholder(logger as Test.Logger) as Boolean {
    // A real zero is a measurement and must render as a number.
    Test.assertEqual(Format.speed(0.0, false), "0.0");
    Test.assertEqual(Format.distance(0.0, false), "0.00");
    Test.assertEqual(Format.integer(0), "0");
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with an undefined-symbol error for `Format`.

- [ ] **Step 3: Write the implementation**

`source/ui/Format.mc`:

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
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 21 tests`, `PASSED (passed=21, failed=0, errors=0)`. If `testSpeedStatute` gives `"22.3"`, check the conversion constant rather than loosening the assertion.

- [ ] **Step 5: Commit**

```bash
git add source/ui/Format.mc tests/FormatTest.mc
git commit -m "feat: display formatting with units, placeholders, and 100 km rule"
```

---

## Task 4: The display model — Snapshot, Style, Fields, Status, pages

Pure. Everything a view needs to decide *what* to draw, with no drawing in it.

**Files:**
- Create: `source/ui/Snapshot.mc`, `source/ui/Style.mc`, `source/ui/Fields.mc`, `source/ui/Status.mc`, `source/ui/PageSpec.mc`
- Test: `tests/DisplayModelTest.mc`

**Interfaces:**
- Consumes: `SessionState` (Task 2), `Format` (Task 3), `Rez.Strings.*` (Task 1)
- Produces:
  - `class Snapshot` — public fields `state as Number`, `autoPaused as Boolean`, `lapNumber as Number`; nullable measurements `elapsedMs`, `speed` (Float, m/s), `distance` (Float, m), `heartRate`, `avgSpeed` (Float), `avgHeartRate`, `gpsQuality` (a `Position.QUALITY_*`), `batteryPct`, `pushCadence`, `glideRatio`, `pushIndex`, `symmetry`, `avgPushCadence`; `clearMeasurements() as Void`
  - `Fonts.HERO|FOOTER|BIG_TIME|HEADER|MENU|LABEL`; `Theme.VALUE|LABEL|RULE|DIM|GOOD|WARN|BAD|PAUSED_BG`
  - `Fields.SPEED..BALANCE` = 0..7, `Fields.COUNT` = 8; `Fields.value(id as Number, s as Snapshot, statute as Boolean) as String`; `Fields.labelId(id as Number, statute as Boolean) as ResourceId`
  - `Status.HEADER_PAGE|PAUSED|AUTO_PAUSED|LOW_BATTERY`, `Status.LOW_BATTERY_PCT` = 15; `Status.headerMode(s as Snapshot) as Number`; `Status.gpsReady(quality as Number?) as Boolean`; `Status.gpsColor(quality as Number?) as Number`
  - `class PageSpec` — `titleId as ResourceId`, `hero as Number`, `footer as Array<Number>`; `Pages.all() as Array<PageSpec>` (SKATE, then TECH)

- [ ] **Step 1: Write the failing tests**

`tests/DisplayModelTest.mc`:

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
        TestSupport.assertEq(Fields.value(id, s, false), Format.PLACEHOLDER);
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
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false), "36.0");
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, true), "22.4");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false), "12.84");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false), "148");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false), "48:52");
    return true;
}

(:test)
function testSpeedLabelFollowsUnits(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Fields.labelId(Fields.SPEED, false), Rez.Strings.LabelSpeedKph);
    TestSupport.assertEq(Fields.labelId(Fields.SPEED, true), Rez.Strings.LabelSpeedMph);
    return true;
}

(:test)
function testPushIndexIsNeverCalledPower(logger as Test.Logger) as Boolean {
    // Spec §7.3: a wrist accelerometer cannot measure watts.
    var label = WatchUi.loadResource(Fields.labelId(Fields.PUSH_INDEX, false)) as String;
    TestSupport.assertEq(label.find("POWER"), null);
    TestSupport.assertEq(label.find("W"), null);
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

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with undefined symbols `Snapshot`, `Fields`, `Status`, `Pages`.

- [ ] **Step 3: Write the snapshot**

`source/ui/Snapshot.mc`:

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
    }
}
```

- [ ] **Step 4: Write fonts and colours**

The font roles were chosen from metrics measured on `venusq` (spec §8). Task 5's `FitTest` is what keeps them honest.

`source/ui/Style.mc`:

```monkeyc
import Toybox.Graphics;

// Font roles. Sizes were chosen from measured venusq metrics and are
// guarded by tests/FitTest.mc: change a font here and FitTest says whether
// the widest real values still fit.
module Fonts {
    const HERO     = Graphics.FONT_NUMBER_THAI_HOT;  // 75 px tall on venusq
    const FOOTER   = Graphics.FONT_NUMBER_MILD;      // 35 px tall
    const BIG_TIME = Graphics.FONT_NUMBER_MEDIUM;    // 47 px tall
    const HEADER   = Graphics.FONT_MEDIUM;
    const MENU     = Graphics.FONT_MEDIUM;
    const LABEL    = Graphics.FONT_XTINY;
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

- [ ] **Step 5: Write fields, status, and pages**

`source/ui/Fields.mc`:

```monkeyc
import Toybox.Lang;

// A field id names one displayable value. Adding a phase-2 metric is adding
// an id here; pages refer to fields only by id.
module Fields {

    const SPEED        = 0;
    const DISTANCE     = 1;
    const HEART_RATE   = 2;
    const AVG_SPEED    = 3;
    const PUSH_CADENCE = 4;
    const GLIDE        = 5;
    const PUSH_INDEX   = 6;
    const BALANCE      = 7;
    const COUNT        = 8;

    function value(id as Number, s as Snapshot, statute as Boolean) as String {
        if (id == SPEED)        { return Format.speed(s.speed, statute); }
        if (id == DISTANCE)     { return Format.distance(s.distance, statute); }
        if (id == HEART_RATE)   { return Format.integer(s.heartRate); }
        if (id == AVG_SPEED)    { return Format.speed(s.avgSpeed, statute); }
        if (id == PUSH_CADENCE) { return Format.integer(s.pushCadence); }
        if (id == GLIDE)        { return Format.integer(s.glideRatio); }
        if (id == PUSH_INDEX)   { return Format.integer(s.pushIndex); }
        if (id == BALANCE)      { return Format.balance(s.symmetry); }
        return Format.PLACEHOLDER;
    }

    function labelId(id as Number, statute as Boolean) as ResourceId {
        if (id == SPEED)        { return statute ? Rez.Strings.LabelSpeedMph : Rez.Strings.LabelSpeedKph; }
        if (id == DISTANCE)     { return Rez.Strings.LabelDistance; }
        if (id == HEART_RATE)   { return Rez.Strings.LabelHeartRate; }
        if (id == AVG_SPEED)    { return Rez.Strings.LabelAvgSpeed; }
        if (id == PUSH_CADENCE) { return Rez.Strings.LabelPushCadence; }
        if (id == GLIDE)        { return Rez.Strings.LabelGlide; }
        if (id == PUSH_INDEX)   { return Rez.Strings.LabelPushIndex; }
        return Rez.Strings.LabelBalance;
    }
}
```

`source/ui/Status.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Position;

// Pure decisions about the status indicators, kept out of view code so they
// can be unit-tested.
module Status {

    const HEADER_PAGE        = 0;
    const HEADER_PAUSED      = 1;
    const HEADER_AUTO_PAUSED = 2;
    const HEADER_LOW_BATTERY = 3;

    const LOW_BATTERY_PCT = 15;

    // What the left side of the data-page header shows. Paused outranks a
    // low battery because it explains why the numbers have stopped moving.
    function headerMode(s as Snapshot) as Number {
        if (s.state == SessionState.STATE_PAUSED) { return HEADER_PAUSED; }
        if (s.autoPaused) { return HEADER_AUTO_PAUSED; }
        var bat = s.batteryPct;
        if (bat != null && bat < LOW_BATTERY_PCT) { return HEADER_LOW_BATTERY; }
        return HEADER_PAGE;
    }

    function gpsReady(quality as Number?) as Boolean {
        return quality != null && quality >= Position.QUALITY_USABLE;
    }

    function gpsColor(quality as Number?) as Number {
        if (gpsReady(quality)) { return Theme.GOOD; }
        if (quality != null && quality == Position.QUALITY_POOR) { return Theme.WARN; }
        return Theme.BAD;
    }
}
```

`source/ui/PageSpec.mc`:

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
    // Called once by AppModel. Adding a page is adding an entry here.
    function all() as Array<PageSpec> {
        return [
            new PageSpec(Rez.Strings.PageSkate, Fields.SPEED,
                [Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED] as Array<Number>),
            new PageSpec(Rez.Strings.PageTechnique, Fields.PUSH_CADENCE,
                [Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE] as Array<Number>)
        ] as Array<PageSpec>;
    }
}
```

- [ ] **Step 6: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 30 tests`, `PASSED (passed=30, failed=0, errors=0)`.

- [ ] **Step 7: Commit**

```bash
git add source/ui/Snapshot.mc source/ui/Style.mc source/ui/Fields.mc \
        source/ui/Status.mc source/ui/PageSpec.mc tests/DisplayModelTest.mc
git commit -m "feat: display model - snapshot, fields, status, pages, style"
```

---

## Task 5: LayoutGeometry and the font fit tests

Pure geometry plus measurement. Replaces the 2026-08-28 plan's Task 5 (`Grid`) with the hero layout (addendum §3.1) and adds the Paused-screen rows and their hit testing. `FitTest` measures the widest strings real values produce against the regions, on a real `Dc`.

**Files:**
- Create: `source/ui/LayoutGeometry.mc`
- Test: `tests/LayoutGeometryTest.mc`, `tests/FitTest.mc`

**Interfaces:**
- Consumes: `Format` (Task 3), `Fonts`, `Fields`, `Pages`, `Rez.Strings.*` (Tasks 1, 4)
- Produces:
  - `LayoutGeometry.HEADER_H` = 38, `RULE_W` = 2, `CORNER_INSET` = 8, `HERO_SHARE_PCT` = 57
  - `class LayoutGeometry.Hero` — `initialize(w as Number, h as Number)`; fields `width, height, centerX, insetX, headerCenterY, headerDotX, headerTitleX, headerTimeX, heroTop, heroBottom, heroLabelY, heroValueY, footerTop, footerLabelY, footerValueY, cellWidth, dotsY` (all `Number`); `cellLeft(i as Number) as Number`; `cellCenterX(i as Number) as Number`
  - `LayoutGeometry.ROW_RESUME|ROW_SAVE|ROW_DISCARD` = 0..2
  - `class LayoutGeometry.Paused` — `initialize(w, h)`; fields `width, insetX, bandBottom, bandLabelY, bandTimeY, rowHeight, footerTop, footerY`; `rowTop(row) as Number`; `rowCenterY(row) as Number`; `rowAt(y as Number) as Number?`

- [ ] **Step 1: Write the failing geometry tests**

`tests/LayoutGeometryTest.mc`:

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

- [ ] **Step 2: Write the failing fit tests**

`tests/FitTest.mc`:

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
            var heroLabel = FitFixtures.label(Fields.labelId(pages[p].hero, statute));
            Test.assert(FitFixtures.width(dc, heroLabel, Fonts.LABEL) <= g.width - 2 * g.insetX);
            for (var f = 0; f < 3; f += 1) {
                var text = FitFixtures.label(Fields.labelId(pages[p].footer[f], statute));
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

- [ ] **Step 3: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with an undefined-symbol error for `LayoutGeometry`.

- [ ] **Step 4: Write the implementation**

`source/ui/LayoutGeometry.mc`:

```monkeyc
import Toybox.Lang;

// The only place that knows pixel positions. Everything is derived from the
// screen size so a new device is a jungle entry, not a view rewrite.
module LayoutGeometry {

    const HEADER_H       = 38;   // header strip height
    const RULE_W         = 2;    // divider thickness
    const CORNER_INSET   = 8;    // clears the Venu Sq's rounded corners
    const HERO_SHARE_PCT = 57;   // hero's share of the space below the header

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

- [ ] **Step 5: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | grep -E "DEBUG|PASSED|FAILED|ERROR$"
```

Expected: `PASSED (passed=40, failed=0, errors=0)`. The `DEBUG` lines print measured widths; on `venusq` expect hero `'199.8' = 131 / 220`, footer `'100.0' = 63 / 70`, and title `'AUTOPAUSE' ends 142, timer starts 150`. If a fit test fails, the fix is a shorter string or a smaller font role in `Style.mc` — never widening a region past the corner inset.

- [ ] **Step 6: Run the same suite on the Music edition**

```bash
monkeyc -f prototype.jungle -o bin/test-m.prg -y developer_key.der -d venusqm -l 3 --unit-test
monkeydo bin/test-m.prg venusqm -t 2>&1 | tail -1
```

Expected: `PASSED (passed=40, failed=0, errors=0)`.

- [ ] **Step 7: Commit**

```bash
git add source/ui/LayoutGeometry.mc tests/LayoutGeometryTest.mc tests/FitTest.mc
git commit -m "feat: hero and paused layout geometry with measured font fit tests"
```

---

## Task 6: Controller and Source contracts, and the fakes

The base classes are the contracts from addendum §5.2 *and* the release build's `(:live)` objects from §5.4: a controller that refuses to start and says why, and a source that reports nothing. The fakes extend them and exist only in the prototype build.

**Files:**
- Create: `source/session/Controller.mc`, `source/ui/Source.mc`, `source/session/FakeController.mc`, `source/ui/FakeSource.mc`, `resources-prototype/properties/properties.xml`, `resources-prototype/settings/settings.xml`
- Test: `tests/FakeDataTest.mc`

**Interfaces:**
- Consumes: `SessionState` (Task 2), `Snapshot`, `Fields`, `Format`, `Status` (Tasks 3–4)
- Produces:
  - `class Controller` — `handle(event as Number) as Boolean`, `getState() as Number`, `getLastError() as String?`. Plan T8's `SessionController` will extend this.
  - `class Source` — `fill(s as Snapshot) as Void`
  - `(:fake_data) class FakeController extends Controller`
  - `(:fake_data) module Scenario` — `NORMAL|NULLS|EXTREMES|GPS_LOST|LOW_BATTERY` = 0..4
  - `(:fake_data) class FakeSource extends Source` — `initialize(scenario as Number, timeScale as Number)`; `static fromProperties() as FakeSource`; `reload() as Void`; `reset(scenario as Number, timeScale as Number) as Void`
  - Properties `FakeScenario` (number) and `FakeTenX` (boolean), prototype build only

- [ ] **Step 1: Write the failing tests**

`tests/FakeDataTest.mc`:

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
        TestSupport.assertEq(Fields.value(id, s, false), Format.PLACEHOLDER);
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
    for (var id = 0; id < Fields.COUNT; id += 1) {
        Test.assert(!Fields.value(id, s, false).equals(Format.PLACEHOLDER));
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
        TestSupport.assertEq(Fields.value(id, s, false), Format.PLACEHOLDER);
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
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false), "199.8");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false), "100.0");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false), "199");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false), "0:100");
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

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with undefined symbols `FakeController`, `Controller`, `Source`, `FakeSource`, `Scenario`.

- [ ] **Step 3: Write the contracts**

`source/session/Controller.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.WatchUi;

// The contract every controller implements (addendum §5.2); plan T8's
// SessionController will extend this class.
//
// This base class is also what the release build runs until the real
// controller exists: it refuses to start and says why, rather than pretending
// to record (spec §11).
class Controller {

    function initialize() {
    }

    // Applies `event` (SessionState.EV_*). Returns false when refused.
    function handle(event as Number) as Boolean {
        return false;
    }

    function getState() as Number {
        return SessionState.STATE_IDLE;
    }

    // A human-readable reason the last action failed, or null.
    function getLastError() as String? {
        return WatchUi.loadResource(Rez.Strings.ErrNoRecorder) as String;
    }
}
```

`source/ui/Source.mc`:

```monkeyc
import Toybox.Lang;

// Fills the measurement fields of a Snapshot once per tick (addendum §5.2).
// FakeSource now, LiveSource (Activity.Info + SensorPipeline) later.
//
// This base class is what the release build runs until LiveSource exists:
// it reports nothing, so every value shows "--".
class Source {

    function initialize() {
    }

    function fill(s as Snapshot) as Void {
        s.clearMeasurements();
    }
}
```

- [ ] **Step 4: Write the fakes**

`source/session/FakeController.mc`:

```monkeyc
import Toybox.Lang;

// Prototype only: walks the real transition table and records nothing.
(:fake_data)
class FakeController extends Controller {

    private var _state as Number = SessionState.STATE_IDLE;

    function initialize() {
        Controller.initialize();
    }

    function handle(event as Number) as Boolean {
        var next = SessionState.next(_state, event);
        if (next == null) {
            return false;
        }
        _state = next as Number;
        return true;
    }

    function getState() as Number {
        return _state;
    }

    function getLastError() as String? {
        return null;
    }
}
```

`source/ui/FakeSource.mc`:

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

    const TEN_HOURS_MS = 36000000;

    private var _scenario  as Number;
    private var _scale     as Number;
    private var _tick      as Number = 0;
    private var _elapsedMs as Number = 0;
    private var _distanceM as Float  = 0.0;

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
        s.heartRate  = moving ? 135 + _wave(30) : 96;
        s.gpsQuality = _gps();
        s.batteryPct = _scenario == Scenario.LOW_BATTERY ? 12 : 78;

        if (_elapsedMs > 0) {
            s.avgSpeed     = _distanceM / (_elapsedMs / 1000.0);
            s.avgHeartRate = 141;
        }

        if (s.state != SessionState.STATE_IDLE) {
            s.pushCadence    = moving ? 52 + _wave(16) : 0;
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

- [ ] **Step 5: Write the prototype-only settings**

These live under `resources-prototype/`, which only `prototype.jungle` includes, so a release build never shows a "Fake data scenario" setting.

`resources-prototype/properties/properties.xml`:

```xml
<properties>
    <property id="FakeScenario" type="number">0</property>
    <property id="FakeTenX" type="boolean">false</property>
</properties>
```

`resources-prototype/settings/settings.xml`:

```xml
<settings>
    <setting propertyKey="@Properties.FakeScenario" title="@Strings.ScenarioTitle">
        <settingConfig type="list">
            <listEntry value="0">@Strings.ScenarioNormal</listEntry>
            <listEntry value="1">@Strings.ScenarioNulls</listEntry>
            <listEntry value="2">@Strings.ScenarioExtremes</listEntry>
            <listEntry value="3">@Strings.ScenarioGpsLost</listEntry>
            <listEntry value="4">@Strings.ScenarioLowBattery</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.FakeTenX" title="@Strings.TenXTitle">
        <settingConfig type="boolean"/>
    </setting>
</settings>
```

- [ ] **Step 6: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 54 tests`, `PASSED (passed=54, failed=0, errors=0)`.

- [ ] **Step 7: Confirm the release build still compiles**

```bash
monkeyc -f monkey.jungle -o bin/release.prg -y developer_key.der -d venusq -l 3 2>&1 | tail -1
```

Expected: `BUILD SUCCESSFUL` — the fakes are excluded and nothing outside tests references them yet.

- [ ] **Step 8: Commit**

```bash
git add source/session/Controller.mc source/ui/Source.mc \
        source/session/FakeController.mc source/ui/FakeSource.mc \
        resources-prototype tests/FakeDataTest.mc
git commit -m "feat: controller and source contracts with prototype fakes"
```

---

## Task 7: AppModel and screen selection

`AppModel` is the only route from input to the controller, and owns the UI state the controller does not: lap count, current page, Paused-menu visibility, lap-banner timing. `Navigator.screenFor` is the pure half of navigation; Task 9 adds the half that builds views.

**Files:**
- Create: `source/AppModel.mc`, `source/ui/Navigator.mc`
- Test: `tests/AppModelTest.mc`

**Interfaces:**
- Consumes: `Controller`, `Source`, `FakeController`, `FakeSource`, `Scenario` (Task 6); `Snapshot`, `Pages`, `PageSpec` (Task 4)
- Produces:
  - `class AppModel` — `initialize(controller as Controller, source as Source)`; fields `snapshot as Snapshot`, `pages as Array<PageSpec>`, `pageIndex as Number`, `pausedMenuVisible as Boolean`; `send(event as Number) as Boolean`; `tick() as Void`; `state() as Number`; `lastError() as String?`; `source() as Source`; `currentPage() as PageSpec`; `nextPage()`; `previousPage()`; `markLap(nowMs as Number)`; `lapBannerVisible(nowMs as Number) as Boolean`
  - `Navigator.SCREEN_START|DATA|PAUSED|SUMMARY` = 0..3; `Navigator.screenFor(model as AppModel) as Number`

- [ ] **Step 1: Write the failing tests**

`tests/AppModelTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
module ModelFixtures {
    function model() as AppModel {
        return new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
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
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with undefined symbols `AppModel` and `Navigator`.

- [ ] **Step 3: Write the model**

`source/AppModel.mc`:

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
        } else if (event == SessionState.EV_PAUSE) {
            pausedMenuVisible = true;
        } else if (event == SessionState.EV_RESUME) {
            pausedMenuVisible = false;
        }
        snapshot.state = _controller.getState();
        return true;
    }

    // Called once per second by the app timer.
    function tick() as Void {
        snapshot.state = _controller.getState();
        _source.fill(snapshot);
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

- [ ] **Step 4: Write screen selection**

`source/ui/Navigator.mc`:

```monkeyc
import Toybox.Lang;

// The only place that knows which screen belongs to which state.
// Task 9 adds build() and show(), which construct and switch to the views.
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
}
```

- [ ] **Step 5: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 62 tests`, `PASSED (passed=62, failed=0, errors=0)`.

- [ ] **Step 6: Commit**

```bash
git add source/AppModel.mc source/ui/Navigator.mc tests/AppModelTest.mc
git commit -m "feat: app model and state-to-screen selection"
```

---

## Task 8: The four views

Drawing only — no input. `RenderTest` draws every view, in every state it appears in, under every scenario, onto an off-screen bitmap, which catches the crash a null or an extreme value would cause. Whether it *looks* right is Task 10's walkthrough.

**Files:**
- Create: `source/ui/DataPageView.mc`, `source/ui/StartView.mc`, `source/ui/PausedView.mc`, `source/ui/SummaryView.mc`
- Test: `tests/RenderTest.mc`

**Interfaces:**
- Consumes: `AppModel` (Task 7); `LayoutGeometry` (Task 5); `Fonts`, `Theme`, `Fields`, `Status`, `Format` (Tasks 3–4)
- Produces:
  - `class DataPageView`, `class StartView`, `class SummaryView` — each `initialize(model as AppModel)`
  - `class PausedView` — `initialize(model as AppModel)`; `rowAt(y as Number) as Number?` (null before `onLayout`)

- [ ] **Step 1: Write the failing render tests**

`tests/RenderTest.mc`:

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
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with undefined symbols for the four view classes.

- [ ] **Step 3: Write the data page**

`source/ui/DataPageView.mc`:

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

    // Loaded once in onLayout so onUpdate loads no resources.
    private var _labels      as Array<String> = [] as Array<String>;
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
        _statute = System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;

        _labels = [] as Array<String>;
        for (var id = 0; id < Fields.COUNT; id += 1) {
            _labels.add(WatchUi.loadResource(Fields.labelId(id, _statute)) as String);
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
        dc.drawText(g.centerX, g.heroLabelY, Fonts.LABEL, _labels[page.hero], CENTER);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.centerX, g.heroValueY, Fonts.HERO,
            Fields.value(page.hero, s, _statute), CENTER);

        // Footer
        for (var i = 0; i < 3; i += 1) {
            var id = page.footer[i];
            var x = g.cellCenterX(i);
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerLabelY, Fonts.LABEL, _labels[id], CENTER);
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerValueY, Fonts.FOOTER, Fields.value(id, s, _statute), CENTER);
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

- [ ] **Step 4: Write the start screen**

`source/ui/StartView.mc`:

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
        _title     = WatchUi.loadResource(Rez.Strings.StartTitle) as String;
        _searching = WatchUi.loadResource(Rez.Strings.GpsSearching) as String;
        _ready     = WatchUi.loadResource(Rez.Strings.GpsReady) as String;
        _canStart  = WatchUi.loadResource(Rez.Strings.GpsCanStart) as String;
        _hint      = WatchUi.loadResource(Rez.Strings.StartHint) as String;
        _hr        = WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String;
        _battery   = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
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
}
```

- [ ] **Step 5: Write the paused screen**

`source/ui/PausedView.mc`:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// The decision screen (addendum §4.1): Resume / Save / Discard.
class PausedView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _geo     as LayoutGeometry.Paused?;
    private var _statute as Boolean = false;

    private var _title as String = "";
    private var _rows  as Array<String> = [] as Array<String>;
    private var _unit  as String = "";
    private var _avg   as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _geo = new LayoutGeometry.Paused(dc.getWidth(), dc.getHeight());
        _statute = System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;
        _title = WatchUi.loadResource(Rez.Strings.HeaderPaused) as String;
        _rows = [
            WatchUi.loadResource(Rez.Strings.Resume) as String,
            WatchUi.loadResource(Rez.Strings.Save) as String,
            WatchUi.loadResource(Rez.Strings.Discard) as String
        ] as Array<String>;
        _unit = WatchUi.loadResource(_statute ? Rez.Strings.UnitMi : Rez.Strings.UnitKm) as String;
        _avg  = WatchUi.loadResource(Rez.Strings.LabelAvgSpeed) as String;
    }

    // For PausedDelegate's tap handling; null until laid out or off-row.
    function rowAt(y as Number) as Number? {
        var g = _geo;
        return g == null ? null : g.rowAt(y);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var s = _model.snapshot;
        var cx = g.width / 2;

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Theme.PAUSED_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, g.width, g.bandBottom);
        dc.setColor(Theme.WARN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, g.bandLabelY, Fonts.LABEL, _title, CENTER);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, g.bandTimeY, Fonts.BIG_TIME, Format.duration(s.elapsedMs), CENTER);

        var colors = [Theme.GOOD, Theme.VALUE, Theme.BAD] as Array<Number>;
        for (var row = 0; row < 3; row += 1) {
            dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, g.rowTop(row), g.width, LayoutGeometry.RULE_W);
            dc.setColor(colors[row], Graphics.COLOR_TRANSPARENT);
            dc.drawText(g.insetX + 14, g.rowCenterY(row), Fonts.MENU, _rows[row], LEFT);
        }

        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, g.footerTop, g.width, LayoutGeometry.RULE_W);
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, g.footerY, Fonts.LABEL,
            Format.distance(s.distance, _statute) + " " + _unit + "   "
                + _avg + " " + Format.speed(s.avgSpeed, _statute),
            CENTER);
    }
}
```

- [ ] **Step 6: Write the summary screen**

`source/ui/SummaryView.mc`:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Shown once after a save. Any input exits the app.
class SummaryView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _w       as Number = 0;
    private var _h       as Number = 0;
    private var _statute as Boolean = false;

    private var _saved  as String = "";
    private var _labels as Array<String> = [] as Array<String>;
    private var _unit   as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _statute = System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;
        _saved = WatchUi.loadResource(Rez.Strings.Saved) as String;
        _labels = [
            WatchUi.loadResource(Rez.Strings.SummaryTime) as String,
            WatchUi.loadResource(Rez.Strings.LabelDistance) as String,
            WatchUi.loadResource(Rez.Strings.LabelAvgSpeed) as String,
            WatchUi.loadResource(Rez.Strings.SummaryAvgHr) as String,
            WatchUi.loadResource(Rez.Strings.SummaryAvgPush) as String
        ] as Array<String>;
        _unit = WatchUi.loadResource(_statute ? Rez.Strings.UnitMi : Rez.Strings.UnitKm) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = _model.snapshot;
        var inset = LayoutGeometry.CORNER_INSET;
        var values = [
            Format.duration(s.elapsedMs),
            Format.distance(s.distance, _statute) + " " + _unit,
            Format.speed(s.avgSpeed, _statute),
            Format.integer(s.avgHeartRate),
            Format.integer(s.avgPushCadence)
        ] as Array<String>;

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_w / 2, _h * 10 / 100, Fonts.MENU, _saved, CENTER);
        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, _h * 19 / 100, _w, LayoutGeometry.RULE_W);

        var top = _h * 27 / 100;
        var step = _h * 15 / 100;
        for (var i = 0; i < values.size(); i += 1) {
            var y = top + step * i;
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(inset + 14, y, Fonts.LABEL, _labels[i], LEFT);
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_w - inset - 14, y, Fonts.MENU, values[i], RIGHT);
        }
    }
}
```

- [ ] **Step 7: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 68 tests`, `PASSED (passed=68, failed=0, errors=0)`.

- [ ] **Step 8: Commit**

```bash
git add source/ui/DataPageView.mc source/ui/StartView.mc source/ui/PausedView.mc \
        source/ui/SummaryView.mc tests/RenderTest.mc
git commit -m "feat: start, data, paused, and summary views with render tests"
```

---

## Task 9: Input, navigation, and the running app

Wires everything together: delegates per addendum §4.2, `Navigator.build/show`, and the real `InlineSkateApp` with its 1 Hz tick and the `(:fake_data)`/`(:live)` factory pairs. After this task the prototype is usable end to end in the simulator.

Physical keys are read in `onKey` so a tap can never be taken for the top button. `onKey` passes the key to a public `handleKey(key)`, because the SDK does not let tests construct a `KeyEvent`; tests call `handleKey` directly.

**Files:**
- Create: `source/ui/Delegates.mc`
- Modify: `source/ui/Navigator.mc` (add `build`, `show`), `source/InlineSkateApp.mc` (replace entirely)
- Test: `tests/DelegateTest.mc`

**Interfaces:**
- Consumes: everything from Tasks 2–8
- Produces:
  - `class StartDelegate`, `class DataDelegate` — `initialize(model as AppModel)`; `handleKey(key as WatchUi.Key) as Boolean`
  - `class PausedDelegate` — `initialize(model as AppModel, view as PausedView)`; `handleKey(key as WatchUi.Key) as Boolean`
  - `class DiscardConfirmDelegate` — `initialize(model as AppModel)`; `onResponse(response as WatchUi.Confirm) as Boolean`
  - `class SummaryDelegate` — `initialize()`
  - `Navigator.build(model as AppModel) as [WatchUi.Views, WatchUi.InputDelegates]`; `Navigator.show(model as AppModel) as Void`
  - Global `makeController() as Controller`, `makeSource() as Source`, `reloadSource(source as Source) as Void` — one `(:fake_data)` and one `(:live)` definition each

- [ ] **Step 1: Write the failing tests**

`tests/DelegateTest.mc`:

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
    Test.assert(!new StartDelegate(m).handleKey(WatchUi.KEY_ESC));
    TestSupport.assertEq(m.state(), SessionState.STATE_IDLE);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS with undefined symbols `DataDelegate`, `DiscardConfirmDelegate`, `StartDelegate`.

- [ ] **Step 3: Write the delegates**

`source/ui/Delegates.mc`:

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

    function initialize(model as AppModel) {
        BehaviorDelegate.initialize();
        _model = model;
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

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        return true;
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

- [ ] **Step 4: Complete the navigator**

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
        return [new StartView(model), new StartDelegate(model)];
    }

    function show(model as AppModel) as Void {
        var pair = build(model);
        WatchUi.switchToView(pair[0], pair[1], WatchUi.SLIDE_IMMEDIATE);
    }
}
```

- [ ] **Step 5: Replace the app entry point**

Replace `source/InlineSkateApp.mc` entirely. `BootView` is deleted with it.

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
monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 72 tests`, `PASSED (passed=72, failed=0, errors=0)`.

- [ ] **Step 7: Build all four combinations**

```bash
for j in monkey prototype; do
  for d in venusq venusqm; do
    echo "== $j $d"
    monkeyc -f $j.jungle -o bin/$j-$d.prg -y developer_key.der -d $d -l 3 2>&1 | tail -3
  done
done
```

Expected: four `BUILD SUCCESSFUL`, no warnings.

- [ ] **Step 8: Smoke-run the prototype**

```bash
monkeydo bin/prototype-venusq.prg venusq
```

Expected: the Start screen, GPS amber then green after ~5 s. Press the simulator's upper right button: the SKATE data page appears and the timer runs. Press it again: the Paused screen. Tap Save: the Saved summary. Any button exits. (The full checklist is Task 10.)

- [ ] **Step 9: Commit**

```bash
git add source/ui/Delegates.mc source/ui/Navigator.mc source/InlineSkateApp.mc \
        tests/DelegateTest.mc
git commit -m "feat: input flow, navigation, and app wiring for the prototype"
```

---

## Task 10: Release isolation, walkthrough checklist, and plan cross-reference

Makes success criterion 3 (no fake symbol in release) a script anyone can rerun, records the manual checklist that criteria 1, 2, and 4 need, and points the older v1 plan at what replaced its Tasks 3, 5, and 9.

**Files:**
- Create: `tools/check-release-isolation.sh`, `docs/prototype-walkthrough.md`
- Modify: `docs/superpowers/plans/2026-08-28-inline-skating-v1.md` (insert a note after the title block)

**Interfaces:**
- Consumes: both jungle files and every class name from Tasks 6 and 9
- Produces: `tools/check-release-isolation.sh [key]` — exit 0 and `Release isolation OK` when no prototype symbol is in either device's release build

- [ ] **Step 1: Write the isolation check**

`tools/check-release-isolation.sh`:

```bash
#!/usr/bin/env bash
# Fails if any prototype-only symbol reaches a release build (addendum §5.4).
# The prototype build is checked too, as a control: if the symbols are missing
# there as well, the grep proves nothing.
set -euo pipefail

key="${1:-developer_key.der}"
symbols=(FakeSource FakeController Scenario)

for device in venusq venusqm; do
    monkeyc -f monkey.jungle    -o "bin/release-$device.prg" -y "$key" -d "$device" -l 3 > /dev/null
    monkeyc -f prototype.jungle -o "bin/proto-$device.prg"   -y "$key" -d "$device" -l 3 > /dev/null

    for symbol in "${symbols[@]}"; do
        if ! grep -q "$symbol" "bin/proto-$device.prg.debug.xml"; then
            echo "CONTROL FAILED: $symbol not found in the prototype build for $device"
            exit 1
        fi
        if grep -q "$symbol" "bin/release-$device.prg.debug.xml"; then
            echo "LEAK: $symbol is in the release build for $device"
            exit 1
        fi
    done
done

echo "Release isolation OK: no prototype symbols in venusq or venusqm release builds."
```

```bash
chmod +x tools/check-release-isolation.sh
```

- [ ] **Step 2: Prove the check can fail**

Temporarily let the fakes into the release build, run the check, and restore:

```bash
cp monkey.jungle /tmp/monkey.jungle.bak
sed -i 's/debug_capture;fake_data/debug_capture;live/' monkey.jungle
./tools/check-release-isolation.sh; echo "exit=$?"
cp /tmp/monkey.jungle.bak monkey.jungle
git diff --exit-code monkey.jungle && echo "monkey.jungle restored"
```

Expected: `LEAK: FakeSource is in the release build for venusq`, `exit=1`, then `monkey.jungle restored`.

- [ ] **Step 3: Run the check for real**

```bash
./tools/check-release-isolation.sh
```

Expected: `Release isolation OK: no prototype symbols in venusq or venusqm release builds.`

- [ ] **Step 4: Write the walkthrough checklist**

`docs/prototype-walkthrough.md`:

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

Signed off by: ______  Date: ______
````

- [ ] **Step 5: Point the v1 plan at its replacements**

In `docs/superpowers/plans/2026-08-28-inline-skating-v1.md`, insert this block directly after the line that starts `**Spec:**`:

```markdown

> **Superseded in part (2026-12-04).** Tasks 3, 5, and 9 are replaced by
> `docs/superpowers/plans/2026-12-04-views-first-prototype.md`, which implements
> the design addendum `docs/superpowers/specs/2026-12-04-views-first-prototype-design.md`.
> `STOPPED_PENDING` and `EV_STOP` no longer exist; Task 8's controller extends
> `Controller` and accepts save/discard from `PAUSED`; Task 11 edits
> `DataPageView`, not `MainView`. Tests in this plan that pass nullable values to
> `Test.assertEqual` do not compile under `-l 3` — use `TestSupport.assertEq`.
```

Check the anchor exists first:

```bash
grep -n '^\*\*Spec:\*\*' docs/superpowers/plans/2026-08-28-inline-skating-v1.md
```

Expected: exactly one match. If there is none, insert the block after the plan's first heading instead.

- [ ] **Step 6: Commit**

```bash
git add tools/check-release-isolation.sh docs/prototype-walkthrough.md \
        docs/superpowers/plans/2026-08-28-inline-skating-v1.md
git commit -m "chore: release isolation check, walkthrough checklist, v1 plan cross-reference"
```

---

## Task 11: Walkthrough and on-wrist sign-off (human)

Not agent-executable: it needs eyes on the simulator, the simulator's memory viewer, and the physical watch outdoors.

- [ ] **Step 1:** Work through `docs/prototype-walkthrough.md` §1–§4 on `venusq`, then §1 again on `venusqm`. Record the §3 memory figures in the file.
- [ ] **Step 2:** Sideload the prototype build: copy `bin/prototype-venusqm.prg` to `GARMIN/APPS/` on the watch over USB, eject, and launch it. This build records nothing and must not be used for a real skate.
- [ ] **Step 3:** Complete walkthrough §5 outdoors. Sign and date the file.
- [ ] **Step 4:** Remove the prototype from the watch (delete it from `GARMIN/APPS/`).
- [ ] **Step 5:** Commit the completed checklist.

```bash
git add docs/prototype-walkthrough.md
git commit -m "docs: views-first prototype walkthrough signed off"
```

Anything found here is fixed before the v1 plan's Tasks 7, 8, 10, and 11 resume against these contracts.

---

## What this plan deliberately does not cover

- Any real recording, sensor, or FIT code — the v1 plan's Tasks 2, 7, 8, 10, 11 do that against the `Controller` and `Source` contracts built here.
- Auto-pause *detection* (plan T11). The `autoPaused` flag and its header are built and tested here; nothing sets it yet except tests.
- Round-screen devices. `LayoutGeometry` is sanity-checked at 260 × 260 only.
- App settings other than the prototype's scenario selector (plan T6).
