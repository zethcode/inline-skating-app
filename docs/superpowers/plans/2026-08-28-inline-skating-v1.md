# Inline Skating Watch App — v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a store-quality Connect IQ watch app that records inline skating
as a first-class activity on the Venu Sq Music, with the 25 Hz sensor pipeline
running and its peak memory measured.

**Architecture:** A Monkey C watch app owning its own `ActivityRecording`
session. Pure-computation modules (`SessionState`, `LayoutGeometry`, `Format`)
are isolated from platform modules (`SessionController`, `SensorPipeline`,
`FitFields`) so they can be unit-tested without hardware. Data flows one way:
sensor callback → accumulator → read by FIT writer and views. Views are drawn in
code from runtime screen dimensions rather than XML layouts, so adding devices
is a jungle entry rather than a resource fork.

**Tech Stack:** Monkey C, Connect IQ SDK 9.2, API level 3.3.1, Toybox
`ActivityRecording` / `FitContributor` / `Sensor` / `WatchUi`, Monkey C `(:test)`
unit tests run in the simulator.

**Spec:** `docs/2026-08-28-inline-skating-app-design.md`

> **Superseded in part (2026-12-04).** Tasks 3, 5, and 9 are replaced by
> `docs/superpowers/plans/2026-12-04-views-first-prototype.md`, which implements
> the design addendum `docs/superpowers/specs/2026-12-04-views-first-prototype-design.md`.
> `STOPPED_PENDING` and `EV_STOP` no longer exist; Task 8's controller extends
> `Controller` and accepts save/discard from `PAUSED`; Task 11 edits
> `DataPageView`, not `MainView`. Tests in this plan that pass nullable values to
> `Test.assertEqual` do not compile under `-l 3` — use `TestSupport.assertEq`.
>
> **Superseded further (2026-12-05).** Tasks 2, 8 and the recording parts of 11
> are replaced by `docs/superpowers/plans/2026-12-05-real-recording.md`. The
> permission list there adds `Fit`, which ActivityRecording requires. Tasks 7,
> 10 and the auto-lap/auto-pause parts of 11 move to later sub-projects.

## Global Constraints

- Target devices: `venusqm` (Venu Sq Music) and `venusq` only. Both 240 × 240 rectangular. API level 3.3.6; `minApiLevel` 3.3.0.
- Type check level **Strict** (`-l 3`) on every build, from the first commit.
- **Memory invariant:** raw accelerometer samples are consumed inside the sensor
  callback and never stored, buffered across callbacks, or written to FIT in any
  shipping build. No allocation in the sensor callback.
- All buffers fixed-size and allocated at initialisation. Nothing grows during
  recording.
- Peak memory must leave ≥ 15 KB headroom against the **`venusq`** limit of
  131,072 B. Less than that is a failing build. (`venusqm` allows 1,048,576 B —
  8× the slack — so it cannot surface a memory problem.)
- **Never lose a recording.** Save is the default path; discard is always
  confirmed; no error path silently drops data.
- Unavailable values display as `--`, never as `0`.
- Push power is an index, never watts. Never label it "Power" or "W".
- FIT developer field IDs are frozen at the values in spec §8.1.
- Permissions: `Positioning`, `FitContributor`, `Sensor`. Nothing else.
- No API above level 3.3.1. No System 6/7/8 features.
- Developer key (`*.pem`, `*.der`) never enters the repo.

---

## File Structure

| File | Responsibility |
|---|---|
| `manifest.xml` | App identity, permissions, min API level, device list |
| `monkey.jungle` | Default build; excludes `debug_capture` |
| `source/InlineSkateApp.mc` | `AppBase` lifecycle only; creates the controller and initial view |
| `source/session/SessionState.mc` | State/event enums and the pure transition function |
| `source/session/SessionController.mc` | Owns the `ActivityRecording.Session`; applies transitions |
| `source/fit/FitFields.mc` | Creates and writes every developer field |
| `source/sensor/SensorPipeline.mc` | Listener registration and the 25 Hz callback |
| `source/ui/LayoutGeometry.mc` | All pixel coordinates, computed from `dc` dimensions |
| `source/ui/Format.mc` | Value → display string, with unit conversion |
| `source/ui/MainView.mc` | Draws the data page |
| `source/ui/MainDelegate.mc` | Input mapping |
| `source/settings/Settings.mc` | Cached property reads and system unit lookup |
| `tests/*.mc` | `(:test)` unit tests, one file per pure module |

Pure modules (`SessionState`, `LayoutGeometry`, `Format`) have no Toybox
dependencies beyond `Lang` and `Math`, which is what makes them testable in the
simulator without a session or a sensor.

---

## Task 1: Toolchain to the wrist

No test cycle — this task's deliverable is a verified environment. It gates
everything after it, so it ships alone.

**Files:**
- Create: `manifest.xml`, `monkey.jungle`, `source/InlineSkateApp.mc`, `.gitignore`

**Interfaces:**
- Consumes: nothing
- Produces: a buildable, sideloadable project skeleton

- [ ] **Step 1: Install prerequisites**

Follow `docs/development-setup.md` §2–§3: JDK 17, VS Code, `garmin.monkey-c`,
`markw65.prettier-extension-monkeyc`, SDK Manager, SDK 9.2, and the
**Venu Sq Music** and **Venu Sq** device profiles only.

Verify:

```bash
monkeyc --version
```

- [ ] **Step 2: Generate and back up the developer key**

```bash
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER \
  -in developer_key.pem -out developer_key.der -nocrypt
```

Copy both files to two separate locations, at least one off-machine. Losing this
key means never being able to update the app in the store.

- [ ] **Step 3: Create `.gitignore` before anything else**

```
*.pem
*.der
bin/
*.prg
*.prg.debug.xml
*.iq
.venv/
.superpowers/
```

Also create the tests directory now, so the `tests` entry in the source path
resolves on the very first build:

```bash
mkdir -p tests && touch tests/.gitkeep
```

- [ ] **Step 4: Write `manifest.xml`**

```xml
<?xml version="1.0"?>
<iq:manifest xmlns:iq="http://www.garmin.com/xml/connectiq" version="3">
    <iq:application
        entry="InlineSkateApp"
        id="0000000000000000000000000000000000000000"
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

Replace the `id` with the UUID the VS Code project generator produces — do not
ship the placeholder above.

- [ ] **Step 5: Write `monkey.jungle`**

```
project.manifest = manifest.xml

base.sourcePath = source;tests

# Strip all raw sensor logging from every shipping build.
base.excludeAnnotations = debug_capture
```

`(:test)` functions are compiled in only when `--unit-test` is passed, so keeping
`tests` on the source path costs nothing in a release build.

- [ ] **Step 6: Write the skeleton app**

`source/InlineSkateApp.mc`:

```monkeyc
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Graphics;

class InlineSkateApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new BootView()] as [Views];
    }
}

class BootView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.drawText(
            dc.getWidth() / 2,
            dc.getHeight() / 2,
            Graphics.FONT_MEDIUM,
            "Inline Skate",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}
```

Add `resources/strings/strings.xml` with `<string id="AppName">Inline Skate</string>`
and a 36 × 36 `resources/drawables/launcher_icon.png` registered in
`resources/drawables/drawables.xml`.

- [ ] **Step 7: Build with strict type checking**

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

Expected: builds with no errors and no type warnings.

- [ ] **Step 8: Run in the simulator**

```bash
connectiq &
monkeydo bin/app.prg venusqm
```

Expected: "Inline Skate" centred on a 240 × 240 screen.

- [ ] **Step 9: Sideload to the watch**

Connect by USB. Copy `bin/app.prg` to `GARMIN/APPS/` and
`bin/app.prg.debug.xml` to `GARMIN/APPS/LOGS/`. Eject.

Expected: the app appears in the activity list and launches, showing the text.
**Do not proceed until this works on the physical wrist.**

- [ ] **Step 10: Record the verification answers**

Open the Venu Sq Music device profile in the SDK and record, in
`docs/2026-08-28-inline-skating-app-design.md` §3, the real API level and the
real app memory limit. Adjust `minApiLevel` in the manifest to match. Replace
the "Verify" confidence markers with the measured values.

- [ ] **Step 11: Commit**

```bash
git add .gitignore manifest.xml monkey.jungle source resources docs
git commit -m "feat: project skeleton building and running on Venu Sq Music"
```

---

## Task 2: Session spike — sport constant and Connect round-trip

The highest-risk unknown in the project. If Garmin Connect will not accept the
sport type, downstream design changes, so this is resolved while there is
nothing to throw away. The probe code is **throwaway** and is deleted in step 6.

**Files:**
- Modify: `source/InlineSkateApp.mc`

**Interfaces:**
- Consumes: Task 1's skeleton
- Produces: a recorded, synced activity confirming the sport constant; no code

- [ ] **Step 1: Add a throwaway recording probe**

Replace `BootView` in `source/InlineSkateApp.mc`:

```monkeyc
import Toybox.Activity;
import Toybox.ActivityRecording;

