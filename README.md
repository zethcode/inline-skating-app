# inline-skating-app

A Connect IQ watch app that records inline skating on a Garmin **Venu Sq Music**,
which has no native inline skating activity. Built for personal use.

Beyond speed, distance, and heart rate, the goal is technique metrics from the
wrist accelerometer: push cadence, glide ratio, a push index, and left/right
balance.

## Status

- **Done:** all screens, running in the simulator on fake data. These are the
  Start screen; three data pages — SKATE (one big value and three small),
  STATS (two medium and three small) and HEART (heart rate on a band coloured by
  HR zone); Paused (Resume / Save / Discard); the discard confirmation; and the
  saved summary.
- **Done:** choose what each data-page slot shows, from 19 fields (speed, pace,
  max speed, HR, HR zone, lap time, calories, time of day, technique metrics, and
  more). Change them on the watch (⚙ on the Start screen) or in the Garmin
  Connect phone app. Distance units are an app setting too: km by default,
  or miles.
- **Done:** a Satellites setting (⚙ on the Start screen): GPS + GLONASS by
  default, GPS + Galileo, or GPS only. The watch's own satellite setting
  does not apply to Connect IQ apps, so the app asks for these itself.
- **Done:** real recording in the release build — start, pause, lap, save,
  discard — with live speed, distance, heart rate, HR zone, calories and time
  of day. Sessions are recorded with the Inline Skating sport type; that
  Garmin Connect files them that way is checked in walkthrough §7.
- **Done:** the restyled pages: page icons, gradient rules, an italic hero
  number with speed lines, colour-coded labels, and a zone strip on HEART.
- **Done:** auto-lap by a learned loop: press the bottom button at the start
  line, skate one loop, press again, and a lap is recorded every loop from
  then on. A press re-syncs it to the line. Any two presses 100 m or more
  apart turn it on, and it stays on until the session is saved or discarded.
- **Not yet:** auto-pause; the technique metrics (push cadence,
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
| Bottom button | Lap. Two presses one loop apart (100 m or more) turn on auto-lap for that loop |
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

The test build shares the prototype's saved settings in the simulator, so
running the tests resets the simulator's data-field choices to the defaults.

To confirm no fake-data code reaches a release build:

```bash
./tools/check-release-isolation.sh
```

## Put it on the watch

Build the release version for the Music edition. It records for real:

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

Then connect the watch by USB, copy `bin/app.prg` to `GARMIN/APPS/`, and eject.
Use `-d venusq` for the non-Music Venu Sq.

To try the screens on the wrist with fake data instead, build
`prototype.jungle` the same way. The prototype records nothing, so don't use
it for a real skate.

Full steps, including copying from WSL, updating, removing and crash logs:
[docs/install-on-watch.md](docs/install-on-watch.md).

## The hero font

The big italic numbers are a bitmap font generated from Roboto Condensed
ExtraBold Italic (SIL Open Font License; `resources/fonts/OFL.txt`). Only the
generated `heroItalic.fnt` and `heroItalic.png` are committed, not the TTF.
To regenerate, download the TTF to a scratch folder outside the repo, then:

```bash
.venv/bin/python -I tools/make_bmfont.py /path/to/RobotoCondensed-Italic.ttf resources/fonts heroItalic 92 "ExtraBold Italic"
```

The source is
`https://github.com/google/fonts/raw/main/ofl/robotocondensed/RobotoCondensed-Italic%5Bwght%5D.ttf`.
The script needs Pillow (`python3 -m venv .venv && .venv/bin/pip install pillow`). It prints the ink overhang; if that changes, update
`Fonts.HERO_INK_LEFT` and `HERO_INK_RIGHT` and rerun the tests.

## Project layout

```
source/      app code: session state, views, delegates, fake data
tests/       unit tests (run in the simulator)
resources/   strings, the launcher icon, and the hero font (fonts/)
resources-prototype/   settings that only the prototype build includes
tools/       icon and font generators, release isolation check
docs/        design spec, setup guide, walkthrough, plans
```

## Docs

- [Design spec](docs/2026-08-28-inline-skating-app-design.md) and the
  [views-first addendum](docs/superpowers/specs/2026-12-04-views-first-prototype-design.md)
- [Development setup](docs/development-setup.md)
- [Install on the watch](docs/install-on-watch.md)
- [Prototype walkthrough checklist](docs/prototype-walkthrough.md)
