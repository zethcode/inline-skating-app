# Real Recording — Design (sub-project 1 of 3)

**Date:** 2026-12-05
**Builds on:** `docs/2026-08-28-inline-skating-app-design.md` (§6 recording, §11
error handling), `docs/superpowers/specs/2026-12-04-views-first-prototype-design.md`,
`docs/superpowers/specs/2026-12-04-configurable-data-fields-design.md`
**Replaces:** the 2026-08-28 v1 plan's Tasks 2 and 8, and the recording half of 11
**Status:** Written in auto mode at the owner's request. Every decision taken on
the owner's behalf is listed in §9 for review.

Where this document and the earlier ones disagree, this one wins.

---

## 1. Intent

Make the release build record a real inline-skating session: start, pause,
resume, lap, save, and discard work on the wrist; the activity syncs to Garmin
Connect labelled Inline Skating; and all 19 data fields show live watch data
instead of `--`.

### Decomposition

Real recording is split into three sub-projects, each with its own spec, plan
and build. This is the first.

| # | Sub-project | Status |
|---|---|---|
| **1** | **Record a real skate** | This document |
| 2 | Auto-lap and auto-pause (spec §10 settings, `Snapshot.autoPaused`) | Later |
| 3 | Sensor pipeline, FIT developer fields, the 128 KB memory gate (spec §4, §7, §8) | Later |

### Success criteria

1. The release build records. A 2–3 minute session saved on the watch syncs to
   Garmin Connect as **Inline Skating**, not "Other" (spec §6.1). This is a human
   check.
2. All 19 fields show live values in the release build. The technique fields
   (push cadence, glide, push index, balance, max push cadence) stay `--` until
   sub-project 3.
3. No recording is lost:
   - Leaving the app mid-session saves it.
   - A failed save keeps the session and says so.
   - A failed start says so and never pretends to record.
4. The prototype build is unchanged: fake data, no recording. Release isolation
   still holds.

### Non-goals

- Auto-lap, auto-pause (sub-project 2).
- The accelerometer pipeline, FIT developer fields, and technique metrics
  (sub-project 3).
- Course, route, or position display.

---

## 2. Verified platform facts (SDK 9.3.0, compiled against `venusq`)

- `ActivityRecording.createSession({:name, :sport})` returns a `Session`.
  `start`, `stop`, `save`, `discard` and `addLap` each return `Boolean`.
- `Activity.SPORT_INLINE_SKATING` = 30, available from API 3.2.0. The device runs
  3.3.6. The older `ActivityRecording.SPORT_*` form is not used.
- **ActivityRecording requires the `Fit` permission.** The original v1 plan's
  permission list omitted it, and a build without it fails to compile.
- The other live reads compile with the current permissions plus `Fit`:
  - `Activity.getActivityInfo()`: `timerTime`, `elapsedDistance`,
    `currentSpeed`, `averageSpeed`, `maxSpeed`, `currentHeartRate`,
    `averageHeartRate`, `maxHeartRate`, `calories`
  - `Sensor.getInfo().heartRate`
  - `Position.getInfo().accuracy`
  - `System.getSystemStats().battery`
  - `System.getClockTime()`
  - `UserProfile.getHeartRateZones(HR_ZONE_SPORT_GENERIC)`
  - `Position.enableLocationEvents(LOCATION_CONTINUOUS, null)`
  - `Sensor.setEnabledSensors([SENSOR_HEARTRATE])`

The permission list becomes `Positioning`, `Fit`, `FitContributor`, `Sensor`,
`UserProfile`.

---

## 3. Architecture

Two contracts already exist from the views work: `Controller` and `Source`. This
sub-project adds the real implementations of both behind the `(:live)`
annotation, so the prototype build is untouched.

```
InlineSkateApp ──(:live)──▶ SessionController(GarminRecorder)
               ──(:live)──▶ LiveSource
               ──(:fake_data)──▶ FakeController, FakeSource   (unchanged)
```

