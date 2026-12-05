# Development Setup — Tools, Stack, and Environment

Companion to `2026-08-28-inline-skating-app-design.md`. Everything needed to go
from an empty directory to a signed app running on a Venu Sq Music.

---

## 1. Stack summary

| Layer | Choice |
|---|---|
| Language | Monkey C |
| Platform | Connect IQ System 5, API 3.3.1 |
| SDK | Connect IQ SDK 9.2 (via SDK Manager) |
| Editor | VS Code + Monkey C extension |
| Build | Monkey C compiler through VS Code tasks; `monkeyc` CLI for scripting |
| Formatter / optimiser | `markw65.prettier-extension-monkeyc` |
| Type checking | Strict, from the first commit |
| Testing | Monkey C `(:test)` unit tests; simulator playback |
| Algorithm prototyping | Python 3.11+ with NumPy, SciPy, Matplotlib |
| FIT parsing | `fitdecode` |
| VCS | git |

---

## 2. Prerequisites

### Java

The Connect IQ SDK Manager is a Java application. Install a JDK 11 or newer.

```bash
# Debian / Ubuntu / WSL
sudo apt update && sudo apt install -y openjdk-17-jdk
java -version
```

### Visual Studio Code

Install VS Code, then these two extensions:

| Extension | ID | Purpose |
|---|---|---|
| Monkey C | `garmin.monkey-c` | Official language support, build tasks, simulator integration |
| Prettier Extension for Monkey C | `markw65.prettier-extension-monkeyc` | Formatting, plus const/enum inlining and dead-code stripping |

```bash
code --install-extension garmin.monkey-c
code --install-extension markw65.prettier-extension-monkeyc
```

**Install the prettier extension on day one, not later.** Against a 128 KB
ceiling its size optimisations buy real headroom, and retrofitting a codebase
that grew without it means discovering the shortfall after the code exists.

---

## 3. Connect IQ SDK

1. Download the **SDK Manager** from
   <https://developer.garmin.com/connect-iq/sdk/> and sign in with a Garmin
   account.
2. In the SDK tab, install **SDK 9.2** and mark it active.
3. In the Devices tab, download **only** the device profiles you target:
   - Venu Sq Music
   - Venu Sq

   Downloading every profile is slow and wastes disk for no benefit. Add profiles
   when you add devices.
4. Confirm the SDK is on `PATH`:

```bash
which monkeyc monkeydo connectiq
monkeyc --version
```

If not found, add the SDK's `bin` directory to `PATH` in your shell profile:

```bash
echo 'export PATH="$HOME/.Garmin/ConnectIQ/Sdks/<sdk-version>/bin:$PATH"' >> ~/.bashrc
```

### WSL note

The SDK Manager and simulator are GUI applications. On WSL2 either run them
under WSLg, or install the SDK and VS Code on the Windows side and keep the repo
on the Windows filesystem so both can reach it. Device sideloading over USB is
simpler from Windows, since WSL does not see USB mass storage by default.

---

## 4. Developer key

Every Connect IQ app is signed with a developer key. **Losing it means you
cannot publish updates to an app already in the store under that identity.**

Generate it via the VS Code command palette — *Monkey C: Generate a Developer
Key* — or directly:

```bash
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER \
  -in developer_key.pem -out developer_key.der -nocrypt
```

Then, immediately and before writing any code:

- Back it up to **two** separate locations, at least one off-machine.
- Add `*.pem` and `*.der` to `.gitignore`. The key must never enter the repo.

```bash
printf '%s\n' '*.pem' '*.der' 'bin/' '*.prg' '*.iq' >> .gitignore
```

---

## 5. Project creation

Command palette → *Monkey C: New Project* → **Watch App** → select **Venu Sq
Music**. Then reconcile the generated skeleton with the design spec:

### `manifest.xml`

Set the minimum API level and declare permissions:

| Permission | Needed for |
|---|---|
| `Positioning` | GPS speed, distance, and position |
| `FitContributor` | Developer fields in the FIT file |
| `Sensor` | Accelerometer and heart rate |

Do **not** request `Communications` or `Background`. Nothing in this design uses
them, and unnecessary permissions are a store review liability.

### Jungle files

Two jungle files, so the release build cannot accidentally carry raw-capture
code.

`monkey.jungle` — the normal build, and the only one that ever ships:

```
project.manifest = manifest.xml

# Strip all raw sensor logging from every shipping build.
base.excludeAnnotations = debug_capture
```

`debug-capture.jungle` — used only for algorithm data collection:

```
project.manifest = manifest.xml

# No exclusions: SensorLogger code is compiled in.
base.excludeAnnotations =
```

The `(:debug_capture)` annotation guards all `SensorLogging.SensorLogger` code.
Because the exclusion lives in the default jungle, forgetting a flag produces a
*safe* build rather than a memory-exhausting one. See design spec §8.2.

Both files are written for multiple devices from the first commit, even while
they hold only two entries.

### Type checking

Set the strictest level from the first commit. In VS Code settings:

```json
{
  "monkeyC.typeCheckLevel": "Strict"
}
```

Equivalently, pass `-l 3` to `monkeyc`. Retrofitting types onto a
dynamically-typed codebase is miserable work; writing them from the start costs
nothing.

---

## 6. Build, run, sideload

### Simulator

