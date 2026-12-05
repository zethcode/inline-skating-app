# Install on the watch

How to get the app onto a Venu Sq Music (or Venu Sq), update it, remove it,
and read a crash log. This is sideloading over USB: no store, no signing step
beyond the developer key every build already uses.

## 1. Pick the build

| Jungle file | Records? | Use it for |
|---|---|---|
| `monkey.jungle` | **Yes**: real GPS, HR, saved activities | Skating |
| `prototype.jungle` | No: fake data, nothing saved | Trying the screens on the wrist |

Never skate with the prototype; nothing it shows is real and nothing is saved.

## 2. Build

From the repo root, for the Music edition:

```bash
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3
```

For the non-Music Venu Sq, use `-d venusq`. A build for the wrong model
installs but does not appear on the watch.

This writes two files. Keep them together:

- `bin/app.prg`: the app.
- `bin/app.prg.debug.xml`: maps crash addresses to source lines. Only the one
  from the **same build** works, so keep it as long as that build is on the
  watch.

Optional, before installing: run the tests and the isolation check (README,
"Test").

## 3. Get the file to Windows (WSL only)

WSL cannot see the watch over USB, so the copy happens from Windows. Either:

- open the build folder in Windows Explorer:

  ```bash
  explorer.exe bin
  ```

- or copy the files somewhere on the Windows side:

  ```bash
  cp bin/app.prg bin/app.prg.debug.xml /mnt/c/Users/<you>/Desktop/
  ```

## 4. Copy it onto the watch

1. Connect the watch with its USB cable. If Garmin Express opens and starts
   syncing, let it finish or close it; it can hold the device.
2. Find the watch in Explorer. Depending on the model and the computer, it
   shows either as a **drive** or as a **device** under "This PC" (a portable
   device, where you browse into internal storage). Both work the same here.
3. Open `GARMIN\Apps` (the case may differ, e.g. `APPS`) and copy `app.prg`
   into it.
4. Eject the watch (drive: "Eject"; device: just wait for the copy to finish),
   then unplug.

The app shows up as **Inline Skate** in the watch's activity/app list after
the watch finishes processing the file, which can take a few seconds after
unplugging.

## 5. Update

Build again and copy the new `app.prg` over the old one, **with the same file
name**. Keep the new `.debug.xml` and retire the old one.

Saved settings (your data-field layout and units) stay across updates. An
upgrade from a version with fewer slots resets the layout to the defaults
once.

## 6. Settings

Change data fields, distance units and satellites on the watch: on the Start
screen, tap ⚙. Satellites (GPS + GLONASS by default, GPS + Galileo, or GPS
only) is the app's own setting; the watch's system satellite setting does not
apply to Connect IQ apps. A change restarts GPS on the Start screen. The phone settings page in Garmin Connect may not be available for a
sideloaded app; the watch menu covers everything it would.

## 7. Remove

Connect the watch and delete `app.prg` from `GARMIN\Apps`. Recorded
activities are ordinary Garmin activities and stay in Garmin Connect.

## 8. After a crash

If the app closes unexpectedly or shows the Connect IQ error icon:

1. Connect the watch and copy `GARMIN\Apps\LOGS\CIQ_LOG.YAML` (older firmware:
   `CIQ_LOG.TXT`) to the computer.
2. Read it alongside the `.prg.debug.xml` from the same build. The log's
   addresses resolve to file and line through that XML.

A log from one build read against another build's XML points at the wrong
lines; that is why each build's XML is kept.

## 9. If it does not appear

| Symptom | Check |
|---|---|
| Not in the app list | Built for the right model (`venusqm` vs `venusq`)? File inside `GARMIN\Apps`, not `GARMIN`? Unplugged properly? |
| Two copies in the list | Two `.prg` files in `GARMIN\Apps` with different names; delete one |
| Error icon on start | Section 8 |
| Screens show fake numbers | That is the prototype build; rebuild with `monkey.jungle` |

## 10. Store package (not needed for personal use)

A Connect IQ Store upload is an `.iq` file for all targeted devices:

```bash
monkeyc -f monkey.jungle -o bin/app.iq -y developer_key.der -e -r
```

Publishing needs a Garmin developer account and store review; this project
does not do that. Losing `developer_key.der` would make future store updates
impossible under the same app identity (see development-setup §4).
