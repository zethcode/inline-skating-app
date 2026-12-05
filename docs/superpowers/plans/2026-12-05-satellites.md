# Satellites Setting Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Satellites app setting (GPS + GLONASS by default, GPS + Galileo, GPS only), on the watch's ⚙ menu and the phone, that the release build uses when it turns GPS on, with a GPS-only fallback.

**Architecture:** A `Satellites` module (no annotation) stores the choice and builds the `enableLocationEvents` request as a pure function: `:configuration` on Connect IQ 3.3.6+ where supported, `:constellations` otherwise. `LiveSource` starts GPS through one routine that remembers the running choice; `Source.applySettings()` (no-op by default) restarts GPS only when the choice changed, and is called from the Start screen's `onShow` and from `AppModel.settingsChanged()` while idle.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0, strict typing (`-l 3`), `(:test)` unit tests via `monkeydo -t`.

**Spec:** `docs/superpowers/specs/2026-12-05-satellites-design.md` (§5 lists decisions taken on the owner's behalf).

**Pre-verified:** every code block was compiled at `-l 3` for `venusq` and `venusqm` under both jungles, stage by stage, with the test counts below and the release isolation check (2026-12-05). The release build was also run in the simulator on `venusqm` with a temporary trace: it requested GPS + GLONASS through `:configuration` without an exception. The plan text itself was then replayed onto a clean checkout and rechecked.

## Global Constraints

- Devices `venusqm`, `venusq`; API 3.3.x (some Venu Sq part numbers report 3.3.1, others 3.3.6); strict typing; permissions unchanged.
- Property `Satellites`: 0 GPS only, 1 GPS + GLONASS (default), 2 GPS + Galileo; anything else reads as 1.
- Never all three systems together. GPS must always run: any exception from the request falls back to plain `LOCATION_CONTINUOUS`.
- GPS is never restarted once a session has started.
- "Reset to defaults" stays data fields only. No other screen changes.

## Review Focus

1. **The 3.3.1 firmware** (no `hasConfigurationSupport`): the request must take the `:constellations` path and never call the missing function. Pinned only by code (`Position has :hasConfigurationSupport`) and `testSatellitesRequestByConstellations`; the simulator runs 3.3.6.
2. **A refused request** must leave GPS running (GPS only), not off. Not unit-testable (`LiveSource` is release-only); check the `try`/`catch` in `_startGps`.
3. **A phone edit mid-session** must not restart GPS. Pinned by `testSettingsChangeAppliesSatellitesOnlyBeforeASession`.
4. **Returning to the Start screen with the same choice** must not restart GPS (it would drop a fix). Check `LiveSource.applySettings`.
5. **Garbage in the property** must read as the default. Pinned by `testSatellitesReadDefaultUnlessValid`.

## Conventions used in every task

Simulator running (`pgrep -x simulator`; start it in its **own** command with `(setsid nohup ~/.local/bin/ciq-sim >/dev/null 2>&1 &)` and wait ~20 s). Never `pkill -f`.

The test run:

```bash
monkeyc -f prototype.jungle -o bin/test.prg -y developer_key.der -d venusq -l 3 --unit-test
timeout 300 monkeydo bin/test.prg venusq -t 2>&1 | grep -E "^test.*(FAIL|ERROR)|PASSED|FAILED"
```

Success is `PASSED (passed=N, failed=0, errors=0)`; `monkeydo -t` exits 1 even on success, and the first run after a build can print nothing (run it again). The suite starts at 177. Before each commit, also build all four combinations and check release isolation:

```bash
for j in prototype monkey; do for d in venusq venusqm; do
  monkeyc -f $j.jungle -o bin/$j-$d.prg -y developer_key.der -d $d -l 3 > /dev/null || echo "FAIL $j $d"
done; done
./tools/check-release-isolation.sh
```

Expected: no `FAIL` lines, then `Release isolation OK`. "Replace `path` entirely" means overwrite the file with the block shown; "In `path`, replace … with …" is an exact, unique text replacement.

---
## Task 1: The `Satellites` setting and its request

**Files:**
- Create: `source/session/Satellites.mc`
- Modify: `resources/strings/strings.xml`, `resources/properties/properties.xml`
- Test: `tests/SatellitesTest.mc` (new)

**Interfaces:**
- Produces: `module Satellites` with `KEY`, `GPS` (0), `GPS_GLONASS` (1), `GPS_GALILEO` (2), `DEFAULT`; `typedef Request`; `fromRaw(raw as Object?) as Number`; `read() as Number`; `write(choice as Number) as Void`; `next(choice as Number) as Number`; `nameId(choice as Number) as ResourceId`; `configuration(choice) as Position.Configuration`; `constellations(choice) as Array<Position.Constellation>`; `options(choice as Number, useConfiguration as Boolean) as Request`. Strings `SettingSatellites`, `SatellitesGps`, `SatellitesGlonass`, `SatellitesGalileo`; property `Satellites` (default 1).

- [ ] **Step 1: Write the failing tests**

Create `tests/SatellitesTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Position;
import Toybox.Test;
import Toybox.WatchUi;

// The satellites setting (satellites spec §2, §3.1).

(:test)
function testSatellitesReadDefaultUnlessValid(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Satellites.DEFAULT, Satellites.GPS_GLONASS);
    TestSupport.assertEq(Satellites.fromRaw(null), Satellites.GPS_GLONASS);   // never set
    TestSupport.assertEq(Satellites.fromRaw(0), Satellites.GPS);
    TestSupport.assertEq(Satellites.fromRaw(1), Satellites.GPS_GLONASS);
    TestSupport.assertEq(Satellites.fromRaw(2), Satellites.GPS_GALILEO);
    TestSupport.assertEq(Satellites.fromRaw(3), Satellites.GPS_GLONASS);      // unknown
    TestSupport.assertEq(Satellites.fromRaw(-1), Satellites.GPS_GLONASS);
    TestSupport.assertEq(Satellites.fromRaw("1"), Satellites.GPS_GLONASS);    // wrong type
    return true;
}

(:test)
function testSatellitesRoundTripAndSurviveReset(logger as Test.Logger) as Boolean {
    Satellites.write(Satellites.GPS_GALILEO);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS_GALILEO);
    FieldSettings.resetDefaults();                    // data fields only
    TestSupport.assertEq(Satellites.read(), Satellites.GPS_GALILEO);
    Satellites.write(Satellites.GPS);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS);
    Satellites.write(Satellites.DEFAULT);
    return true;
}

(:test)
function testSatellitesCycleThroughAllThree(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Satellites.next(Satellites.GPS_GLONASS), Satellites.GPS_GALILEO);
    TestSupport.assertEq(Satellites.next(Satellites.GPS_GALILEO), Satellites.GPS);
    TestSupport.assertEq(Satellites.next(Satellites.GPS), Satellites.GPS_GLONASS);
    return true;
}

(:test)
function testSatellitesRequestByConfiguration(logger as Test.Logger) as Boolean {
    // Connect IQ 3.3.6+: one :configuration value, no :constellations.
    var expected = [Position.CONFIGURATION_GPS, Position.CONFIGURATION_GPS_GLONASS,
        Position.CONFIGURATION_GPS_GALILEO] as Array<Number>;
    for (var c = 0; c < 3; c += 1) {
        var o = Satellites.options(c, true);
        TestSupport.assertEq(o[:acquisitionType], Position.LOCATION_CONTINUOUS);
        TestSupport.assertEq(o[:configuration], expected[c]);
        Test.assert(!o.hasKey(:constellations));
        TestSupport.assertEq(o.size(), 2);
    }
    return true;
}

(:test)
function testSatellitesRequestByConstellations(logger as Test.Logger) as Boolean {
    // Connect IQ 3.2 to 3.3.5: an array of constellations, GPS first.
    var expected = [
        [Position.CONSTELLATION_GPS],
        [Position.CONSTELLATION_GPS, Position.CONSTELLATION_GLONASS],
        [Position.CONSTELLATION_GPS, Position.CONSTELLATION_GALILEO]
    ] as Array<Array<Number>>;
    for (var c = 0; c < 3; c += 1) {
        var o = Satellites.options(c, false);
        TestSupport.assertEq(o[:acquisitionType], Position.LOCATION_CONTINUOUS);
        Test.assert(!o.hasKey(:configuration));
        TestSupport.assertEq(o.size(), 2);
        var got = o[:constellations] as Array<Number>;
        TestSupport.assertEq(got.size(), expected[c].size());
        for (var i = 0; i < got.size(); i += 1) {
            TestSupport.assertEq(got[i], expected[c][i]);
        }
    }
    return true;
}

(:test)
function testSatellitesNamesAreDistinct(logger as Test.Logger) as Boolean {
    var a = WatchUi.loadResource(Satellites.nameId(Satellites.GPS)) as String;
    var b = WatchUi.loadResource(Satellites.nameId(Satellites.GPS_GLONASS)) as String;
    var c = WatchUi.loadResource(Satellites.nameId(Satellites.GPS_GALILEO)) as String;
    TestSupport.assertEq(a, "GPS only");
    TestSupport.assertEq(b, "GPS + GLONASS");
    TestSupport.assertEq(c, "GPS + Galileo");
    return true;
}
```

- [ ] **Step 2: Run them to make sure they fail**

Run the test run. Expected: the build fails with `Undefined symbol ':Satellites'`.

- [ ] **Step 3: Implement**

Create `source/session/Satellites.mc`:

```monkeyc
import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;

// Which satellite systems GPS uses (satellites spec). An app setting like
// distance units: the watch's own satellite setting applies to native
// activities, not to this app. The menu uses it in both builds; only
// LiveSource turns GPS on with it.
module Satellites {

    const KEY = "Satellites";

    const GPS         = 0;
    const GPS_GLONASS = 1;
    const GPS_GALILEO = 2;
    const DEFAULT     = GPS_GLONASS;

    // Anything but 0, 1 or 2 reads as the default.
    function fromRaw(raw as Object?) as Number {
        if (raw instanceof Number && raw >= GPS && raw <= GPS_GALILEO) {
            return raw;
        }
        return DEFAULT;
    }

    function read() as Number {
        return fromRaw(FieldSettings.readRaw(KEY));
    }

    function write(choice as Number) as Void {
        Application.Properties.setValue(KEY, choice);
    }

    // The menu's tap order: the default first.
    function next(choice as Number) as Number {
        if (choice == GPS_GLONASS) { return GPS_GALILEO; }
        if (choice == GPS_GALILEO) { return GPS; }
        return GPS_GLONASS;
    }

    function nameId(choice as Number) as ResourceId {
        if (choice == GPS) { return Rez.Strings.SatellitesGps; }
        if (choice == GPS_GALILEO) { return Rez.Strings.SatellitesGalileo; }
        return Rez.Strings.SatellitesGlonass;
    }

    function configuration(choice as Number) as Position.Configuration {
        if (choice == GPS) { return Position.CONFIGURATION_GPS; }
        if (choice == GPS_GALILEO) { return Position.CONFIGURATION_GPS_GALILEO; }
        return Position.CONFIGURATION_GPS_GLONASS;
    }

    function constellations(choice as Number) as Array<Position.Constellation> {
        if (choice == GPS) {
            return [Position.CONSTELLATION_GPS] as Array<Position.Constellation>;
        }
        return [Position.CONSTELLATION_GPS,
            choice == GPS_GALILEO ? Position.CONSTELLATION_GALILEO : Position.CONSTELLATION_GLONASS
        ] as Array<Position.Constellation>;
    }

    // The enableLocationEvents request: `:configuration` on Connect IQ
    // 3.3.6+ where the watch supports it, `:constellations` otherwise.
    function options(choice as Number, useConfiguration as Boolean) as Dictionary<Symbol, Object> {
        if (useConfiguration) {
            return {
                :acquisitionType => Position.LOCATION_CONTINUOUS,
                :configuration   => configuration(choice)
            } as Dictionary<Symbol, Object>;
        }
        return {
            :acquisitionType => Position.LOCATION_CONTINUOUS,
            :constellations  => constellations(choice)
        } as Dictionary<Symbol, Object>;
    }
}
```

In `resources/strings/strings.xml`, replace:

```
    <string id="UnitsKm">Kilometres</string>
    <string id="UnitsMi">Miles</string>

    <!-- Shown by the release build until the real SessionController exists -->
```

with:

```
    <string id="UnitsKm">Kilometres</string>
    <string id="UnitsMi">Miles</string>
    <string id="SettingSatellites">Satellites</string>
    <string id="SatellitesGps">GPS only</string>
    <string id="SatellitesGlonass">GPS + GLONASS</string>
    <string id="SatellitesGalileo">GPS + Galileo</string>

    <!-- Shown by the release build until the real SessionController exists -->
```

In `resources/properties/properties.xml`, replace:

```
    <!-- 0 = km (default), 1 = miles; FieldSettings.UNITS_* -->
    <property id="DistanceUnits" type="number">0</property>
    <!-- FieldSettings.migrate(): 0 until the pages-v2 layout reset has run. -->
    <property id="LayoutVersion" type="number">0</property>
```

with:

```
    <!-- 0 = km (default), 1 = miles; FieldSettings.UNITS_* -->
    <property id="DistanceUnits" type="number">0</property>
    <!-- 0 = GPS only, 1 = GPS + GLONASS (default), 2 = GPS + Galileo; Satellites.* -->
    <property id="Satellites" type="number">1</property>
    <!-- FieldSettings.migrate(): 0 until the pages-v2 layout reset has run. -->
    <property id="LayoutVersion" type="number">0</property>
```

- [ ] **Step 4: Run the tests and make sure they pass**

Run the test run. Expected: `PASSED (passed=183, failed=0, errors=0)`. Then the four builds and isolation check.

- [ ] **Step 5: Commit**

```bash
git add source/session/Satellites.mc resources/strings/strings.xml resources/properties/properties.xml tests/SatellitesTest.mc
git commit -m "feat: Satellites setting and the GPS request it makes"
```

---
## Task 2: The menu row and the phone setting

**Files:**
- Modify: `source/ui/FieldMenus.mc`, `resources/settings/settings.xml`
- Test: `tests/MenuTest.mc` (replaced entirely)

**Interfaces:**
- Consumes: `Satellites` (Task 1).
- Produces: `FieldMenus.ROOT_SATELLITES` (4), the root row at index 3 (Reset moves to 4), `FieldMenus.cycleSatellites(row as WatchUi.MenuItem?) as Void`, `FieldMenus.satellitesName() as String`.

- [ ] **Step 1: Write the failing tests**

Replace `tests/MenuTest.mc` entirely:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// The watch menu's content and its effect on the saved slots. Opening and
// popping the menu views is covered by the simulator walkthrough.
(:test)
module MenuFixtures {
    function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function item(menu as WatchUi.Menu2, index as Number) as WatchUi.MenuItem {
        return menu.getItem(index) as WatchUi.MenuItem;
    }
}

(:test)
function testRootMenuHasBothPagesAndReset(logger as Test.Logger) as Boolean {
    var menu = FieldMenus.root();
    TestSupport.assertEq(MenuFixtures.item(menu, 0).getId(), FieldMenus.ROOT_PAGE0);
    TestSupport.assertEq(MenuFixtures.item(menu, 1).getId(), FieldMenus.ROOT_PAGE1);
    TestSupport.assertEq(MenuFixtures.item(menu, 2).getId(), FieldMenus.ROOT_UNITS);
    TestSupport.assertEq(MenuFixtures.item(menu, 3).getId(), FieldMenus.ROOT_SATELLITES);
    TestSupport.assertEq(MenuFixtures.item(menu, 4).getId(), FieldMenus.ROOT_RESET);
    TestSupport.assertEq(menu.getItem(5), null);
    return true;
}

(:test)
function testPageMenuShowsEachSlotsCurrentField(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var skate = FieldMenus.page(0);
    TestSupport.assertEq(MenuFixtures.item(skate, 0).getId(), 0);
    TestSupport.assertEq(MenuFixtures.item(skate, 0).getSubLabel(), "Speed");
    TestSupport.assertEq(MenuFixtures.item(skate, 3).getSubLabel(), "Time of day");
    var tech = FieldMenus.page(1);
    TestSupport.assertEq(MenuFixtures.item(tech, 0).getId(), 4);
    TestSupport.assertEq(MenuFixtures.item(tech, 0).getSubLabel(), "Max speed");
    TestSupport.assertEq(tech.getItem(5), null);
    return true;
}

(:test)
function testPickerListsEveryFieldAndMarksTheCurrentOne(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var picker = FieldMenus.picker(1);            // SKATE left: Distance
    var order = Fields.pickerOrder();
    var current = MenuFixtures.text(Rez.Strings.MenuCurrent);
    for (var i = 0; i < order.size(); i += 1) {
        var item = MenuFixtures.item(picker, i);
        TestSupport.assertEq(item.getId(), order[i]);
        if (order[i] == Fields.DISTANCE) {
            TestSupport.assertEq(item.getSubLabel(), current);
        } else {
            TestSupport.assertEq(item.getSubLabel(), null);
        }
    }
    TestSupport.assertEq(picker.getItem(order.size()), null);
    return true;
}

(:test)
function testChoosingAFieldSavesItAndUpdatesTheRow(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var row = MenuFixtures.item(FieldMenus.page(0), 1);
    FieldMenus.choose(1, Fields.PACE, row);
    TestSupport.assertEq(FieldSettings.read()[1], Fields.PACE);
    TestSupport.assertEq(row.getSubLabel(), "Pace");
    TestSupport.assertEq(FieldSettings.read()[0], Fields.SPEED);   // other slots untouched
    FieldSettings.resetDefaults();
    return true;
}

(:test)
function testResetNeedsAnExplicitYes(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    FieldSettings.write(0, Fields.PACE);
    var confirm = new ResetConfirmDelegate();
    confirm.onResponse(WatchUi.CONFIRM_NO);
    TestSupport.assertEq(FieldSettings.read()[0], Fields.PACE);
    confirm.onResponse(WatchUi.CONFIRM_YES);
    TestSupport.assertEq(FieldSettings.read()[0], Fields.SPEED);
    return true;
}

(:test)
function testGearHitArea(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Start(240, 240);
    TestSupport.assertEq(g.gearX, 30);
    TestSupport.assertEq(g.gearY, 55);
    Test.assert(g.gearHit(30, 55));
    Test.assert(g.gearHit(0, 0));
    Test.assert(!g.gearHit(200, 55));     // the START hint side
    Test.assert(!g.gearHit(30, 150));     // the middle of the screen
    return true;
}

(:test)
function testStartViewGearNeedsLayout(logger as Test.Logger) as Boolean {
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    var view = new StartView(m);
    Test.assert(!view.gearHit(30, 55));   // before onLayout
    view.onLayout(new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc());
    Test.assert(view.gearHit(30, 55));
    return true;
}

(:test)
function testUnitsRowShowsAndTogglesTheChoice(logger as Test.Logger) as Boolean {
    FieldSettings.setStatute(false);
    var row = MenuFixtures.item(FieldMenus.root(), 2);
    TestSupport.assertEq(row.getSubLabel(), "Kilometres");
    FieldMenus.toggleUnits(row);
    Test.assert(FieldSettings.statute());
    TestSupport.assertEq(row.getSubLabel(), "Miles");
    FieldMenus.toggleUnits(row);
    Test.assert(!FieldSettings.statute());
    TestSupport.assertEq(row.getSubLabel(), "Kilometres");
    return true;
}

(:test)
function testSatellitesRowShowsAndCyclesTheChoice(logger as Test.Logger) as Boolean {
    // Satellites spec §2: a tap cycles GLONASS -> Galileo -> GPS only -> GLONASS.
    Satellites.write(Satellites.DEFAULT);
    var row = MenuFixtures.item(FieldMenus.root(), 3);
    TestSupport.assertEq(row.getSubLabel(), "GPS + GLONASS");
    FieldMenus.cycleSatellites(row);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS_GALILEO);
    TestSupport.assertEq(row.getSubLabel(), "GPS + Galileo");
    FieldMenus.cycleSatellites(row);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS);
    TestSupport.assertEq(row.getSubLabel(), "GPS only");
    FieldMenus.cycleSatellites(row);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS_GLONASS);
    TestSupport.assertEq(row.getSubLabel(), "GPS + GLONASS");
    return true;
}
```

- [ ] **Step 2: Run them to make sure they fail**

Run the test run. Expected: the build fails with `Undefined symbol ':ROOT_SATELLITES'` and `':cycleSatellites'`.

- [ ] **Step 3: Implement**

In `source/ui/FieldMenus.mc`, replace:

```
    const ROOT_RESET = 2;
    const ROOT_UNITS = 3;

    function root() as WatchUi.Menu2 {
```

with:

```
    const ROOT_RESET = 2;
    const ROOT_UNITS = 3;
    const ROOT_SATELLITES = 4;

    function root() as WatchUi.Menu2 {
```

In `source/ui/FieldMenus.mc`, replace:

```
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.PageStats, null, ROOT_PAGE1, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SettingDistanceUnits, unitsName(), ROOT_UNITS, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.MenuReset, null, ROOT_RESET, null));
        return menu;
