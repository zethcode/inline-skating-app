import Toybox.Graphics;
import Toybox.System;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Draws every screen, in every state it can appear in, under every fake-data
// scenario, onto an off-screen buffer. Catches the crash a null or an
// unexpected value would cause before anyone has to find it by hand.
(:test)
module RenderFixtures {

    function scenarios() as Array<Number> {
        return [
            Scenario.NORMAL, Scenario.NULLS, Scenario.EXTREMES,
            Scenario.GPS_LOST, Scenario.LOW_BATTERY
        ] as Array<Number>;
    }

    function draw(view as WatchUi.View, w as Number, h as Number) as Void {
        var dc = new Graphics.BufferedBitmap({:width => w, :height => h}).getDc();
        view.onLayout(dc);
        view.onUpdate(dc);
    }

    // A model that has been ticked a few times in `state`.
    function model(scenario as Number, events as Array<Number>) as AppModel {
        var m = new AppModel(new FakeController(), new FakeSource(scenario, 1));
        for (var i = 0; i < events.size(); i += 1) {
            m.send(events[i]);
        }
        for (var t = 0; t < 7; t += 1) {
            m.tick();
        }
        return m;
    }
}

(:test)
function testStartViewRendersEveryScenario(logger as Test.Logger) as Boolean {
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var m = RenderFixtures.model(all[i], [] as Array<Number>);
        RenderFixtures.draw(new StartView(m), 240, 240);
    }
    // The release build's controller always reports an error on the start screen.
    var release = new AppModel(new Controller(), new Source());
    release.tick();
    RenderFixtures.draw(new StartView(release), 240, 240);
    return true;
}

(:test)
function testDataPagesRenderEveryScenarioAndState(logger as Test.Logger) as Boolean {
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var recording = RenderFixtures.model(all[i], [SessionState.EV_START] as Array<Number>);
        var paused = RenderFixtures.model(all[i],
            [SessionState.EV_START, SessionState.EV_PAUSE] as Array<Number>);
        var models = [recording, paused] as Array<AppModel>;
        for (var m = 0; m < models.size(); m += 1) {
            for (var p = 0; p < models[m].pages.size(); p += 1) {
                models[m].pageIndex = p;
                RenderFixtures.draw(new DataPageView(models[m]), 240, 240);
            }
        }
        recording.snapshot.autoPaused = true;
        RenderFixtures.draw(new DataPageView(recording), 240, 240);
    }
    return true;
}

(:test)
function testLapBannerRenders(logger as Test.Logger) as Boolean {
    var m = RenderFixtures.model(Scenario.NORMAL,
        [SessionState.EV_START, SessionState.EV_LAP] as Array<Number>);
    m.markLap(System.getTimer());
    RenderFixtures.draw(new DataPageView(m), 240, 240);
    return true;
}

(:test)
function testPausedAndSummaryRenderEveryScenario(logger as Test.Logger) as Boolean {
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var paused = RenderFixtures.model(all[i],
            [SessionState.EV_START, SessionState.EV_PAUSE] as Array<Number>);
        RenderFixtures.draw(new PausedView(paused), 240, 240);
        var saved = RenderFixtures.model(all[i],
            [SessionState.EV_START, SessionState.EV_PAUSE, SessionState.EV_SAVE] as Array<Number>);
        RenderFixtures.draw(new SummaryView(saved), 240, 240);
    }
    return true;
}

(:test)
function testViewsRenderOn260(logger as Test.Logger) as Boolean {
    // Sanity for future devices; not a supported target.
    var m = RenderFixtures.model(Scenario.EXTREMES, [SessionState.EV_START] as Array<Number>);
    RenderFixtures.draw(new StartView(m), 260, 260);
    RenderFixtures.draw(new DataPageView(m), 260, 260);
    m.send(SessionState.EV_PAUSE);
    RenderFixtures.draw(new PausedView(m), 260, 260);
    RenderFixtures.draw(new SummaryView(m), 260, 260);
    return true;
}

(:test)
function testPausedViewHitTestNeedsLayout(logger as Test.Logger) as Boolean {
    var m = RenderFixtures.model(Scenario.NORMAL,
        [SessionState.EV_START, SessionState.EV_PAUSE] as Array<Number>);
    var v = new PausedView(m);
    TestSupport.assertEq(v.rowAt(100), null);            // before onLayout
    RenderFixtures.draw(v, 240, 240);
    TestSupport.assertEq(v.rowAt(100), LayoutGeometry.ROW_RESUME);
    TestSupport.assertEq(v.rowAt(190), LayoutGeometry.ROW_DISCARD);
    return true;
}

