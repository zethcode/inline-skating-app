# Real Recording Implementation Plan (sub-project 1 of 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The release build records a real inline-skating session — start, pause, resume, lap, save, discard — saved with the Inline Skating sport type, with live watch data in all non-technique fields, and never loses a session.

**Architecture:** The views work left two contracts, `Controller` and `Source`. This plan adds their real implementations behind `(:live)`: `SessionController` drives a `Recorder` (the real one wraps `ActivityRecording`), and `LiveSource` reads the platform into `Readings` that the pure `LiveMapping` maps and clamps into the `Snapshot`. Every decision lives in the tested classes; the two platform wrappers are thin and release-only.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0, strict typing (`-l 3`), `ActivityRecording`, `Activity.Info`, `Position`, `Sensor`, `UserProfile`, `(:test)` unit tests run with `monkeydo -t`.

**Spec:** `docs/superpowers/specs/2026-12-05-real-recording-design.md` (written in auto mode — §9 lists the decisions taken on the owner's behalf). It builds on `docs/2026-08-28-inline-skating-app-design.md` §6 and §11 and the two 2026-12-04 specs.

**Pre-verified:** every code block was compiled at `-l 3` for `venusq` and `venusqm` under both jungles, stage by stage; test counts were confirmed; the release build ran 25 s in the simulator with the live source and recorder wired in and no exception (2026-12-05).

## Global Constraints

- Target devices: `venusqm` and `venusq`. API 3.3.6; `minApiLevel` 3.3.0.
- Strict typing (`-l 3`) on every build.
- Permissions: `Positioning`, `Fit`, `FitContributor`, `Sensor`, `UserProfile`. `Fit` is new and required by `ActivityRecording`.
- Sport: `Activity.SPORT_INLINE_SKATING` (API 3.2.0+); session name from `Rez.Strings.AppName` ("Inline Skate").
- **Never lose a recording.** A failed save keeps the session paused and says so; leaving the app mid-session saves; a failed start never pretends to record.
- Unavailable values show `--`, never `0`; a real `0` shows `0`.
- Technique fields (push cadence, max push cadence, glide, push index, balance) stay `--` — they belong to sub-project 3.
- `GarminRecorder` and `LiveSource` are `(:live)`; the fakes stay `(:fake_data)`. The prototype build must not change behaviour.
- Every helper in `tests/` lives in a `(:test)`-annotated module.

## Review Focus

1. **A recorder call that fails** (no session created, storage full on save) must leave the state where it was and say why, never pretend. Pinned by `testFailedCreateStaysIdleAndSaysSo`, `testFailedSaveKeepsTheSessionPaused`, `testFailedPauseKeepsRecording` (Task 1).
2. **The app closed by the system mid-session** must save, via the state table (pause, then save). Pinned by `testSaveOnExitFromRecordingPausesThenSaves` and `testSaveOnExitWithNoSessionDoesNothing` (Task 1), `testSaveOnExitGoesThroughTheController` (Task 3).
3. **Sensor glitches** (a GPS speed spike, absurd HR or calories, negative values) must display the clamped maximum or zero, never clip or go negative. Pinned by `testGlitchesClampToWhatFits` and `testNegativeReadingsClampToZero` (Task 2).
4. **Missing readings** (no fix yet, HR not available, profile zones unreadable) must show `--` while everything else still works. Pinned by `testMissingReadingsShowDashesNotZeros`, `testZoneNeedsZones` (Task 2).
5. **A lap pressed between ticks** must start the lap at the press, not up to a second earlier. Pinned by `testLapStartsFromAFreshFill` (Task 3).

## Conventions used in every task

The simulator must be running for unit tests (`ciq-sim &`; check with `pgrep -x simulator`). Never use `pkill -f` (the pattern can match your own shell); use `pgrep -x simulator | xargs -r kill`. **After any manual app launch, restart the simulator before running tests**, or `monkeydo` may hang.

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Success is `PASSED (passed=N, failed=0, errors=0)`; `monkeydo -t` exits 1 even on success. Equality uses `TestSupport.assertEq`. The suite starts this plan at 108. **"Replace `path` entirely"** means overwrite the existing file with the block shown.

---

## File Structure

| File | Change | Task |
|---|---|---|
| `source/session/Recorder.mc` | New: the six recording calls, base reports success | 1 |
| `source/session/SessionController.mc` | New: state table + recorder + errors | 1 |
| `source/session/Controller.mc` | `saveOnExit()` on the base class | 1 |
| `resources/strings/strings.xml` | Start and save error messages | 1 |
| `source/ui/Readings.mc`, `source/ui/LiveMapping.mc` | New: raw readings and the pure, clamped mapping | 2 |
| `source/ui/Source.mc` | `enable()` / `disable()` no-ops | 3 |
| `source/AppModel.mc` | `saveOnExit()`; fresh fill at a lap | 3 |
| `source/ui/PausedView.mc`, `source/ui/Delegates.mc` | Save failure shown on the Paused footer | 3 |
| `source/session/GarminRecorder.mc`, `source/ui/LiveSource.mc` | New, `(:live)`: the platform wrappers | 4 |
| `source/InlineSkateApp.mc`, `manifest.xml` | Live factories, enable/disable, save on stop; `Fit` permission | 4 |
| `tools/check-release-isolation.sh` | Also proves live symbols stay out of the prototype | 4 |
| `docs/prototype-walkthrough.md`, `README.md`, v1 plan | Recording checks and status | 5 |

---

## Task 1: SessionController and the Recorder seam

The SDK cannot create a real session in a unit test, so `SessionController` talks to a `Recorder`. Tests use one that logs calls and fails on demand; Task 4 adds the real one.

**Files:**
- Create: `source/session/Recorder.mc`, `source/session/SessionController.mc`
- Modify: `source/session/Controller.mc`, `resources/strings/strings.xml` (each replaced entirely)
- Test: `tests/SessionControllerTest.mc`

**Interfaces:**
- Consumes: `SessionState` (existing), `Controller` (existing)
- Produces:
  - `class Recorder` — `create()`, `start()`, `stop()`, `addLap()`, `save()`, `discard()`, each `as Boolean`
  - `class SessionController extends Controller` — `initialize(recorder as Recorder)`; `handle`, `getState`, `getLastError` as the contract
  - `Controller.saveOnExit() as Boolean` (base class, so every controller has it)
  - `Rez.Strings.ErrStartFailed`, `Rez.Strings.ErrSaveFailed`

- [ ] **Step 1: Write the failing tests**

`tests/SessionControllerTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

// SessionController against a recorder whose calls are logged and whose
// failures are chosen per test. The SDK cannot create a real session in a
// unit test, which is why the Recorder seam exists (real-recording spec §3).
(:test)
module RecorderFixtures {

    class TestRecorder extends Recorder {
        var calls as Array<String> = [] as Array<String>;
        var failing as String = "";        // the one call that returns false

        function initialize() {
            Recorder.initialize();
        }

        function create() as Boolean { return _call("create"); }
        function start() as Boolean { return _call("start"); }
        function stop() as Boolean { return _call("stop"); }
        function addLap() as Boolean { return _call("addLap"); }
        function save() as Boolean { return _call("save"); }
        function discard() as Boolean { return _call("discard"); }

        private function _call(name as String) as Boolean {
            calls.add(name);
            return !name.equals(failing);
        }

        function log() as String {
            var text = "";
            for (var i = 0; i < calls.size(); i += 1) {
                text += (i == 0 ? "" : ",") + calls[i];
            }
            return text;
        }
    }

    function recording(recorder as TestRecorder) as SessionController {
        var c = new SessionController(recorder);
        c.handle(SessionState.EV_START);
        recorder.calls = [] as Array<String>;
        return c;
    }
}

(:test)
function testStartCreatesAndStartsASession(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = new SessionController(r);
    Test.assert(c.handle(SessionState.EV_START));
    TestSupport.assertEq(r.log(), "create,start");
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    TestSupport.assertEq(c.getLastError(), null);
    return true;
}

(:test)
function testEachEventCallsItsRecorderMethod(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    Test.assert(c.handle(SessionState.EV_LAP));
    Test.assert(c.handle(SessionState.EV_PAUSE));
    Test.assert(c.handle(SessionState.EV_RESUME));
    Test.assert(c.handle(SessionState.EV_PAUSE));
    Test.assert(c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(r.log(), "addLap,stop,start,stop,save");
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    return true;
}

(:test)
function testDiscardCallsDiscard(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    c.handle(SessionState.EV_PAUSE);
    Test.assert(c.handle(SessionState.EV_DISCARD));
    TestSupport.assertEq(r.log(), "stop,discard");
    TestSupport.assertEq(c.getState(), SessionState.STATE_DISCARDED);
    return true;
}

(:test)
function testRefusedEventTouchesNothing(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    Test.assert(!c.handle(SessionState.EV_SAVE));        // must pause first
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(r.log(), "");
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testFailedCreateStaysIdleAndSaysSo(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    r.failing = "create";
    var c = new SessionController(r);
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(r.log(), "create");             // never starts a session it couldn't make
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.getLastError() != null);
    return true;
}

(:test)
function testFailedStartStaysIdle(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    r.failing = "start";
    var c = new SessionController(r);
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.getLastError() != null);
    return true;
}

(:test)
function testFailedSaveKeepsTheSessionPaused(logger as Test.Logger) as Boolean {
    // Spec §11: storage full on save keeps the session and says so.
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    c.handle(SessionState.EV_PAUSE);
    r.failing = "save";
    Test.assert(!c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_PAUSED);
    var error = c.getLastError();
    Test.assert(error != null);
    r.failing = "";
    Test.assert(c.handle(SessionState.EV_SAVE));          // retry works
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    TestSupport.assertEq(c.getLastError(), null);         // success clears it
    return true;
}

(:test)
function testFailedPauseKeepsRecording(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    r.failing = "stop";
    Test.assert(!c.handle(SessionState.EV_PAUSE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testSaveOnExitFromRecordingPausesThenSaves(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    Test.assert(c.saveOnExit());
    TestSupport.assertEq(r.log(), "stop,save");
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    return true;
}

(:test)
function testSaveOnExitFromPausedSaves(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    c.handle(SessionState.EV_PAUSE);
    r.calls = [] as Array<String>;
    Test.assert(c.saveOnExit());
    TestSupport.assertEq(r.log(), "save");
    return true;
}

(:test)
function testSaveOnExitWithNoSessionDoesNothing(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var idle = new SessionController(r);
    Test.assert(idle.saveOnExit());
    TestSupport.assertEq(r.log(), "");
    var saved = RecorderFixtures.recording(r);
    saved.handle(SessionState.EV_PAUSE);
    saved.handle(SessionState.EV_SAVE);
    r.calls = [] as Array<String>;
    Test.assert(saved.saveOnExit());
    TestSupport.assertEq(r.log(), "");
    return true;
}

(:test)
function testFakeControllerAlsoSavesOnExit(logger as Test.Logger) as Boolean {
    // saveOnExit lives on the base class, so every controller has it.
    var c = new FakeController();
    c.handle(SessionState.EV_START);
    Test.assert(c.saveOnExit());
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `Recorder`, `SessionController`, `saveOnExit`.

- [ ] **Step 3: Write the implementation**

`source/session/Recorder.mc`:

```monkeyc
import Toybox.Lang;

// The six recording calls SessionController makes, each returning whether it
// worked. GarminRecorder wraps ActivityRecording; tests use their own.
// This base records nothing and reports success.
class Recorder {

    function initialize() {
    }

    // Creates the session. False if the platform refused.
    function create() as Boolean { return true; }

    function start() as Boolean { return true; }
    function stop() as Boolean { return true; }
    function addLap() as Boolean { return true; }
    function save() as Boolean { return true; }
    function discard() as Boolean { return true; }
}
```

`source/session/SessionController.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.WatchUi;

// Real recording (real-recording spec §4.1): applies the state table and
// makes the matching Recorder call. A failed call leaves the state unchanged
// and explains itself through getLastError(); success clears the error.
class SessionController extends Controller {

    private var _recorder  as Recorder;
    private var _state     as Number = SessionState.STATE_IDLE;
    private var _lastError as String? = null;

    function initialize(recorder as Recorder) {
        Controller.initialize();
        _recorder = recorder;
    }

    function handle(event as Number) as Boolean {
        var next = SessionState.next(_state, event);
        if (next == null) {
            return false;               // refused by the table: no recorder call
        }
        if (!_apply(event)) {
            return false;
        }
        _state = next as Number;
        _lastError = null;
        return true;
    }

    function getState() as Number {
        return _state;
    }

    function getLastError() as String? {
        return _lastError;
    }

    private function _apply(event as Number) as Boolean {
        if (event == SessionState.EV_START) {
            if (!_recorder.create() || !_recorder.start()) {
                _lastError = WatchUi.loadResource(Rez.Strings.ErrStartFailed) as String;
                return false;
            }
            return true;
        }
        if (event == SessionState.EV_PAUSE)   { return _recorder.stop(); }
        if (event == SessionState.EV_RESUME)  { return _recorder.start(); }
        if (event == SessionState.EV_LAP)     { return _recorder.addLap(); }
        if (event == SessionState.EV_DISCARD) { return _recorder.discard(); }
        if (event == SessionState.EV_SAVE) {
            if (!_recorder.save()) {
                _lastError = WatchUi.loadResource(Rez.Strings.ErrSaveFailed) as String;
                return false;
            }
            return true;
        }
        return false;
    }
}
```

Replace `source/session/Controller.mc` entirely:

```monkeyc
import Toybox.Lang;
import Toybox.WatchUi;

// The contract every controller implements (addendum §5.2). SessionController
// records for real; FakeController drives the prototype.
//
// This base class refuses to start and says why, rather than pretending to
// record (spec §11). No shipping build uses it directly any more.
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

    // Called when the app is closed by the system. Uses the state table rather
    // than bypassing it: a recording session is paused first, then saved
    // (real-recording spec §4.2). Does nothing when there is no session.
    function saveOnExit() as Boolean {
        if (getState() == SessionState.STATE_RECORDING && !handle(SessionState.EV_PAUSE)) {
            return false;
        }
        if (getState() == SessionState.STATE_PAUSED) {
            return handle(SessionState.EV_SAVE);
        }
        return true;
    }

    // A human-readable reason the last action failed, or null.
    function getLastError() as String? {
        return WatchUi.loadResource(Rez.Strings.ErrNoRecorder) as String;
    }
}
```

Replace `resources/strings/strings.xml` entirely (adds `ErrStartFailed`, `ErrSaveFailed`):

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
    <string id="ErrStartFailed">Couldn't start recording</string>
    <string id="ErrSaveFailed">Save failed - try again</string>
</strings>
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 120 tests`, `PASSED (passed=120, failed=0, errors=0)`.

