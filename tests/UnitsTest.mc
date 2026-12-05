import Toybox.Lang;
import Toybox.Test;

// Distance units are an app setting, default km (pages-v2 spec §3); the
// watch's own unit setting is no longer consulted.

(:test)
function testUnitsReadKmUnlessMilesIsChosen(logger as Test.Logger) as Boolean {
    Test.assert(!FieldSettings.statuteFrom(null));                    // never set: km
    Test.assert(!FieldSettings.statuteFrom(FieldSettings.UNITS_KM));
    Test.assert(FieldSettings.statuteFrom(FieldSettings.UNITS_MI));
    Test.assert(!FieldSettings.statuteFrom(7));                       // unknown: km
    Test.assert(!FieldSettings.statuteFrom("miles"));                 // wrong type: km
    return true;
}

(:test)
function testUnitsRoundTrip(logger as Test.Logger) as Boolean {
    FieldSettings.setStatute(true);
    Test.assert(FieldSettings.statute());
    FieldSettings.setStatute(false);
    Test.assert(!FieldSettings.statute());
    return true;
}

(:test)
function testResetLeavesUnitsAlone(logger as Test.Logger) as Boolean {
    // "Reset to defaults" is about data fields only.
    FieldSettings.setStatute(true);
    FieldSettings.resetDefaults();
    Test.assert(FieldSettings.statute());
    FieldSettings.setStatute(false);
    return true;
}
