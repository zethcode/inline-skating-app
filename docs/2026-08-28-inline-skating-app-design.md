# Inline Skating Watch App — Design Spec

**Date:** 2026-08-28
**Target device (v1):** Garmin Venu Sq Music
**Status:** Approved design, pre-implementation

---

## 1. Purpose

A Connect IQ watch app that records inline skating as a first-class activity and
derives skating-specific technique metrics from the wrist accelerometer that no
stock Garmin profile provides.

Garmin's own profiles treat inline skating as a generic cardio activity. Speed,
distance, and heart rate are recorded, but nothing describes *how* you skate.
This app adds push cadence, glide ratio, push power, and left/right symmetry —
the numbers that tell you whether your technique is improving, not just whether
you went far.

### Success criteria

**v1 ships when:**

- A recorded session appears in Garmin Connect labelled as inline skating, not
  "Other".
- Elapsed time, distance, speed, and heart rate are accurate against a
  reference recording of the same session.
- Start, pause, resume, lap, save, and discard all behave correctly on the
  wrist, including across a mid-session backlight timeout and a mid-session
  incoming notification.
- No recording is ever lost to a crash, a memory error, or a mis-press.
- The sensor pipeline runs at 25 Hz for the full session with measured peak
  memory inside budget.

**Phase 2 ships when:**

- Push cadence tracks hand-counted ground truth within 10% across three
  distinct cadences.
- Glide ratio and push power move in the expected direction between a
  deliberately efficient run and a deliberately choppy one.
- Symmetry either passes its validation gate (§7.4) or is cut.

### Non-goals

- Elevation-derived metrics of any kind. The Venu Sq has no barometric
  altimeter; GPS elevation is too noisy to build on.
- Power in watts. A wrist accelerometer cannot measure it. Push power is a
  relative index and the UI says so.
- Route navigation, mapping, or course following.
- A companion phone application.
- Any feature depending on Connect IQ System 6, 7, or 8 APIs.

---

## 2. Audience and phasing

The app is built to Connect IQ store quality from the first commit — settings,
defensive error handling, and multi-device structure — but features ship in two
phases.

| Phase | Contents |
|---|---|
| **v1** | Reliable recording session, single data page, full state machine, settings, sensor pipeline running with stubbed metric computation |
| **Phase 2** | Push detection and the four derived metrics, live on the data page and written to FIT |

**Why the sensor pipeline is in v1 despite metrics being phase 2:** the binding
constraint on this project is memory. If v1 ships without ever running the 25 Hz
pipeline, peak memory with real accelerometer batches flowing stays unknown until
phase 2 — after the UI and state machine have been built against a budget that
may turn out to be wrong. Running the pipeline in v1 with a stub computation
converts the memory ceiling from a phase-2 surprise into a v1 measurement.

---

## 3. Device constraints

These are the constraints the design is built around. The forum-sourced
assumptions this project started from were verified against the installed device
profiles on 2026-08-28; the API level and both memory ceilings differ from what
was originally assumed.

| Constraint | Value | Confidence |
|---|---|---|
| Connect IQ system version | System 5 | High |
| API level | **3.3.6** | Verified 2026-08-28 from the installed `venusqm` device profile |
| App memory ceiling (Venu Sq Music) | **1,048,576 B = 1024 KB** | Verified from `venusqm` `appTypes.watchApp.memoryLimit` |
| App memory ceiling (Venu Sq) | **131,072 B = 128 KB** | Verified from `venusq` `appTypes.watchApp.memoryLimit` |
| Screen | 240 × 240, rectangular, LCD | High |
| Barometric altimeter | Absent | High |
| Physical buttons | Two, plus touchscreen | High |
| Accelerometer | Present, usable via `SensorDataListener` | High |
| Max accelerometer sample rate | Expected 25 Hz | **Verify at runtime** via `Sensor.getMaxSampleRate()` |
| Device id | `venusqm` (Music), `venusq` | Verified — **not** `venusqmusic` |
| Launcher icon | 36 × 36 | Verified from the device profile |

