import Toybox.Lang;
import Toybox.Test;
import Toybox.Graphics;
import Toybox.WatchUi;

// Font choices are decided by these tests, not by eye (addendum §3.1).
// Each test measures the widest string a real value can produce.

(:test)
module FitFixtures {

    const PADDING = 4;

    function dc() as Graphics.Dc {
        return new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    }

    function width(dc as Graphics.Dc, text as String, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(text, font);
    }

    function label(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}

(:test)
function testHeroFitsWidestValues(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var maxW = g.width - 2 * g.insetX - FitFixtures.PADDING;
    var widest = [Format.speed(55.5, false), Format.integer(199), Format.PLACEHOLDER] as Array<String>;
    for (var i = 0; i < widest.size(); i += 1) {
        var w = FitFixtures.width(dc, widest[i], Fonts.HERO);
        logger.debug("hero '" + widest[i] + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    var valueH = Graphics.getFontHeight(Fonts.HERO);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(g.heroValueY - valueH / 2 >= g.heroLabelY + labelH / 2);
    Test.assert(g.heroValueY + valueH / 2 <= g.heroBottom);
    return true;
}

(:test)
function testFooterFitsWidestValues(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var maxW = g.cellWidth - FitFixtures.PADDING;
    var widest = [
        Format.distance(100000.0, false), Format.distance(99990.0, false),
        Format.speed(55.5, false), Format.integer(199), Format.balance(0),
        Format.PLACEHOLDER
    ] as Array<String>;
    for (var i = 0; i < widest.size(); i += 1) {
        var w = FitFixtures.width(dc, widest[i], Fonts.FOOTER);
        logger.debug("footer '" + widest[i] + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    var valueH = Graphics.getFontHeight(Fonts.FOOTER);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(g.footerValueY - valueH / 2 >= g.footerLabelY + labelH / 2);
    Test.assert(g.footerValueY + valueH / 2 <= g.dotsY - FitFixtures.PADDING);
    return true;
}

(:test)
function testLabelsFit(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var pages = Pages.fromSettings(FieldSettings.defaults());
    for (var p = 0; p < pages.size(); p += 1) {
        for (var u = 0; u < 2; u += 1) {
            var statute = u == 1;
            var heroLabel = FitFixtures.label(Fields.heroLabelId(pages[p].hero, statute));
            Test.assert(FitFixtures.width(dc, heroLabel, Fonts.LABEL) <= g.width - 2 * g.insetX);
            for (var f = 0; f < 3; f += 1) {
                var text = FitFixtures.label(Fields.slotLabelId(pages[p].footer[f]));
                var w = FitFixtures.width(dc, text, Fonts.LABEL);
                logger.debug("label '" + text + "' = " + w);
                Test.assert(w <= g.cellWidth - FitFixtures.PADDING);
            }
        }
    }
    return true;
}

(:test)
function testHeaderFitsTenHourTimerAndLongestTitle(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);   // "10:59:00"
    var timeLeft = g.headerTimeX - FitFixtures.width(dc, time, Fonts.HEADER);
    Test.assert(Graphics.getFontHeight(Fonts.HEADER) <= LayoutGeometry.HEADER_H);
    // Every possible left-side title must end before the timer starts.
    var titles = [
        FitFixtures.label(Rez.Strings.PageSkate),
        FitFixtures.label(Rez.Strings.PageTechnique),
        FitFixtures.label(Rez.Strings.HeaderPaused),
        FitFixtures.label(Rez.Strings.HeaderAutoPaused),
        FitFixtures.label(Rez.Strings.HeaderBattery) + " 14%"
    ] as Array<String>;
    for (var i = 0; i < titles.size(); i += 1) {
        var right = g.headerTitleX + FitFixtures.width(dc, titles[i], Fonts.LABEL);
        logger.debug("title '" + titles[i] + "' ends " + right + ", timer starts " + timeLeft);
        Test.assert(right + FitFixtures.PADDING <= timeLeft);
    }
    return true;
}

(:test)
function testPausedBandFitsTenHourTimer(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var p = new LayoutGeometry.Paused(240, 240);
    var time = Format.duration(36000000 + 59 * 60000);
    Test.assert(FitFixtures.width(dc, time, Fonts.BIG_TIME) <= p.width - 2 * p.insetX);
    var timeH = Graphics.getFontHeight(Fonts.BIG_TIME);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    Test.assert(p.bandTimeY - timeH / 2 >= p.bandLabelY + labelH / 2);
    Test.assert(p.bandTimeY + timeH / 2 <= p.bandBottom);
    Test.assert(Graphics.getFontHeight(Fonts.MENU) <= p.rowHeight);
    return true;
}
