import Toybox.Lang;
import Toybox.Test;

(:test)
function testPaceMetricAndStatute(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.pace(10.0, false), "1:40");   // 100 s per km
    TestSupport.assertEq(Format.pace(10.0, true), "2:41");    // 160.9 s per mile
    TestSupport.assertEq(Format.pace(5.5, false), "3:02");    // 181.8 s per km
    return true;
}

(:test)
function testPaceWhenStoppedOrMissing(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.pace(null, false), Format.PLACEHOLDER);
    TestSupport.assertEq(Format.pace(0.0, false), Format.PLACEHOLDER);
    TestSupport.assertEq(Format.pace(0.49, false), Format.PLACEHOLDER);
    return true;
}

(:test)
function testSlowestPaceShown(logger as Test.Logger) as Boolean {
    // The 0.5 m/s floor is also the slowest pace that can ever appear.
    TestSupport.assertEq(Format.pace(0.5, false), "33:20");
    TestSupport.assertEq(Format.pace(0.5, true), "53:39");
    return true;
}

(:test)
function testTimeOfDay24Hour(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.timeOfDay(14 * 60 + 5, true), "14:05");
    TestSupport.assertEq(Format.timeOfDay(9 * 60 + 5, true), "09:05");
    TestSupport.assertEq(Format.timeOfDay(0, true), "00:00");
    TestSupport.assertEq(Format.timeOfDay(23 * 60 + 59, true), "23:59");
    return true;
}

(:test)
function testTimeOfDay12Hour(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.timeOfDay(0, false), "12:00");          // midnight
    TestSupport.assertEq(Format.timeOfDay(12 * 60, false), "12:00");    // noon
    TestSupport.assertEq(Format.timeOfDay(13 * 60 + 5, false), "1:05");
    TestSupport.assertEq(Format.timeOfDay(9 * 60 + 5, false), "9:05");
    TestSupport.assertEq(Format.timeOfDay(null, false), Format.PLACEHOLDER);
    return true;
}

(:test)
function testLapTime(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Format.lapTime(null), Format.PLACEHOLDER);
    TestSupport.assertEq(Format.lapTime(83000), "1:23");
    TestSupport.assertEq(Format.lapTime(35999000), "9:59:59");
    // Ten hours and over drops the seconds so it still fits a small slot.
    TestSupport.assertEq(Format.lapTime(36001000), "10:00");
    TestSupport.assertEq(Format.lapTime(37800000), "10:30");
    return true;
}

(:test)
function testHrZoneBoundaries(logger as Test.Logger) as Boolean {
    var bounds = [100, 120, 140, 160, 175, 195] as Array<Number>;
    TestSupport.assertEq(HrZones.zoneFor(99, bounds), 0);
    TestSupport.assertEq(HrZones.zoneFor(100, bounds), 1);
    TestSupport.assertEq(HrZones.zoneFor(119, bounds), 1);
    TestSupport.assertEq(HrZones.zoneFor(120, bounds), 2);
    TestSupport.assertEq(HrZones.zoneFor(140, bounds), 3);
    TestSupport.assertEq(HrZones.zoneFor(160, bounds), 4);
    TestSupport.assertEq(HrZones.zoneFor(175, bounds), 5);
    TestSupport.assertEq(HrZones.zoneFor(194, bounds), 5);
    TestSupport.assertEq(HrZones.zoneFor(230, bounds), 5);
    return true;
}

(:test)
function testHrZoneMissingInputs(logger as Test.Logger) as Boolean {
    var bounds = [100, 120, 140, 160, 175, 195] as Array<Number>;
    TestSupport.assertEq(HrZones.zoneFor(null, bounds), null);
    TestSupport.assertEq(HrZones.zoneFor(150, null), null);
    TestSupport.assertEq(HrZones.zoneFor(150, [100, 120] as Array<Number>), null);
    return true;
}