(:test)
function testEveryFieldInEverySlotRenders(logger as Test.Logger) as Boolean {
    // Any field may be placed anywhere; draw each one in all 8 slots under
    // every scenario. One bitmap is reused to keep test memory flat.
    var dc = new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    var all = RenderFixtures.scenarios();
    for (var i = 0; i < all.size(); i += 1) {
        var m = RenderFixtures.model(all[i], [SessionState.EV_START] as Array<Number>);
        for (var id = 0; id < Fields.COUNT; id += 1) {
            m.pages = Pages.fromSettings([id, id, id, id, id, id, id, id, id] as Array<Number>);
            for (var p = 0; p < m.pages.size(); p += 1) {
                m.pageIndex = p;
                var view = new DataPageView(m);
                view.onLayout(dc);
                view.onUpdate(dc);
            }
        }
    }
    return true;
}

(:test)
function testPausedScreenShowsASaveFailure(logger as Test.Logger) as Boolean {
    var recorder = new RecorderFixtures.TestRecorder();
    var m = new AppModel(new SessionController(recorder), new FakeSource(Scenario.NORMAL, 1));
    m.send(SessionState.EV_START);
    m.tick();
    m.send(SessionState.EV_PAUSE);
    recorder.failing = "save";
    Test.assert(!m.send(SessionState.EV_SAVE));
    TestSupport.assertEq(m.state(), SessionState.STATE_PAUSED);
    Test.assert(m.lastError() != null);
    RenderFixtures.draw(new PausedView(m), 240, 240);
    return true;
}

(:test)
function testHeartPageRendersEveryZone(logger as Test.Logger) as Boolean {
    var dc = new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    var m = RenderFixtures.model(Scenario.NORMAL, [SessionState.EV_START] as Array<Number>);
    m.pageIndex = 2;
    // 9 and -1 are nonsense zones: a strip with no outline, never a crash.
    var zones = [null, 0, 1, 2, 3, 4, 5, 9, -1] as Array<Number?>;
    for (var i = 0; i < zones.size(); i += 1) {
        m.snapshot.hrZone = zones[i];
        m.snapshot.heartRate = zones[i] == null ? null : 150;
        var view = new DataPageView(m);
        view.onLayout(dc);
        view.onUpdate(dc);
    }
    return true;
}

(:test)
function testSkateHeroRendersEveryWidth(logger as Test.Logger) as Boolean {
    // Restyle spec §3.3: lines on both sides, no lines ("10:00" fills the
    // hero), the upright fallback ("9:59:59"), and "--"; each under a
    // ten-hour timer with a status title, the widest header.
    var dc = new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    var m = RenderFixtures.model(Scenario.NORMAL, [SessionState.EV_START] as Array<Number>);
    m.pages = Pages.fromSettings([
        Fields.LAP_TIME, Fields.DISTANCE, Fields.HEART_RATE, Fields.TIME_OF_DAY,
        Fields.MAX_SPEED, Fields.LAP_TIME, Fields.AVG_SPEED, Fields.LAP_DISTANCE, Fields.LAP_TIME
    ] as Array<Number>);
    m.snapshot.elapsedMs = 36000000 + 59 * 60000;
    m.snapshot.autoPaused = true;
    var laps = [61000, 36001000, 35999000, null] as Array<Number?>;
    for (var i = 0; i < laps.size(); i += 1) {
        m.snapshot.lapElapsedMs = laps[i];
        for (var p = 0; p < m.pages.size(); p += 1) {
            m.pageIndex = p;
            var view = new DataPageView(m);
            view.onLayout(dc);
            view.onUpdate(dc);
        }
    }
    return true;
}

(:test)
function testAutoLapBannerRenders(logger as Test.Logger) as Boolean {
    // The banner after the press that turned auto-lap on, every page, km
    // and miles.
    var dc = new Graphics.BufferedBitmap({:width => 240, :height => 240}).getDc();
    var m = AutoLapFixtures.armed(new AutoLapFixtures.DistanceSource());
    m.markLap(System.getTimer());
    for (var u = 0; u < 2; u += 1) {
        FieldSettings.setStatute(u == 1);
        for (var p = 0; p < m.pages.size(); p += 1) {
            m.pageIndex = p;
            var view = new DataPageView(m);
            view.onLayout(dc);
            view.onUpdate(dc);
        }
    }
    FieldSettings.setStatute(false);
    return true;
}