class BootView extends WatchUi.View {

    private var _session as ActivityRecording.Session?;
    private var _status as String = "ready";

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        _session = ActivityRecording.createSession({
            :name  => "Inline Skate",
            :sport => Activity.SPORT_INLINE_SKATING
        });

        if (_session == null) {
            _status = "create FAILED";
            return;
        }

        _session.start();
        _status = "recording";
        WatchUi.requestUpdate();
    }

    function stopAndSave() as Void {
        var s = _session;
        if (s != null && s.isRecording()) {
            s.stop();
            s.save();
            _status = "saved";
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.drawText(
            dc.getWidth() / 2, dc.getHeight() / 2,
            Graphics.FONT_MEDIUM, _status,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}
```

Wire a delegate so the top button calls `stopAndSave()`:

```monkeyc
class BootDelegate extends WatchUi.BehaviorDelegate {

    private var _view as BootView;

    function initialize(view as BootView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onSelect() as Boolean {
        _view.stopAndSave();
        return true;
    }
}
```

Return both from `getInitialView()`:

```monkeyc
function getInitialView() as [Views] or [Views, InputDelegates] {
    var view = new BootView();
    return [view, new BootDelegate(view)] as [Views, InputDelegates];
}
```

- [ ] **Step 2: Resolve the sport constant**

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

If the compiler rejects `Activity.SPORT_INLINE_SKATING`, the SDK expects the
older `ActivityRecording.SPORT_INLINE_SKATING`. Switch and rebuild. Record which
form compiled in spec §6.1.

If **neither** resolves, stop and report — the whole sport-type approach needs
rethinking and the rest of this plan is on hold.

- [ ] **Step 3: Verify in the simulator**

```bash
monkeydo bin/app.prg venusqm
```

Expected: the screen reads `recording`. Press the select button; it reads
`saved`. If it reads `create FAILED`, the session options dictionary is wrong.

- [ ] **Step 4: Record a real session on the wrist**

Sideload, launch, let it run for two minutes, press the top button to save.

- [ ] **Step 5: Verify the round-trip in Garmin Connect**

Sync the watch. Open the activity.

Expected: the activity type reads **Inline Skating**, not "Other", not
"Walking". This is the gate for the entire plan.

Record the result in spec §7 of `docs/development-setup.md`, ticking the
"Connect round-trip" checklist item.

- [ ] **Step 6: Delete the probe and commit the finding**

Revert `source/InlineSkateApp.mc` to the Task 1 skeleton. The probe was
throwaway; what survives is the recorded answer in the docs.

```bash
git add source/InlineSkateApp.mc docs
git commit -m "docs: verify inline skating sport type round-trips to Garmin Connect"
```

---

## Task 3: SessionState — the transition table

Pure computation, no Toybox platform dependencies, so it is fully unit-tested.
The state machine is where watch apps most often have bugs; getting it correct
while it is a pure function is far cheaper than debugging it on a wrist.

**Files:**
- Create: `source/session/SessionState.mc`
- Test: `tests/SessionStateTest.mc`

**Interfaces:**
- Consumes: nothing
- Produces:
  - `SessionState.STATE_IDLE|RECORDING|PAUSED|STOPPED_PENDING|SAVED|DISCARDED` as `Number`
  - `SessionState.EV_START|PAUSE|RESUME|LAP|STOP|SAVE|DISCARD` as `Number`
  - `SessionState.next(state as Number, event as Number) as Number?` — returns
    the new state, or `null` if the transition is not permitted
  - `SessionState.isActive(state as Number) as Boolean`

- [ ] **Step 1: Write the failing test**

`tests/SessionStateTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testStartFromIdle(logger as Test.Logger) as Boolean {
    Test.assertEqual(
        SessionState.next(SessionState.STATE_IDLE, SessionState.EV_START),
        SessionState.STATE_RECORDING
    );
    return true;
}

(:test)
function testPauseResumeCycle(logger as Test.Logger) as Boolean {
    var s = SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_PAUSE);
    Test.assertEqual(s, SessionState.STATE_PAUSED);
    s = SessionState.next(s, SessionState.EV_RESUME);
    Test.assertEqual(s, SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testLapKeepsRecording(logger as Test.Logger) as Boolean {
    Test.assertEqual(
        SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_LAP),
        SessionState.STATE_RECORDING
    );
    return true;
}

(:test)
function testStopFromRecordingAndPaused(logger as Test.Logger) as Boolean {
    Test.assertEqual(
        SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_STOP),
        SessionState.STATE_STOPPED_PENDING
    );
    Test.assertEqual(
        SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_STOP),
        SessionState.STATE_STOPPED_PENDING
    );
    return true;
}

(:test)
function testSaveAndDiscardFromPending(logger as Test.Logger) as Boolean {
    Test.assertEqual(
        SessionState.next(SessionState.STATE_STOPPED_PENDING, SessionState.EV_SAVE),
        SessionState.STATE_SAVED
    );
    Test.assertEqual(
        SessionState.next(SessionState.STATE_STOPPED_PENDING, SessionState.EV_DISCARD),
        SessionState.STATE_DISCARDED
    );
    return true;
}

(:test)
function testInvalidTransitionsReturnNull(logger as Test.Logger) as Boolean {
    Test.assertEqual(
        SessionState.next(SessionState.STATE_IDLE, SessionState.EV_PAUSE), null);
    Test.assertEqual(
        SessionState.next(SessionState.STATE_IDLE, SessionState.EV_SAVE), null);
    Test.assertEqual(
        SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_LAP), null);
    Test.assertEqual(
        SessionState.next(SessionState.STATE_SAVED, SessionState.EV_START), null);
    return true;
}

(:test)
function testPendingNeverAutoExits(logger as Test.Logger) as Boolean {
    // The only ways out of STOPPED_PENDING are an explicit save or discard.
    var events = [
        SessionState.EV_START, SessionState.EV_PAUSE,
        SessionState.EV_RESUME, SessionState.EV_LAP, SessionState.EV_STOP
    ];
    for (var i = 0; i < events.size(); i += 1) {
        Test.assertEqual(
            SessionState.next(SessionState.STATE_STOPPED_PENDING, events[i]), null);
    }
    return true;
}

(:test)
function testIsActive(logger as Test.Logger) as Boolean {
    Test.assert(SessionState.isActive(SessionState.STATE_RECORDING));
    Test.assert(SessionState.isActive(SessionState.STATE_PAUSED));
    Test.assert(!SessionState.isActive(SessionState.STATE_IDLE));
    Test.assert(!SessionState.isActive(SessionState.STATE_SAVED));
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
```

Expected: compilation FAILS with an undefined-symbol error for `SessionState`.

- [ ] **Step 3: Write the minimal implementation**

`source/session/SessionState.mc`:

```monkeyc
import Toybox.Lang;

module SessionState {

    const STATE_IDLE            = 0;
    const STATE_RECORDING       = 1;
    const STATE_PAUSED          = 2;
    const STATE_STOPPED_PENDING = 3;
    const STATE_SAVED           = 4;
    const STATE_DISCARDED       = 5;

    const EV_START   = 0;
    const EV_PAUSE   = 1;
    const EV_RESUME  = 2;
    const EV_LAP     = 3;
    const EV_STOP    = 4;
    const EV_SAVE    = 5;
    const EV_DISCARD = 6;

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
            if (event == EV_STOP)  { return STATE_STOPPED_PENDING; }
            return null;
        }
        if (state == STATE_PAUSED) {
            if (event == EV_RESUME) { return STATE_RECORDING; }
            if (event == EV_STOP)   { return STATE_STOPPED_PENDING; }
            return null;
        }
        if (state == STATE_STOPPED_PENDING) {
            if (event == EV_SAVE)    { return STATE_SAVED; }
            if (event == EV_DISCARD) { return STATE_DISCARDED; }
            return null;
        }
        return null;
    }

    function isActive(state as Number) as Boolean {
        return state == STATE_RECORDING || state == STATE_PAUSED;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
monkeydo bin/app-test.prg venusqm -t
```

Expected: all 8 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add source/session/SessionState.mc tests/SessionStateTest.mc
git commit -m "feat: session state machine with transition table and tests"
```

---

## Task 4: Format — display strings and unit conversion

Pure computation. Every `--` for missing data in the UI originates here, so the
"never show 0 for absent" rule is enforced in one tested place rather than
scattered through view code.

**Files:**
- Create: `source/ui/Format.mc`
- Test: `tests/FormatTest.mc`

**Interfaces:**
- Consumes: nothing
- Produces:
  - `Format.duration(ms as Number?) as String` — `"H:MM:SS"` or `"MM:SS"`
  - `Format.speed(mps as Float?, statute as Boolean) as String` — one decimal
  - `Format.distance(m as Float?, statute as Boolean) as String` — two decimals
  - `Format.integer(value as Number?) as String`
  - `Format.PLACEHOLDER as String` — `"--"`

- [ ] **Step 1: Write the failing test**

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
    return true;
}