| Unit | Kind | Responsibility |
|---|---|---|
| `Recorder` | Base class, tested | The six recording calls (`create`, `start`, `stop`, `addLap`, `save`, `discard`), each returning `Boolean`. The base returns `true` and does nothing. |
| `GarminRecorder` | `(:live)` | Wraps `ActivityRecording`. `create()` returns `false` if `createSession` throws. |
| `SessionController` | Extends `Controller`, tested | Applies `SessionState` and calls the `Recorder`. On a failed call the state does not change and `getLastError()` explains. |
| `Readings` | Plain data, tested | One tick's raw platform values, all nullable. |
| `LiveMapping` | Pure, tested | `apply(readings, snapshot)`: maps, converts, and clamps readings into the `Snapshot`. |
| `LiveSource` | `(:live)` | Turns GPS and HR on and off, reads the platform into `Readings`, and calls `LiveMapping.apply`. |

The platform calls live only in `GarminRecorder` and `LiveSource`, which are two
thin classes. Every decision sits in `SessionController` and `LiveMapping`, which
unit tests drive through a test `Recorder` and hand-built `Readings`. The SDK
does not let tests create a real session or `Activity.Info`, and this split is
how the logic gets tested anyway.

`GarminRecorder` and `LiveSource` are `(:live)`, so the prototype build does not
carry them, and the release-isolation check stays meaningful in both directions.

---

## 4. Recording behaviour

### 4.1 SessionController

| Event | Recorder calls | On failure |
|---|---|---|
| START | `create()`, then `start()` | Stay IDLE. Error: "Couldn't start recording". The Start screen shows it in red (as it does today). |
| PAUSE | `stop()` | Stay RECORDING. |
| RESUME | `start()` | Stay PAUSED. |
| LAP | `addLap()` | Lap not counted. |
| SAVE | `save()` | Stay PAUSED. Error: "Save failed - try again". The Paused screen shows it (§4.3). |
| DISCARD | `discard()` | Stay PAUSED. |

- A successful event clears the last error.
- An event the state table refuses calls nothing on the recorder.

### 4.2 Leaving the app mid-session

`Controller.saveOnExit()` is a base-class method, so every controller gets it:

- If RECORDING, it sends PAUSE.
- Then, if PAUSED, it sends SAVE.

It uses the state table rather than bypassing it. That resolves the views
review's note that SAVE is refused from RECORDING. `InlineSkateApp.onStop` calls
it through `AppModel.saveOnExit()`.

In SAVED, DISCARDED or IDLE it does nothing. This is spec §11's "App exit while
recording: save the session in `onStop`".

### 4.3 Paused screen shows a save failure

When `lastError()` is not null, `PausedView` replaces its footer line (distance
and average speed) with the error in red. The session stays paused and Save can
be tapped again.

### 4.4 Lap boundaries use fresh values

On an accepted LAP, `AppModel` fills the snapshot from the source before it
records the lap start. Without this, the lap start could be up to one second
stale. This resolves the data-fields review's deferred minor #2. A side effect
in the prototype: the fake clock advances by one extra tick per lap press, which
is harmless.

---

## 5. Live data

### 5.1 LiveSource lifecycle

`Source` gains `enable()` and `disable()`, which do nothing in the base class.
`InlineSkateApp` calls `enable()` in `onStart` and `disable()` in `onStop`, after
`saveOnExit`.

`LiveSource.enable()`:
- starts GPS (`LOCATION_CONTINUOUS`, no callback; values are read from
  `Position.getInfo()`);
- enables the HR sensor;
- reads the profile's HR zones once, guarded with `try`, and caches them.

`disable()` turns GPS and sensors off.

GPS starts on the Start screen, so a fix is usually ready by the time START is
pressed, and the Start screen's GPS indicator becomes real.

### 5.2 Mapping and clamps

`LiveMapping.apply` clears the measurements first, then:

| Snapshot field | Reading | Clamp |
|---|---|---|
| `elapsedMs` | `timerTime` (honours pauses, spec §6.4) | 0 … 359 999 000 ms (99:59:59) |
| `distance` | `elapsedDistance` | 0 … 999 900 m (`999.9`) |
| `speed`, `avgSpeed`, `maxSpeed` | `currentSpeed`, `averageSpeed`, `maxSpeed` | 0 … 55.5 m/s (`199.8`) |
| `heartRate` | `currentHeartRate`, or the sensor's HR when that is null (before recording starts) | 0 … 255 |
| `avgHeartRate`, `maxHeartRate` | `averageHeartRate`, `maxHeartRate` | 0 … 255 |
| `hrZone` | `HrZones.zoneFor(heartRate, cached zones)` | — |
| `calories` | `calories` | 0 … 9999 |
| `gpsQuality` | `Position.getInfo().accuracy` | — |
| `batteryPct` | `battery`, rounded | 0 … 100 |
| `timeOfDayMin` | `getClockTime()` hour × 60 + minute | — |
| technique fields | none | stay null (`--`) until sub-project 3 |