The rectangular screen is an advantage over round devices: nothing is clipped at
the corners, so the full 240 × 240 area is usable for layout.

### Sample rate adequacy

Inline skating push cadence runs roughly 40–70 pushes per minute, a fundamental
frequency of about 0.7–1.2 Hz. Sampling at 25 Hz gives more than 20× oversampling
of the signal of interest. **Sample rate is not a limiting factor for any metric
in this spec.** The limits on metric quality are signal quality and arm-swing
confounds, not temporal resolution.

---

## 4. The memory rule

This is the single most important constraint in the project and it shapes
every other decision.

A developer logging accelerometer data on this exact device reported the watch
auto-exiting with a low-memory error after 5.5 hours, with the FIT file at
roughly 7,400 KB — against a manual-advertised 200 hours. The cause was writing
raw samples at sensor rate, which defeats Garmin's smart recording. Switching to
`FitContributor` fields fed by a `SensorDataListener` got the same developer past
24 hours.

### The invariant

> **Raw accelerometer samples are consumed inside the sensor callback and are
> never stored, buffered across callbacks, or written to the FIT file in any
> production build.**

Every consequence of that invariant:

1. All buffers are allocated once at initialisation and are fixed-size. Nothing
   grows during recording.
2. No array append, no object allocation, and no string construction occurs in
   the sensor callback.
3. Exactly one small scalar per metric per second reaches the FIT file.
4. Raw-sample logging exists only in a debug build that is excluded from release
   at compile time (§8).

### Memory budget

**Corrected 2026-08-28 against the installed device profiles.** The 128 KB
figure this project was originally scoped around came from forum reports about
System 5 generally. The real limits differ by an order of magnitude between the
two targets:

| Device | watchApp memory limit |
|---|---|
| Venu Sq **Music** (`venusqm`) — the dev device | 1,048,576 B (1024 KB) |
| Venu Sq (`venusq`) — the second target | 131,072 B (128 KB) |

**The binding device is `venusq`, not the Music edition.** The app must fit in
128 KB to keep the multi-device commitment in §13; on the development watch
there is 8× that headroom, which means the simulator will not show a memory
problem unless it is profiled against `venusq` specifically.

Targets, to be replaced with measured figures during v1, profiled **against
`venusq`** at peak mid-session with GPS active and the pipeline running:

| Region | Target |
|---|---|
| Code and resources | ≤ 70 KB |
| Sensor pipeline fixed buffers | ≤ 4 KB |
| Metric accumulator state | ≤ 2 KB |
| UI and framework overhead | ≤ 30 KB |
| Headroom | ≥ 20 KB |

A `venusq` build that leaves under 15 KB headroom at peak is treated as failing,
not as passing narrowly.

The memory invariant in this section is unchanged by the correction. It is what
keeps the app inside 128 KB on `venusq`, and it remains correct practice on the
Music edition regardless of the slack there.

---

## 5. Architecture

### 5.1 Module layout

```
source/
  InlineSkateApp.mc              AppBase lifecycle only
  session/
    SessionController.mc         recording state machine; owns the session object
    SessionState.mc              state constants and the transition table
  sensor/
    SensorPipeline.mc            listener registration; owns the 25 Hz callback
    StrideDetector.mc            push detection over one sample batch  [phase 2]
    MetricAccumulator.mc         rolling windows; per-second scalars    [phase 2]
  fit/
    FitFields.mc                 developer field registration and writes
  ui/
    LayoutGeometry.mc            coordinates derived from dc dimensions
    MainView.mc                  the data page
    MainDelegate.mc              input handling
    ConfirmView.mc               discard confirmation
  settings/
    Settings.mc                  cached property reads
```

### 5.2 Module contracts

Each module answers: what it does, how it is used, what it depends on.

**`SessionController`** — owns the `ActivityRecording.Session` and enforces the
state machine. Exposes `start()`, `pause()`, `resume()`, `lap()`,
`stop()`, `save()`, `discard()`, and `getState()`. Depends on
`ActivityRecording` and `FitFields`. Depends on no UI type.

