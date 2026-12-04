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
function testDefaultsAreTheOriginalLayout(logger as Test.Logger) as Boolean {
    SettingsFixtures.assertIds(FieldSettings.defaults(), [
        Fields.SPEED, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
        Fields.PUSH_CADENCE, Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE
    ] as Array<Number>);
    return true;
}

(:test)
function testInvalidValueFallsBackForThatSlotOnly(logger as Test.Logger) as Boolean {
    // A bad phone edit must never break a page.
    var raw = [Fields.PACE, 99, -1, "speed", null, Fields.MAX_PUSH_CADENCE, 2.5, Fields.HR_ZONE] as Array;
    SettingsFixtures.assertIds(FieldSettings.slotIds(raw), [
        Fields.PACE, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
        Fields.PUSH_CADENCE, Fields.MAX_PUSH_CADENCE, Fields.PUSH_INDEX, Fields.HR_ZONE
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
        Fields.HR_ZONE, Fields.AVG_HR, Fields.MAX_HR, Fields.TIME_OF_DAY
    ] as Array<Number>;
    var pages = Pages.fromSettings(ids);
    TestSupport.assertEq(pages.size(), 2);
    TestSupport.assertEq(pages[0].titleId, Rez.Strings.PageSkate);
    TestSupport.assertEq(pages[0].hero, Fields.MAX_SPEED);
    SettingsFixtures.assertIds(pages[0].footer, [Fields.PACE, Fields.LAP_TIME, Fields.CALORIES] as Array<Number>);
    TestSupport.assertEq(pages[1].titleId, Rez.Strings.PageTechnique);
    TestSupport.assertEq(pages[1].hero, Fields.HR_ZONE);
    SettingsFixtures.assertIds(pages[1].footer, [Fields.AVG_HR, Fields.MAX_HR, Fields.TIME_OF_DAY] as Array<Number>);
    return true;
}

(:test)
function testModelPicksUpSettingsOnReload(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    TestSupport.assertEq(m.pages[0].hero, Fields.SPEED);
    FieldSettings.write(0, Fields.MAX_SPEED);
    TestSupport.assertEq(m.pages[0].hero, Fields.SPEED);       // not until reloaded
    m.reloadPages();
    TestSupport.assertEq(m.pages[0].hero, Fields.MAX_SPEED);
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
    TestSupport.assertEq(m.pages[0].hero, Fields.SPEED);
    m.send(SessionState.EV_PAUSE);
    m.settingsChanged();
    TestSupport.assertEq(m.pages[0].hero, Fields.SPEED);           // paused is still mid-session
    var idle = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    idle.settingsChanged();
    TestSupport.assertEq(idle.pages[0].hero, Fields.MAX_SPEED);    // between sessions it applies
    FieldSettings.resetDefaults();
    return true;
}