(:test)
function testSpeedMetric(logger as Test.Logger) as Boolean {
    // 10 m/s = 36.0 km/h
    Test.assertEqual(Format.speed(10.0, false), "36.0");
    return true;
}

(:test)
function testSpeedStatute(logger as Test.Logger) as Boolean {
    // 10 m/s = 22.4 mph
    Test.assertEqual(Format.speed(10.0, true), "22.4");
    return true;
}

(:test)
function testDistanceMetric(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.distance(12840.0, false), "12.84");
    return true;
}

(:test)
function testDistanceStatute(logger as Test.Logger) as Boolean {
    // 12840 m = 7.98 miles
    Test.assertEqual(Format.distance(12840.0, true), "7.98");
    return true;
}

(:test)
function testZeroIsNotPlaceholder(logger as Test.Logger) as Boolean {
    // A real zero is a measurement and must render as a number.
    Test.assertEqual(Format.speed(0.0, false), "0.0");
    Test.assertEqual(Format.integer(0), "0");
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
```

Expected: compilation FAILS with an undefined-symbol error for `Format`.

- [ ] **Step 3: Write the minimal implementation**

`source/ui/Format.mc`:

```monkeyc
import Toybox.Lang;

module Format {

    const PLACEHOLDER = "--";

    const MPS_TO_KPH  = 3.6;
    const MPS_TO_MPH  = 2.23694;
    const M_TO_KM     = 0.001;
    const M_TO_MILE   = 0.000621371;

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
        return v.format("%.2f");
    }

    function integer(value as Number?) as String {
        if (value == null) { return PLACEHOLDER; }
        return value.format("%d");
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
monkeydo bin/app-test.prg venusqm -t
```

Expected: all 9 tests PASS. If `testSpeedStatute` returns `"22.4"` versus
`"22.3"`, check the conversion constant rather than loosening the assertion.

- [ ] **Step 5: Commit**

```bash
git add source/ui/Format.mc tests/FormatTest.mc
git commit -m "feat: display formatting with unit conversion and null handling"
```

---

## Task 5: LayoutGeometry — computed coordinates

Pure computation. Isolating pixel arithmetic here is what makes adding a device
a jungle entry instead of a view rewrite, per spec §5.4.

**Files:**
- Create: `source/ui/LayoutGeometry.mc`
- Test: `tests/LayoutGeometryTest.mc`

**Interfaces:**
- Consumes: nothing
- Produces: `class LayoutGeometry.Grid`
  - `initialize(width as Number, height as Number)`
  - `headerHeight as Number`, `cellWidth as Number`, `cellHeight as Number`
  - `cellCenterX(col as Number) as Number` — col 0 or 1
  - `cellCenterY(row as Number) as Number` — row 0 or 1
  - `labelOffsetY as Number` — label baseline offset above the cell centre
  - `headerCenterY as Number`

- [ ] **Step 1: Write the failing test**

`tests/LayoutGeometryTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testGridOn240Square(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Grid(240, 240);
    Test.assertEqual(g.headerHeight, 52);   // 240 * 0.22 truncated
    Test.assertEqual(g.cellWidth, 120);     // 240 / 2
    Test.assertEqual(g.cellHeight, 94);     // (240 - 52) / 2
    return true;
}

(:test)
function testCellCentresAreInsideTheScreen(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Grid(240, 240);
    for (var row = 0; row < 2; row += 1) {
        for (var col = 0; col < 2; col += 1) {
            var x = g.cellCenterX(col);
            var y = g.cellCenterY(row);
            Test.assert(x > 0 && x < 240);
            Test.assert(y > g.headerHeight && y < 240);
        }
    }
    return true;
}

(:test)
function testColumnsAreSymmetric(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Grid(240, 240);
    Test.assertEqual(g.cellCenterX(0), 60);
    Test.assertEqual(g.cellCenterX(1), 180);
    return true;
}

(:test)
function testRowsDoNotOverlapTheHeader(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Grid(240, 240);
    Test.assert(g.cellCenterY(0) - g.cellHeight / 2 >= g.headerHeight);
    return true;
}

(:test)
function testScalesToADifferentScreen(logger as Test.Logger) as Boolean {
    // Proves nothing is hardcoded to 240 — this is the multi-device guarantee.
    var g = new LayoutGeometry.Grid(280, 280);
    Test.assertEqual(g.cellWidth, 140);
    Test.assertEqual(g.headerHeight, 61);
    Test.assertEqual(g.cellCenterX(1), 210);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
```

Expected: compilation FAILS with an undefined-symbol error for `LayoutGeometry`.

- [ ] **Step 3: Write the minimal implementation**

`source/ui/LayoutGeometry.mc`:

```monkeyc
import Toybox.Lang;

module LayoutGeometry {

    const HEADER_FRACTION = 0.22;

    class Grid {

        public var screenWidth   as Number;
        public var screenHeight  as Number;
        public var headerHeight  as Number;
        public var cellWidth     as Number;
        public var cellHeight    as Number;
        public var headerCenterY as Number;
        public var labelOffsetY  as Number;

        function initialize(width as Number, height as Number) {
            screenWidth   = width;
            screenHeight  = height;
            headerHeight  = (height * HEADER_FRACTION).toNumber();
            cellWidth     = width / 2;
            cellHeight    = (height - headerHeight) / 2;
            headerCenterY = headerHeight / 2;
            labelOffsetY  = cellHeight / 3;
        }

        function cellCenterX(col as Number) as Number {
            return col * cellWidth + cellWidth / 2;
        }

        function cellCenterY(row as Number) as Number {
            return headerHeight + row * cellHeight + cellHeight / 2;
        }
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
monkeydo bin/app-test.prg venusqm -t
```

Expected: all 5 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add source/ui/LayoutGeometry.mc tests/LayoutGeometryTest.mc
git commit -m "feat: screen-derived layout geometry with multi-resolution tests"
```

---

## Task 6: Settings — properties and system units

**Files:**
- Create: `source/settings/Settings.mc`
- Create: `resources/settings/settings.xml`, `resources/settings/properties.xml`
- Modify: `resources/strings/strings.xml`
- Test: `tests/SettingsTest.mc`

**Interfaces:**
- Consumes: nothing
- Produces:
  - `Settings.isStatute() as Boolean` — from `System.getDeviceSettings()`
  - `Settings.autoLapMeters() as Number` — `0` means off
  - `Settings.autoPauseEnabled() as Boolean`
  - `Settings.reload() as Void` — re-reads cached properties
  - `Settings.autoLapMetersFor(index as Number) as Number` — pure index → metres

- [ ] **Step 1: Write the failing test**

Only the pure index mapping is unit-testable; the property reads need a running
app. `tests/SettingsTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testAutoLapIndexMapping(logger as Test.Logger) as Boolean {
    Test.assertEqual(Settings.autoLapMetersFor(0), 0);       // off
    Test.assertEqual(Settings.autoLapMetersFor(1), 1000);    // 1 km
    Test.assertEqual(Settings.autoLapMetersFor(2), 5000);    // 5 km
    Test.assertEqual(Settings.autoLapMetersFor(3), 1609);    // 1 mi
    Test.assertEqual(Settings.autoLapMetersFor(4), 8047);    // 5 mi
    return true;
}

(:test)
function testUnknownAutoLapIndexIsOff(logger as Test.Logger) as Boolean {
    // An out-of-range stored property must not crash or lap unexpectedly.
    Test.assertEqual(Settings.autoLapMetersFor(99), 0);
    Test.assertEqual(Settings.autoLapMetersFor(-1), 0);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
```

Expected: compilation FAILS with an undefined-symbol error for `Settings`.

- [ ] **Step 3: Write the minimal implementation**

`source/settings/Settings.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.System;
import Toybox.Application;

module Settings {

    const AUTOLAP_OFF   = 0;
    const AUTOLAP_1KM   = 1000;
    const AUTOLAP_5KM   = 5000;
    const AUTOLAP_1MI   = 1609;
    const AUTOLAP_5MI   = 8047;

    var _autoLapMeters as Number  = AUTOLAP_OFF;
    var _autoPause     as Boolean = true;

    function autoLapMetersFor(index as Number) as Number {
        if (index == 1) { return AUTOLAP_1KM; }
        if (index == 2) { return AUTOLAP_5KM; }
        if (index == 3) { return AUTOLAP_1MI; }
        if (index == 4) { return AUTOLAP_5MI; }
        return AUTOLAP_OFF;
    }

    function reload() as Void {
        var lap = Application.Properties.getValue("autoLap");
        _autoLapMeters = (lap instanceof Number)
            ? autoLapMetersFor(lap)
            : AUTOLAP_OFF;

        var pause = Application.Properties.getValue("autoPause");
        _autoPause = (pause instanceof Boolean) ? pause : true;
    }

    function autoLapMeters() as Number   { return _autoLapMeters; }
    function autoPauseEnabled() as Boolean { return _autoPause; }

    // Units follow the watch's own preference; the app never stores its own.
    function isStatute() as Boolean {
        return System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
monkeydo bin/app-test.prg venusqm -t
```

Expected: both tests PASS.

- [ ] **Step 5: Add the settings resources**

`resources/settings/properties.xml`:

```xml
<properties>
    <property id="autoLap" type="number">0</property>
    <property id="autoPause" type="boolean">true</property>
</properties>
```

`resources/settings/settings.xml`:

```xml
<settings>
    <setting propertyKey="@Properties.autoLap" title="@Strings.SettingAutoLap">
        <settingConfig type="list">
            <listEntry value="0">@Strings.AutoLapOff</listEntry>
            <listEntry value="1">@Strings.AutoLap1Km</listEntry>
            <listEntry value="2">@Strings.AutoLap5Km</listEntry>
            <listEntry value="3">@Strings.AutoLap1Mi</listEntry>
            <listEntry value="4">@Strings.AutoLap5Mi</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.autoPause" title="@Strings.SettingAutoPause">
        <settingConfig type="boolean"/>
    </setting>
</settings>
```

Add to `resources/strings/strings.xml`:

```xml
<string id="SettingAutoLap">Auto Lap</string>
<string id="SettingAutoPause">Auto Pause</string>
<string id="AutoLapOff">Off</string>
<string id="AutoLap1Km">1 km</string>
<string id="AutoLap5Km">5 km</string>
<string id="AutoLap1Mi">1 mi</string>
<string id="AutoLap5Mi">5 mi</string>
<string id="LabelSpeed">SPEED</string>
<string id="LabelDistance">DIST</string>
<string id="LabelHeartRate">HR</string>
<string id="LabelAvgSpeed">AVG</string>
<string id="ConfirmDiscard">Discard activity?</string>
```

- [ ] **Step 6: Verify settings appear in the simulator**

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
monkeydo bin/app.prg venusqm
```

In the simulator menu choose **File → Edit Persistent Storage → Application
Settings**. Expected: both settings render with their labels and options.

- [ ] **Step 7: Commit**

```bash
git add source/settings/Settings.mc resources tests/SettingsTest.mc
git commit -m "feat: app settings with system-derived units"
```

---

## Task 7: FitFields — developer field registration and writes

**Files:**
- Create: `source/fit/FitFields.mc`

**Interfaces:**
- Consumes: nothing (constructed by Task 8 with a live session)
- Produces: `class FitFields`
  - `initialize(session as ActivityRecording.Session)` — creates every field
  - `setRecordMetrics(cadence as Number?, glide as Number?, power as Number?, symmetry as Number?) as Void`
  - `setLapAverage(cadence as Number?) as Void`
  - `setSessionSummary(avgCadence as Number?, maxCadence as Number?, avgGlide as Number?) as Void`

- [ ] **Step 1: Write the implementation**

There is no unit test for this task: `createField` requires a live session, and
a mock would only assert that the mock was called. Verification is the FIT
round-trip in step 3, which tests the thing that actually matters.

`source/fit/FitFields.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.ActivityRecording;
import Toybox.FitContributor;

// Field IDs are frozen. Reassigning one silently reinterprets every
// previously recorded activity. See design spec section 8.1.
class FitFields {

    private var _pushCadence   as FitContributor.Field?;
    private var _glideRatio    as FitContributor.Field?;
    private var _pushPower     as FitContributor.Field?;
    private var _symmetry      as FitContributor.Field?;
    private var _lapAvgCadence as FitContributor.Field?;
    private var _avgCadence    as FitContributor.Field?;
    private var _maxCadence    as FitContributor.Field?;
    private var _avgGlide      as FitContributor.Field?;

    function initialize(session as ActivityRecording.Session) {
        _pushCadence = session.createField(
            "push_cadence", 0, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "ppm" });

        _glideRatio = session.createField(
            "glide_ratio", 1, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "%" });

        // An index, not watts. Never label this "power" in any UI.
        _pushPower = session.createField(
            "push_power", 2, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "idx" });

        _symmetry = session.createField(
            "symmetry", 3, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "%" });

        _avgCadence = session.createField(
            "avg_push_cadence", 4, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "ppm" });

        _maxCadence = session.createField(
            "max_push_cadence", 5, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "ppm" });

        _avgGlide = session.createField(
            "avg_glide_ratio", 6, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "%" });

        _lapAvgCadence = session.createField(
            "lap_avg_push_cadence", 7, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "ppm" });
    }

    // Called at most once per record, i.e. once per second.
    function setRecordMetrics(
        cadence as Number?, glide as Number?,
        power as Number?, symmetry as Number?) as Void {

        _write(_pushCadence, cadence);
        _write(_glideRatio, glide);
        _write(_pushPower, power);
        _write(_symmetry, symmetry);
    }

    function setLapAverage(cadence as Number?) as Void {
        _write(_lapAvgCadence, cadence);
    }

    function setSessionSummary(
        avgCadence as Number?, maxCadence as Number?,
        avgGlide as Number?) as Void {

        _write(_avgCadence, avgCadence);
        _write(_maxCadence, maxCadence);
        _write(_avgGlide, avgGlide);
    }

    private function _write(field as FitContributor.Field?, value as Number?) as Void {
        if (field != null && value != null) {
            field.setData(value);
        }
    }
}
```

`_write` skipping nulls is deliberate: an absent metric leaves the field unset in
that record rather than writing a misleading zero, matching the `--` rule.

- [ ] **Step 2: Build and verify it compiles under strict typing**

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

Expected: builds with no errors and no type warnings.

- [ ] **Step 3: Defer round-trip verification**

Field data cannot be verified until Task 8 creates a session and Task 10 feeds
values. Task 10 step 8 performs the FIT round-trip check.

- [ ] **Step 4: Commit**

```bash
git add source/fit/FitFields.mc
git commit -m "feat: FIT developer field registration with frozen field IDs"
```

---

## Task 8: SessionController — recording lifecycle

**Files:**
- Create: `source/session/SessionController.mc`

`source/InlineSkateApp.mc` is intentionally untouched here — see step 2.

**Interfaces:**
- Consumes: `SessionState`, `FitFields`, `Settings`
- Produces: `class SessionController`
  - `initialize()`
  - `getState() as Number`
  - `handle(event as Number) as Boolean` — applies an event, returns whether it
    was permitted
  - `getFitFields() as FitFields?`
  - `onAppStop() as Void` — saves any in-flight session
  - `getLastError() as String?`

- [ ] **Step 1: Write the implementation**

`source/session/SessionController.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Activity;
import Toybox.ActivityRecording;

