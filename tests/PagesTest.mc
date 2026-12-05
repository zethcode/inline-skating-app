import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Three pages: SKATE (one big + three), STATS (two + three), HEART (fixed),
// from nine slot settings (pages-v2 spec §2).

(:test)
module PagesFixtures {
    function assertIds(actual as Array<Number>, expected as Array<Number>) as Void {
        TestSupport.assertEq(actual.size(), expected.size());
        for (var i = 0; i < expected.size(); i += 1) {
            TestSupport.assertEq(actual[i], expected[i]);
        }
    }

    function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}

(:test)
function testDefaultsAreTheOwnersLayout(logger as Test.Logger) as Boolean {
    PagesFixtures.assertIds(FieldSettings.defaults(), [
        Fields.SPEED, Fields.DISTANCE, Fields.HEART_RATE, Fields.TIME_OF_DAY,
        Fields.MAX_SPEED, Fields.PACE, Fields.AVG_SPEED, Fields.LAP_DISTANCE, Fields.LAP_TIME
    ] as Array<Number>);
    TestSupport.assertEq(FieldSettings.keys().size(), FieldSettings.SLOT_COUNT);
    TestSupport.assertEq(FieldSettings.keys()[5], "Page1Hero2");
    return true;
}

(:test)
function testThreePagesFromSettings(logger as Test.Logger) as Boolean {
    var pages = Pages.fromSettings(FieldSettings.defaults());
    TestSupport.assertEq(pages.size(), 3);

    TestSupport.assertEq(pages[0].kind, Pages.HERO);
    TestSupport.assertEq(pages[0].titleId, Rez.Strings.PageSkate);
    PagesFixtures.assertIds(pages[0].top, [Fields.SPEED] as Array<Number>);
    PagesFixtures.assertIds(pages[0].footer, [Fields.DISTANCE, Fields.HEART_RATE, Fields.TIME_OF_DAY] as Array<Number>);

    TestSupport.assertEq(pages[1].kind, Pages.DUO);
    TestSupport.assertEq(pages[1].titleId, Rez.Strings.PageStats);
    PagesFixtures.assertIds(pages[1].top, [Fields.MAX_SPEED, Fields.PACE] as Array<Number>);
    PagesFixtures.assertIds(pages[1].footer, [Fields.AVG_SPEED, Fields.LAP_DISTANCE, Fields.LAP_TIME] as Array<Number>);

    TestSupport.assertEq(pages[2].kind, Pages.HEART);
    TestSupport.assertEq(pages[2].titleId, Rez.Strings.PageHeart);
    PagesFixtures.assertIds(pages[2].top, [Fields.HEART_RATE] as Array<Number>);
    PagesFixtures.assertIds(pages[2].footer, [Fields.AVG_HR, Fields.MAX_HR] as Array<Number>);
    return true;
}

(:test)
function testHeartPageIgnoresTheSlotSettings(logger as Test.Logger) as Boolean {
    var all = [Fields.CALORIES, Fields.CALORIES, Fields.CALORIES, Fields.CALORIES, Fields.CALORIES,
        Fields.CALORIES, Fields.CALORIES, Fields.CALORIES, Fields.CALORIES] as Array<Number>;
    var heart = Pages.fromSettings(all)[2];
    PagesFixtures.assertIds(heart.top, [Fields.HEART_RATE] as Array<Number>);
    PagesFixtures.assertIds(heart.footer, [Fields.AVG_HR, Fields.MAX_HR] as Array<Number>);
    return true;
}

(:test)
function testSlotsBelongToTheirPages(logger as Test.Logger) as Boolean {
    PagesFixtures.assertIds(FieldSettings.pageSlots(0), [0, 1, 2, 3] as Array<Number>);
    PagesFixtures.assertIds(FieldSettings.pageSlots(1), [4, 5, 6, 7, 8] as Array<Number>);
    return true;
}

(:test)
function testStatsMenuHasFiveRows(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var stats = FieldMenus.page(1);
    var names = ["Top left", "Top right", "Left", "Middle", "Right"] as Array<String>;
    var fields = ["Max speed", "Pace", "Average speed", "Lap distance", "Lap time"] as Array<String>;
    for (var i = 0; i < 5; i += 1) {
        var item = stats.getItem(i) as WatchUi.MenuItem;
        TestSupport.assertEq(item.getId(), 4 + i);
        TestSupport.assertEq(item.getLabel(), names[i]);
        TestSupport.assertEq(item.getSubLabel(), fields[i]);
    }
    TestSupport.assertEq(stats.getItem(5), null);
    TestSupport.assertEq((FieldMenus.page(0).getItem(0) as WatchUi.MenuItem).getLabel(), "Big");
    TestSupport.assertEq(FieldMenus.page(0).getItem(4), null);
    return true;
}

(:test)
function testUpgradeFromTheOldLayoutResetsDataFieldsOnce(logger as Test.Logger) as Boolean {
    // An install from before pages v2 keeps its stored slot values, which
    // now mean different cells; the first launch of this version resets them
    // to the new defaults, once, and leaves units alone.
    Application.Properties.setValue(FieldSettings.LAYOUT_KEY, 0);       // as an old install reads
    FieldSettings.write(4, Fields.PUSH_CADENCE);                         // old TECH defaults
    FieldSettings.write(3, Fields.AVG_SPEED);
    FieldSettings.setStatute(true);
    FieldSettings.migrate();
    PagesFixtures.assertIds(FieldSettings.read(), FieldSettings.defaults());
    Test.assert(FieldSettings.statute());                               // units untouched
    // Choices made after the upgrade survive later launches.
    FieldSettings.write(4, Fields.CALORIES);
    FieldSettings.migrate();
    TestSupport.assertEq(FieldSettings.read()[4], Fields.CALORIES);
    FieldSettings.resetDefaults();
    FieldSettings.setStatute(false);
    return true;
}
