import Toybox.Lang;
import Toybox.Test;
import Toybox.Graphics;
import Toybox.System;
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

    // A VCENTER-drawn line of height `h` at `y` covers top(y, h)..bottom(y, h).
    function top(y as Number, h as Number) as Number {
        return y - h / 2;
    }

    function bottom(y as Number, h as Number) as Number {
        return y - h / 2 + h;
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
function testTopRegionsNeverOverlap(logger as Test.Logger) as Boolean {
    // Every font a value can step down to, boxed by its full height
    // (restyle spec §3.3–3.5). Boxes may touch; they may not overlap.
    var g = new LayoutGeometry.Hero(240, 240);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    var hero = Fonts.heroList();
    for (var i = 0; i < hero.size(); i += 1) {
        var h = Graphics.getFontHeight(hero[i]);
        // SKATE: value, then the unit line, then the rule.
        Test.assert(FitFixtures.top(g.heroNumY, h) >= g.heroTop);
        Test.assert(FitFixtures.bottom(g.heroNumY, h) <= FitFixtures.top(g.heroUnitY, labelH));
        // HEART: "ZONE n", then the heart rate, inside the band.
        Test.assert(FitFixtures.bottom(g.heroLabelY, labelH) <= FitFixtures.top(g.heroValueY, h));
        Test.assert(FitFixtures.bottom(g.heroValueY, h) <= g.heroBottom);
    }
    Test.assert(FitFixtures.bottom(g.heroUnitY, labelH) <= g.heroBottom);
    var duo = Fonts.duoList();
    for (var i = 0; i < duo.size(); i += 1) {
        var h = Graphics.getFontHeight(duo[i]);
        // STATS with a unit: value, title, unit.
        Test.assert(FitFixtures.top(g.duoValueY, h) >= g.heroTop);
        Test.assert(FitFixtures.bottom(g.duoValueY, h) <= FitFixtures.top(g.duoTitleY, labelH));
        // STATS without one: value and title.
        Test.assert(FitFixtures.top(g.duoPairValueY, h) >= g.heroTop);
        Test.assert(FitFixtures.bottom(g.duoPairValueY, h) <= FitFixtures.top(g.duoPairTitleY, labelH));
    }
    Test.assert(FitFixtures.bottom(g.duoTitleY, labelH) <= FitFixtures.top(g.duoUnitY, labelH));
    Test.assert(FitFixtures.bottom(g.duoUnitY, labelH) <= g.heroBottom);
    Test.assert(FitFixtures.bottom(g.duoPairTitleY, labelH) <= g.heroBottom);
    return true;
}

(:test)
function testFooterNeverOverlaps(logger as Test.Logger) as Boolean {
    // Value, then its label, clear of the HEART zone strip above and the
    // page dots below.
    var g = new LayoutGeometry.Hero(240, 240);
    var labelH = Graphics.getFontHeight(Fonts.LABEL);
    var slot = Fonts.slotList();
    for (var i = 0; i < slot.size(); i += 1) {
        var h = Graphics.getFontHeight(slot[i]);
        Test.assert(FitFixtures.top(g.footerValueY, h) >= g.heroBottom + LayoutGeometry.ZONE_STRIP_H);
        Test.assert(FitFixtures.bottom(g.footerValueY, h) <= FitFixtures.top(g.footerLabelY, labelH));
    }
    Test.assert(FitFixtures.bottom(g.footerLabelY, labelH) <= g.dotsY - 3 - FitFixtures.PADDING);
    return true;
}

(:test)
function testHeaderFitsTenHourTimerAndLongestTitle(logger as Test.Logger) as Boolean {
    // Icon, title, GPS dot, time, left to right (restyle spec §3.1).
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    // The widest timer: the widest digit in every place of "HH:MM:SS", so
    // proportional digits cannot sneak past (any session under 100 h).
    var digit = "0";
    for (var d = 1; d <= 9; d += 1) {
        if (FitFixtures.width(dc, d.toString(), Fonts.HEADER) > FitFixtures.width(dc, digit, Fonts.HEADER)) {
            digit = d.toString();
        }
    }
    var time = digit + digit + ":" + digit + digit + ":" + digit + digit;
    var timeW = FitFixtures.width(dc, time, Fonts.HEADER);
    Test.assert(timeW >= FitFixtures.width(dc, Format.duration(36000000 + 59 * 60000), Fonts.HEADER));
    // The dot ends before the time starts.
    Test.assert(g.headerDotX(timeW) + LayoutGeometry.GPS_DOT_R < g.headerTimeX - timeW);
    var dotLeft = g.headerDotX(timeW) - LayoutGeometry.GPS_DOT_R;
    Test.assert(Graphics.getFontHeight(Fonts.HEADER) <= LayoutGeometry.HEADER_H);
    Test.assert(LayoutGeometry.ICON_SIZE <= LayoutGeometry.HEADER_H);
    Test.assert(g.insetX + LayoutGeometry.ICON_SIZE + 4 <= g.headerTitleX);
    Test.assert(g.headerTimeX <= 240 - g.insetX);
    // Every possible left-side title must end before the dot starts.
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
        logger.debug("title '" + titles[i] + "' ends " + right + ", dot starts " + dotLeft);
        Test.assert(right + LayoutGeometry.DOT_GAP <= dotLeft);
    }
    return true;
}

