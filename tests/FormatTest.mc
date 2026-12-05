import Toybox.Lang;
import Toybox.Test;

(:test)
function testDurationUnderAnHour(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(2537000), "42:17");
    return true;
}

(:test)
function testDurationOverAnHour(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(3723000), "1:02:03");
    return true;
}

(:test)
function testDurationTenHours(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(36000000), "10:00:00");
    return true;
}

(:test)
function testDurationZero(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(0), "0:00");
    return true;
}

(:test)
function testNullsBecomePlaceholder(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.duration(null), Format.PLACEHOLDER);
    Test.assertEqual(Format.speed(null, false), Format.PLACEHOLDER);
    Test.assertEqual(Format.distance(null, false), Format.PLACEHOLDER);
    Test.assertEqual(Format.integer(null), Format.PLACEHOLDER);
    Test.assertEqual(Format.balance(null), Format.PLACEHOLDER);
    return true;
}

(:test)
function testSpeedMetric(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.speed(10.0, false), "36.0");   // 10 m/s = 36.0 km/h
    Test.assertEqual(Format.speed(55.5, false), "199.8");  // the "extremes" value
    return true;
}

(:test)
function testSpeedStatute(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.speed(10.0, true), "22.4");    // 10 m/s = 22.4 mph
    return true;
}

(:test)
function testDistanceMetric(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.distance(12840.0, false), "12.84");
    Test.assertEqual(Format.distance(99990.0, false), "99.99");
    return true;
}

(:test)
function testDistanceDropsToOneDecimalAtOneHundred(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.distance(99999.0, false), "100.0");
    Test.assertEqual(Format.distance(100000.0, false), "100.0");
    Test.assertEqual(Format.distance(123456.0, false), "123.5");
    return true;
}

(:test)
function testDistanceStatute(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.distance(12840.0, true), "7.98");     // 12840 m = 7.98 mi
    Test.assertEqual(Format.distance(160934.0, true), "100.0");   // 100 mi
    return true;
}

(:test)
function testBalance(logger as Test.Logger) as Boolean {
    Test.assertEqual(Format.balance(48), "48:52");
    Test.assertEqual(Format.balance(50), "50:50");
    Test.assertEqual(Format.balance(0), "0:100");
    return true;
}

(:test)
function testZeroIsNotPlaceholder(logger as Test.Logger) as Boolean {
    // A real zero is a measurement and must render as a number.
    Test.assertEqual(Format.speed(0.0, false), "0.0");
    Test.assertEqual(Format.distance(0.0, false), "0.00");
    Test.assertEqual(Format.integer(0), "0");
    return true;
}

(:test)
function testLapBannerText(logger as Test.Logger) as Boolean {
    // Auto-lap spec §2: "LAP n" normally; "AUTO" and the loop after the
    // press that turned auto-lap on, in the distance fields' format.
    TestSupport.assertEq(Format.lapBanner("LAP", "AUTO", "km", 3, null, false), "LAP 3");
    TestSupport.assertEq(Format.lapBanner("LAP", "AUTO", "km", 2, 412.0, false), "AUTO 0.41 km");
    TestSupport.assertEq(Format.lapBanner("LAP", "AUTO", "mi", 2, 1609.344, true), "AUTO 1.00 mi");
    return true;
}
