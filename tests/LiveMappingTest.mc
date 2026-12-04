import Toybox.Lang;
import Toybox.Position;
import Toybox.Test;

(:test)
module LiveFixtures {
    // A plausible mid-skate set of readings.
    function typical() as Readings {
        var r = new Readings();
        r.timerTime = 2537000;
        r.elapsedDistance = 12840.0;
        r.currentSpeed = 6.75;
        r.averageSpeed = 6.03;
        r.maxSpeed = 9.2;
        r.currentHeartRate = 148;
        r.averageHeartRate = 141;
        r.maxHeartRate = 172;
        r.sensorHeartRate = 150;
        r.calories = 512;
        r.gpsAccuracy = Position.QUALITY_GOOD;
        r.battery = 77.6;
        r.clockHour = 14;
        r.clockMin = 5;
        r.hrZones = [100, 120, 140, 160, 175, 195] as Array<Number>;
        return r;
    }

    function applied(r as Readings) as Snapshot {
        var s = new Snapshot();
        s.state = SessionState.STATE_RECORDING;
        LiveMapping.apply(r, s);
        return s;
    }
}

(:test)
function testTypicalReadingsMapToTheirFields(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(LiveFixtures.typical());
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "24.3");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "12.84");
    TestSupport.assertEq(Fields.value(Fields.AVG_SPEED, s, false, true), "21.7");
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "33.1");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "148");
    TestSupport.assertEq(Fields.value(Fields.AVG_HR, s, false, true), "141");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "172");
    TestSupport.assertEq(Fields.value(Fields.HR_ZONE, s, false, true), "3");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "512");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, true), "14:05");
    TestSupport.assertEq(Format.duration(s.elapsedMs), "42:17");
    TestSupport.assertEq(s.gpsQuality, Position.QUALITY_GOOD);
    TestSupport.assertEq(s.batteryPct, 78);                      // rounded
    return true;
}

(:test)
function testTechniqueFieldsStayEmptyUntilPhaseTwo(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(LiveFixtures.typical());
    var technique = [
        Fields.PUSH_CADENCE, Fields.MAX_PUSH_CADENCE, Fields.GLIDE,
        Fields.PUSH_INDEX, Fields.BALANCE
    ] as Array<Number>;
    for (var i = 0; i < technique.size(); i += 1) {
        TestSupport.assertEq(Fields.value(technique[i], s, false, true), Format.PLACEHOLDER);
    }
    return true;
}

(:test)
function testMissingReadingsShowDashesNotZeros(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(new Readings());
    for (var id = 0; id < Fields.COUNT; id += 1) {
        if (id == Fields.LAP_TIME || id == Fields.LAP_DISTANCE || id == Fields.LAP_AVG_SPEED) {
            continue;                                             // lap values come from AppModel
        }
        TestSupport.assertEq(Fields.value(id, s, false, true), Format.PLACEHOLDER);
    }
    TestSupport.assertEq(s.elapsedMs, null);
    TestSupport.assertEq(s.gpsQuality, null);
    TestSupport.assertEq(s.batteryPct, null);
    return true;
}

(:test)
function testRealZerosStayZero(logger as Test.Logger) as Boolean {
    var r = new Readings();
    r.timerTime = 0;
    r.currentSpeed = 0.0;
    r.elapsedDistance = 0.0;
    r.calories = 0;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "0.0");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "0.00");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "0");
    TestSupport.assertEq(Format.duration(s.elapsedMs), "0:00");
    return true;
}

(:test)
function testHeartRateFallsBackToTheSensorBeforeRecording(logger as Test.Logger) as Boolean {
    // Before a session starts Activity.Info has no current HR; the sensor does.
    var r = new Readings();
    r.sensorHeartRate = 92;
    r.hrZones = [100, 120, 140, 160, 175, 195] as Array<Number>;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.heartRate, 92);
    TestSupport.assertEq(s.hrZone, 0);
    return true;
}

(:test)
function testZoneNeedsZones(logger as Test.Logger) as Boolean {
    var r = LiveFixtures.typical();
    r.hrZones = null;                                             // profile unreadable
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.hrZone, null);
    TestSupport.assertEq(s.heartRate, 148);                       // the rest unaffected
    return true;
}

(:test)
function testGlitchesClampToWhatFits(logger as Test.Logger) as Boolean {
    // Every ceiling is a value FitTest proves fits every slot.
    var r = LiveFixtures.typical();
    r.currentSpeed = 412.0;                                       // GPS spike
    r.maxSpeed = 412.0;
    r.averageSpeed = 60.0;
    r.elapsedDistance = 1500000.0;
    r.currentHeartRate = 300;
    r.maxHeartRate = 300;
    r.calories = 25000;
    r.timerTime = 400000000;
    r.battery = 100.4;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(Fields.value(Fields.SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.AVG_SPEED, s, false, true), "199.8");
    TestSupport.assertEq(Fields.value(Fields.DISTANCE, s, false, true), "999.9");
    TestSupport.assertEq(Fields.value(Fields.HEART_RATE, s, false, true), "255");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "255");
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "9999");
    TestSupport.assertEq(Format.duration(s.elapsedMs), "99:59:59");
    TestSupport.assertEq(s.batteryPct, 100);
    return true;
}

(:test)
function testNegativeReadingsClampToZero(logger as Test.Logger) as Boolean {
    var r = new Readings();
    r.currentSpeed = -1.0;
    r.elapsedDistance = -5.0;
    r.timerTime = -1000;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.speed, 0.0);
    TestSupport.assertEq(s.distance, 0.0);
    TestSupport.assertEq(s.elapsedMs, 0);
    return true;
}

(:test)
function testClockNeedsBothParts(logger as Test.Logger) as Boolean {
    var r = new Readings();
    r.clockHour = 9;
    var s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.timeOfDayMin, null);
    r.clockMin = 7;
    s = LiveFixtures.applied(r);
    TestSupport.assertEq(s.timeOfDayMin, 9 * 60 + 7);
    return true;
}

(:test)
function testApplyClearsStaleValues(logger as Test.Logger) as Boolean {
    var s = LiveFixtures.applied(LiveFixtures.typical());
    LiveMapping.apply(new Readings(), s);
    TestSupport.assertEq(s.speed, null);
    TestSupport.assertEq(s.heartRate, null);
    TestSupport.assertEq(s.state, SessionState.STATE_RECORDING);  // state is not a reading
    return true;
}
