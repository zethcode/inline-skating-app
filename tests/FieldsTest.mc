import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
module FieldsFixtures {
    function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}

(:test)
function testFieldIdsAreFrozen(logger as Test.Logger) as Boolean {
    // Ids are stored in the slot settings. If this test fails, a field was
    // renumbered and every saved layout now shows the wrong data.
    var expected = [
        Fields.SPEED, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
        Fields.PUSH_CADENCE, Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE,
        Fields.MAX_SPEED, Fields.PACE, Fields.MAX_HR, Fields.AVG_HR,
        Fields.HR_ZONE, Fields.LAP_TIME, Fields.LAP_DISTANCE, Fields.LAP_AVG_SPEED,
        Fields.CALORIES, Fields.TIME_OF_DAY, Fields.MAX_PUSH_CADENCE
    ] as Array<Number>;
    for (var i = 0; i < expected.size(); i += 1) {
        TestSupport.assertEq(expected[i], i);
    }
    TestSupport.assertEq(Fields.COUNT, 19);
    // The names line up with the ids too.
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.SPEED)), "Speed");
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.BALANCE)), "Balance L:R");
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.MAX_SPEED)), "Max speed");
    TestSupport.assertEq(FieldsFixtures.text(Fields.nameId(Fields.MAX_PUSH_CADENCE)), "Max push cadence");
    return true;
}

(:test)
function testPickerOrderHasEveryFieldOnce(logger as Test.Logger) as Boolean {
    var order = Fields.pickerOrder();
    TestSupport.assertEq(order.size(), Fields.COUNT);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        var seen = 0;
        for (var i = 0; i < order.size(); i += 1) {
            if (order[i] == id) { seen += 1; }
        }
        TestSupport.assertEq(seen, 1);
    }
    return true;
}

(:test)
function testEveryFieldHasItsLabels(logger as Test.Logger) as Boolean {
    for (var id = 0; id < Fields.COUNT; id += 1) {
        Test.assert(FieldsFixtures.text(Fields.nameId(id)).length() > 0);
        Test.assert(FieldsFixtures.text(Fields.titleId(id)).length() > 0);
        Test.assert(FieldsFixtures.text(Fields.slotLabelId(id)).length() > 0);
    }
    return true;
}

(:test)
function testTitlesAndUnitsForEveryField(logger as Test.Logger) as Boolean {
    // Restyle spec §3.4: title, km unit, miles unit ("" = no unit), by id.
    var table = [
        ["SPEED", "KM/H", "MPH"], ["DISTANCE", "KM", "MI"], ["HEART", "BPM", "BPM"],
        ["AVG SPEED", "KM/H", "MPH"], ["CADENCE", "PUSH/MIN", "PUSH/MIN"], ["GLIDE", "%", "%"],
        ["PUSH IDX", "", ""], ["BALANCE", "L:R", "L:R"], ["MAX SPEED", "KM/H", "MPH"],
        ["PACE", "MIN/KM", "MIN/MI"], ["MAX HR", "BPM", "BPM"], ["AVG HR", "BPM", "BPM"],
        ["HR ZONE", "", ""], ["LAP TIME", "", ""], ["LAP DIST", "KM", "MI"],
        ["LAP AVG", "KM/H", "MPH"], ["CALORIES", "KCAL", "KCAL"], ["CLOCK", "", ""],
        ["MAX CAD", "PUSH/MIN", "PUSH/MIN"]
    ] as Array<Array<String> >;
    TestSupport.assertEq(table.size(), Fields.COUNT);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(FieldsFixtures.text(Fields.titleId(id)), table[id][0]);
        for (var u = 0; u < 2; u += 1) {
            var unit = Fields.unitId(id, u == 1);
            TestSupport.assertEq(unit == null ? "" : FieldsFixtures.text(unit), table[id][1 + u]);
        }
    }
    return true;
}