- [ ] **Step 5: Commit**

```bash
git add source/session/Recorder.mc source/session/SessionController.mc \
        source/session/Controller.mc resources/strings/strings.xml tests/SessionControllerTest.mc
git commit -m "feat: session controller over a recorder seam, with save on exit"
```

---

## Task 2: Readings and LiveMapping

Pure: one tick's raw readings in, a filled `Snapshot` out, with every clamp from spec §5.2. Every clamp ceiling is a value the existing `FitTest` proves fits every slot.

**Files:**
- Create: `source/ui/Readings.mc`, `source/ui/LiveMapping.mc`
- Test: `tests/LiveMappingTest.mc`

**Interfaces:**
- Consumes: `Snapshot`, `HrZones.zoneFor`, `Fields`, `Format` (existing)
- Produces:
  - `class Readings` — nullable `timerTime`, `elapsedDistance`, `currentSpeed`, `averageSpeed`, `maxSpeed`, `currentHeartRate`, `averageHeartRate`, `maxHeartRate`, `sensorHeartRate`, `calories`, `gpsAccuracy`, `battery` (Float), `clockHour`, `clockMin`, `hrZones` (`Array<Number>?`)
  - `LiveMapping.apply(r as Readings, s as Snapshot) as Void`; constants `MAX_ELAPSED_MS`, `MAX_DISTANCE_M`, `MAX_SPEED_MPS`, `MAX_HR`, `MAX_KCAL`