**`SensorPipeline`** — registers and deregisters the `SensorDataListener` and
owns the callback. Exposes `enable()`, `disable()`, and
`getCurrentMetrics()` returning a fixed struct of the latest scalars. Depends
on `Sensor`, `StrideDetector`, and `MetricAccumulator`. **Holds no reference to
any view or to `SessionController`.**

**`StrideDetector`** — pure computation. Given one batch of 25 samples per axis,
returns zero or more detected push events with timestamps and amplitudes. No
I/O, no globals, no allocation beyond its pre-allocated working buffer. This is
the only genuinely hard code in the project, and it is isolated specifically so
it can be unit-tested without a device.

**`MetricAccumulator`** — consumes push events and sample statistics, maintains
fixed-size rolling windows, and emits the four per-second scalars plus running
session and lap aggregates. Also pure, also unit-tested.

**`FitFields`** — creates every developer field at session start and provides
one typed setter per field. The only module that touches `FitContributor`.

**`LayoutGeometry`** — computes all screen coordinates from `dc.getWidth()` and
`dc.getHeight()` at view initialisation. The only module that knows pixel
positions.

### 5.3 Data flow

One direction, no cycles:

```
Sensor callback ──▶ StrideDetector ──▶ MetricAccumulator
                                              │
                              ┌───────────────┴───────────────┐
                              ▼                               ▼
                         FitFields                   MainView (reads)
```

`SensorPipeline` never calls into the UI. `MainView` never calls into
`SessionController` internals — it reads state and issues intents through the
delegate. This boundary is what keeps `StrideDetector` and `MetricAccumulator`
testable in isolation, which is the point.

### 5.4 Layout strategy

Views are drawn in code, with all coordinates computed by `LayoutGeometry` from
the runtime `dc` dimensions. Fonts, strings, and colours remain in resources.

The Connect IQ idiom is per-device XML layout resources, and XML is marginally
cheaper at runtime. It is rejected here because the roadmap includes expansion to
other devices, including round screens. XML means a new resource set and
duplicated coordinate arithmetic per device family. Computed layout means a new
device is a jungle entry plus, at most, one branch for round geometry.

---

## 6. Recording session

### 6.1 Session creation

```monkeyc
var session = ActivityRecording.createSession({
    :name  => "Inline Skate",
    :sport => Activity.SPORT_INLINE_SKATING
});
```

**Day-2 verification spike, before any other work:** confirm that
`Activity.SPORT_INLINE_SKATING` resolves at the target API level. The sport
constants migrated from `ActivityRecording.SPORT_*` to `Activity.SPORT_*`; the
compiler will state immediately which form the installed SDK expects. Then
record, save, sync, and confirm Garmin Connect labels the activity as inline
skating rather than "Other". If Connect will not accept the sport type, every
downstream decision changes, so this is resolved before the UI exists.

### 6.2 State machine

```
IDLE ──start──▶ RECORDING ⇄ pause/resume ⇄ PAUSED
                    │                         │
                    └────────stop─────────────┘
                              │
                              ▼
                      STOPPED_PENDING
                         │        │
                      save      discard (confirmed)
                         ▼        ▼
                      SAVED   DISCARDED
```

| From | Event | To | Side effect |
|---|---|---|---|
| IDLE | start | RECORDING | create session, start it, enable pipeline |
| RECORDING | pause | PAUSED | `session.stop()`, pipeline stays enabled |
| PAUSED | resume | RECORDING | `session.start()` |
| RECORDING | lap | RECORDING | `session.addLap()`, reset lap aggregates |
| RECORDING/PAUSED | stop | STOPPED_PENDING | `session.stop()`, disable pipeline |
| STOPPED_PENDING | save | SAVED | write session aggregates, `session.save()` |
| STOPPED_PENDING | discard | DISCARDED | `session.discard()` — **confirmation required** |