```bash
connectiq                                    # start the simulator
monkeyc -f monkey.jungle -o bin/app.prg \
        -y developer_key.der -d venusqm -l 3
monkeydo bin/app.prg venusqm
```

Or use the VS Code build task, which wires all of this together.

### Sideload to the watch

The Venu Sq Music is a System 5 device, so it is **not** subject to the System 8
sideload signing requirement. Installing is a plain file copy.

Step-by-step, including the WSL-to-Windows copy, updating and removing:
[install-on-watch.md](install-on-watch.md).

1. Connect the watch by USB; it appears in Explorer as a drive or as a
   portable device.
2. Copy `bin/app.prg` to `GARMIN/APPS/` on the device.
3. Copy `bin/app.prg.debug.xml` to `GARMIN/APPS/LOGS/` so runtime errors can be
   resolved to source lines.
4. Eject and disconnect. The app appears in the activity list.

**Do this on day one, before writing any further code.** Confirming the
toolchain reaches the wrist is the cheapest possible time to discover it does
not.

### Reading crash logs

After a crash, `GARMIN/APPS/LOGS/CIQ_LOG.YAML` (older firmware:
`CIQ_LOG.TXT`) holds the stack trace. Paired with the `.prg.debug.xml` from the
same build, it resolves to source lines. Keep the debug XML for any build you
put on the watch — a trace against a mismatched build is worse than no trace.

---

## 7. Day-one verification checklist

The design spec carries three assumptions taken from forum reports rather than
from primary sources. Resolve them before building on them, and record the
answers in the spec.

- [ ] **API level.** Read the actual API level from the installed Venu Sq Music
      device profile. Set `minApiLevel` in the manifest to match.
- [ ] **Memory ceiling.** Read the app memory limit from the device profile, and
      confirm against the compiler's memory report on a real build.
- [ ] **Max accelerometer sample rate.** Call `Sensor.getMaxSampleRate()` in the
      simulator and on the device. The design assumes 25 Hz; if the device
      reports lower, the detector's constants change.
- [ ] **Sport constant.** Confirm whether the SDK expects
      `Activity.SPORT_INLINE_SKATING` or `ActivityRecording.SPORT_INLINE_SKATING`.
      The compiler answers this immediately.
- [ ] **Connect round-trip.** Record, save, sync, and confirm Garmin Connect
      labels the activity as inline skating and not "Other".

The last item is the highest-risk single unknown in the project. Resolve it
before any UI work exists to be thrown away.

---

## 8. Python toolchain for algorithm work

Used from milestone M7 onward, for parsing collected FIT files and prototyping
push detection before porting to Monkey C.

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install fitdecode numpy scipy matplotlib jupyterlab
```

| Package | Purpose |
|---|---|
| `fitdecode` | Parse FIT files, including developer fields and raw sensor records |
| `numpy` | Vectorised signal processing |
| `scipy` | Filtering (`scipy.signal.butter`, `filtfilt`) and peak detection (`find_peaks`) |
| `matplotlib` | Plot the accelerometer trace against hand-counted push markers |
| `jupyterlab` | Iterate on the detector interactively |

Add `.venv/` to `.gitignore`. Keep collected FIT files and the notebook in the
repo — the dataset is the ground truth every future change to the detector is
validated against, and it is not reproducible without going skating again.

Suggested layout:

```
analysis/
  data/           collected FIT files, one per labelled run
  ground_truth/   hand-counted push tallies per segment
  detector.ipynb  prototyping notebook
  detector.py     the algorithm, in the form that gets ported
```

---

## 9. Repository layout

```
inline-skating-app/
  manifest.xml
  monkey.jungle
  source/                 see design spec §5.1
  resources/
    drawables/
    fonts/
    strings/
    settings/
  tests/                  (:test) annotated unit tests
  analysis/               Python prototyping, see §8
  docs/
    2026-08-28-inline-skating-app-design.md
    development-setup.md
  .gitignore
```

---

## 10. Recurring commands

```bash
# Build for the simulator, strict type checking
monkeyc -f monkey.jungle -o bin/app.prg -y developer_key.der -d venusqm -l 3

# Build the debug-capture variant for data collection. Planned for the
# accelerometer sub-project; debug-capture.jungle does not exist yet.
monkeyc -f debug-capture.jungle -o bin/app-capture.prg -y developer_key.der \
        -d venusqm -l 3

# Build with unit tests compiled in. Tests need the fake data, so they build
# from prototype.jungle; monkey.jungle --unit-test does not compile.
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der \
        -d venusq -l 3 --unit-test

# Run unit tests in the simulator (exits 1 even on success; read PASSED)
monkeydo bin/test.prg venusq -t

# Build a store-ready package for all targeted devices
monkeyc -f monkey.jungle -o bin/app.iq -y developer_key.der -e -r
```

---

## 11. References

- Connect IQ SDK downloads and API documentation —
  <https://developer.garmin.com/connect-iq/sdk/>
- Connect IQ API reference —
  <https://developer.garmin.com/connect-iq/api-docs/>
- Connect IQ developer forum, the primary source for device-specific memory and
  sensor behaviour —
  <https://forums.garmin.com/developer/connect-iq/>
- FIT SDK, for understanding developer field encoding —
  <https://developer.garmin.com/fit/>

Forum threads are the practical source for device-specific limits, and also the
least reliable. Treat any number from a forum as a hypothesis to verify against
the device profile or the compiler, which is why §7 exists.