- [ ] **Step 1: Write the failing tests**

`tests/LiveMappingTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Position;
import Toybox.Test;

(:test)
module LiveFixtures {
    // A plausible mid-skate set of readings.
    function typical() as Readings {
        var r = new Readings();
        r.timerTime = 2537000;
        r.elapsedDistance = 12840.0;
        r.currentSpeed = 6.75;
        r.averageSpeed = 6.03;
        r.maxSpeed = 9.2;
        r.currentHeartRate = 148;
        r.averageHeartRate = 141;
        r.maxHeartRate = 172;
        r.sensorHeartRate = 150;
        r.calories = 512;
        r.gpsAccuracy = Position.QUALITY_GOOD;
        r.battery = 77.6;
        r.clockHour = 14;
        r.clockMin = 5;
        r.hrZones = [100, 120, 140, 160, 175, 195] as Array<Number>;
        return r;
    }

    function applied(r as Readings) as Snapshot {
        var s = new Snapshot();
        s.state = SessionState.STATE_RECORDING;
        LiveMapping.apply(r, s);
        return s;
    }
}

(:test)
function testTypicalReadingsMapToTheirFields(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(LiveFixtures.typical());
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "24.3");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "12.84");
    TestSupport.assertEq(Fields.value(Fields.AVG_SPEED, s, false, true), "21.7");
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "33.1");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "148");
    TestSupport.assertEq(Fields.value(Fields.AVG_HR, s, false, true), "141");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "172");
    TestSupport.assertEq(Fields.value(Fields.HR_ZONE, s, false, true), "3");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "512");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, true), "14:05");
    TestSupport.assertEq(Format.duration(s.elapsedMs), "42:17");
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_GOOD);
    TestSupport.assertEq(s.batteryPct, 78);                      // rounded
    return true;
}

(:test)
function testTechniqueFieldsStayEmptyUntilPhaseTwo(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(LiveFixtures.typical());
    var technique = [
        Fields.PUSH_CADENCE, Fields.MAX_PUSH_CADENCE, Fields.GLIDE,
        Fields.PUSH_INDEX, Fields.BALANCE
    ] as Array<Number>;
    for (var i = 0; i < technique.size(); i += 1) {
        TestSupport.assertEq(Fields.value(technique[i], s, false, true), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testMissingReadingsShowDashesNotZeros(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(new Readings());
    for (var id = 0; id < Fields.COUNT; id += 1) {
        if (id == Fields.LAP_TIME || id == Fields.LAP_DISTANCE || id == Fields.LAP_AVG_SPEED) {
            continue;                                             // lap values come from AppModel
        }
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    TestSupport.assertEq(s.elapsedMs, null);
    TestSupport.assertEq(s.gpsQuality, null);
    TestSupport.assertEq(s.batteryPct, null);
    return true;
}

(:test)
function testRealZerosStayZero(logger as Test.Logger) as Boolean {
    var r = new Readings();
    r.timerTime = 0;
    r.currentSpeed = 0.0;
    r.elapsedDistance = 0.0;
    r.calories = 0;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "0.0");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "0.00");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "0");
    TestSupport.assertEq(Format.duration(s.elapsedMs), "0:00");
    return true;
}

(:test)
function testHeartRateFallsBackToTheSensorBeforeRecording(logger as Test.Logger) as Boolean {
    // Before a session starts Activity.Info has no current HR; the sensor does.
    var r = new Readings();
    r.sensorHeartRate = 92;
    r.hrZones = [100, 120, 140, 160, 175, 195] as Array<Number>;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.heartRate, 92);
    TestSupport.assertEq(s.hrZone, 0);
    return true;
}

(:test)
function testZoneNeedsZones(logger as Test.Logger) as Boolean {
    var r = LiveFixtures.typical();
    r.hrZones = null;                                             // profile unreadable
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.hrZone, null);
    TestSupport.assertEq(s.heartRate, 148);                       // the rest unaffected
    return true;
}

(:test)
function testGlitchesClampToWhatFits(logger as Test.Logger) as Boolean {
    // Every ceiling is a value FitTest proves fits every slot.
    var r = LiveFixtures.typical();
    r.currentSpeed = 412.0;                                       // GPS spike
    r.maxSpeed = 412.0;
    r.averageSpeed = 60.0;
    r.elapsedDistance = 1500000.0;
    r.currentHeartRate = 300;
    r.maxHeartRate = 300;
    r.calories = 25000;
    r.timerTime = 400000000;
    r.battery = 100.4;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.AVG_SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "999.9");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "255");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "255");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "9999");
    TestSupport.assertEq(Format.duration(s.elapsedMs), "99:59:59");
    TestSupport.assertEq(s.batteryPct, 100);
    return true;
}

(:test)
function testNegativeReadingsClampToZero(logger as Test.Logger) as Boolean {
    var r = new Readings();
    r.currentSpeed = -1.0;
    r.elapsedDistance = -5.0;
    r.timerTime = -1000;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.speed, 0.0);
    TestSupport.assertEq(s.distance, 0.0);
    TestSupport.assertEq(s.elapsedMs, 0);
    return true;
}

(:test)
function testClockNeedsBothParts(logger as Test.Logger) as Boolean {
    var r = new Readings();
    r.clockHour = 9;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.timeOfDayMin, null);
    r.clockMin = 7;
    s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.timeOfDayMin, 9 * 60 + 7);
    return true;
}

(:test)
function testApplyClearsStaleValues(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(LiveFixtures.typical());
    LiveMapping.apply(new Readings(), s);
    TestSupport.assertEq(s.speed, null);
    TestSupport.assertEq(s.heartRate, null);
    TestSupport.assertEq(s.state, SessionState.STATE_RECORDING);  // state is not a reading
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `Readings`, `LiveMapping`.

- [ ] **Step 3: Write the implementation**

`source/ui/Readings.mc`:

```monkeyc
import Toybox.Lang;