```

with:

```
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.PageStats, null, ROOT_PAGE1, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SettingDistanceUnits, unitsName(), ROOT_UNITS, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SettingSatellites, satellitesName(), ROOT_SATELLITES, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.MenuReset, null, ROOT_RESET, null));
        return menu;
```

In `source/ui/FieldMenus.mc`, replace:

```
    }

    function name(fieldId as Number) as String {
        return WatchUi.loadResource(Fields.nameId(fieldId)) as String;
```

with:

```
    }

    // The next satellites choice (Satellites.next); the row's sublabel shows
    // it. GPS restarts with it when the Start screen is shown again
    // (satellites spec §2).
    function cycleSatellites(row as WatchUi.MenuItem?) as Void {
        Satellites.write(Satellites.next(Satellites.read()));
        if (row != null) {
            row.setSubLabel(satellitesName());
        }
    }

    function satellitesName() as String {
        return WatchUi.loadResource(Satellites.nameId(Satellites.read())) as String;
    }

    function name(fieldId as Number) as String {
        return WatchUi.loadResource(Fields.nameId(fieldId)) as String;
```

In `source/ui/FieldMenus.mc`, replace:

```
            return;
        }
        if (id == FieldMenus.ROOT_RESET) {
            var prompt = WatchUi.loadResource(Rez.Strings.ConfirmReset) as String;
```

with:

```
            return;
        }
        if (id == FieldMenus.ROOT_SATELLITES) {
            FieldMenus.cycleSatellites(item);
            WatchUi.requestUpdate();
            return;
        }
        if (id == FieldMenus.ROOT_RESET) {
            var prompt = WatchUi.loadResource(Rez.Strings.ConfirmReset) as String;
```

In `resources/settings/settings.xml`, replace:

```
        </settingConfig>
    </setting>
</settings>
```

with:

```
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.Satellites" title="@Strings.SettingSatellites">
        <settingConfig type="list">
            <listEntry value="1">@Strings.SatellitesGlonass</listEntry>
            <listEntry value="2">@Strings.SatellitesGalileo</listEntry>
            <listEntry value="0">@Strings.SatellitesGps</listEntry>
        </settingConfig>
    </setting>
</settings>
```

- [ ] **Step 4: Run the tests and make sure they pass**

Run the test run. Expected: `PASSED (passed=184, failed=0, errors=0)`. Then the four builds and isolation check.

- [ ] **Step 5: Commit**

```bash
git add source/ui/FieldMenus.mc resources/settings/settings.xml tests/MenuTest.mc
git commit -m "feat: Satellites row in the watch menu and the phone settings"
```

---
## Task 3: GPS starts and restarts with the choice

**Files:**
- Modify: `source/ui/Source.mc`, `source/ui/StartView.mc`, `source/AppModel.mc`, `source/ui/LiveSource.mc`
- Test: `tests/SatellitesWiringTest.mc` (new)

**Interfaces:**
- Consumes: `Satellites` (Task 1).
- Produces: `Source.applySettings() as Void` (no-op); `LiveSource.applySettings()` restarts GPS only when `Satellites.read()` differs from the running choice; `StartView.onShow` and `AppModel.settingsChanged()` (idle only) call it.

- [ ] **Step 1: Write the failing tests**

Create `tests/SatellitesWiringTest.mc`:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

// When GPS picks up a new satellites choice (satellites spec §2, §3.2).

(:test)
module SatellitesFixtures {
    // Counts applySettings() calls; otherwise an empty source.
    class CountingSource extends Source {
        var applied as Number = 0;

        function initialize() {
            Source.initialize();
        }

        function applySettings() as Void {
            applied += 1;
        }
    }
}

(:test)
function testSettingsChangeAppliesSatellitesOnlyBeforeASession(logger as Test.Logger) as Boolean {
    var src = new SatellitesFixtures.CountingSource();
    var m = new AppModel(new FakeController(), src);
    m.settingsChanged();
    TestSupport.assertEq(src.applied, 1);              // idle: GPS restarts if needed
    m.send(SessionState.EV_START);
    m.settingsChanged();
    TestSupport.assertEq(src.applied, 1);              // recording: no restart mid-skate
    return true;
}

(:test)
function testStartScreenAppliesSatellites(logger as Test.Logger) as Boolean {
    // Back from the ⚙ menu, the Start screen is shown again.
    var src = new SatellitesFixtures.CountingSource();
    var m = new AppModel(new FakeController(), src);
    var view = new StartView(m);
    view.onShow();
    TestSupport.assertEq(src.applied, 1);
    return true;
}

(:test)
function testBaseSourceApplySettingsIsANoOp(logger as Test.Logger) as Boolean {
    // The fake source has no GPS to restart; calling it changes nothing.
    var src = new FakeSource(Scenario.NORMAL, 1);
    src.applySettings();
    return true;
}
```

- [ ] **Step 2: Run them to make sure they fail**

Run the test run. Expected: the build fails with `Cannot find symbol ':applySettings' on type '$.FakeSource'`.

- [ ] **Step 3: Implement**

`LiveSource` is release-only, so its part is checked by the release builds, not by a unit test. The request is typed as `Satellites.Request`, which is what `enableLocationEvents` accepts at `-l 3`.

In `source/ui/Source.mc`, replace:

```
    function disable() as Void {
    }
}
```

with:

```
    function disable() as Void {
    }

    // Called when settings may have changed while no session runs (the
    // Start screen shown again, a phone edit). LiveSource restarts GPS here
    // if the satellites choice changed (satellites spec §3.2).
    function applySettings() as Void {
    }
}
```

In `source/ui/StartView.mc`, replace:

```
    function onShow() as Void {
        _model.reloadPages();
    }
```

with:

```
    function onShow() as Void {
        _model.reloadPages();
        _model.source().applySettings();   // satellites spec §2
    }
```

In `source/AppModel.mc`, replace:

```
        if (state() == SessionState.STATE_IDLE) {
            reloadPages();
        }
    }
```

with:

```
        if (state() == SessionState.STATE_IDLE) {
            reloadPages();
            _source.applySettings();
        }
    }
```

In `source/session/Satellites.mc`, replace:

```
    const KEY = "Satellites";

    const GPS         = 0;
    const GPS_GLONASS = 1;
```

with:

```
    const KEY = "Satellites";

    // The options enableLocationEvents takes (without :mode).
    typedef Request as {
        :acquisitionType as Position.LocationAcquisitionType,
        :constellations as Array<Position.Constellation>,
        :configuration as Position.Configuration
    };

    const GPS         = 0;
    const GPS_GLONASS = 1;
```

In `source/session/Satellites.mc`, replace:

```
    // The enableLocationEvents request: `:configuration` on Connect IQ
    // 3.3.6+ where the watch supports it, `:constellations` otherwise.
    function options(choice as Number, useConfiguration as Boolean) as Dictionary<Symbol, Object> {
        if (useConfiguration) {
            return {
                :acquisitionType => Position.LOCATION_CONTINUOUS,
                :configuration   => configuration(choice)
            } as Dictionary<Symbol, Object>;
        }
        return {
            :acquisitionType => Position.LOCATION_CONTINUOUS,
            :constellations  => constellations(choice)
        } as Dictionary<Symbol, Object>;
    }
}
```

with:

```
    // The enableLocationEvents request: `:configuration` on Connect IQ
    // 3.3.6+ where the watch supports it, `:constellations` otherwise.
    function options(choice as Number, useConfiguration as Boolean) as Request {
        if (useConfiguration) {
            return {
                :acquisitionType => Position.LOCATION_CONTINUOUS,
                :configuration   => configuration(choice)
            };
        }
        return {
            :acquisitionType => Position.LOCATION_CONTINUOUS,
            :constellations  => constellations(choice)
        };
    }
}
```

In `source/ui/LiveSource.mc`, replace:

```
    private var _readings as Readings;
    private var _zones    as Array<Number>? = null;

    function initialize() {
```

with:

```
    private var _readings as Readings;
    private var _zones    as Array<Number>? = null;
    private var _satellites as Number? = null;   // the choice GPS runs with

    function initialize() {
```

In `source/ui/LiveSource.mc`, replace:

```
    // GPS and HR start on the Start screen, so a fix is usually ready by START.
    function enable() as Void {
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, null);
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        try {
```

with:

```
    // GPS and HR start on the Start screen, so a fix is usually ready by START.
    function enable() as Void {
        _startGps();
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        try {
```

In `source/ui/LiveSource.mc`, replace:

```
    }

    function disable() as Void {
        Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
        Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
```

with:

```
    }

    // A new satellites choice restarts GPS; the same one leaves it alone.
    function applySettings() as Void {
        if (_satellites != null && Satellites.read() != _satellites) {
            _startGps();
        }
    }

    // GPS with the chosen satellite systems (satellites spec §2), in the form
    // this watch's Connect IQ accepts. If the request is refused, GPS only.
    private function _startGps() as Void {
        var choice = Satellites.read();
        var useConfiguration = (Position has :hasConfigurationSupport)
            && Position.hasConfigurationSupport(Satellites.configuration(choice));
        try {
            Position.enableLocationEvents(Satellites.options(choice, useConfiguration), null);
        } catch (e) {
            Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, null);
        }
        _satellites = choice;
    }

    function disable() as Void {
        _satellites = null;
        Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
        Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
```

- [ ] **Step 4: Run the tests and make sure they pass**

Run the test run. Expected: `PASSED (passed=187, failed=0, errors=0)`. Then the four builds and isolation check (the release builds compile `LiveSource`).

- [ ] **Step 5: Commit**

```bash
git add source/ui/Source.mc source/ui/StartView.mc source/AppModel.mc source/session/Satellites.mc source/ui/LiveSource.mc tests/SatellitesWiringTest.mc
git commit -m "feat: GPS starts with the chosen satellites and restarts when it changes"
```

---
## Task 4: Docs

**Files:**
- Modify: `README.md`, `docs/install-on-watch.md`, `docs/prototype-walkthrough.md`, `docs/superpowers/specs/2026-12-05-satellites-design.md`

- [ ] **Step 1: Edit the docs**

In `README.md`, replace:

```
  Connect phone app. Distance units are an app setting too: km by default,
  or miles.
- **Done:** real recording in the release build — start, pause, lap, save,
  discard — with live speed, distance, heart rate, HR zone, calories and time
```

with:

```
  Connect phone app. Distance units are an app setting too: km by default,
  or miles.
- **Done:** a Satellites setting (⚙ on the Start screen): GPS + GLONASS by
  default, GPS + Galileo, or GPS only. The watch's own satellite setting
  does not apply to Connect IQ apps, so the app asks for these itself.
- **Done:** real recording in the release build — start, pause, lap, save,
  discard — with live speed, distance, heart rate, HR zone, calories and time
```

In `docs/install-on-watch.md`, replace:

```
## 6. Settings

Change data fields and distance units on the watch: on the Start screen, tap
⚙. The phone settings page in Garmin Connect may not be available for a
sideloaded app; the watch menu covers everything it would.
```

with:

```
## 6. Settings

Change data fields, distance units and satellites on the watch: on the Start
screen, tap ⚙. Satellites (GPS + GLONASS by default, GPS + Galileo, or GPS
only) is the app's own setting; the watch's system satellite setting does not
apply to Connect IQ apps. A change restarts GPS on the Start screen. The phone settings page in Garmin Connect may not be available for a
sideloaded app; the watch menu covers everything it would.
```

In `docs/prototype-walkthrough.md`, replace:

```
| 11 | Press at the line | The next auto laps land near the line again | [ ] |
| 12 | Save; open Garmin Connect | Every lap (manual and auto) is listed with its distance | [ ] |
```

with:

```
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
```

In `docs/superpowers/specs/2026-12-05-satellites-design.md`, replace:

```
- **Fallback:** if `enableLocationEvents` throws, it is called again with plain
  `LOCATION_CONTINUOUS` (GPS only).
- **When it applies:** GPS starts on app start with the stored choice, as
  today. When the Start screen is shown again (back from the ⚙ menu), and
```

with:

```
- **Fallback:** if `enableLocationEvents` throws, it is called again with plain
  `LOCATION_CONTINUOUS` (GPS only).
  On the 3.3.1 firmware `hasConfigurationSupport` does not exist, so the
  request uses `:constellations`; the `CONFIGURATION_*` values are compile-time
  constants and cost nothing there. Checked in the simulator: the release
  build on `venusqm` takes the `:configuration` path for GPS + GLONASS.
- **When it applies:** GPS starts on app start with the stored choice, as
  today. When the Start screen is shown again (back from the ⚙ menu), and
```

- [ ] **Step 2: Check and commit**

Run the test run (187 passing) and the four builds. Then:

```bash
git add README.md docs/install-on-watch.md docs/prototype-walkthrough.md docs/superpowers/specs/2026-12-05-satellites-design.md
git commit -m "docs: satellites setting in README, install guide and walkthrough"
```

---

## Task 5: Walkthrough (human)

The owner runs `docs/prototype-walkthrough.md` §11 outdoors with the release build.

## What this plan deliberately does not cover

All three systems at once, multi-band (L1/L5, the Venu Sq has none), SatIQ, an on-screen indicator of the systems in use, and restarting GPS mid-session.
