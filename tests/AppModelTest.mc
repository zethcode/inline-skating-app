import Toybox.Lang;
import Toybox.Test;

(:test)
module ModelFixtures {
    // Tests share the simulator's saved settings with the prototype app, so a
    // model must never be built on whatever layout was last saved there.
    function model() as AppModel {
        FieldSettings.resetDefaults();
        return new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    }

    // Reports a different value on every fill, whatever the state — like a
    // live source whose Activity.Info resets after session.save().
    // Reports whatever elapsed time the test sets.
    class ClockSource extends Source {
        var nowMs as Number = 0;

        function initialize() {
            Source.initialize();
        }

        function fill(s as Snapshot) as Void {
            s.elapsedMs = nowMs;
        }
    }

    class CountingSource extends Source {
        var fills as Number = 0;

        function initialize() {
            Source.initialize();
        }

        function fill(s as Snapshot) as Void {
            fills += 1;
            s.elapsedMs = fills * 1000;
        }
    }
}

(:test)
function testLapCountsOnlyAcceptedLaps(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    Test.assert(!m.send(SessionState.EV_LAP));          // refused in IDLE
    TestSupport.assertEq(m.snapshot.lapNumber, 0);
    Test.assert(m.send(SessionState.EV_START));
    Test.assert(m.send(SessionState.EV_LAP));
    Test.assert(m.send(SessionState.EV_LAP));
    TestSupport.assertEq(m.snapshot.lapNumber, 2);
    return true;
}

(:test)
function testPauseShowsMenuAndResumeHidesIt(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    Test.assert(!m.pausedMenuVisible);
    m.send(SessionState.EV_PAUSE);
    Test.assert(m.pausedMenuVisible);
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_PAUSED);
    m.send(SessionState.EV_RESUME);
    Test.assert(!m.pausedMenuVisible);
    return true;
}

(:test)
function testRefusedEventChangesNothing(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    Test.assert(!m.send(SessionState.EV_SAVE));         // must pause first
    TestSupport.assertEq(m.state(), SessionState.STATE_RECORDING);
    Test.assert(!m.pausedMenuVisible);
    return true;
}

(:test)
function testTickCopiesStateThenFills(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.tick();
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_RECORDING);
    TestSupport.assertEq(m.snapshot.elapsedMs, 1000);
    return true;
}

(:test)
function testPagesWrapBothWays(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    TestSupport.assertEq(m.pageIndex, 0);
    m.nextPage();
    TestSupport.assertEq(m.pageIndex, 1);
    m.nextPage();
    TestSupport.assertEq(m.pageIndex, 2);
    m.nextPage();
    TestSupport.assertEq(m.pageIndex, 0);
    m.previousPage();
    TestSupport.assertEq(m.pageIndex, 2);
    TestSupport.assertEq(m.currentPage().kind, Pages.HEART);
    m.previousPage();
    TestSupport.assertEq(m.currentPage().top[0], Fields.MAX_SPEED);
    return true;
}

(:test)
function testLapBannerLastsTwoSeconds(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    Test.assert(!m.lapBannerVisible(5000));
    m.markLap(1000);
    Test.assert(m.lapBannerVisible(1000));
    Test.assert(m.lapBannerVisible(2999));
    Test.assert(!m.lapBannerVisible(3000));
    return true;
}

(:test)
function testScreenForEveryState(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_START);
    m.send(SessionState.EV_START);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_DATA);
    m.send(SessionState.EV_PAUSE);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_PAUSED);
    m.pausedMenuVisible = false;                     // bottom button on Paused
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_DATA);
    m.send(SessionState.EV_SAVE);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_SUMMARY);
    return true;
}

(:test)
function testDiscardedMapsToStart(logger as Test.Logger) as Boolean {
    // The app exits right after a discard; if a frame is drawn first it must
    // not be the data page of a session that no longer exists.
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.send(SessionState.EV_PAUSE);
    m.send(SessionState.EV_DISCARD);
    TestSupport.assertEq(Navigator.screenFor(m), Navigator.SCREEN_START);
    return true;
}