(:test)
function testSpeedLinesNeverTouchTheValue(logger as Test.Logger) as Boolean {
    // The lines stop short of the value's ink, which leans past the measured
    // width by Fonts.HERO_INK_* (restyle spec §2, §3.3).
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var hero = Fonts.heroList();
    var texts = ["199.8", "24.3", "10:00", "0.0", Format.PLACEHOLDER, "9:59:59"] as Array<String>;
    for (var i = 0; i < texts.size(); i += 1) {
        var font = Fonts.pick(dc, texts[i], hero, g.heroMaxWidth) as Graphics.FontType;
        var w = FitFixtures.width(dc, texts[i], font);
        var len = g.speedLineLength(w);
        logger.debug("'" + texts[i] + "' " + w + " px: lines " + len);
        if (len > 0) {
            Test.assert(len >= LayoutGeometry.SPEED_MIN);
            var inkLeft = g.centerX - w / 2 - Fonts.HERO_INK_LEFT;
            var inkRight = g.centerX - w / 2 + w + Fonts.HERO_INK_RIGHT;
            Test.assert(g.insetX + len + 2 <= inkLeft);
            Test.assert(240 - g.insetX - len >= inkRight + 2);
        }
    }
    Test.assert(g.speedLineLength(FitFixtures.width(dc, "199.8", hero[0])) == 0);   // no room
    Test.assert(g.speedLineLength(FitFixtures.width(dc, "24.3", hero[0])) > 0);
    // The rows stay inside the smallest hero font's box.
    var smallest = Graphics.getFontHeight(hero[hero.size() - 1]);
    var reach = LayoutGeometry.SPEED_ROW + LayoutGeometry.SPEED_THICK / 2 + 1;
    Test.assert(g.heroNumY - reach >= FitFixtures.top(g.heroNumY, smallest));
    Test.assert(g.heroNumY + reach <= FitFixtures.bottom(g.heroNumY, smallest));
    return true;
}

(:test)
function testZoneStripAndHeartFooterFit(logger as Test.Logger) as Boolean {
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    // Five segments, apart, inside the insets.
    Test.assert(g.zoneSegLeft(0) >= g.insetX);
    for (var i = 0; i < 4; i += 1) {
        Test.assert(g.zoneSegLeft(i) + g.zoneSegWidth < g.zoneSegLeft(i + 1));
    }
    Test.assert(g.zoneSegLeft(4) + g.zoneSegWidth <= 240 - g.insetX);
    // Footer dividers start below the strip on HEART, right after the rule
    // elsewhere; they run to the same bottom.
    Test.assert(g.dividerTop(true) >= g.heroBottom + LayoutGeometry.ZONE_STRIP_H);
    TestSupport.assertEq(g.dividerTop(false), g.footerTop);
    Test.assert(g.dividerTop(true) < g.dividerBottom);
    // A heart icon and its label share a 112 px cell.
    Test.assert(LayoutGeometry.FOOT_ICON <= Graphics.getFontHeight(Fonts.LABEL));
    var ids = [Fields.AVG_HR, Fields.MAX_HR] as Array<Number>;
    for (var i = 0; i < ids.size(); i += 1) {
        var w = FitFixtures.width(dc, FitFixtures.label(Fields.slotLabelId(ids[i])), Fonts.LABEL);
        Test.assert(LayoutGeometry.FOOT_ICON + LayoutGeometry.FOOT_ICON_GAP + w <= g.duoMaxWidth);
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

(:test)
function testHeroFontMemory(logger as Test.Logger) as Boolean {
    // Restyle spec §1: the italic font costs about 2.6 KB while loaded. Its
    // cost is measured here; the release peak is walkthrough §9.
    var before = System.getSystemStats().usedMemory;
    var hero = Fonts.heroList();
    var cost = System.getSystemStats().usedMemory - before;
    logger.debug("hero font list: " + cost + " bytes; free " + System.getSystemStats().freeMemory
        + " of " + System.getSystemStats().totalMemory);
    Test.assert(hero.size() == 3);
    Test.assert(cost < 4096);
    return true;
}

(:test)
function testLapBannerFits(logger as Test.Logger) as Boolean {
    // The widest banners, in both unit systems, fit the hero width and the
    // banner's height (auto-lap spec §4).
    var dc = FitFixtures.dc();
    var g = new LayoutGeometry.Hero(240, 240);
    var lap = FitFixtures.label(Rez.Strings.LapBanner);
    var auto = FitFixtures.label(Rez.Strings.AutoLapBanner);
    Test.assert(Graphics.getFontHeight(Fonts.MENU) <= LayoutGeometry.BANNER_H);
    var texts = [Format.lapBanner(lap, auto, "", 999, null, false)] as Array<String>;
    var loops = [100.0, 99990.0, 160934.0, 999000.0] as Array<Float>;
    for (var u = 0; u < 2; u += 1) {
        var unit = FitFixtures.label(u == 1 ? Rez.Strings.UnitMi : Rez.Strings.UnitKm);
        for (var i = 0; i < loops.size(); i += 1) {
            texts.add(Format.lapBanner(lap, auto, unit, 2, loops[i], u == 1));
        }
    }
    for (var i = 0; i < texts.size(); i += 1) {
        var w = FitFixtures.width(dc, texts[i], Fonts.MENU);
        logger.debug("banner '" + texts[i] + "' = " + w);
        Test.assert(w <= g.heroMaxWidth);
    }
    return true;
}
