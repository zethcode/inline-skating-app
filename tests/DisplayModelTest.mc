import Toybox.Lang;
import Toybox.Test;
import Toybox.Position;
import Toybox.WatchUi;

(:test)
function testNewSnapshotHasNoMeasurements(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    TestSupport.assertEq(s.state, SessionState.STATE_IDLE);
    TestSupport.assertEq(s.lapNumber, 0);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.value(id, s, false), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testClearMeasurementsKeepsStateAndLaps(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.state = SessionState.STATE_RECORDING;
    s.lapNumber = 3;
    s.heartRate = 150;
    s.speed = 6.0;
    s.clearMeasurements();
    TestSupport.assertEq(s.heartRate, null);
    TestSupport.assertEq(s.speed, null);
    TestSupport.assertEq(s.state, SessionState.STATE_RECORDING);
    TestSupport.assertEq(s.lapNumber, 3);
    return true;
}

(:test)
function testFieldValuesUseFormat(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.speed = 10.0;
    s.distance = 12840.0;
    s.heartRate = 148;
    s.symmetry = 48;
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false), "36.0");
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, true), "22.4");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false), "12.84");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false), "148");
    TestSupport.assertEq(Fields.value(Fields.BALANCE, s, false), "48:52");
    return true;
}

(:test)
function testSpeedLabelFollowsUnits(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Fields.labelId(Fields.SPEED, false), Rez.Strings.LabelSpeedKph);
    TestSupport.assertEq(Fields.labelId(Fields.SPEED, true), Rez.Strings.LabelSpeedMph);
    return true;
}

(:test)
function testPushIndexIsNeverCalledPower(logger as Test.Logger) as Boolean {
    // Spec §7.3: a wrist accelerometer cannot measure watts.
    var label = WatchUi.loadResource(Fields.labelId(Fields.PUSH_INDEX, false)) as String;
    TestSupport.assertEq(label.find("POWER"), null);
    TestSupport.assertEq(label.find("W"), null);
    return true;
}

(:test)
function testPagesReferToValidFields(logger as Test.Logger) as Boolean {
    var pages = Pages.all();
    TestSupport.assertEq(pages.size(), 2);
    for (var p = 0; p < pages.size(); p += 1) {
        Test.assert(pages[p].hero >= 0 && pages[p].hero < Fields.COUNT);
        TestSupport.assertEq(pages[p].footer.size(), 3);
        for (var f = 0; f < 3; f += 1) {
            Test.assert(pages[p].footer[f] >= 0 && pages[p].footer[f] < Fields.COUNT);
        }
    }
    return true;
}

(:test)
function testHeaderModePriority(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.state = SessionState.STATE_RECORDING;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    s.batteryPct = 14;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_LOW_BATTERY);
    s.autoPaused = true;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_AUTO_PAUSED);
    s.state = SessionState.STATE_PAUSED;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAUSED);
    return true;
}

(:test)
function testBatteryThresholdIsBelowFifteen(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.batteryPct = 15;
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    s.batteryPct = null;   // unknown battery is not a warning
    TestSupport.assertEq(Status.headerMode(s), Status.HEADER_PAGE);
    return true;
}

(:test)
function testGpsColours(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Status.gpsColor(null), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_NOT_AVAILABLE), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_LAST_KNOWN), Theme.BAD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_POOR), Theme.WARN);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_USABLE), Theme.GOOD);
    TestSupport.assertEq(Status.gpsColor(Position.QUALITY_GOOD), Theme.GOOD);
    return true;
}
