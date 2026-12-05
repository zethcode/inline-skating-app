# Auto-lap by learned loop — Design

**Date:** 2026-12-05
**Builds on:** `docs/superpowers/specs/2026-12-05-real-recording-design.md`
(laps, recording) and `docs/superpowers/specs/2026-12-05-restyle-design.md`
(current screens)
**Status:** Agreed with the owner in brainstorming. This is the auto-lap half
of sub-project 2; auto-pause is not part of it.

Where this document and the earlier ones disagree, this one wins. It replaces
the original design's auto-lap setting (`docs/2026-08-28-inline-skating-app-design.md`
§10: off / 1 km / 5 km / 1 mi / 5 mi).

---

## 1. Intent

The owner skates loops. They want to press the bottom button at the start
line, skate one loop, press again at the start line, and from then on get a
lap automatically every time they have skated that distance.

### Owner decisions

| Question | Choice |
|---|---|
| How the auto-lap distance is chosen | **Learned**: the distance between the first two presses |
| A press while auto-lap is on | **Lap now and restart the count**: the next auto lap is one loop after the press; the loop stays as learned |
| Does the loop carry over to the next session | **No**, per session only; every session starts with auto-lap off |
| How "back at the start" is detected | **Distance** (approach A). Position-based detection (approach B) may replace it later |

### Success criteria

1. Two presses at least 100 m apart turn auto-lap on, using the distance
   between them as the loop.
2. With auto-lap on, a lap is recorded each time one loop is skated since the
   last lap's boundary. It is the same lap a press makes: in the recording,
   the lap count, the lap fields, the buzz and the banner.
3. Firing up to a second late never adds up: each auto-lap boundary is the
   previous boundary plus one loop.
4. Nothing fires while paused, before auto-lap is on, or without a distance
   reading.
5. Nothing else changes: no new setting, no new property, the same recording
   calls.

---

## 2. Behaviour

Auto-lap has three states, kept per session.

| State | Bottom button (recording) | Each tick (recording) |
|---|---|---|
| **Off** (session start) | Lap. Learning starts at this press's distance. → Learning | — |
| **Learning** | Lap. If the distance since the learning start is ≥ 100 m, it becomes the loop. → On. Otherwise learning restarts at this press | — |
| **On** | Lap. Next boundary = this press's distance + loop | If distance ≥ next boundary: lap, then next boundary += loop |

- **Minimum loop: 100 m.** Two presses closer together than that (a double
  press, or no GPS movement) are two ordinary laps, and the second one
  becomes the new learning start.
- **No distance reading** (GPS lost, `distance` null):
  - a press in Off or Learning is still a lap, but cannot start or finish
    learning. The state stays as it was, and a learning start is kept.
  - a press in On is a lap. The boundary keeps its old value, because there is
    no position to re-sync to.
  - ticks fire nothing.
- **Paused:** ticks don't check. The distance doesn't grow while paused, so
  counting carries on after resume. Presses while paused open the Paused
  menu, as today.
- **Catching up:** at most one auto lap fires per tick. If the distance jumps
  past two boundaries at once (GPS catching up), the next tick fires the next
  one.
- **Session reset:** a new session begins in Off. Each session is a new app
  launch (Save and Discard exit the app), so a new model, so a new `AutoLap`.

### Feedback

- Every lap, manual or auto, buzzes as a manual lap does today (75 %, 250 ms)
  and shows the banner for 2 s.
- Banner text:
  - "LAP n" normally;
  - "AUTO" + the loop distance, from the press that turns auto-lap on
    (e.g. "AUTO 0.41 km", or "mi" in miles). It uses the same number format
    as the distance fields (`Format.distance`) and the existing `UnitKm` /
    `UnitMi` strings.

---

## 3. Design

### 3.1 `AutoLap` (new, `source/session/AutoLap.mc`)

A pure class: `Toybox.Lang` only, no sensors or screen.

