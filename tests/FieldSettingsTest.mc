import Toybox.Lang;
import Toybox.Test;

(:test)
module SettingsFixtures {
    function assertIds(actual as Array<Number>, expected as Array<Number>) as Void {
        TestSupport.assertEq(actual.size(), expected.size());
        for (var i = 0; i < expected.size(); i += 1) {
            TestSupport.assertEq(actual[i], expected[i]);
        }
    }
}

(:test)
function testEmptySettingsGiveDefaults(logger as Test.Logger) as Boolean {
    var raw = [null, null, null, null, null, null, null, null] as Array;
    SettingsFixtures.assertIds(FieldSettings.slotIds(raw), FieldSettings.defaults());
    SettingsFixtures.assertIds(FieldSettings.slotIds([] as Array), FieldSettings.defaults());
    return true;
}

(:test)
function testInvalidValueFallsBackForThatSlotOnly(logger as Test.Logger) as Boolean {
    // A bad phone edit must never break a page.
    var raw = [Fields.PACE, 99, -1, "speed", null, Fields.MAX_PUSH_CADENCE, 2.5, Fields.HR_ZONE, null] as Array;
    SettingsFixtures.assertIds(FieldSettings.slotIds(raw), [
        Fields.PACE, Fields.DISTANCE, Fields.HEART_RATE, Fields.TIME_OF_DAY,
        Fields.MAX_SPEED, Fields.MAX_PUSH_CADENCE, Fields.AVG_SPEED, Fields.HR_ZONE, Fields.LAP_TIME
    ] as Array<Number>);
    return true;
}

(:test)
function testWriteReadAndReset(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    FieldSettings.write(1, Fields.PACE);
    FieldSettings.write(4, Fields.TIME_OF_DAY);
    var ids = FieldSettings.read();
    TestSupport.assertEq(ids[1], Fields.PACE);
    TestSupport.assertEq(ids[4], Fields.TIME_OF_DAY);
    TestSupport.assertEq(ids[0], Fields.SPEED);
    FieldSettings.resetDefaults();
    SettingsFixtures.assertIds(FieldSettings.read(), FieldSettings.defaults());
    return true;
}

(:test)
function testPagesFromSettings(logger as Test.Logger) as Boolean {
    var ids = [
        Fields.MAX_SPEED, Fields.PACE, Fields.LAP_TIME, Fields.CALORIES,
        Fields.HR_ZONE, Fields.AVG_HR, Fields.MAX_HR, Fields.TIME_OF_DAY, Fields.GLIDE
    ] as Array<Number>;
    var pages = Pages.fromSettings(ids);
    TestSupport.assertEq(pages[0].top[0], Fields.MAX_SPEED);
    SettingsFixtures.assertIds(pages[0].footer, [Fields.PACE, Fields.LAP_TIME, Fields.CALORIES] as Array<Number>);
    SettingsFixtures.assertIds(pages[1].top, [Fields.HR_ZONE, Fields.AVG_HR] as Array<Number>);
    SettingsFixtures.assertIds(pages[1].footer, [Fields.MAX_HR, Fields.TIME_OF_DAY, Fields.GLIDE] as Array<Number>);
    return true;
}

(:test)
function testModelPicksUpSettingsOnReload(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    TestSupport.assertEq(m.pages[0].top[0], Fields.SPEED);
    FieldSettings.write(0, Fields.MAX_SPEED);
    TestSupport.assertEq(m.pages[0].top[0], Fields.SPEED);       // not until reloaded
    m.reloadPages();
    TestSupport.assertEq(m.pages[0].top[0], Fields.MAX_SPEED);
    FieldSettings.resetDefaults();
    return true;
}

(:test)
function testSettingsChangeMidSessionKeepsPages(logger as Test.Logger) as Boolean {
    // A phone edit must not rearrange the pages under a moving skater; it
    // waits for the next Start screen.
    FieldSettings.resetDefaults();
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    m.send(SessionState.EV_START);
    FieldSettings.write(0, Fields.MAX_SPEED);
    m.settingsChanged();
    TestSupport.assertEq(m.pages[0].top[0], Fields.SPEED);
    m.send(SessionState.EV_PAUSE);
    m.settingsChanged();
    TestSupport.assertEq(m.pages[0].top[0], Fields.SPEED);           // paused is still mid-session
    var idle = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    idle.settingsChanged();
    TestSupport.assertEq(idle.pages[0].top[0], Fields.MAX_SPEED);    // between sessions it applies
    FieldSettings.resetDefaults();
    return true;
}
