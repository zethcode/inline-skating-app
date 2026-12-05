import Toybox.Lang;
import Toybox.Test;

(:test)
function testHeroRegionsOn240(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Hero(240, 240);
    TestSupport.assertEq(g.centerX, 120);
    TestSupport.assertEq(g.headerCenterY, 19);
    TestSupport.assertEq(g.headerTitleX, 26);
    TestSupport.assertEq(g.headerTimeX, 228);
    TestSupport.assertEq(g.headerDotX(76), 146);   // a 10-hour timer
    TestSupport.assertEq(g.heroTop, 40);
    TestSupport.assertEq(g.heroBottom, 154);
    TestSupport.assertEq(g.heroLabelY, 54);
    TestSupport.assertEq(g.heroValueY, 116);
    TestSupport.assertEq(g.heroNumY, 81);
    TestSupport.assertEq(g.heroUnitY, 133);
    TestSupport.assertEq(g.footerTop, 156);
    TestSupport.assertEq(g.footerValueY, 179);
    TestSupport.assertEq(g.footerLabelY, 210);
    TestSupport.assertEq(g.cellWidth, 74);
    TestSupport.assertEq(g.dotsY, 233);
    TestSupport.assertEq(g.heroMaxWidth, 220);
    TestSupport.assertEq(g.slotMaxWidth, 70);
    return true;
}

(:test)
function testFooterCellsOn240(logger as Test.Logger) as Boolean {
    var g = new LayoutGeometry.Hero(240, 240);
    TestSupport.assertEq(g.cellLeft(0), 8);
    TestSupport.assertEq(g.cellLeft(1), 82);
    TestSupport.assertEq(g.cellLeft(2), 156);
    TestSupport.assertEq(g.cellCenterX(0), 45);
    TestSupport.assertEq(g.cellCenterX(1), 119);
    TestSupport.assertEq(g.cellCenterX(2), 193);
    // The last cell ends inside the right corner inset.
    Test.assert(g.cellLeft(2) + g.cellWidth <= 240 - LayoutGeometry.CORNER_INSET);
    return true;
}

(:test)
function testHeroRegionsDoNotOverlapOn260(logger as Test.Logger) as Boolean {
    // Sanity only: a round 260 px target is not supported yet.
    var g = new LayoutGeometry.Hero(260, 260);
    Test.assert(g.heroTop > LayoutGeometry.HEADER_H);
    Test.assert(g.heroLabelY < g.heroValueY);
    Test.assert(g.heroValueY < g.heroBottom);
    Test.assert(g.heroNumY < g.heroUnitY);
    Test.assert(g.heroUnitY < g.heroBottom);
    Test.assert(g.duoValueY < g.duoTitleY);
    Test.assert(g.duoTitleY < g.duoUnitY);
    Test.assert(g.duoUnitY < g.heroBottom);
    Test.assert(g.heroBottom < g.footerTop);
    Test.assert(g.footerValueY < g.footerLabelY);
    Test.assert(g.footerLabelY < g.dotsY);
    Test.assert(g.dotsY < 260);
    Test.assert(g.cellWidth > 0);
    return true;
}

(:test)
function testPausedRowsOn240(logger as Test.Logger) as Boolean {
    var p = new LayoutGeometry.Paused(240, 240);
    TestSupport.assertEq(p.bandBottom, 78);
    TestSupport.assertEq(p.rowHeight, 44);
    TestSupport.assertEq(p.rowTop(LayoutGeometry.ROW_RESUME), 78);
    TestSupport.assertEq(p.rowTop(LayoutGeometry.ROW_SAVE), 122);
    TestSupport.assertEq(p.rowTop(LayoutGeometry.ROW_DISCARD), 166);
    TestSupport.assertEq(p.footerTop, 210);
    TestSupport.assertEq(p.footerY, 225);
    return true;
}

(:test)
function testPausedRowHitTesting(logger as Test.Logger) as Boolean {
    var p = new LayoutGeometry.Paused(240, 240);
    TestSupport.assertEq(p.rowAt(10), null);    // band
    TestSupport.assertEq(p.rowAt(77), null);    // last band pixel
    TestSupport.assertEq(p.rowAt(78), LayoutGeometry.ROW_RESUME);
    TestSupport.assertEq(p.rowAt(121), LayoutGeometry.ROW_RESUME);
    TestSupport.assertEq(p.rowAt(122), LayoutGeometry.ROW_SAVE);
    TestSupport.assertEq(p.rowAt(165), LayoutGeometry.ROW_SAVE);
    TestSupport.assertEq(p.rowAt(166), LayoutGeometry.ROW_DISCARD);
    TestSupport.assertEq(p.rowAt(209), LayoutGeometry.ROW_DISCARD);
    TestSupport.assertEq(p.rowAt(210), null);   // footer
    TestSupport.assertEq(p.rowAt(239), null);
    return true;
}