// One tick's raw platform values, before any mapping. LiveSource fills it
// from Activity.Info, the sensor, GPS, the battery and the clock; tests build
// it by hand. Every field may be null.
class Readings {
    var timerTime        as Number? = null;   // ms, honours pauses
    var elapsedDistance  as Float?  = null;   // m
    var currentSpeed     as Float?  = null;   // m/s
    var averageSpeed     as Float?  = null;
    var maxSpeed         as Float?  = null;
    var currentHeartRate as Number? = null;   // from Activity.Info
    var averageHeartRate as Number? = null;
    var maxHeartRate     as Number? = null;
    var sensorHeartRate  as Number? = null;   // from Sensor.Info, before recording
    var calories         as Number? = null;   // kcal
    var gpsAccuracy      as Number? = null;   // Position.QUALITY_*
    var battery          as Float?  = null;   // percent
    var clockHour        as Number? = null;
    var clockMin         as Number? = null;
    var hrZones          as Array<Number>? = null;

    function initialize() {
    }
}
```

`source/ui/LiveMapping.mc`:

```monkeyc
import Toybox.Lang;

// Readings -> Snapshot, with clamps (real-recording spec §5.2). Every ceiling
// is a value FitTest proves fits every slot, so a sensor glitch shows the
// maximum instead of clipping. A null reading stays null ("--"); a real zero
// stays zero.
module LiveMapping {

    const MAX_ELAPSED_MS = 359999000;   // 99:59:59
    const MAX_DISTANCE_M = 999900.0;    // 999.9 km
    const MAX_SPEED_MPS  = 55.5;        // 199.8 km/h
    const MAX_HR         = 255;
    const MAX_KCAL       = 9999;