(:test)
function testSavedSnapshotIsFrozen(logger as Test.Logger) as Boolean {
    // The summary must keep showing the session that was saved, even if the
    // source reports something else afterwards.
    var source = new ModelFixtures.CountingSource();
    var m = new AppModel(new FakeController(), source);
    m.send(SessionState.EV_START);
    m.tick();
    m.send(SessionState.EV_PAUSE);
    m.tick();
    var saved = m.snapshot.elapsedMs;
    m.send(SessionState.EV_SAVE);
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.elapsedMs, saved);
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_SAVED);
    return true;
}

(:test)
function testLapBeforeFirstLapIsTheWholeSession(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.tick();
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, m.snapshot.elapsedMs);
    TestSupport.assertEq(m.snapshot.lapDistance, m.snapshot.distance);
    Test.assert(m.snapshot.lapAvgSpeed != null);
    return true;
}

(:test)
function testLapRestartsAtEachLap(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.tick();
    m.tick();
    m.tick();
    m.send(SessionState.EV_LAP);
    var distanceAtLap = m.snapshot.distance as Float;     // filled fresh at the press
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 2000);
    var lapDistance = m.snapshot.lapDistance as Float;
    var expected = (m.snapshot.distance as Float) - distanceAtLap;
    Test.assert((lapDistance - expected).abs() < 0.001);
    m.send(SessionState.EV_LAP);
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 1000);
    return true;
}

(:test)
function testLapValuesFollowMissingInputs(logger as Test.Logger) as Boolean {
    // The nulls scenario still runs the timer but has no distance.
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NULLS, 1));
    m.send(SessionState.EV_START);
    m.tick();
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 2000);
    TestSupport.assertEq(m.snapshot.lapDistance, null);
    TestSupport.assertEq(m.snapshot.lapAvgSpeed, null);
    return true;
}

(:test)
function testLapStartsFromAFreshFill(logger as Test.Logger) as Boolean {
    // Lap boundaries use values read at the press, not the last tick's
    // (real-recording spec §4.4). ClockSource reports whatever time the test
    // sets, so time can pass between ticks.
    var clock = new ModelFixtures.ClockSource();
    var m = new AppModel(new FakeController(), clock);
    m.send(SessionState.EV_START);
    clock.nowMs = 1000;
    m.tick();                                // last tick saw 1000 ms
    clock.nowMs = 1800;
    m.send(SessionState.EV_LAP);             // pressed at 1800 ms, between ticks
    clock.nowMs = 3000;
    m.tick();
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 1200);   // a stale start would give 2000
    return true;
}

(:test)
function testSaveOnExitGoesThroughTheController(logger as Test.Logger) as Boolean {
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    Test.assert(m.saveOnExit());
    TestSupport.assertEq(m.state(), SessionState.STATE_SAVED);
    TestSupport.assertEq(m.snapshot.state, SessionState.STATE_SAVED);
    return true;
}

(:test)
function testBaseSourceLifecycleIsHarmless(logger as Test.Logger) as Boolean {
    var source = new Source();
    source.enable();
    source.disable();
    var fake = new FakeSource(Scenario.NORMAL, 1);
    fake.enable();
    fake.disable();
    return true;
}

(:test)
function testLapFieldsReadZeroRightAfterALap(logger as Test.Logger) as Boolean {
    // The skater looks at the watch right after pressing lap; lap fields must
    // read 0, not "--", before the next tick.
    var m = ModelFixtures.model();
    m.send(SessionState.EV_START);
    m.tick();
    m.tick();
    m.send(SessionState.EV_LAP);
    TestSupport.assertEq(m.snapshot.lapElapsedMs, 0);
    TestSupport.assertEq(m.snapshot.lapDistance, 0.0);
    TestSupport.assertEq(Fields.value(Fields.LAP_TIME, m.snapshot, false, true), "0:00");
    return true;
}