(:test)
function testHeroLineNamesTheFieldUnlessItIsSpeed(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Fields.heroLine(Fields.SPEED, false), "KM/H");
    TestSupport.assertEq(Fields.heroLine(Fields.SPEED, true), "MPH");
    TestSupport.assertEq(Fields.heroLine(Fields.AVG_SPEED, false), "AVG SPEED KM/H");
    TestSupport.assertEq(Fields.heroLine(Fields.LAP_DISTANCE, true), "LAP DIST MI");
    TestSupport.assertEq(Fields.heroLine(Fields.HEART_RATE, false), "HEART BPM");
    TestSupport.assertEq(Fields.heroLine(Fields.LAP_TIME, false), "LAP TIME");
    return true;
}

(:test)
function testAccentColourForEveryField(logger as Test.Logger) as Boolean {
    // Restyle spec §3.6, by id.
    var expected = [
        Theme.CYAN, Theme.CYAN, Theme.RED, Theme.CYAN, Theme.PURPLE, Theme.PURPLE,
        Theme.PURPLE, Theme.PURPLE, Theme.CYAN, Theme.CYAN, Theme.RED, Theme.RED,
        Theme.RED, Theme.BLUE, Theme.BLUE, Theme.BLUE, Theme.ORANGE, Theme.YELLOW,
        Theme.PURPLE
    ] as Array<Number>;
    TestSupport.assertEq(expected.size(), Fields.COUNT);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        TestSupport.assertEq(Fields.accentColor(id), expected[id]);
    }
    return true;
}

(:test)
function testPushIndexIsNeverCalledPower(logger as Test.Logger) as Boolean {
    // Spec §7.3: a wrist accelerometer cannot measure watts.
    var labels = [
        FieldsFixtures.text(Fields.nameId(Fields.PUSH_INDEX)),
        FieldsFixtures.text(Fields.titleId(Fields.PUSH_INDEX)),
        FieldsFixtures.text(Fields.slotLabelId(Fields.PUSH_INDEX))
    ] as Array<String>;
    for (var i = 0; i < labels.size(); i += 1) {
        TestSupport.assertEq(labels[i].toUpper().find("POWER"), null);
        TestSupport.assertEq(labels[i].find("W"), null);
    }
    return true;
}

(:test)
function testNewFieldValues(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.speed = 10.0;
    s.maxSpeed = 12.5;
    s.maxHeartRate = 181;
    s.avgHeartRate = 140;
    s.hrZone = 0;
    s.calories = 512;
    s.timeOfDayMin = 13 * 60 + 5;
    s.lapElapsedMs = 83000;
    s.lapDistance = 1500.0;
    s.lapAvgSpeed = 5.0;
    TestSupport.assertEq(Fields.value(Fields.MAX_SPEED, s, false, true), "45.0");
    TestSupport.assertEq(Fields.value(Fields.PACE, s, false, true), "1:40");
    TestSupport.assertEq(Fields.value(Fields.MAX_HR, s, false, true), "181");
    TestSupport.assertEq(Fields.value(Fields.AVG_HR, s, false, true), "140");
    TestSupport.assertEq(Fields.value(Fields.HR_ZONE, s, false, true), "0");   // a real zone 0
    TestSupport.assertEq(Fields.value(Fields.CALORIES, s, false, true), "512");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, true), "13:05");
    TestSupport.assertEq(Fields.value(Fields.TIME_OF_DAY, s, false, false), "1:05");
    TestSupport.assertEq(Fields.value(Fields.LAP_TIME, s, false, true), "1:23");
    TestSupport.assertEq(Fields.value(Fields.LAP_DISTANCE, s, false, true), "1.50");
    TestSupport.assertEq(Fields.value(Fields.LAP_AVG_SPEED, s, false, true), "18.0");
    TestSupport.assertEq(Fields.value(Fields.MAX_PUSH_CADENCE, s, false, true), Format.PLACEHOLDER);
    return true;
}

(:test)
function testUnknownFieldIsPlaceholder(logger as Test.Logger) as Boolean {
    var s = new Snapshot();
    s.speed = 10.0;
    TestSupport.assertEq(Fields.value(Fields.COUNT, s, false, true), Format.PLACEHOLDER);
    TestSupport.assertEq(Fields.value(-1, s, false, true), Format.PLACEHOLDER);
    return true;
}
