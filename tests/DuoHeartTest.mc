import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Geometry, fonts and colours for the STATS (two on top) and HEART layouts
// (pages-v2 spec §2). Uses FitFixtures from FitTest.mc.

(:test)
function testDuoCellsOn240(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Hero(240, 240);
    TestSupport.assertEq(g.duoCellWidth, 112);
    TestSupport.assertEq(g.duoMaxWidth, 108);
    TestSupport.assertEq(g.duoCenterX(0), 64);
    TestSupport.assertEq(g.duoCenterX(1), 176);
    TestSupport.assertEq(g.duoValueY, 108);
    Test.assert(g.duoCenterX(1) + g.duoCellWidth / 2 <= 240 - LayoutGeometry.CORNER_INSET);
    return true;
}

(:test)
function testEveryFieldFitsADuoCell(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var snapshots = FitFixtures.snapshots();
    for (var id = 0; id < Fields.COUNT; id += 1) {
        for (var k = 0; k < snapshots.size(); k += 1) {
            for (var u = 0; u < 4; u += 1) {
                var text = Fields.value(id, snapshots[k], u % 2 == 1, u < 2);
                var fit = Fonts.pick(dc, text, Fonts.duoList(), g.duoMaxWidth) != null;
                if (!fit) { logger.debug("duo: field " + id + " '" + text + "'"); }
                Test.assert(fit);
            }
        }
    }
    return true;
}

(:test)
function testDuoValueSitsBetweenLabelAndRule(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Hero(240, 240);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    var valueH = Graphics.getFontHeight(Fonts.duoList()[0]);
    Test.assert(g.duoValueY - valueH / 2 >= g.heroLabelY + labelH / 2);
    Test.assert(g.duoValueY + valueH / 2 <= g.heroBottom);
    return true;
}

(:test)
function testHeartBandFitsItsText(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var widest = ["255", Format.PLACEHOLDER] as Array<String>;
    for (var i = 0; i < widest.size(); i += 1) {
        Test.assert(Fonts.pick(dc, widest[i], Fonts.heroList(), g.heroMaxWidth) != null);
    }
    var zone = FitFixtures.label(Rez.Strings.HeartZone) + " " + Format.PLACEHOLDER;
    Test.assert(FitFixtures.width(dc, zone, Fonts.LABEL) <= g.heroMaxWidth);
    return true;
}

(:test)
function testZoneColoursFollowGarmin(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Status.zoneColor(1), Theme.ZONE_1);
    TestSupport.assertEq(Status.zoneColor(2), Theme.ZONE_2);
    TestSupport.assertEq(Status.zoneColor(3), Theme.ZONE_3);
    TestSupport.assertEq(Status.zoneColor(4), Theme.ZONE_4);
    TestSupport.assertEq(Status.zoneColor(5), Theme.ZONE_5);
    TestSupport.assertEq(Status.zoneColor(0), Theme.ZONE_0);
    TestSupport.assertEq(Status.zoneColor(null), Theme.ZONE_NONE);
    TestSupport.assertEq(Status.zoneColor(9), Theme.ZONE_NONE);      // nonsense: treated as none
    return true;
}

(:test)
function testZoneTextStaysReadable(logger as Test.Logger) as Boolean {
    // Black on the bright zone colours, white on the dark "zone 0" and "none".
    for (var z = 1; z <= 5; z += 1) {
        TestSupport.assertEq(Status.zoneTextColor(z), Graphics.COLOR_BLACK);
    }
    TestSupport.assertEq(Status.zoneTextColor(0), Graphics.COLOR_WHITE);
    TestSupport.assertEq(Status.zoneTextColor(null), Graphics.COLOR_WHITE);
    return true;
}