`STOPPED_PENDING` is a real state, not a modal flourish. The session is stopped
and the data is intact, and the app will not leave that state without an
explicit decision. There is no timeout and no default action that discards.

### 6.3 Input mapping

| Control | Action |
|---|---|
| Top button | Start / pause / resume |
| Bottom button, short press | Lap (while RECORDING) |
| Bottom button, long press | Stop → `STOPPED_PENDING` |
| Touchscreen | Nothing safety-critical |

Every control that affects the recording is a physical button. Touch is reserved
for non-critical interaction, because the design assumes sweaty hands, gloves,
and motion.

### 6.4 Elapsed time

Read from `Activity.getActivityInfo().timerTime` rather than maintained by an
app-side timer. The system already implements pause semantics correctly and the
value costs no memory to track.

---

## 7. Metrics

All four metrics are phase 2. They are listed in dependency order: each depends
on the one above it working.

### 7.1 Push cadence — pushes per minute

Compute the accelerometer magnitude per sample, high-pass to remove the gravity
component, and smooth. Detect peaks with an adaptive threshold derived from a
rolling amplitude estimate, gated by a **350 ms refractory period**, which caps
detection at 170 pushes/min — comfortably above any real skating cadence and
tight enough to reject double-triggering on a single push.

Report a rolling 10-second rate, plus running lap and session averages.

**Open empirical question, to be resolved from ground truth:** the sensor is on a
swinging wrist. Depending on skating style, one arm swing may correspond to one
push or to one full stride cycle of two pushes. The detector may therefore
require a ×1 or ×2 calibration factor. This is determined from the data
collection runs (§8.2), not guessed. The calibration factor is a named constant,
not a magic number scattered through the detector.

### 7.2 Glide ratio — percent

Within each detected stride cycle, the fraction of time whose accelerometer
magnitude variance falls below a glide threshold. Reported 0–100.

A high glide ratio means long efficient glides between pushes; a low one means
choppy, high-frequency skating. Depends on push detection to delimit cycles.

### 7.3 Push power index — 0–100, unitless

Peak-to-trough amplitude of the accelerometer magnitude during the push phase,
normalised against a rolling maximum to a 0–100 index.

**This is not power in watts and the UI must never present it as such.** A wrist
accelerometer cannot measure mechanical power output. The index is meaningful for
comparison within and between your own sessions, and meaningless as an absolute
physical quantity. Label it "Push" or "Push Idx", never "Power" or "W".

### 7.4 Left/right symmetry — percent, 50 is balanced

Consecutive detected pushes are assumed to alternate legs. Compare the mean
amplitude of odd-indexed against even-indexed pushes and report the balance as a
percentage where 50 is symmetric.

**This metric carries a kill criterion.** It is the least reliable of the four:
it depends on push detection being not merely accurate in count but correct in
alternation, from a single sensor on a swinging arm whose motion is confounded
with the leg cycle.

> **Gate:** if odd/even classification matches ground-truth left/right below
> **70%** agreement across the validation runs, symmetry is cut from the app
> rather than shipped as a plausible-looking number that is actually noise.

The criterion is written down before the work starts, deliberately, so the
decision is made against evidence rather than against sunk cost.

---

## 8. FIT output

### 8.1 Fields

Standard fields — position, speed, distance, heart rate, laps, timestamps — are
produced by the recording session with no additional work.

Developer fields, all `UINT8`, written at most once per record:

| ID | Field | Scope | Units | Notes |
|---|---|---|---|---|
| 0 | `push_cadence` | record, 1 Hz | pushes/min | |
| 1 | `glide_ratio` | record, 1 Hz | percent | |
| 2 | `push_power` | record, 1 Hz | index | not watts |
| 3 | `symmetry` | record, 1 Hz | percent | 50 = balanced; omitted if cut per §7.4 |
| 4 | `avg_push_cadence` | session | pushes/min | |
| 5 | `max_push_cadence` | session | pushes/min | |
| 6 | `avg_glide_ratio` | session | percent | |
| 7 | `lap_avg_push_cadence` | lap | pushes/min | |