    function apply(r as Readings, s as Snapshot) as Void {
        s.clearMeasurements();

        s.elapsedMs = clampNumber(r.timerTime, 0, MAX_ELAPSED_MS);
        s.distance  = clampFloat(r.elapsedDistance, MAX_DISTANCE_M);
        s.speed     = clampFloat(r.currentSpeed, MAX_SPEED_MPS);
        s.avgSpeed  = clampFloat(r.averageSpeed, MAX_SPEED_MPS);
        s.maxSpeed  = clampFloat(r.maxSpeed, MAX_SPEED_MPS);

        var hr = r.currentHeartRate;
        if (hr == null) {
            hr = r.sensorHeartRate;
        }
        s.heartRate    = clampNumber(hr, 0, MAX_HR);
        s.avgHeartRate = clampNumber(r.averageHeartRate, 0, MAX_HR);
        s.maxHeartRate = clampNumber(r.maxHeartRate, 0, MAX_HR);
        s.hrZone       = HrZones.zoneFor(s.heartRate, r.hrZones);
        s.calories     = clampNumber(r.calories, 0, MAX_KCAL);

        s.gpsQuality = r.gpsAccuracy;
        var battery = r.battery;
        if (battery != null) {
            s.batteryPct = clampNumber((battery + 0.5).toNumber(), 0, 100);
        }
        var hour = r.clockHour;
        var minute = r.clockMin;
        if (hour != null && minute != null) {
            s.timeOfDayMin = hour * 60 + minute;
        }
        // Push cadence, glide, push index, balance and their maxima stay null
        // until the sensor pipeline exists (sub-project 3).
    }

    function clampNumber(value as Number?, low as Number, high as Number) as Number? {
        if (value == null) { return null; }
        if (value < low) { return low; }
        if (value > high) { return high; }
        return value;
    }

    // Floats here are all non-negative quantities, so the floor is 0.
    function clampFloat(value as Float?, high as Float) as Float? {
        if (value == null) { return null; }
        if (value < 0.0) { return 0.0; }
        if (value > high) { return high; }
        return value;
    }
}
```

- [ ] **Step 4: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -3
```

Expected: `Ran 130 tests`, `PASSED (passed=130, failed=0, errors=0)`.

- [ ] **Step 5: Commit**

```bash
git add source/ui/Readings.mc source/ui/LiveMapping.mc tests/LiveMappingTest.mc
git commit -m "feat: readings and clamped live mapping"
```

---

## Task 3: Save on exit, fresh lap boundaries, and save failures on screen

`AppModel` forwards `saveOnExit`, and fills fresh values before recording a lap start. `Source` gains `enable`/`disable`. The Paused screen shows a failed save in its footer.

**Files:**
- Modify: `source/ui/Source.mc`, `source/ui/PausedView.mc`, `source/ui/Delegates.mc`, `source/AppModel.mc` (each replaced entirely)
- Modify: `tests/AppModelTest.mc`, `tests/RenderTest.mc`, `tests/FitTest.mc` (each replaced entirely)

**Interfaces:**
- Consumes: Task 1's `Controller.saveOnExit`, `SessionController`, `RecorderFixtures.TestRecorder`
- Produces:
  - `Source.enable() as Void`, `Source.disable() as Void` (no-ops in the base)
  - `AppModel.saveOnExit() as Boolean`
  - On an accepted LAP, `AppModel` calls `source.fill` before recording the lap start

- [ ] **Step 1: Write the failing tests**

Replace `tests/AppModelTest.mc` entirely. `testLapRestartsAtEachLap` now reads the lap-start distance *after* the press, and `ClockSource` lets a test move time between ticks:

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
    // Reports whatever elapsed time the test sets.
    class ClockSource extends Source {
        var nowMs as Number = 0;

        function initialize() {
            Source.initialize();
        }

        function fill(s as Snapshot) as Void {
            s.elapsedMs = nowMs;
        }
    }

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
    m.send(SessionState.EV_LAP);
    var distanceAtLap = m.snapshot.distance as Float;     // filled fresh at the press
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

(:test)
function testLapStartsFromAFreshFill(logger as Test.Logger) as Boolean {
    // Lap boundaries use values read at the press, not the last tick's
    // (real-recording spec §4.4). ClockSource reports whatever time the test
    // sets, so time can pass between ticks.
    var clock = new ModelFixtures.ClockSource();
    var m = new AppModel(new FakeController(), clock);
    m.send(SessionState.EV_START);
    clock.nowMs = 1000;
    m.tick();                                // last tick saw 1000 ms
    clock.nowMs = 1800;
    m.send(SessionState.EV_LAP);             // pressed at 1800 ms, between ticks
    clock.nowMs = 3000;
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 1200);   // a stale start would give 2000
    return true;
}

(:test)
function testSaveOnExitGoesThroughTheController(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    Test.assert(m.saveOnExit());
    TestSupport.assertEq(m.state(), SessionState.STATE_SAVED);
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_SAVED);
    return true;
}

(:test)
function testBaseSourceLifecycleIsHarmless(logger as Test.Logger) as Boolean {
    var source = new Source();
    source.enable();
    source.disable();
    var fake = new FakeSource(Scenario.NORMAL, 1);
    fake.enable();
    fake.disable();
    return true;
}
```

Replace `tests/RenderTest.mc` entirely (adds the Paused-screen save failure):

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

(:test)
function testPausedScreenShowsASaveFailure(logger as Test.Logger) as Boolean {
    var recorder = new RecorderFixtures.TestRecorder();
    var m = new AppModel(new SessionController(recorder), new FakeSource(Scenario.NORMAL, 1));
    m.send(SessionState.EV_START);
    m.tick();
    m.send(SessionState.EV_PAUSE);
    recorder.failing = "save";
    Test.assert(!m.send(SessionState.EV_SAVE));
    TestSupport.assertEq(m.state(), SessionState.STATE_PAUSED);
    Test.assert(m.lastError() != null);
    RenderFixtures.draw(new PausedView(m), 240, 240);
    return true;
}
```

