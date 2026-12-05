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
| Data page — STATS | [ ] | [ ] | [ ] | [ ] | [ ] |
| Data page — HEART | [ ] | [ ] | [ ] | [ ] | [ ] |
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

Expected: `Release isolation OK`. The release build records for real (§7);
the prototype never does.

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


## 8. STATS, HEART and units — pages-v2 spec

Prototype build. Running the unit tests resets the simulator's data-field
settings, so set them after testing, not before.

| # | Action | Expected | ✓ |
|---|---|---|---|
| 1 | Swipe through the pages | SKATE → STATS → HEART → SKATE; three page dots | [ ] |
| 2 | SKATE defaults | Speed big; Distance, HR, Time of day below | [ ] |
| 3 | STATS defaults | Top: MAX SPEED KM/H, PACE MIN/KM; bottom: AVG, LAP D, LAP | [ ] |
| 4 | HEART, scenario `normal`, recording | Band green or blue (zone 2–3), "ZONE n" over the HR; AVG HR, TOP HR below | [ ] |
| 5 | HEART, before START | Resting HR ~96: dark band, "ZONE 0", white text | [ ] |
| 6 | HEART, scenario `extremes` | Red band, "ZONE 5", 199 | [ ] |
| 7 | HEART, scenario `nulls` | Darkest band, "ZONE --", "--" | [ ] |
| 8 | ⚙ → Distance units | Row shows Kilometres; tap → Miles; tap → Kilometres | [ ] |
| 9 | Set Miles, back to Start, START | Units read MPH / MI / MIN/MI, values convert | [ ] |
| 10 | ⚙ → STATS page | Five rows: Top left, Top right, Left, Middle, Right | [ ] |
| 11 | Reset to defaults → Yes | Fields return to the defaults; units stay as chosen | [ ] |
| 12 | Phone app (or simulator settings editor) | One dropdown per slot (9) plus Distance units | [ ] |

## 9. Restyle — restyle spec §3

Prototype build, `venusq` then `venusqm`. Compare each page with the reference
image. Nothing may overlap anything else; the LAP banner is the one overlay.

| # | Action | Expected | ✓ |
|---|---|---|---|
| 1 | SKATE, recording | Cyan skate icon + SKATE; GPS dot just left of the time; cyan→green rule under the header | [ ] |
| 2 | SKATE hero | Italic speed, "KM/H" under it; dark-teal speed lines either side, never touching the number | [ ] |
| 3 | SKATE, scenario `extremes` | A wide value ("199.8"-wide) shows no speed lines; nothing clipped | [ ] |
| 4 | SKATE footer | Values on top; labels under them in colour (DIST cyan, HR red, CLOCK yellow); yellow dividers; cyan→yellow rule above | [ ] |
| 5 | STATS | Blue bars icon; multi-colour rules; orange top divider; `33.1` / MAX SPEED / KM/H style cells | [ ] |
| 6 | STATS with a no-unit field on top (⚙ → STATS → Top left → Lap time) | Value and LAP TIME centred, no third line | [ ] |
| 7 | HEART | Green heart icon; italic HR on the band; zone strip under the band, current zone outlined white | [ ] |
| 8 | HEART, scenario `nulls` and before START (zone 0) | Zone strip shows, no outline | [ ] |
| 9 | HEART footer | Red AVG HR / TOP HR, each after a small heart | [ ] |
| 10 | PAUSE; scenario `low-battery` | PAUSED / BAT n% replace the title in their colours; the icon stays | [ ] |
| 11 | Memory on `venusq` (File → View Memory), prototype build, SKATE recording 1 min | Peak noted here: ______ . An upper bound for the release build, as in §3; the italic font itself measures 2,664 bytes (`testHeroFontMemory`) | [ ] |

## 10. Auto-lap — auto-lap spec

**Simulator** (prototype build, scenario `normal`). The fake distance grows
by itself; watch LAP D on STATS.

| # | Action | Expected | ✓ |
|---|---|---|---|
| 1 | START; wait ~30 s without pressing | No laps | [ ] |
| 2 | Bottom button | LAP 1 banner and buzz; auto-lap is learning | [ ] |
| 3 | Bottom button again within a few metres | LAP 2; still no auto-lap (under 100 m) | [ ] |
| 4 | Wait until LAP D passes ~0.2 km, then bottom button | Banner reads AUTO 0.2x km (the learned loop) | [ ] |
| 5 | Wait one loop's distance | A LAP n banner and buzz with no press; LAP D restarts at 0 | [ ] |
| 6 | Press mid-loop | LAP n; the next auto lap comes one full loop after this press | [ ] |
| 7 | PAUSE for a while, then RESUME | No laps while paused; counting carries on after resume | [ ] |
| 8 | Miles (⚙ → Distance units), new session, repeat 2–4 | Banner reads AUTO … mi | [ ] |

**Outdoors** (release build, a known loop, e.g. a track):

| # | Action | Expected | ✓ |
|---|---|---|---|
| 9 | START; press at the start line; skate one loop; press at the line | AUTO <loop> banner; the loop roughly matches the track | [ ] |
| 10 | Skate 5 loops without pressing | 5 auto laps, each near the line; note how far off the 5th is: ______ m | [ ] |
| 11 | Press at the line | The next auto laps land near the line again | [ ] |
| 12 | Save; open Garmin Connect | Every lap (manual and auto) is listed with its distance | [ ] |

## 11. Satellites — satellites spec

**Release build, outdoors**, open sky. GPS fix needs to be outside; indoors
GPS SEARCHING is expected.

| # | Action | Expected | ✓ |
|---|---|---|---|
| 1 | ⚙ on the Start screen | A Satellites row reading GPS + GLONASS | [ ] |
| 2 | Tap it three times | GPS + Galileo, GPS only, GPS + GLONASS; back to Start | [ ] |
| 3 | Close and reopen the app | The choice is kept | [ ] |
| 4 | GPS + GLONASS: open the app, time to GPS READY | ______ s | [ ] |
| 5 | GPS only: same | ______ s (usually slower) | [ ] |
| 6 | GPS + Galileo: same | ______ s | [ ] |
| 7 | Change the choice on the Start screen while READY | It may drop to SEARCHING briefly, then READY again | [ ] |
| 8 | A short skate with the default | Speed and distance move; the saved activity has a track | [ ] |
