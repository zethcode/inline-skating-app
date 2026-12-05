import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// The watch menu's content and its effect on the saved slots. Opening and
// popping the menu views is covered by the simulator walkthrough.
(:test)
module MenuFixtures {
    function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function item(menu as WatchUi.Menu2, index as Number) as WatchUi.MenuItem {
        return menu.getItem(index) as WatchUi.MenuItem;
    }
}

(:test)
function testRootMenuHasBothPagesAndReset(logger as Test.Logger) as Boolean {
    var menu = FieldMenus.root();
    TestSupport.assertEq(MenuFixtures.item(menu, 0).getId(), FieldMenus.ROOT_PAGE0);
    TestSupport.assertEq(MenuFixtures.item(menu, 1).getId(), FieldMenus.ROOT_PAGE1);
    TestSupport.assertEq(MenuFixtures.item(menu, 2).getId(), FieldMenus.ROOT_UNITS);
    TestSupport.assertEq(MenuFixtures.item(menu, 3).getId(), FieldMenus.ROOT_SATELLITES);
    TestSupport.assertEq(MenuFixtures.item(menu, 4).getId(), FieldMenus.ROOT_RESET);
    TestSupport.assertEq(menu.getItem(5), null);
    return true;
}

(:test)
function testPageMenuShowsEachSlotsCurrentField(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var skate = FieldMenus.page(0);
    TestSupport.assertEq(MenuFixtures.item(skate, 0).getId(), 0);
    TestSupport.assertEq(MenuFixtures.item(skate, 0).getSubLabel(), "Speed");
    TestSupport.assertEq(MenuFixtures.item(skate, 3).getSubLabel(), "Time of day");
    var tech = FieldMenus.page(1);
    TestSupport.assertEq(MenuFixtures.item(tech, 0).getId(), 4);
    TestSupport.assertEq(MenuFixtures.item(tech, 0).getSubLabel(), "Max speed");
    TestSupport.assertEq(tech.getItem(5), null);
    return true;
}

(:test)
function testPickerListsEveryFieldAndMarksTheCurrentOne(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var picker = FieldMenus.picker(1);            // SKATE left: Distance
    var order = Fields.pickerOrder();
    var current = MenuFixtures.text(Rez.Strings.MenuCurrent);
    for (var i = 0; i < order.size(); i += 1) {
        var item = MenuFixtures.item(picker, i);
        TestSupport.assertEq(item.getId(), order[i]);
        if (order[i] == Fields.DISTANCE) {
            TestSupport.assertEq(item.getSubLabel(), current);
        } else {
            TestSupport.assertEq(item.getSubLabel(), null);
        }
    }
    TestSupport.assertEq(picker.getItem(order.size()), null);
    return true;
}

(:test)
function testChoosingAFieldSavesItAndUpdatesTheRow(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    var row = MenuFixtures.item(FieldMenus.page(0), 1);
    FieldMenus.choose(1, Fields.PACE, row);
    TestSupport.assertEq(FieldSettings.read()[1], Fields.PACE);
    TestSupport.assertEq(row.getSubLabel(), "Pace");
    TestSupport.assertEq(FieldSettings.read()[0], Fields.SPEED);   // other slots untouched
    FieldSettings.resetDefaults();
    return true;
}

(:test)
function testResetNeedsAnExplicitYes(logger as Test.Logger) as Boolean {
    FieldSettings.resetDefaults();
    FieldSettings.write(0, Fields.PACE);
    var confirm = new ResetConfirmDelegate();
    confirm.onResponse(WatchUi.CONFIRM_NO);
    TestSupport.assertEq(FieldSettings.read()[0], Fields.PACE);
    confirm.onResponse(WatchUi.CONFIRM_YES);
    TestSupport.assertEq(FieldSettings.read()[0], Fields.SPEED);
    return true;
}

(:test)
function testGearHitArea(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Start(240, 240);
    TestSupport.assertEq(g.gearX, 30);
    TestSupport.assertEq(g.gearY, 55);
    Test.assert(g.gearHit(30, 55));
    Test.assert(g.gearHit(0, 0));
    Test.assert(!g.gearHit(200, 55));     // the START hint side
    Test.assert(!g.gearHit(30, 150));     // the middle of the screen
    return true;
}

(:test)
function testStartViewGearNeedsLayout(logger as Test.Logger) as Boolean {
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    var view = new StartView(m);
    Test.assert(!view.gearHit(30, 55));   // before onLayout
    view.onLayout(new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc());
    Test.assert(view.gearHit(30, 55));
    return true;
}

(:test)
function testUnitsRowShowsAndTogglesTheChoice(logger as Test.Logger) as Boolean {
    FieldSettings.setStatute(false);
    var row = MenuFixtures.item(FieldMenus.root(), 2);
    TestSupport.assertEq(row.getSubLabel(), "Kilometres");
    FieldMenus.toggleUnits(row);
    Test.assert(FieldSettings.statute());
    TestSupport.assertEq(row.getSubLabel(), "Miles");
    FieldMenus.toggleUnits(row);
    Test.assert(!FieldSettings.statute());
    TestSupport.assertEq(row.getSubLabel(), "Kilometres");
    return true;
}

(:test)
function testSatellitesRowShowsAndCyclesTheChoice(logger as Test.Logger) as Boolean {
    // Satellites spec §2: a tap cycles GLONASS -> Galileo -> GPS only -> GLONASS.
    Satellites.write(Satellites.DEFAULT);
    var row = MenuFixtures.item(FieldMenus.root(), 3);
    TestSupport.assertEq(row.getSubLabel(), "GPS + GLONASS");
    FieldMenus.cycleSatellites(row);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS_GALILEO);
    TestSupport.assertEq(row.getSubLabel(), "GPS + Galileo");
    FieldMenus.cycleSatellites(row);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS);
    TestSupport.assertEq(row.getSubLabel(), "GPS only");
    FieldMenus.cycleSatellites(row);
    TestSupport.assertEq(Satellites.read(), Satellites.GPS_GLONASS);
    TestSupport.assertEq(row.getSubLabel(), "GPS + GLONASS");
    return true;
}