class SessionController {

    private var _state   as Number = SessionState.STATE_IDLE;
    private var _session as ActivityRecording.Session?;
    private var _fit     as FitFields?;
    private var _error   as String?;

    function initialize() {
    }

    function getState() as Number { return _state; }
    function getFitFields() as FitFields? { return _fit; }
    function getLastError() as String? { return _error; }

    // Applies an event. Returns false when the transition is not permitted,
    // leaving state untouched.
    function handle(event as Number) as Boolean {
        var target = SessionState.next(_state, event);
        if (target == null) {
            return false;
        }

        if (event == SessionState.EV_START)   { if (!_doStart())  { return false; } }
        if (event == SessionState.EV_PAUSE)   { _doPause(); }
        if (event == SessionState.EV_RESUME)  { _doResume(); }
        if (event == SessionState.EV_LAP)     { _doLap(); }
        if (event == SessionState.EV_STOP)    { _doStop(); }
        if (event == SessionState.EV_SAVE)    { _doSave(); }
        if (event == SessionState.EV_DISCARD) { _doDiscard(); }

        _state = target as Number;
        return true;
    }

    private function _doStart() as Boolean {
        var s = ActivityRecording.createSession({
            :name  => "Inline Skate",
            :sport => Activity.SPORT_INLINE_SKATING
        });

        if (s == null) {
            // Stay in IDLE rather than pretending to record.
            _error = "session_create_failed";
            return false;
        }

        _session = s;
        _fit = new FitFields(s);
        s.start();
        _error = null;
        return true;
    }