**Field IDs are frozen once a build reaches the store.** Reassigning an ID
silently reinterprets every previously recorded activity. New metrics take new
IDs; retired metrics leave their IDs permanently retired.

Units and display scale are declared in each field definition so Garmin Connect
renders labelled values rather than bare integers.

### 8.2 Raw data capture for algorithm development

Developer fields attach to FIT *records*, and records are written at
approximately 1 Hz. Raw 25 Hz accelerometer data cannot pass through them without
either declaring 75 separate fields or forcing a 25 Hz record rate — and forcing
the record rate is exactly what produced the memory failure described in §4.

The API that writes raw multi-Hz sensor data into a FIT file is
`SensorLogging.SensorLogger`. It is unusable in production for precisely the
memory reason above, and entirely adequate for a 20–30 minute labelled data run.

**Therefore:** `SensorLogger` is used for raw capture, in a debug build only,
guarded by the `(:debug_capture)` annotation, which the default jungle file
excludes at compile time. The raw-capture build requires a separate jungle file,
so forgetting a flag yields a safe build rather than a memory-exhausting one.
The release build contains none of it.

**Ground truth protocol.** The algorithm cannot be validated without knowing the
true push count, so data collection is a designed procedure, not an afterthought:

1. Film your legs with a phone for the duration of each run.
2. Press lap at the start of each segment to create a syncable marker in both
   the video and the FIT file.
3. Skate three segments of 2–3 minutes each at deliberately different cadences —
   slow and gliding, moderate, and fast and choppy.
4. Hand-count pushes from the video for each segment, recording left and right
   separately so §7.4's gate can be evaluated.
5. Prototype detection in Python against the parsed FIT. Port only the finished
   algorithm to Monkey C.

---

## 9. User interface

### 9.1 Data page

240 × 240 rectangular, full area usable.

```
┌────────────────────────────┐
│  ●GPS            ⏱ 00:42:17│   status strip + elapsed
├─────────────┬──────────────┤
│   SPEED     │   DISTANCE   │
│   24.3      │   12.84      │
├─────────────┼──────────────┤
│    HR       │  AVG SPEED   │   ← phase 2: PUSH CADENCE
│    148      │    21.7      │
└─────────────┴──────────────┘
```

Phase 2 replaces the average-speed cell with push cadence; average speed moves to
a second page.

Legibility governs every typographic choice. Large numerals from the
`NUMBER_HOT` font family, maximum contrast, no thin weights. The app is read at
speed, in motion, in direct tropical sun — density loses to readability in every
case where they conflict.

Persistent indicators: GPS fix quality, recording/paused state, and a low-battery
warning below 15%.

### 9.2 Pages

One data page in v1, implemented behind a page abstraction so that adding a
second page in phase 2 is additive rather than a restructure.

---

## 10. Settings

| Setting | Values | Default |
|---|---|---|
| Auto-lap | off / 1 km / 5 km / 1 mi / 5 mi | off |
| Auto-pause | on / off | on |
| Show metrics page | on / off (phase 2) | on |

Distance and speed units are **not** a setting. They are read from
`System.getDeviceSettings().distanceUnits`, so the app follows the watch's own
preference. Duplicating a system setting into an app setting is a way to make the
two disagree.

---

## 11. Error handling

The governing rule: **never lose a recording.** Save is the default path;
discard is always explicitly confirmed; no error path silently drops data.

| Condition | Behaviour |
|---|---|
| `createSession` returns null | Show an error, remain in IDLE, do not pretend to record |
| GPS not yet acquired | Allow starting; record without position and display a GPS-searching indicator |
| GPS lost mid-session | Continue recording; indicate lost fix; do not stop the session |
| Sensor registration fails | Continue the session with metrics unavailable; display dashes, not zeros |
| Low memory warning | Disable the sensor pipeline, keep the recording alive, surface a notice |
| Storage full on save | Report the failure explicitly and keep the session in `STOPPED_PENDING` |
| App exit while recording | Save the session in `onStop` |

