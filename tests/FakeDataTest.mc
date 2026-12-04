import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Position;

(:test)
module FakeFixtures {
    function snapshotIn(state as Number) as Snapshot {
        var s = new Snapshot();
        s.state = state;
        return s;
    }

    function fillTimes(source as FakeSource, s as Snapshot, times as Number) as Void {
        for (var i = 0; i < times; i += 1) {
            source.fill(s);
        }
    }
}

(:test)
function testFakeControllerFollowsTheTable(logger as Test.Logger) as Boolean {
    var c = new FakeController();
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    Test.assert(c.handle(SessionState.EV_PAUSE));
    Test.assert(c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    TestSupport.assertEq(c.getLastError(), null);
    return true;
}

(:test)
function testFakeControllerRefusalKeepsState(logger as Test.Logger) as Boolean {
    var c = new FakeController();
    Test.assert(!c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.handle(SessionState.EV_START));
    Test.assert(!c.handle(SessionState.EV_DISCARD));   // must pause first
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testBaseControllerRefusesAndExplains(logger as Test.Logger) as Boolean {
    // What the release build ships until SessionController exists.
    var c = new Controller();
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.getLastError() != null);
    return true;
}

(:test)
function testBaseSourceReportsNothing(logger as Test.Logger) as Boolean {
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    s.heartRate = 150;
    new Source().fill(s);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testElapsedAdvancesOnlyWhileRecording(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 0);
    s.state = SessionState.STATE_RECORDING;
    FakeFixtures.fillTimes(source, s, 3);
    TestSupport.assertEq(s.elapsedMs, 3000);
    s.state = SessionState.STATE_PAUSED;
    FakeFixtures.fillTimes(source, s, 2);
    TestSupport.assertEq(s.elapsedMs, 3000);
    s.state = SessionState.STATE_RECORDING;
    s.autoPaused = true;
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 3000);
    return true;
}

(:test)
function testTenXTimeScale(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 10);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 2);
    TestSupport.assertEq(s.elapsedMs, 20000);
    return true;
}

(:test)
function testNormalHasValuesWhileRecording(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 3);
    // Lap values come from AppModel, not the source; everything else is filled.
    for (var id = 0; id < Fields.COUNT; id += 1) {
        if (id == Fields.LAP_TIME || id == Fields.LAP_DISTANCE || id == Fields.LAP_AVG_SPEED) {
            continue;
        }
        Test.assert(!Fields.value(id, s, false, true).equals(Format.PLACEHOLDER));
    }
    return true;
}

(:test)
function testIdleHasNoTechniqueValues(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.pushCadence, null);
    TestSupport.assertEq(s.symmetry, null);
    Test.assert(s.heartRate != null);
    return true;
}

(:test)
function testNullsLeavesEveryValueNull(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NULLS, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 3);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    TestSupport.assertEq(s.gpsQuality, null);
    TestSupport.assertEq(s.batteryPct, null);
    TestSupport.assertEq(s.avgHeartRate, null);
    TestSupport.assertEq(s.elapsedMs, 3000);   // the timer still runs
    return true;
}

(:test)
function testExtremesAreTheWidestValues(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.EXTREMES, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    source.fill(s);
    TestSupport.assertEq(Format.duration(s.elapsedMs), "10:00:01");
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "100.0");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "199");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false, true), "0:100");
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "199");
    TestSupport.assertEq(Fields.value(Fields.HR_ZONE, s, false, true), "5");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "9999");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, true), "23:59");
    TestSupport.assertEq(Fields.value(Fields.MAX_PUSH_CADENCE, s, false, true), "199");
    return true;
}

(:test)
function testLowBatteryScenario(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.LOW_BATTERY, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    source.fill(s);
    TestSupport.assertEq(s.batteryPct, 12);
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_LOW_BATTERY);
    return true;
}

(:test)
function testGpsLostAlternates(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.GPS_LOST, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    var sawGood = false;
    var sawLost = false;
    for (var i = 0; i < 30; i += 1) {
        source.fill(s);
        if (s.gpsQuality == Position.QUALITY_GOOD) { sawGood = true; }
        if (s.gpsQuality == Position.QUALITY_NOT_AVAILABLE) { sawLost = true; }
    }
    Test.assert(sawGood && sawLost);
    return true;
}

(:test)
function testNormalGpsAcquiresAfterFiveTicks(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_POOR);
    FakeFixtures.fillTimes(source, s, 5);
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_GOOD);
    return true;
}

(:test)
function testResetRestartsTheScript(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 4);
    source.reset(Scenario.NULLS, 1);
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 1000);
    TestSupport.assertEq(s.heartRate, null);
    return true;
}

(:test)
function testMaxesTrackAndHoldThroughPause(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 12);
    var topSpeed = s.maxSpeed;
    var topHr = s.maxHeartRate;
    Test.assert(topSpeed != null && (topSpeed as Float) >= 5.5);
    s.state = SessionState.STATE_PAUSED;
    FakeFixtures.fillTimes(source, s, 3);
    TestSupport.assertEq(s.maxSpeed, topSpeed);     // stopping does not lower a max
    TestSupport.assertEq(s.maxHeartRate, topHr);
    return true;
}

(:test)
function testIdleHasClockAndZoneButNoSessionTotals(logger as Test.Logger) as Boolean {
    var source = new FakeSource(Scenario.NORMAL, 1);
    var s = FakeFixtures.snapshotIn(SessionState.STATE_IDLE);
    source.fill(s);
    Test.assert(s.timeOfDayMin != null);
    Test.assert(s.hrZone != null);
    TestSupport.assertEq(s.maxSpeed, null);
    TestSupport.assertEq(s.calories, null);
    TestSupport.assertEq(s.maxPushCadence, null);
    return true;
}

(:test)
function testSettingsReloadOnlyResetsTheFakeWhenItsOwnSettingsChange(logger as Test.Logger) as Boolean {
    // Any settings change (e.g. a data-field edit) reaches reload(); the fake
    // session must survive unless the scenario or 10x setting itself changed.
    Application.Properties.setValue("FakeScenario", Scenario.NORMAL);
    Application.Properties.setValue("FakeTenX", false);
    var source = FakeSource.fromProperties();
    var s = FakeFixtures.snapshotIn(SessionState.STATE_RECORDING);
    FakeFixtures.fillTimes(source, s, 3);
    source.reload();
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 4000);
    Application.Properties.setValue("FakeScenario", Scenario.NULLS);
    source.reload();
    source.fill(s);
    TestSupport.assertEq(s.elapsedMs, 1000);                      // a real scenario change restarts
    TestSupport.assertEq(s.heartRate, null);
    Application.Properties.setValue("FakeScenario", Scenario.NORMAL);
    return true;
}