    private function _doPause() as Void {
        var s = _session;
        if (s != null && s.isRecording()) { s.stop(); }
    }

    private function _doResume() as Void {
        var s = _session;
        if (s != null) { s.start(); }
    }

    private function _doLap() as Void {
        var s = _session;
        if (s != null) { s.addLap(); }
    }

    private function _doStop() as Void {
        var s = _session;
        if (s != null && s.isRecording()) { s.stop(); }
    }

    private function _doSave() as Void {
        var s = _session;
        if (s != null) {
            s.save();
            _session = null;
            _fit = null;
        }
    }

    private function _doDiscard() as Void {
        var s = _session;
        if (s != null) {
            s.discard();
            _session = null;
            _fit = null;
        }
    }

    // Never lose a recording: an app teardown while data exists saves it.
    function onAppStop() as Void {
        var s = _session;
        if (s != null) {
            if (s.isRecording()) { s.stop(); }
            s.save();
            _session = null;
            _fit = null;
        }
    }
}
```

Note the asymmetry in `handle`: only `EV_START` can veto its own transition,
because session creation is the only step that can fail in a way that must leave
the state machine where it was.

- [ ] **Step 2: Build**

`source/InlineSkateApp.mc` is deliberately left alone in this task. Wiring the
controller into the app requires `MainView` and `MainDelegate`, which arrive in
Task 9, and a task that knowingly commits a tree that does not compile defeats
its own review gate.

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

Expected: builds with no errors and no type warnings. `SessionController` is
unreferenced at this point, which is fine — it is not dead code, it is code
whose consumer is one task away.

- [ ] **Step 3: Commit**

```bash
git add source/session/SessionController.mc
git commit -m "feat: session controller wiring the state machine to ActivityRecording"
```

---

## Task 9: MainView and MainDelegate — data page and input

**Files:**
- Create: `source/ui/MainView.mc`, `source/ui/MainDelegate.mc`
- Modify: `source/InlineSkateApp.mc`

**Interfaces:**
- Consumes: `SessionController`, `LayoutGeometry.Grid`, `Format`, `Settings`
- Produces:
  - `class MainView` — `initialize(controller as SessionController)`
  - `class MainDelegate` — `initialize(controller as SessionController, view as MainView)`

- [ ] **Step 1: Write MainView**

`source/ui/MainView.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.Activity;

class MainView extends WatchUi.View {

    private var _controller as SessionController;
    private var _grid       as LayoutGeometry.Grid?;

    function initialize(controller as SessionController) {
        View.initialize();
        _controller = controller;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _grid = new LayoutGeometry.Grid(dc.getWidth(), dc.getHeight());
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _grid;
        if (g == null) { return; }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var info    = Activity.getActivityInfo();
        var statute = Settings.isStatute();

        _drawHeader(dc, g, info);

        _drawCell(dc, g, 0, 0, Rez.Strings.LabelSpeed,
            Format.speed(info != null ? info.currentSpeed : null, statute));

        _drawCell(dc, g, 0, 1, Rez.Strings.LabelDistance,
            Format.distance(info != null ? info.elapsedDistance : null, statute));

        _drawCell(dc, g, 1, 0, Rez.Strings.LabelHeartRate,
            Format.integer(info != null ? info.currentHeartRate : null));

        _drawCell(dc, g, 1, 1, Rez.Strings.LabelAvgSpeed,
            Format.speed(info != null ? info.averageSpeed : null, statute));

        _drawGridLines(dc, g);
    }

    private function _drawHeader(
        dc as Graphics.Dc, g as LayoutGeometry.Grid,
        info as Activity.Info?) as Void {

        var recording = _controller.getState() == SessionState.STATE_RECORDING;
        dc.setColor(recording ? Graphics.COLOR_GREEN : Graphics.COLOR_DK_GRAY,
                    Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(14, g.headerCenterY, 6);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            g.screenWidth / 2 + 10, g.headerCenterY,
            Graphics.FONT_NUMBER_MEDIUM,
            Format.duration(info != null ? info.timerTime : null),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function _drawCell(
        dc as Graphics.Dc, g as LayoutGeometry.Grid,
        row as Number, col as Number,
        labelRez as ResourceId, value as String) as Void {

        var cx = g.cellCenterX(col);
        var cy = g.cellCenterY(row);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy - g.labelOffsetY, Graphics.FONT_XTINY,
            WatchUi.loadResource(labelRez) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + 6, Graphics.FONT_NUMBER_MEDIUM, value,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function _drawGridLines(dc as Graphics.Dc, g as LayoutGeometry.Grid) as Void {
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, g.headerHeight, g.screenWidth, g.headerHeight);
        dc.drawLine(0, g.headerHeight + g.cellHeight,
                    g.screenWidth, g.headerHeight + g.cellHeight);
        dc.drawLine(g.cellWidth, g.headerHeight, g.cellWidth, g.screenHeight);
    }
}
```

- [ ] **Step 2: Write MainDelegate**

Stop is mapped to `onMenu()`, which is the long-press of the bottom button on
this device — cleaner than timing key events by hand. Discard goes through the
built-in `WatchUi.Confirmation`, which is cheap in memory and already localised.

`source/ui/MainDelegate.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.System;

class MainDelegate extends WatchUi.BehaviorDelegate {

    private var _controller as SessionController;
    private var _view       as MainView;

    function initialize(controller as SessionController, view as MainView) {
        BehaviorDelegate.initialize();
        _controller = controller;
        _view = view;
    }

    // Top button: start / pause / resume.
    function onSelect() as Boolean {
        var state = _controller.getState();

        if (state == SessionState.STATE_IDLE) {
            _controller.handle(SessionState.EV_START);
        } else if (state == SessionState.STATE_RECORDING) {
            _controller.handle(SessionState.EV_PAUSE);
        } else if (state == SessionState.STATE_PAUSED) {
            _controller.handle(SessionState.EV_RESUME);
        }

        WatchUi.requestUpdate();
        return true;
    }

    // Bottom button, short press: lap.
    function onBack() as Boolean {
        if (_controller.getState() == SessionState.STATE_RECORDING) {
            _controller.handle(SessionState.EV_LAP);
            WatchUi.requestUpdate();
            return true;
        }
        // Nothing recording: let the framework exit the app.
        return false;
    }

    // Bottom button, long press: stop, then demand an explicit decision.
    function onMenu() as Boolean {
        if (!SessionState.isActive(_controller.getState())) {
            return true;
        }

        _controller.handle(SessionState.EV_STOP);

        var prompt = WatchUi.loadResource(Rez.Strings.ConfirmDiscard) as String;
        WatchUi.pushView(
            new WatchUi.Confirmation(prompt),
            new DiscardConfirmationDelegate(_controller),
            WatchUi.SLIDE_IMMEDIATE
        );
        return true;
    }
}

// Save is the default: only an explicit yes discards.
class DiscardConfirmationDelegate extends WatchUi.ConfirmationDelegate {

    private var _controller as SessionController;

    function initialize(controller as SessionController) {
        ConfirmationDelegate.initialize();
        _controller = controller;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            _controller.handle(SessionState.EV_DISCARD);
        } else {
            _controller.handle(SessionState.EV_SAVE);
        }
        System.exit();
        return true;
    }
}
```

`onResponse` saving on **any** answer other than an explicit yes is the
`never lose a recording` rule made concrete: a dismissed dialog, a timeout, or a
mis-press all save.

- [ ] **Step 3: Wire the controller into the app**

Now that both classes exist, replace `source/InlineSkateApp.mc`:

```monkeyc
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class InlineSkateApp extends Application.AppBase {

    private var _controller as SessionController?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        Settings.reload();
    }