Replace `tests/FitTest.mc` entirely (adds `testErrorMessagesFit`):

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

(:test)
function testErrorMessagesFit(logger as Test.Logger) as Boolean {
    // Start screen and Paused footer show these across the full width.
    var dc = FitFixtures.dc();
    var maxW = 240 - 2 * LayoutGeometry.CORNER_INSET;
    var messages = [Rez.Strings.ErrStartFailed, Rez.Strings.ErrSaveFailed, Rez.Strings.ErrNoRecorder] as Array<ResourceId>;
    for (var i = 0; i < messages.size(); i += 1) {
        var text = FitFixtures.label(messages[i]);
        var w = FitFixtures.width(dc, text, Fonts.LABEL);
        logger.debug("error '" + text + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    return true;
}
```

- [ ] **Step 2: Run the tests and verify they fail**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
```

Expected: compile FAILS on undefined `enable`, `disable`, `saveOnExit`.

- [ ] **Step 3: Write everything except the lap fix**

Replace `source/ui/Source.mc` entirely:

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

    // Called on app start and stop. LiveSource turns GPS and the HR sensor on
    // and off here; sources with nothing to switch inherit these no-ops.
    function enable() as Void {
    }

    function disable() as Void {
    }
}
```

Replace `source/ui/PausedView.mc` entirely:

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
        // A failed save takes the footer: the session is kept and Save can
        // be tapped again (real-recording spec §4.3).
        var error = _model.lastError();
        if (error != null) {
            dc.setColor(Theme.BAD, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, g.footerY, Fonts.LABEL, error, CENTER);
            return;
        }
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, g.footerY, Fonts.LABEL,
            Format.distance(s.distance, _statute) + " " + _unit + "   "
                + _avg + " " + Format.speed(s.avgSpeed, _statute),
            CENTER);
    }
}
```

Replace `source/ui/Delegates.mc` entirely (a failed Save redraws so the footer shows why):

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
            } else {
                WatchUi.requestUpdate();   // the Paused footer shows why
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

    // The system is closing the app: keep any session (spec §11).
    function saveOnExit() as Boolean {
        var saved = _controller.saveOnExit();
        snapshot.state = _controller.getState();
        return saved;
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

    // A settings change (e.g. a phone edit) applies between sessions only;
    // during one it waits for the next Start screen, so the pages never
    // rearrange under a moving skater.
    function settingsChanged() as Void {
        if (state() == SessionState.STATE_IDLE) {
            reloadPages();
        }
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

- [ ] **Step 4: Run the tests and verify only the lap test fails**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | grep -E "ERROR$|expected|^(PASSED|FAILED)"
```

Expected: `testLapStartsFromAFreshFill ERROR` with `expected 1200 but got 2000`, and `FAILED (passed=134, failed=0, errors=1)`. The lap starts from the last tick's 1000 ms instead of the press at 1800 ms.

- [ ] **Step 5: Fill fresh values at the lap**

In `source/AppModel.mc`, inside `send`, in the `EV_LAP` branch, add these three lines directly after `snapshot.lapNumber += 1;`:

```monkeyc
            // Read the lap boundary now, not from the last tick, which can be
            // up to a second old (real-recording spec §4.4).
            _source.fill(snapshot);
```

- [ ] **Step 6: Run the tests and verify they pass**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | grep -E "error '|^Ran|^(PASSED|FAILED)"
```

Expected: `Ran 135 tests`, `PASSED (passed=135, failed=0, errors=0)`; the error-message widths print as 210, 193 and 201 of 224.

- [ ] **Step 7: Commit**

```bash
git add source/ui/Source.mc source/ui/PausedView.mc source/ui/Delegates.mc source/AppModel.mc \
        tests/AppModelTest.mc tests/RenderTest.mc tests/FitTest.mc
git commit -m "feat: save on exit, fresh lap boundaries, save failures on the Paused screen"
```

---

## Task 4: Wire in the real recorder and live data

The two platform wrappers, release-only, and the app lifecycle around them. `(:live)` code is excluded from the unit-test build, so this task's checks are builds, the two-way isolation check, and a real run of the release build in the simulator.

**Files:**
- Create: `source/session/GarminRecorder.mc`, `source/ui/LiveSource.mc`
- Modify: `source/InlineSkateApp.mc`, `tools/check-release-isolation.sh` (each replaced entirely), `manifest.xml` (one line)

**Interfaces:**
- Consumes: Task 1's `Recorder`, `SessionController`; Task 2's `Readings`, `LiveMapping`; Task 3's `Source.enable/disable`, `AppModel.saveOnExit`
- Produces:
  - `(:live) class GarminRecorder extends Recorder`
  - `(:live) class LiveSource extends Source` — `enable`, `disable`, `fill`
  - `(:live) makeController()` → `new SessionController(new GarminRecorder())`; `(:live) makeSource()` → `new LiveSource()`
  - `InlineSkateApp.onStart` enables the source; `onStop` saves on exit, then disables it

- [ ] **Step 1: Add the Fit permission**

In `manifest.xml`, add this line inside `<iq:permissions>`, directly before the `FitContributor` line. Edit in place — do not regenerate the manifest:

```xml
            <iq:uses-permission id="Fit"/>
```

```bash
grep -c 'uses-permission' manifest.xml
```

Expected: `5`.

- [ ] **Step 2: Write the platform wrappers**

`source/session/GarminRecorder.mc`:

```monkeyc
import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;
import Toybox.WatchUi;

// The real recorder: a thin wrapper over ActivityRecording. All decisions live
// in SessionController, which tests drive through a test Recorder instead.
// Release build only (real-recording spec §3).
(:live)
class GarminRecorder extends Recorder {

    private var _session as ActivityRecording.Session? = null;

    function initialize() {
        Recorder.initialize();
    }

    function create() as Boolean {
        try {
            _session = ActivityRecording.createSession({
                :name  => WatchUi.loadResource(Rez.Strings.AppName) as String,
                :sport => Activity.SPORT_INLINE_SKATING
            });
        } catch (e) {
            _session = null;
        }
        return _session != null;
    }

    function start() as Boolean {
        var session = _session;
        return session != null && session.start();
    }

    function stop() as Boolean {
        var session = _session;
        return session != null && session.stop();
    }

    function addLap() as Boolean {
        var session = _session;
        return session != null && session.addLap();
    }

    function save() as Boolean {
        var session = _session;
        if (session == null || !session.save()) {
            return false;
        }
        _session = null;
        return true;
    }

    function discard() as Boolean {
        var session = _session;
        if (session == null || !session.discard()) {
            return false;
        }
        _session = null;
        return true;
    }
}
```

`source/ui/LiveSource.mc`:

```monkeyc
import Toybox.Activity;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.System;
import Toybox.UserProfile;

// Reads the watch into Readings each tick and hands them to LiveMapping, where
// every decision is made and tested. Release build only (real-recording spec
// §3, §5). One Readings object is reused, so a tick allocates nothing here.
(:live)
class LiveSource extends Source {

    private var _readings as Readings;
    private var _zones    as Array<Number>? = null;

    function initialize() {
        Source.initialize();
        _readings = new Readings();
    }

    // GPS and HR start on the Start screen, so a fix is usually ready by START.
    function enable() as Void {
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, null);
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        try {
            _zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
        } catch (e) {
            _zones = null;   // zone shows "--"; everything else is unaffected
        }
    }

    function disable() as Void {
        Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
        Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
    }

    function fill(s as Snapshot) as Void {
        var r = _readings;
        var info = Activity.getActivityInfo();
        if (info != null) {
            r.timerTime        = info.timerTime;
            r.elapsedDistance  = info.elapsedDistance;
            r.currentSpeed     = info.currentSpeed;
            r.averageSpeed     = info.averageSpeed;
            r.maxSpeed         = info.maxSpeed;
            r.currentHeartRate = info.currentHeartRate;
            r.averageHeartRate = info.averageHeartRate;
            r.maxHeartRate     = info.maxHeartRate;
            r.calories         = info.calories;
        } else {
            r.timerTime        = null;
            r.elapsedDistance  = null;
            r.currentSpeed     = null;
            r.averageSpeed     = null;
            r.maxSpeed         = null;
            r.currentHeartRate = null;
            r.averageHeartRate = null;
            r.maxHeartRate     = null;
            r.calories         = null;
        }
        r.sensorHeartRate = Sensor.getInfo().heartRate;
        r.gpsAccuracy     = Position.getInfo().accuracy as Number;
        r.battery         = System.getSystemStats().battery;
        var clock = System.getClockTime();
        r.clockHour = clock.hour;
        r.clockMin  = clock.min;
        r.hrZones   = _zones;
        LiveMapping.apply(r, s);
    }
}
```

- [ ] **Step 3: Wire the app**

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
        model.source().enable();
        model.tick();
        _model = model;

        var timer = new Timer.Timer();
        timer.start(method(:onTick), 1000, true);
        _timer = timer;
    }

    // The system is closing the app. Any session is kept (spec §11): paused
    // if needed, then saved. Then GPS and the HR sensor are switched off.
    function onStop(state as Dictionary?) as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
        }
        var model = _model;
        if (model != null) {
            model.saveOnExit();
            model.source().disable();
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
            model.settingsChanged();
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
    return new SessionController(new GarminRecorder());
}

(:live)
function makeSource() as Source {
    return new LiveSource();
}

(:live)
function reloadSource(source as Source) as Void {
}
```

- [ ] **Step 4: Build four ways**

```bash
for j in monkey prototype; do
  for d in venusq venusqm; do
    echo "== $j $d"
    monkeyc -f $j.jungle -o bin/$j-$d.prg -y developer_key.der -d $d -l 3 2>&1 | tail -2
  done
done
```

Expected: four `BUILD SUCCESSFUL`, no warnings. Without the `Fit` permission the release builds fail with "Permission 'Fit' required for '$.Toybox.ActivityRecording'".

- [ ] **Step 5: Extend the isolation check to both directions**

Replace `tools/check-release-isolation.sh` entirely:

```bash
#!/usr/bin/env bash
# Proves the two builds stay separate (views addendum §5.4, real-recording §3):
#   - no prototype-only symbol reaches a release build;
#   - no live-only symbol (real recording, real sensors) reaches a prototype.
# Each check has a control: the symbol must be present in the other build,
# or the grep proves nothing.
set -euo pipefail

key="${1:-developer_key.der}"
fake_symbols=(FakeSource FakeController Scenario)
live_symbols=(GarminRecorder LiveSource)

for device in venusq venusqm; do
    monkeyc -f monkey.jungle    -o "bin/release-$device.prg" -y "$key" -d "$device" -l 3 > /dev/null
    monkeyc -f prototype.jungle -o "bin/proto-$device.prg"   -y "$key" -d "$device" -l 3 > /dev/null
    release="bin/release-$device.prg.debug.xml"
    proto="bin/proto-$device.prg.debug.xml"

    for symbol in "${fake_symbols[@]}"; do
        if ! grep -q "$symbol" "$proto"; then
            echo "CONTROL FAILED: $symbol not found in the prototype build for $device"
            exit 1
        fi
        if grep -q "$symbol" "$release"; then
            echo "LEAK: $symbol is in the release build for $device"
            exit 1
        fi
    done

    for symbol in "${live_symbols[@]}"; do
        if ! grep -q "$symbol" "$release"; then
            echo "CONTROL FAILED: $symbol not found in the release build for $device"
            exit 1
        fi
        if grep -q "$symbol" "$proto"; then
            echo "LEAK: $symbol is in the prototype build for $device"
            exit 1
        fi
    done
done

echo "Release isolation OK: no prototype symbols in release, no live symbols in prototype (venusq, venusqm)."
```

```bash
./tools/check-release-isolation.sh
```

Expected: `Release isolation OK: no prototype symbols in release, no live symbols in prototype (venusq, venusqm).`

A prototype build that included the live code would not even compile — both factory pairs would exist ("Redefinition of 'makeController'") — so the build structure guards this direction as well as the grep.

- [ ] **Step 6: Run the release build in the simulator**

```bash
timeout 25 monkeydo bin/monkey-venusq.prg venusq; echo "exit=$?"
```

Expected: `exit=124` (still running when the timeout stops it) and **no** `Unhandled Exception` text. This runs the real `LiveSource.enable()` and 25 live fills. Then restart the simulator before any test run:

```bash
pgrep -x simulator | xargs -r kill
(setsid nohup ~/.local/bin/ciq-sim >/dev/null 2>&1 &)
until pgrep -x simulator >/dev/null; do sleep 2; done; sleep 15
```

The `( … &)` form matters: a simulator started from a script that then exits can die with it, and the next test run reports nothing at all.

- [ ] **Step 7: Run the suite**

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 150 monkeydo bin/test.prg venusq -t 2>&1 | tail -1
```

Expected: `PASSED (passed=135, failed=0, errors=0)` (retry once if the simulator was still starting).

- [ ] **Step 8: Commit**

```bash
git add manifest.xml source/session/GarminRecorder.mc source/ui/LiveSource.mc \
        source/InlineSkateApp.mc tools/check-release-isolation.sh
git commit -m "feat: real recording and live data in the release build"
```

---

## Task 5: Docs

**Files:**
- Modify: `docs/prototype-walkthrough.md`, `README.md` (each replaced entirely), `docs/superpowers/plans/2026-08-28-inline-skating-v1.md` (one block)

- [ ] **Step 1: Walkthrough and README**

Replace `docs/prototype-walkthrough.md` entirely (adds §7, real recording on the watch):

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
| 12 | During a session (recording, then paused), change a slot in the app-settings editor | Pages and the running timer/laps unchanged; the change appears at the next Start screen | [ ] |

Signed off by: ______  Date: ______

## 7. Real recording on the watch — release build (real-recording spec §7)

This uses the **release** build (`monkey.jungle`), which records for real.

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

Copy `bin/app.prg` to `GARMIN/APPS/` on the watch over USB and eject. Outdoors:

| # | Action | Expected | ✓ |
|---|---|---|---|
| 1 | Open the app; wait on the Start screen | GPS goes amber → green; HR and battery are real | [ ] |
| 2 | START; skate or walk 2–3 minutes | Timer, speed, distance and HR move; time of day is right | [ ] |
| 3 | BACK once mid-way | Lap banner; LAP fields restart from 0 | [ ] |
| 4 | START to pause, wait 20 s, START to resume | Timer stops while paused, then continues | [ ] |
| 5 | Pause → tap Save | Saved summary with this session's time, distance, avg speed, avg HR | [ ] |
| 6 | Sync with Garmin Connect | The activity appears | [ ] |
| 7 | In Connect: activity type | **Inline Skating** — if it says "Other", stop and record it (spec §6.1) | [ ] |
| 8 | In Connect: name, time, distance, HR, laps | "Inline Skate"; values plausible; 2 laps | [ ] |
| 9 | Start a second session, pause, tap Discard → Yes | No second activity appears in Connect | [ ] |

Leaving the app mid-session cannot be done by hand (no button exits during a
session); the save-on-exit path is covered by unit tests.

Connect activity type: ______  Signed off by: ______  Date: ______
````

Replace `README.md` entirely:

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
- **Done:** real recording in the release build — start, pause, lap, save,
  discard — with live speed, distance, heart rate, HR zone, calories and time
  of day. Sessions are recorded with the Inline Skating sport type; that
  Garmin Connect files them that way is checked in walkthrough §7.
- **Not yet:** auto-lap and auto-pause; the technique metrics (push cadence,
  glide, push index, balance), which show `--` until the accelerometer
  pipeline exists.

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
| `monkey.jungle` | The release build: records for real, no fake data |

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
The prototype records nothing, so don't use it for a real skate. To record
for real, build `monkey.jungle` instead and copy that `.prg`.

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

- [ ] **Step 2: Point the old v1 plan here**

In `docs/superpowers/plans/2026-08-28-inline-skating-v1.md`, directly after the line ending `use \`TestSupport.assertEq\`.` inside the top "Superseded in part" note, add:

```markdown
>
> **Superseded further (2026-12-05).** Tasks 2, 8 and the recording parts of 11
> are replaced by `docs/superpowers/plans/2026-12-05-real-recording.md`. The
> permission list there adds `Fit`, which ActivityRecording requires. Tasks 7,
> 10 and the auto-lap/auto-pause parts of 11 move to later sub-projects.
```

```bash
grep -c "Superseded further" docs/superpowers/plans/2026-08-28-inline-skating-v1.md
```

Expected: `1`.

- [ ] **Step 3: Commit**

```bash
git add docs/prototype-walkthrough.md README.md docs/superpowers/plans/2026-08-28-inline-skating-v1.md
git commit -m "docs: real recording walkthrough, README status, v1 plan pointer"
```

---

## Task 6: Record a real session (human)

Needs the physical watch and a Garmin Connect sync.

- [ ] **Step 1:** Work through `docs/prototype-walkthrough.md` §7 outdoors.
- [ ] **Step 2:** Record the activity type Connect shows. If it is **not** Inline Skating, stop: the sport-type approach changes (original spec §6.1) before sub-projects 2 and 3.
- [ ] **Step 3:** Commit the filled-in checklist.

```bash
git add docs/prototype-walkthrough.md
git commit -m "docs: real recording verified on the watch"
```

---

## What this plan deliberately does not cover

- Auto-lap and auto-pause (sub-project 2): `Snapshot.autoPaused` is still only set by tests.
- The accelerometer pipeline, FIT developer fields, technique metrics, low-memory handling and the 128 KB measurement (sub-project 3).