```
class AutoLap {
    const MIN_LOOP_M = 100.0;
    const OFF = 0; const LEARNING = 1; const ON = 2;
    function state() as Number
    function loopM() as Float?          // null until On
    function onManualLap(distanceM as Float?) as Boolean   // true: this press turned it On
    function due(distanceM as Float?) as Boolean            // On and distance ≥ boundary
    function onAutoLap() as Void        // boundary += loop
}
```

Only `due` knows what "back at the start" means, so a position-based version
would replace `due` and leave the rest alone.

### 3.2 `AppModel`

- Owns an `AutoLap`, created with the model. No reset on `EV_START` is
  needed: Save and Discard exit the app, so every session has a new model.
- Manual and auto laps share one private lap routine (today's `EV_LAP`
  branch). It reads the boundary distance, resets the lap fields, and counts
  the lap.
- `send(EV_LAP)` is the button's path. After the shared routine, it calls
  `onManualLap(distance)` with the distance read at the press.
- `tick()` now returns `Boolean`: true when it recorded an auto lap. It checks
  `due` only while recording, after filling the snapshot. When due, it hands
  `EV_LAP` to the controller directly, not through `send`, so the recorder's
  `addLap()` runs exactly as for a press but `onManualLap` does not. Then it
  runs the shared routine and calls `onAutoLap()`.
- Banner: `markLap(nowMs)` stays. The model also exposes what the banner
  says: the lap number, or the learned loop for the press that turned
  auto-lap on.

### 3.3 Buzz

The buzz moves from `DataDelegate` into one helper (`Feedback.lap()`), called
by the delegate after a manual lap and by `InlineSkateApp.onTick` when
`tick()` reports an auto lap. The tick then also calls `markLap`.

### 3.4 Unchanged

Recording calls (`GarminRecorder.addLap`), the controller and session state
machine, settings and properties, the ⚙ menu, the pages and their geometry,
and release isolation. The fake data's distance already grows, so the
prototype shows auto-lap in the simulator.

---

## 4. Testing

**Unit (`AutoLap`):**
- Off → Learning → On with a 412 m loop; `loopM` is 412.
- A second press under 100 m keeps Learning and restarts it at that press.
- `due` is false in Off and Learning, false below the boundary, and true at
  and above it.
- Lateness doesn't compound: after `onAutoLap` the boundary is
  previous + loop, not the lap's actual distance.
- A press in On re-syncs: boundary = press + loop.
- Null distance: a press never changes state, and `due` is false.

**Model** (a source whose distance the test sets):
- press, 412 m, press, then 412 m more: the tick returns true and the lap
  count goes up by one; the next boundary is at 1236 m.
- No auto lap while paused, even past the boundary.
- A new session starts Off.
- The banner says AUTO with the loop after the arming press, and LAP n
  otherwise.

**Fit:** "AUTO 99.99 km" and "AUTO 99.99 mi" fit the banner in `Fonts.MENU`
within the hero width.

**Render:** a data page with the AUTO banner showing.

**Walkthrough:** a new section in `docs/prototype-walkthrough.md`: prototype
in the simulator, then the release build outdoors on a known loop. Do the
auto laps land near the start line, and does a press re-sync them?

---

## 5. Decisions taken on the owner's behalf

| Decision | Reason | Cost if wrong |
|---|---|---|
| Minimum loop 100 m | Stops a double press from lapping every few metres; any real loop is longer | A constant |
| Boundary carries over (previous + loop) | One-second ticks would otherwise make every lap up to ~8 m long | — |
| One auto lap per tick at most | A GPS jump should not record two zero-length laps in the same second | — |
| A press without distance keeps state; in On it keeps the old boundary | There is no position to learn or re-sync from | The owner presses again once GPS is back |
| Arming banner "AUTO <loop>" | The owner needs to know the second press was understood | A string |
| Auto laps buzz like manual ones | The owner needs to notice a lap without looking | A second vibe profile |