    function onStop(state as Dictionary?) as Void {
        var c = _controller;
        if (c != null) { c.onAppStop(); }
    }

    function onSettingsChanged() as Void {
        Settings.reload();
        WatchUi.requestUpdate();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var c = new SessionController();
        _controller = c;
        var view = new MainView(c);
        return [view, new MainDelegate(c, view)] as [Views, InputDelegates];
    }

    function getController() as SessionController? { return _controller; }
}
```

Exactly one `SessionController` is constructed, in `getInitialView`. Building a
second one in `onStart` would leave the app holding a controller that is not the
one owning the live recording session.

- [ ] **Step 4: Build**

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

Expected: builds with no errors and no type warnings.

- [ ] **Step 5: Exercise every transition in the simulator**

```bash
monkeydo bin/app.prg venusqm
```

Walk the full table from spec §6.2 and confirm each:

| Action | Expected |
|---|---|
| Launch | Grey dot, timer `0:00`, all cells `--` |
| Select | Dot turns green, timer runs |
| Select again | Dot greys, timer freezes |
| Select again | Dot greens, timer resumes |
| Back while recording | Lap taken, no visible state change |
| Long-press back | Confirmation appears |
| Answer No | Activity saved, app exits |
| Relaunch, long-press back, answer Yes | Activity discarded, app exits |

Enable simulator activity data playback (**Simulation → Activity Data → Playback**)
so speed, distance, and heart rate show real values rather than `--`.

- [ ] **Step 6: Verify on the wrist**

Sideload and repeat step 4's table on the physical watch. Button feel and
long-press timing cannot be validated in the simulator.

- [ ] **Step 7: Commit**

```bash
git add source/ui/MainView.mc source/ui/MainDelegate.mc source/InlineSkateApp.mc
git commit -m "feat: data page and input mapping with confirmed discard"
```

---

## Task 10: SensorPipeline — 25 Hz listener and the memory measurement

The deliverable that de-risks the whole project. The pipeline computes nothing
in v1; its purpose is to make peak memory with real accelerometer batches
flowing a **measured v1 number** rather than a phase-2 surprise (spec §2).

**Files:**
- Create: `source/sensor/SensorPipeline.mc`
- Modify: `source/session/SessionController.mc`
- Test: `tests/SensorPipelineTest.mc`

**Interfaces:**
- Consumes: nothing
- Produces: `class SensorPipeline`
  - `initialize()`
  - `enable() as Boolean` — returns false if registration failed
  - `disable() as Void`
  - `isAvailable() as Boolean`
  - `getBatchCount() as Number` — batches processed, for the memory probe
  - `getPushCadence() as Number?` — always `null` in v1
  - `getGlideRatio() as Number?` — always `null` in v1
  - `getPushPower() as Number?` — always `null` in v1
  - `getSymmetry() as Number?` — always `null` in v1
  - `computeStub(x as Array<Number>, y as Array<Number>, z as Array<Number>) as Number`

- [ ] **Step 1: Write the failing test**

The callback needs hardware, but the per-batch computation is a pure function
and is tested directly. `tests/SensorPipelineTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testStubConsumesABatchWithoutRetaining(logger as Test.Logger) as Boolean {
    var p = new SensorPipeline();
    var x = new [25] as Array<Number>;
    var y = new [25] as Array<Number>;
    var z = new [25] as Array<Number>;
    for (var i = 0; i < 25; i += 1) {
        x[i] = i;
        y[i] = 0;
        z[i] = 1000;
    }

    var result = p.computeStub(x, y, z);
    Test.assert(result > 0);
    return true;
}

(:test)
function testStubIsStableAcrossRepeatedBatches(logger as Test.Logger) as Boolean {
    // Proves nothing accumulates between calls.
    var p = new SensorPipeline();
    var x = new [25] as Array<Number>;
    var y = new [25] as Array<Number>;
    var z = new [25] as Array<Number>;
    for (var i = 0; i < 25; i += 1) { x[i] = 10; y[i] = 20; z[i] = 30; }

    var first = p.computeStub(x, y, z);
    for (var n = 0; n < 100; n += 1) {
        Test.assertEqual(p.computeStub(x, y, z), first);
    }
    return true;
}

