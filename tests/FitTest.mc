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

    // The widest value every field can produce, in two variants so both lap
    // formats and both clock hours are covered.
    function widest(lapMs as Number, clockMin as Number) as Snapshot {
        var s = new Snapshot();
        s.speed = 55.5;           s.maxSpeed = 55.5;      s.avgSpeed = 55.5;
        s.lapAvgSpeed = 55.5;     s.distance = 100000.0;  s.lapDistance = 100000.0;
        s.heartRate = 199;        s.maxHeartRate = 199;   s.avgHeartRate = 199;
        s.hrZone = 5;             s.calories = 9999;      s.timeOfDayMin = clockMin;
        s.pushCadence = 199;      s.maxPushCadence = 199; s.avgPushCadence = 199;
        s.glideRatio = 100;       s.pushIndex = 100;      s.symmetry = 0;
        s.lapElapsedMs = lapMs;
        return s;
    }

    // The slowest pace that can show: 33:20 /km, 53:39 /mi.
    function slowest() as Snapshot {
        var s = new Snapshot();
        s.speed = 0.5;
        return s;
    }

    function snapshots() as Array<Snapshot> {
        return [
            widest(35999000, 23 * 60 + 59),    // "9:59:59", "23:59" / "11:59"
            widest(36001000, 12 * 60 + 59),    // "10:00",   "12:59"
            slowest(),
            new Snapshot()                     // every value "--"
        ] as Array<Snapshot>;
    }
}

(:test)
function testEveryFieldFitsEverySlot(logger as Test.Logger) as Boolean {
    // Any field can be put in any slot, so every field's widest value must
    // fit both slot sizes after stepping down (configurable-fields §5.2).
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var snapshots = FitFixtures.snapshots();
    var heroFonts = Fonts.heroList();
    var slotFonts = Fonts.slotList();
    for (var id = 0; id < Fields.COUNT; id += 1) {
        for (var k = 0; k < snapshots.size(); k += 1) {
            for (var u = 0; u < 4; u += 1) {
                var text = Fields.value(id, snapshots[k], u % 2 == 1, u < 2);
                var heroFit = Fonts.pick(dc, text, heroFonts, g.heroMaxWidth) != null;
                var slotFit = Fonts.pick(dc, text, slotFonts, g.slotMaxWidth) != null;
                if (!heroFit || !slotFit) {
                    logger.debug("field " + id + " '" + text + "' hero=" + heroFit + " slot=" + slotFit);
                }
                Test.assert(heroFit && slotFit);
            }
        }
    }
    return true;
}

(:test)
function testFontsStepDown(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    // Short values keep the italic hero font; a ten-hour lap falls back to
    // the biggest upright one (restyle spec §2). A FontResource is compared
    // by reference: assertEq cannot format one.
    var hero = Fonts.heroList();
    TestSupport.assertEq(Graphics.getFontHeight(hero[0]), 73);   // the generated italic
    Test.assert(Fonts.pick(dc, "199.8", hero, g.heroMaxWidth) == hero[0]);
    Test.assert(Fonts.pick(dc, "10:00", hero, g.heroMaxWidth) == hero[0]);
    TestSupport.assertEq(Fonts.pick(dc, "9:59:59", hero, g.heroMaxWidth), Graphics.FONT_NUMBER_HOT);
    TestSupport.assertEq(Fonts.pick(dc, "100.0", Fonts.slotList(), g.slotMaxWidth), Graphics.FONT_NUMBER_MILD);
    // A long lap time steps down in a small slot.
    TestSupport.assertEq(Fonts.pick(dc, "9:59:59", Fonts.slotList(), g.slotMaxWidth), Graphics.FONT_MEDIUM);
    // Too wide for every font: the reason Format.lapTime drops seconds at 10 h.
    TestSupport.assertEq(Fonts.pick(dc, "10:00:01", Fonts.slotList(), g.slotMaxWidth), null);
    return true;
}

(:test)
function testEveryLabelFits(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    for (var id = 0; id < Fields.COUNT; id += 1) {
        var slot = FitFixtures.label(Fields.slotLabelId(id));
        var w = FitFixtures.width(dc, slot, Fonts.LABEL);
        if (w > g.slotMaxWidth) { logger.debug("slot label '" + slot + "' = " + w); }
        Test.assert(w <= g.slotMaxWidth);
        // STATS titles and units fit a top cell; the SKATE line fits the hero.
        var title = FitFixtures.label(Fields.titleId(id));
        w = FitFixtures.width(dc, title, Fonts.LABEL);
        if (w > g.duoMaxWidth) { logger.debug("title '" + title + "' = " + w); }
        Test.assert(w <= g.duoMaxWidth);
        for (var u = 0; u < 2; u += 1) {
            var unit = Fields.unitId(id, u == 1);
            if (unit != null) {
                Test.assert(FitFixtures.width(dc, FitFixtures.label(unit), Fonts.LABEL) <= g.duoMaxWidth);
            }
            Test.assert(FitFixtures.width(dc, Fields.heroLine(id, u == 1), Fonts.LABEL) <= g.heroMaxWidth);
        }
    }
    return true;
}

(:test)
function testValuesSitBetweenLabelAndEdge(logger as Test.Logger) as Boolean {
    // Vertical fit for the largest font of each role; smaller fonts are shorter.
    var g = new LayoutGeometry.Hero(240, 240);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    var heroH = Graphics.getFontHeight(Fonts.heroList()[0]);
    Test.assert(g.heroValueY - heroH / 2 >= g.heroLabelY + labelH / 2);
    Test.assert(g.heroValueY + heroH / 2 <= g.heroBottom);
    var slotH = Graphics.getFontHeight(Fonts.slotList()[0]);
    Test.assert(g.footerValueY - slotH / 2 >= g.footerLabelY + labelH / 2);
    Test.assert(g.footerValueY + slotH / 2 <= g.dotsY - FitFixtures.PADDING);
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
        FitFixtures.label(Rez.Strings.PageStats),
        FitFixtures.label(Rez.Strings.PageHeart),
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

(:test)
function testErrorMessagesFit(logger as Test.Logger) as Boolean {
    // Start screen and Paused footer show these across the full width.
    var dc = FitFixtures.dc();
    var maxW = 240 - 2 * LayoutGeometry.CORNER_INSET;
    var messages = [Rez.Strings.ErrStartFailed, Rez.Strings.ErrSaveFailed, Rez.Strings.ErrNoRecorder] as Array<ResourceId>;
    for (var i = 0; i < messages.size(); i += 1) {
        var text = FitFixtures.label(messages[i]);
        var w = FitFixtures.width(dc, text, Fonts.LABEL);
        logger.debug("error '" + text + "' = " + w + " / " + maxW);
        Test.assert(w <= maxW);
    }
    return true;
}
