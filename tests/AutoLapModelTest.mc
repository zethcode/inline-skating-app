import Toybox.Lang;
import Toybox.Test;

// Auto-lap through the model (auto-lap spec §3.2, §4), with a source whose
// distance the test sets.

(:test)
module AutoLapFixtures {

    class DistanceSource extends Source {
        var distanceM as Float? = 0.0;

        function initialize() {
            Source.initialize();
        }

        function fill(s as Snapshot) as Void {
            s.distance = distanceM;
            s.elapsedMs = 0;
        }
    }

    // Recording, with auto-lap on: presses at 0 m and 412 m, so the first
    // auto-lap boundary is 824 m.
    function armed(src as DistanceSource) as AppModel {
        var m = new AppModel(new FakeController(), src);
        m.send(SessionState.EV_START);
        src.distanceM = 0.0;
        m.send(SessionState.EV_LAP);
        src.distanceM = 412.0;
        m.send(SessionState.EV_LAP);
        return m;
    }
}

(:test)
function testAutoLapFiresEachLoopAfterTwoPresses(logger as Test.Logger) as Boolean {
    var src = new AutoLapFixtures.DistanceSource();
    var m = AutoLapFixtures.armed(src);
    TestSupport.assertEq(m.snapshot.lapNumber, 2);
    TestSupport.assertEq(m.armedLoopM(), 412.0);         // the arming press
    src.distanceM = 823.0;
    Test.assert(!m.tick());
    src.distanceM = 830.0;                               // a second late
    Test.assert(m.tick());
    TestSupport.assertEq(m.snapshot.lapNumber, 3);
    TestSupport.assertEq(m.armedLoopM(), null);          // an ordinary lap now
    TestSupport.assertEq(m.snapshot.lapDistance, 0.0);   // lap fields restart
    src.distanceM = 1235.0;                              // boundary is 1236, not 1242
    Test.assert(!m.tick());
    src.distanceM = 1236.0;
    Test.assert(m.tick());
    TestSupport.assertEq(m.snapshot.lapNumber, 4);
    return true;
}

(:test)
function testNoAutoLapBeforeTheLoopIsLearned(logger as Test.Logger) as Boolean {
    // A fresh model is a fresh session: auto-lap is off until two presses.
    var src = new AutoLapFixtures.DistanceSource();
    var m = new AppModel(new FakeController(), src);
    m.send(SessionState.EV_START);
    src.distanceM = 5000.0;
    Test.assert(!m.tick());
    m.send(SessionState.EV_LAP);                         // learning starts
    TestSupport.assertEq(m.armedLoopM(), null);
    src.distanceM = 20000.0;
    Test.assert(!m.tick());
    TestSupport.assertEq(m.snapshot.lapNumber, 1);
    return true;
}

(:test)
function testNoAutoLapWhilePaused(logger as Test.Logger) as Boolean {
    var src = new AutoLapFixtures.DistanceSource();
    var m = AutoLapFixtures.armed(src);
    m.send(SessionState.EV_PAUSE);
    src.distanceM = 900.0;
    Test.assert(!m.tick());
    TestSupport.assertEq(m.snapshot.lapNumber, 2);
    m.send(SessionState.EV_RESUME);
    Test.assert(m.tick());                               // counting carries on
    TestSupport.assertEq(m.snapshot.lapNumber, 3);
    return true;
}

(:test)
function testPressWhileOnResyncsThroughTheModel(logger as Test.Logger) as Boolean {
    var src = new AutoLapFixtures.DistanceSource();
    var m = AutoLapFixtures.armed(src);
    src.distanceM = 700.0;
    m.send(SessionState.EV_LAP);                         // re-sync: next at 1112
    TestSupport.assertEq(m.armedLoopM(), null);
    src.distanceM = 1111.0;
    Test.assert(!m.tick());
    src.distanceM = 1112.0;
    Test.assert(m.tick());
    return true;
}

(:test)
function testOneAutoLapPerTickAfterAJump(logger as Test.Logger) as Boolean {
    // A GPS catch-up past several boundaries records one lap per second.
    var src = new AutoLapFixtures.DistanceSource();
    var m = AutoLapFixtures.armed(src);
    src.distanceM = 2000.0;                              // past 824, 1236, 1648
    Test.assert(m.tick());
    Test.assert(m.tick());
    Test.assert(m.tick());
    Test.assert(!m.tick());                              // 2060 not reached
    TestSupport.assertEq(m.snapshot.lapNumber, 5);
    return true;
}

(:test)
function testNoAutoLapWithoutDistance(logger as Test.Logger) as Boolean {
    var src = new AutoLapFixtures.DistanceSource();
    var m = AutoLapFixtures.armed(src);
    src.distanceM = null;                                // GPS lost
    Test.assert(!m.tick());
    src.distanceM = 900.0;                               // back
    Test.assert(m.tick());
    return true;
}

(:test)
function testRefusedAutoLapIsRetriedNotCounted(logger as Test.Logger) as Boolean {
    // If the recorder refuses the lap, nothing is counted and the boundary
    // stays, so the next tick tries again.
    var r = new RecorderFixtures.TestRecorder();
    var src = new AutoLapFixtures.DistanceSource();
    var m = new AppModel(new SessionController(r), src);
    m.send(SessionState.EV_START);
    m.send(SessionState.EV_LAP);
    src.distanceM = 412.0;
    m.send(SessionState.EV_LAP);
    r.failing = "addLap";
    src.distanceM = 900.0;
    Test.assert(!m.tick());
    TestSupport.assertEq(m.snapshot.lapNumber, 2);
    r.failing = "";
    Test.assert(m.tick());
    TestSupport.assertEq(m.snapshot.lapNumber, 3);
    return true;
}