(:test)
function testMetricsAreNullInV1(logger as Test.Logger) as Boolean {
    // Absent metrics must be null so the UI renders "--", never 0.
    var p = new SensorPipeline();
    Test.assertEqual(p.getPushCadence(), null);
    Test.assertEqual(p.getGlideRatio(), null);
    Test.assertEqual(p.getPushPower(), null);
    Test.assertEqual(p.getSymmetry(), null);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
```

Expected: compilation FAILS with an undefined-symbol error for `SensorPipeline`.

- [ ] **Step 3: Write the minimal implementation**

`source/sensor/SensorPipeline.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.Math;

// MEMORY INVARIANT: sample arrays are read inside the callback and never
// stored, buffered across callbacks, or written to FIT. No allocation
// happens in the callback path. See design spec section 4.
class SensorPipeline {

    const SAMPLE_RATE = 25;
    const PERIOD_SEC  = 1;

    private var _available  as Boolean = false;
    private var _batchCount as Number  = 0;
    private var _lastMean   as Number  = 0;

    function initialize() {
    }

    function isAvailable() as Boolean { return _available; }
    function getBatchCount() as Number { return _batchCount; }

    // v1 computes no metrics. Null, not zero, so the UI shows "--".
    function getPushCadence() as Number? { return null; }
    function getGlideRatio() as Number?  { return null; }
    function getPushPower() as Number?   { return null; }
    function getSymmetry() as Number?    { return null; }

    function enable() as Boolean {
        try {
            Sensor.registerSensorDataListener(method(:onSensorData), {
                :period => PERIOD_SEC,
                :accelerometer => {
                    :enabled    => true,
                    :sampleRate => SAMPLE_RATE
                }
            });
            _available = true;
        } catch (e) {
            // A missing sensor must not end the recording.
            _available = false;
        }
        return _available;
    }

    function disable() as Void {
        if (_available) {
            Sensor.unregisterSensorDataListener();
            _available = false;
        }
    }

    function onSensorData(sensorData as Sensor.SensorData) as Void {
        var accel = sensorData.accelerometerData;
        if (accel == null) { return; }

        var x = accel.x;
        var y = accel.y;
        var z = accel.z;
        if (x == null || y == null || z == null) { return; }

        // Consume in place. The arrays go out of scope at return.
        _lastMean = computeStub(x, y, z);
        _batchCount += 1;
    }

    // Pure: mean accelerometer magnitude over one batch. Stands in for the
    // phase 2 detector so that v1 measures the real per-batch cost.
    function computeStub(
        x as Array<Number>, y as Array<Number>,
        z as Array<Number>) as Number {

        var n = x.size();
        if (n == 0) { return 0; }

        var total = 0;
        for (var i = 0; i < n; i += 1) {
            var xi = x[i];
            var yi = y[i];
            var zi = z[i];
            total += Math.sqrt(xi * xi + yi * yi + zi * zi).toNumber();
        }
        return total / n;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
monkeydo bin/app-test.prg venusqm -t
```

Expected: all 3 tests PASS, plus every test from Tasks 3–6.

- [ ] **Step 5: Wire the pipeline into the controller lifecycle**

In `source/session/SessionController.mc`, add the field and accessor:

```monkeyc
    private var _pipeline as SensorPipeline = new SensorPipeline();

    function getPipeline() as SensorPipeline { return _pipeline; }
```

In `_doStart()`, after `s.start();`:

```monkeyc
        _pipeline.enable();
```

In `_doStop()`, after the `isRecording` check:

```monkeyc
        _pipeline.disable();
```

Add to `onAppStop()`, before the save:

```monkeyc
        _pipeline.disable();
```

The pipeline stays enabled through pause, per spec §6.2.

- [ ] **Step 6: Confirm the sample rate on real hardware**

Add a temporary line to `enable()`, before `registerSensorDataListener`:

```monkeyc
            System.println("max sample rate: " + Sensor.getMaxSampleRate());
```

Build, sideload, start a recording, and read the value from the simulator
console or `GARMIN/APPS/LOGS/CIQ_LOG.YAML`.

Expected: 25 or higher. If lower, record the real figure in spec §3 and change
`SAMPLE_RATE` to match — the phase 2 detector constants depend on it. If
`getMaxSampleRate` does not resolve at this API level, delete the line and note
in spec §3 that the rate was confirmed only by the listener registering
successfully at 25 Hz.

Remove the temporary line before committing.

- [ ] **Step 7: Measure peak memory — the gate for this task**

```bash
monkeydo bin/app.prg venusqm
```

In the simulator: enable activity data playback, start a recording, let it run
five simulated minutes, then open **File → View Memory**.

**Profile against `venusq`, not `venusqm`.** The Music edition has a 1024 KB
watchApp limit; the non-Music has 128 KB. Only the smaller one can fail, so a
measurement taken on `venusqm` proves nothing:

```bash
monkeyc -f monkey.jungle -o bin/app-sq.prg -y developer_key.der -d venusq -l 3
monkeydo bin/app-sq.prg venusq
```

Record in spec §4, replacing the target table with measured values:

| Reading | Where |
|---|---|
| Peak total memory | View Memory, peak column, `venusq` |
| Device limit | 131,072 B (`venusq` profile) |
| Headroom | limit − peak |

**Gate: headroom ≥ 15 KB on `venusq`.** If it is below, stop and report before continuing —
the design needs revisiting while the app is still small enough to revisit
cheaply. That is precisely why this task sits here rather than in phase 2.

- [ ] **Step 8: Verify the FIT round-trip on the wrist**

Sideload. Record a 10-minute session outdoors with GPS. Save, sync, and open the
activity in Garmin Connect.

Expected: sport is Inline Skating; distance, speed, and heart rate are populated;
the four developer fields exist but are empty, because v1 writes no metrics. An
empty field is correct here — a field full of zeros would mean `_write` is not
skipping nulls.

- [ ] **Step 9: Commit**

```bash
git add source/sensor/SensorPipeline.mc source/session/SessionController.mc \
        tests/SensorPipelineTest.mc docs
git commit -m "feat: 25 Hz sensor pipeline with stub computation and measured memory"
```

---

## Task 11: Auto-lap, auto-pause, and error handling

Spec §10 defines auto-lap and auto-pause as real settings, and Task 6 only read
them. This task makes them behave, and turns every row of spec §11 into
observable behaviour. Both halves touch the same two files and the same
one-second tick, so they share a task.

**Files:**
- Create: `source/session/AutoTrigger.mc`
- Modify: `source/session/SessionController.mc`, `source/ui/MainView.mc`
- Modify: `resources/strings/strings.xml`
- Test: `tests/AutoTriggerTest.mc`

**Interfaces:**
- Consumes: `Settings.autoLapMeters()`, `Settings.autoPauseEnabled()`,
  `SessionController.getLastError()`
- Produces:
  - `AutoTrigger.shouldLap(distance as Float?, lastLapDistance as Float, lapMeters as Number) as Boolean`
  - `AutoTrigger.shouldPause(speed as Float?, enabled as Boolean) as Boolean`
  - `AutoTrigger.shouldResume(speed as Float?, enabled as Boolean, wasAutoPaused as Boolean) as Boolean`
  - `SessionController.onTick() as Void`

- [ ] **Step 1: Write the failing test**

The decisions are pure functions so they can be tested exhaustively without a
session. `tests/AutoTriggerTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function testNoLapWhenAutoLapIsOff(logger as Test.Logger) as Boolean {
    Test.assert(!AutoTrigger.shouldLap(9999.0, 0.0, 0));
    return true;
}

(:test)
function testLapAtThreshold(logger as Test.Logger) as Boolean {
    Test.assert(!AutoTrigger.shouldLap(999.0, 0.0, 1000));
    Test.assert(AutoTrigger.shouldLap(1000.0, 0.0, 1000));
    Test.assert(AutoTrigger.shouldLap(2500.0, 1500.0, 1000));
    return true;
}

(:test)
function testNoLapOnNullDistance(logger as Test.Logger) as Boolean {
    Test.assert(!AutoTrigger.shouldLap(null, 0.0, 1000));
    return true;
}

(:test)
function testAutoPauseBelowThreshold(logger as Test.Logger) as Boolean {
    Test.assert(AutoTrigger.shouldPause(0.0, true));
    Test.assert(AutoTrigger.shouldPause(0.3, true));
    Test.assert(!AutoTrigger.shouldPause(2.0, true));
    return true;
}

(:test)
function testAutoPauseDisabledNeverPauses(logger as Test.Logger) as Boolean {
    Test.assert(!AutoTrigger.shouldPause(0.0, false));
    return true;
}

(:test)
function testNullSpeedNeverPauses(logger as Test.Logger) as Boolean {
    // Speed unavailable is not the same as stopped.
    Test.assert(!AutoTrigger.shouldPause(null, true));
    return true;
}

(:test)
function testResumeOnlyAfterAutoPause(logger as Test.Logger) as Boolean {
    // A pause the user asked for must never be undone by moving.
    Test.assert(AutoTrigger.shouldResume(3.0, true, true));
    Test.assert(!AutoTrigger.shouldResume(3.0, true, false));
    Test.assert(!AutoTrigger.shouldResume(0.1, true, true));
    return true;
}

(:test)
function testResumeHysteresisAvoidsFlapping(logger as Test.Logger) as Boolean {
    // Resume threshold sits above the pause threshold, so hovering at
    // walking pace cannot oscillate the session.
    Test.assert(!AutoTrigger.shouldResume(0.6, true, true));
    Test.assert(AutoTrigger.shouldResume(1.6, true, true));
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
```

Expected: compilation FAILS with an undefined-symbol error for `AutoTrigger`.

- [ ] **Step 3: Write the minimal implementation**

`source/session/AutoTrigger.mc`:

```monkeyc
import Toybox.Lang;

module AutoTrigger {

    const PAUSE_SPEED_MPS  = 0.5;
    // Above the pause threshold, so drifting at walking pace cannot flap
    // the session between recording and paused.
    const RESUME_SPEED_MPS = 1.5;

    function shouldLap(
        distance as Float?, lastLapDistance as Float,
        lapMeters as Number) as Boolean {

        if (lapMeters <= 0 || distance == null) { return false; }
        return (distance - lastLapDistance) >= lapMeters;
    }

    function shouldPause(speed as Float?, enabled as Boolean) as Boolean {
        // A missing speed reading is not evidence of standing still.
        if (!enabled || speed == null) { return false; }
        return speed < PAUSE_SPEED_MPS;
    }

    function shouldResume(
        speed as Float?, enabled as Boolean,
        wasAutoPaused as Boolean) as Boolean {

        if (!enabled || !wasAutoPaused || speed == null) { return false; }
        return speed >= RESUME_SPEED_MPS;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f monkey.jungle -o bin/app-test.prg -y developer_key.der \
        -d venusqm -l 3 --unit-test
monkeydo bin/app-test.prg venusqm -t
```

Expected: all 8 tests PASS, plus every test from Tasks 3–6 and 10.

- [ ] **Step 5: Wire the tick into the controller**

In `source/session/SessionController.mc`, add fields:

```monkeyc
    private var _lastLapDistance as Float   = 0.0;
    private var _autoPaused      as Boolean = false;
```

Add the tick method:

```monkeyc
    // Driven once per second by the view's timer.
    function onTick() as Void {
        var info = Activity.getActivityInfo();
        if (info == null) { return; }

        var speed    = info.currentSpeed;
        var distance = info.elapsedDistance;
        var autoPauseOn = Settings.autoPauseEnabled();

        if (_state == SessionState.STATE_RECORDING) {
            if (AutoTrigger.shouldLap(distance, _lastLapDistance,
                                      Settings.autoLapMeters())) {
                _lastLapDistance = (distance != null) ? distance : 0.0;
                handle(SessionState.EV_LAP);
            }
            if (AutoTrigger.shouldPause(speed, autoPauseOn)) {
                if (handle(SessionState.EV_PAUSE)) { _autoPaused = true; }
            }
        } else if (_state == SessionState.STATE_PAUSED) {
            if (AutoTrigger.shouldResume(speed, autoPauseOn, _autoPaused)) {
                if (handle(SessionState.EV_RESUME)) { _autoPaused = false; }
            }
        }
    }

    function isAutoPaused() as Boolean { return _autoPaused; }
```

In `_doStart()`, reset the lap baseline after `s.start();`:

```monkeyc
        _lastLapDistance = 0.0;
        _autoPaused = false;
```

A user-initiated pause must clear `_autoPaused` so auto-resume cannot undo it.
In `MainDelegate.onSelect()`, replace the `STATE_RECORDING` branch:

```monkeyc
        } else if (state == SessionState.STATE_RECORDING) {
            _controller.handle(SessionState.EV_PAUSE);
            _controller.clearAutoPause();
        } else if (state == SessionState.STATE_PAUSED) {
```

and add to `SessionController`:

```monkeyc
    function clearAutoPause() as Void { _autoPaused = false; }
```

- [ ] **Step 6: Drive the tick from the view**

In `source/ui/MainView.mc`, add `import Toybox.Timer;` and:

```monkeyc
    private var _timer as Timer.Timer?;

    function onShow() as Void {
        var t = new Timer.Timer();
        t.start(method(:onTick), 1000, true);
        _timer = t;
    }

    function onHide() as Void {
        var t = _timer;
        if (t != null) { t.stop(); _timer = null; }
    }

    function onTick() as Void {
        _controller.onTick();
        WatchUi.requestUpdate();
    }
```

- [ ] **Step 7: Add the status strings**

In `resources/strings/strings.xml`:

```xml
<string id="ErrSessionCreate">Cannot record</string>
<string id="StatusGpsSearching">GPS</string>
<string id="StatusLowBattery">BATT</string>
<string id="StatusAutoPaused">AUTO</string>
```

- [ ] **Step 8: Surface session creation failure**

In `MainView.onUpdate`, immediately after `dc.clear()`:

```monkeyc
        if (_controller.getLastError() != null) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                dc.getWidth() / 2, dc.getHeight() / 2,
                Graphics.FONT_MEDIUM,
                WatchUi.loadResource(Rez.Strings.ErrSessionCreate) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
            return;
        }
```

The app stays in `IDLE` and says so, rather than showing a running timer for a
session that does not exist.

- [ ] **Step 9: Add GPS, battery, and auto-pause indicators**

Add to `MainView`, and add `import Toybox.Position;` and `import Toybox.System;`:

```monkeyc
    private function _drawIndicators(
        dc as Graphics.Dc, g as LayoutGeometry.Grid,
        info as Activity.Info?) as Void {

        var quality = (info != null) ? info.currentLocationAccuracy : null;
        var searching = (quality == null) || (quality < Position.QUALITY_USABLE);

        if (searching) {
            dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                g.screenWidth - 6, g.headerCenterY, Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.StatusGpsSearching) as String,
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }

        if (_controller.isAutoPaused()) {
            dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                6, g.screenHeight - 8, Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.StatusAutoPaused) as String,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }

        if (System.getSystemStats().battery < 15.0) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                g.screenWidth - 6, g.screenHeight - 8, Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.StatusLowBattery) as String,
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }
```

Call it at the end of `onUpdate`. A lost GPS fix mid-session shows the indicator
and never stops the recording.

- [ ] **Step 10: Build and verify the indicators**

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
monkeydo bin/app.prg venusqm
```

In the simulator: set **Simulation → GPS → Poor** and confirm the GPS indicator
appears; set the battery below 15% under **Simulation → Battery** and confirm the
battery indicator appears.

- [ ] **Step 11: Verify auto-lap and auto-pause with playback**

Enable activity data playback with a track long enough to cross an auto-lap
threshold. Set auto-lap to 1 km in application settings.

Expected: a lap is recorded at each kilometre. Pausing playback drops speed
below 0.5 m/s and the `AUTO` indicator appears within a few seconds; resuming
playback clears it. Pausing manually with the top button and then resuming
playback must **not** auto-resume — that is the `wasAutoPaused` guard.

- [ ] **Step 12: Run the long-session test**

Sideload. Start a recording and leave the watch running for **two hours** with
the pipeline active. Set auto-pause off for this run so the session does not
pause while stationary.

Expected: no low-memory exit, no crash, the timer still advancing, and the
session saving normally. This is the direct check against the failure mode in
spec §4. If the app exits, read `GARMIN/APPS/LOGS/CIQ_LOG.YAML` against the
matching `.prg.debug.xml` and stop to report.

- [ ] **Step 13: Record the two unhandleable error rows**

Spec §11 lists two conditions Connect IQ gives no hook for at this API level:

- **Low memory warning** — there is no callback. The mitigation is the memory
  invariant itself plus the Task 10 headroom gate, not runtime detection.
- **Storage full on save** — `Session.save()` returns no status. The app cannot
  detect or report the failure.

Amend spec §11 to say so plainly rather than leaving rows that imply behaviour
no task delivers.

- [ ] **Step 14: Commit**

```bash
git add source/session/AutoTrigger.mc source/session/SessionController.mc \
        source/ui/MainView.mc source/ui/MainDelegate.mc \
        resources/strings/strings.xml tests/AutoTriggerTest.mc docs
git commit -m "feat: auto-lap, auto-pause with hysteresis, and error states"
```

---

## Task 12: Field test and v1 sign-off

The simulator cannot show GPS drift through turns, screen readability in direct
sun, or whether the buttons work while moving. Spec §12 requires this before any
feature is layered on top.

**Files:**
- Modify: `docs/2026-08-28-inline-skating-app-design.md`

**Interfaces:**
- Consumes: the complete v1 app
- Produces: a signed-off v1 and a findings list for phase 2

- [ ] **Step 1: Run the on-wrist release checklist**

From spec §12, tick each item:

- [ ] Full session: start → lap → pause → resume → lap → stop → save
- [ ] Discard path including the confirmation
- [ ] Backlight timeout during recording
- [ ] Incoming notification during recording
- [ ] Session exceeding two hours without memory error
- [ ] Sync to Garmin Connect: sport type and every developer field verified

- [ ] **Step 2: Verify the second device target builds**

```bash
monkeyc -f monkey.jungle -o bin/app-venusq.prg -y developer_key.der \
        -d venusq -l 3
monkeydo bin/app-venusq.prg venusq
```

Expected: builds clean and renders correctly in the Venu Sq simulator. This is
the only check that the multi-device structure from spec §13 actually holds; the
layout tests prove the arithmetic scales, but only a real build proves the
jungle and manifest do.

- [ ] **Step 3: Skate two or three real sessions**

Record at least 30 minutes each. During each, deliberately check:

- Screen readability in direct sun at speed
- Whether the top and bottom buttons are pressable while moving
- Whether long-press-for-stop can be triggered accidentally
- GPS distance against a known route length
- GPS drift through tight turns

- [ ] **Step 4: Record the findings**

Add a "v1 field test findings" section to the design spec with what the sessions
revealed. Anything affecting layout, button mapping, or GPS handling is fixed
now, before phase 2 — that is the entire point of milestone M6.

- [ ] **Step 5: Fix what the field test found**

Each fix follows the same cycle used above: failing test where the logic is pure,
implementation, verification, commit.

- [ ] **Step 6: Tag v1**

```bash
git tag -a v1.0.0 -m "v1: inline skating recorder with sensor pipeline"
git add docs
git commit -m "docs: v1 field test findings and sign-off"
```

---

## What this plan deliberately does not cover

Phase 2 — push detection and the four metrics — is not planned here. Its tasks
cannot be written yet: the detector's threshold, the refractory constant, and the
×1-or-×2 arm-swing calibration all come out of the ground-truth dataset that
milestone M7 collects, and inventing values before the data exists would be
guessing dressed as a plan.

Phase 2 gets its own spec-to-plan cycle once M7 data collection is complete. Its
entry conditions:

1. Task 10's memory measurement passed with ≥ 15 KB headroom.
2. Task 12 is signed off.
3. A labelled dataset exists per spec §8.2 — three segments at distinct cadences,
   with hand-counted left and right push tallies.
