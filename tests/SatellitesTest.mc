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
