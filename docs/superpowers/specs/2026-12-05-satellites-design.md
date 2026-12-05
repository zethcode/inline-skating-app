# Satellites setting — Design

**Date:** 2026-12-05
**Builds on:** `docs/superpowers/specs/2026-12-05-real-recording-design.md`
(live GPS), `docs/superpowers/specs/2026-12-05-pages-v2-design.md` §3 (the
distance-units app setting, the pattern this follows)
**Status:** Agreed with the owner: a configurable setting, default
GPS + GLONASS.

---

## 1. Intent

The release build turns GPS on with `LOCATION_CONTINUOUS` and nothing else,
so it uses GPS only. The watch's own satellite setting applies to native
activities, not to a Connect IQ app. The owner wants to choose, as the
watch's own activities allow:

| Choice | Value | Note |
|---|---|---|
| GPS only | 0 | Today's behaviour; longest battery |
| **GPS + GLONASS** (default) | 1 | Faster fix, more satellites; the pair most used by Connect IQ apps |
| GPS + Galileo | 2 | Similar benefit |

All three together is not offered: some devices reject that constellation
combination with an exception.

### Success criteria

1. The choice is an app setting, editable on the watch (⚙ on the Start
   screen) and in the phone settings, stored like distance units.
2. GPS is requested with the chosen systems in whatever form the watch's
   Connect IQ version accepts. The Venu Sq ships with 3.3.6 on some part
   numbers and 3.3.1 on others.
3. If the request is refused, GPS still runs (GPS only). The app never
   crashes or stays without GPS because of this setting.
4. A change made on the Start screen takes effect right away; a change
   during a session takes effect at the next Start screen.
5. Nothing else changes: screens, recording, other settings.

---

## 2. Behaviour

- **Stored:** property `Satellites` (number), default 1. Anything that is not
  0, 1 or 2 reads as the default.
- **Watch menu:** a "Satellites" row in the ⚙ root menu, under "Distance
  units", with the current choice as its sublabel. A tap cycles GPS + GLONASS
  → GPS + Galileo → GPS only → GPS + GLONASS, like the units row toggles.
  "Reset to defaults" stays about data fields only.
- **Phone:** a list setting with the three choices.
- **Request:** on Connect IQ 3.3.6 or later, if the watch reports support
  for the matching `CONFIGURATION_*` (`Position.hasConfigurationSupport`),
  the request uses `:configuration`. Otherwise it uses `:constellations`
  (3.2.0 and later). Both with `:acquisitionType => LOCATION_CONTINUOUS`.
- **Fallback:** if `enableLocationEvents` throws, it is called again with plain
  `LOCATION_CONTINUOUS` (GPS only).
  On the 3.3.1 firmware `hasConfigurationSupport` does not exist, so the
  request uses `:constellations`; the `CONFIGURATION_*` values are compile-time
  constants and cost nothing there. Checked in the simulator: the release
  build on `venusqm` takes the `:configuration` path for GPS + GLONASS.
- **When it applies:** GPS starts on app start with the stored choice, as
  today. When the Start screen is shown again (back from the ⚙ menu), and
  when phone settings change while no session has started, GPS is
  restarted only if the choice differs from the one running. Once a session
  has started, the running choice stays until the app closes.

---

## 3. Design

### 3.1 `Satellites` (new, `source/session/Satellites.mc`)

A module with no annotation (used by the menu in both builds and by
`LiveSource` in the release build):

```
module Satellites {
    const KEY = "Satellites";
    const GPS = 0; const GPS_GLONASS = 1; const GPS_GALILEO = 2;
    const DEFAULT = GPS_GLONASS;
    function fromRaw(raw as Object?) as Number      // invalid → DEFAULT
    function read() as Number
    function write(choice as Number) as Void
    function next(choice as Number) as Number       // the menu's cycle order
    function nameId(choice as Number) as ResourceId
    function configuration(choice as Number) as Position.Configuration
    function constellations(choice as Number) as Array<Position.Constellation>
    function options(choice as Number, useConfiguration as Boolean) as Dictionary
}
```

`options` is pure, so the request shape is unit-tested. Only
`LiveSource` decides `useConfiguration` (a runtime `has` check plus
`hasConfigurationSupport`) and calls `enableLocationEvents`.

### 3.2 `Source` and `LiveSource`

- `Source` gains `applySettings() as Void`, a no-op by default.
- `LiveSource.enable()` starts GPS through one private routine that
  remembers the choice it started. `applySettings()` restarts GPS through the
  same routine only if `Satellites.read()` differs.
- `StartView.onShow` calls `_model.source().applySettings()`.
  `InlineSkateApp.onSettingsChanged` calls it when the model is idle.

### 3.3 Menu

`FieldMenus` gains `ROOT_SATELLITES`, a row built from `Satellites.nameId`,
and `cycleSatellites(row)`, which saves `next(read())` and updates the
sublabel.

### 3.4 Unchanged

The recording calls, sport type, pages and geometry, the prototype's fake
GPS, and release isolation.

---

## 4. Testing

**Unit:**
- `fromRaw`: null, 0, 1, 2, an out-of-range number and a string.
- Round trip through `write`/`read`. "Reset to defaults" leaves it alone.
- `next` cycles through all three, starting from the default.
- `options` for each choice in both forms: acquisition type, then exactly one
  of `:configuration` / `:constellations`, holding the right values.

**Menu:** the root has the Satellites row with the current choice. Tapping it
three times cycles through all three and saves each one.

**Release build:** builds for both devices at `-l 3`; isolation check passes.

**Walkthrough** (owner, outdoors): from the Start screen, time to GPS READY with
each choice. The setting survives an app restart. Changing it on the Start
screen re-acquires.

---

## 5. Decisions taken on the owner's behalf

| Decision | Reason | Cost if wrong |
|---|---|---|
| No GPS + GLONASS + Galileo choice | Reported to throw on some devices | One more list entry later |
| Tap cycles the choice (no picker) | Same as the units row; three values | Two taps to go back one step |
| Fallback to GPS only on any exception | GPS must always run | The owner sees no sign that the choice was refused |
| No restart of GPS mid-session | Re-acquiring mid-skate would lose distance | A phone change mid-skate waits for the next session |
| No on-screen indicator of the systems in use | Keeps the screens unchanged | Owner checks the setting in the menu |