Unavailable metrics display as dashes. A zero is a measurement; a dash is an
absence, and conflating them makes a broken sensor look like perfect stillness.

---

## 12. Testing

**Unit tests** — `(:test)` annotated tests over `StrideDetector` and
`MetricAccumulator`, driven by canned sample arrays including synthetic
known-cadence signals, a flat stationary signal, and a recorded real segment.
These modules are pure functions specifically so they can be tested without
hardware.

**Simulator** — activity data playback for integration testing of the session
lifecycle, plus every state machine transition in §6.2 exercised explicitly.

**Memory** — a simulator memory-profile check gates every build. Peak memory at
mid-session with GPS active and the pipeline running, against §4's budget.

**On-wrist checklist** — run before each release:

- Full session start → lap → pause → resume → lap → stop → save
- Discard path, including the confirmation
- Backlight timeout during recording
- Incoming notification during recording
- Session exceeding two hours without memory error
- Sync to Garmin Connect and verify sport type and every developer field

**Field testing** — two or three real skating sessions before any feature is
added on top. The simulator cannot show GPS drift through turns, screen
readability in direct sun, or whether the button placement works while moving.

---

## 13. Multi-device structure

v1 targets **Venu Sq Music** and **Venu Sq** — near-identical 240 × 240
rectangular devices.

The jungle file is written for multiple devices from the first commit, even
while it holds only two entries, and layout is computed rather than hardcoded
(§5.4). Adding a device later is then a jungle entry and possibly one geometry
branch, rather than a refactor of the view layer.

Candidate expansion targets, in rough priority order: Vivoactive 4 / 4S, Venu 2
/ 2S, Forerunner 245 / 745. Round-screen support requires one additional
`LayoutGeometry` branch and its own on-device legibility pass.

---

## 14. Build milestones

Revised from the original week-one plan, with the §8.2 correction folded in.

| Milestone | Contents | Gate |
|---|---|---|
| **M1 — Toolchain** | SDK, device profile, developer key, sideloaded hello-world | App launches on the wrist |
| **M2 — Session spike** | Sport constant verified; record → save → sync | Connect labels it inline skating |
| **M3 — Permissions and one screen** | Manifest permissions; static data page | Live speed, distance, HR on the wrist |
| **M4 — State machine** | §6.2 in full, with confirmation | Every transition tested |
| **M5 — Pipeline stub** | 25 Hz listener running, stub computation | **Peak memory measured against §4** |
| **M6 — Field test** | Two or three real sessions | Issues found are fixed before features are added |
| **M7 — Data collection** | Debug build, §8.2 protocol | Labelled dataset in hand |
| **M8 — Algorithm** | Python prototype → Monkey C port | §7.1 within 10% of ground truth |
| **M9 — Metrics live** | Four metrics on screen and in FIT | §7.4 gate evaluated and decided |

M5 is deliberately placed before the field test: the memory measurement is the
finding that can force a redesign, so it happens while the app is still small
enough to redesign cheaply.

---

## 15. Decisions and their reasons

| Decision | Reason |
|---|---|
| Watch app, not data field | No native inline skating profile; the app must own its recording session |
| `SensorDataListener`, not `SensorLogger`, in production | `SensorLogger` writes raw samples to FIT and exhausts RAM within hours |
| `SensorLogger` in the debug build | It is the only API that writes raw multi-Hz data, and 20-minute debug runs stay well inside the memory limit |
| Pipeline in v1 with stubbed metrics | Makes the memory ceiling a v1 measurement rather than a phase-2 surprise |
| Code-drawn layout | Multi-device expansion including round screens is on the roadmap |
| Units from system settings | An app-level unit setting can disagree with the watch |
| Symmetry has a written kill criterion | Decided against evidence rather than against sunk cost |
| Push power labelled as an index | A wrist accelerometer cannot measure watts |