Every clamp ceiling is a value `FitTest` already proves fits every slot. A GPS
speed spike therefore shows `199.8` rather than clipping. This resolves the
data-fields review's "values above the widest fixture" ruling.

A null reading stays null and shows `--`, never 0. A reading of exactly 0 is
kept as a measurement.

---

## 6. Error handling (spec §11, as it applies to this sub-project)

| Condition | Behaviour |
|---|---|
| `createSession` throws or `start()` fails | Stay IDLE; the Start screen shows "Couldn't start recording" |
| GPS not acquired | Starting is allowed; GPS dot amber or red; distance and speed stay `--` until a fix |
| GPS lost mid-session | Recording continues; the dot turns red |
| HR unavailable | HR fields `--` |
| `save()` fails (for example, storage full) | Stay PAUSED; the Paused screen shows "Save failed - try again" |
| App exits mid-session | `saveOnExit()` pauses if needed, then saves |
| HR zones unreadable | Zone `--`, the rest unaffected |

Low-memory handling belongs to sub-project 3, which owns the pipeline that would
need disabling.

---

## 7. Testing

**Unit tests:**
- `SessionController` with a test recorder:
  - every state-table row calls exactly the right recorder method;
  - each recorder failure keeps the state and sets the right error;
  - a refused event makes no recorder call;
  - success clears the error;
  - `saveOnExit` from RECORDING, PAUSED, IDLE and SAVED.
- `LiveMapping`:
  - full readings map correctly;
  - all-null readings give all-null fields;
  - each clamp, at its ceiling and below 0;
  - HR falls back to the sensor reading;
  - zone from the cached zones;
  - battery rounding;
  - clock to minutes.
- `AppModel`:
  - the lap boundary uses a fresh fill;
  - `saveOnExit` forwards to the controller.
- **Render:** the Paused screen with a save error.

**Builds:** four-way at `-l 3`, plus the release-isolation check.

**Human (on the watch):**
1. Sideload the release build to the Venu Sq Music. Record 2–3 minutes walking or
   skating outdoors, with a lap and a pause. Save and sync.
2. In Garmin Connect, confirm:
   - the activity type is **Inline Skating**;
   - time, distance, HR and the lap count are plausible;
   - the name reads "Inline Skate".
3. If Connect files the activity as "Other", stop and record the finding. It
   changes the sport-type approach (original spec §6.1).

Leaving the app mid-session cannot be done by hand. No button exits during a
session (views addendum §4.2); only the system closes the app then, for example
on low battery. `saveOnExit` is therefore covered by unit tests, not by a manual
check.

---

## 8. Effect on earlier plans

- The 2026-08-28 v1 plan's Task 2 (session spike), Task 8 (SessionController) and
  the recording parts of Task 11 are replaced by this sub-project. Its Tasks 7, 10
  and the auto-lap/pause parts of 11 move to sub-projects 2 and 3.
- The base `Controller`'s "Recording not built yet" message stays for any build
  without a real controller. The release build now uses `SessionController`.

---

## 9. Decisions taken on the owner's behalf (auto mode)

| Decision | Reason | Cost if wrong |
|---|---|---|
| Split real recording into 3 sub-projects, this one first | The owner agreed to start with 1 | — |
| `Recorder` seam plus pure `LiveMapping` for testability | The SDK cannot fake a session or `Activity.Info` in tests | Two small extra classes |
| Add the `Fit` permission | ActivityRecording does not compile without it | None; it is required |
| The Connect check comes after the code, as a human task | The code compiles against verified APIs; the check needs a recording build anyway | If Connect says "Other", one sport-type change follows |
| GPS and HR start on the Start screen | A fix is ready by START; the Start screen's indicators become real | A little battery before starting |
| Clamp to the FitTest maxima | A display can never clip on a sensor glitch | An absurd reading displays as the maximum |
| Save failure shown on the Paused footer | The only screen where retrying makes sense | Footer distance is hidden while an error shows |
| Lap boundary refreshes the source first | A stale lap start skews lap time and distance by up to 1 s | The fake advances an extra tick per lap |
| Session name "Inline Skate" | Spec §6.1 | Rename in Connect |
