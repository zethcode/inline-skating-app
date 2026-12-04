import Toybox.Lang;
import Toybox.Test;

// SessionController against a recorder whose calls are logged and whose
// failures are chosen per test. The SDK cannot create a real session in a
// unit test, which is why the Recorder seam exists (real-recording spec §3).
(:test)
module RecorderFixtures {

    class TestRecorder extends Recorder {
        var calls as Array<String> = [] as Array<String>;
        var failing as String = "";        // the one call that returns false

        function initialize() {
            Recorder.initialize();
        }

        function create() as Boolean { return _call("create"); }
        function start() as Boolean { return _call("start"); }
        function stop() as Boolean { return _call("stop"); }
        function addLap() as Boolean { return _call("addLap"); }
        function save() as Boolean { return _call("save"); }
        function discard() as Boolean { return _call("discard"); }

        private function _call(name as String) as Boolean {
            calls.add(name);
            return !name.equals(failing);
        }

        function log() as String {
            var text = "";
            for (var i = 0; i < calls.size(); i += 1) {
                text += (i == 0 ? "" : ",") + calls[i];
            }
            return text;
        }
    }

    function recording(recorder as TestRecorder) as SessionController {
        var c = new SessionController(recorder);
        c.handle(SessionState.EV_START);
        recorder.calls = [] as Array<String>;
        return c;
    }
}

(:test)
function testStartCreatesAndStartsASession(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = new SessionController(r);
    Test.assert(c.handle(SessionState.EV_START));
    TestSupport.assertEq(r.log(), "create,start");
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    TestSupport.assertEq(c.getLastError(), null);
    return true;
}

(:test)
function testEachEventCallsItsRecorderMethod(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    Test.assert(c.handle(SessionState.EV_LAP));
    Test.assert(c.handle(SessionState.EV_PAUSE));
    Test.assert(c.handle(SessionState.EV_RESUME));
    Test.assert(c.handle(SessionState.EV_PAUSE));
    Test.assert(c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(r.log(), "addLap,stop,start,stop,save");
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    return true;
}

(:test)
function testDiscardCallsDiscard(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    c.handle(SessionState.EV_PAUSE);
    Test.assert(c.handle(SessionState.EV_DISCARD));
    TestSupport.assertEq(r.log(), "stop,discard");
    TestSupport.assertEq(c.getState(), SessionState.STATE_DISCARDED);
    return true;
}

(:test)
function testRefusedEventTouchesNothing(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    Test.assert(!c.handle(SessionState.EV_SAVE));        // must pause first
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(r.log(), "");
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testFailedCreateStaysIdleAndSaysSo(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    r.failing = "create";
    var c = new SessionController(r);
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(r.log(), "create");             // never starts a session it couldn't make
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.getLastError() != null);
    return true;
}

(:test)
function testFailedStartStaysIdle(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    r.failing = "start";
    var c = new SessionController(r);
    Test.assert(!c.handle(SessionState.EV_START));
    TestSupport.assertEq(c.getState(), SessionState.STATE_IDLE);
    Test.assert(c.getLastError() != null);
    return true;
}

(:test)
function testFailedSaveKeepsTheSessionPaused(logger as Test.Logger) as Boolean {
    // Spec §11: storage full on save keeps the session and says so.
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    c.handle(SessionState.EV_PAUSE);
    r.failing = "save";
    Test.assert(!c.handle(SessionState.EV_SAVE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_PAUSED);
    var error = c.getLastError();
    Test.assert(error != null);
    r.failing = "";
    Test.assert(c.handle(SessionState.EV_SAVE));          // retry works
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    TestSupport.assertEq(c.getLastError(), null);         // success clears it
    return true;
}

(:test)
function testFailedPauseKeepsRecording(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    r.failing = "stop";
    Test.assert(!c.handle(SessionState.EV_PAUSE));
    TestSupport.assertEq(c.getState(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testSaveOnExitFromRecordingPausesThenSaves(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    Test.assert(c.saveOnExit());
    TestSupport.assertEq(r.log(), "stop,save");
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    return true;
}

(:test)
function testSaveOnExitFromPausedSaves(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    c.handle(SessionState.EV_PAUSE);
    r.calls = [] as Array<String>;
    Test.assert(c.saveOnExit());
    TestSupport.assertEq(r.log(), "save");
    return true;
}

(:test)
function testSaveOnExitWithNoSessionDoesNothing(logger as Test.Logger) as Boolean {
    var r = new RecorderFixtures.TestRecorder();
    var idle = new SessionController(r);
    Test.assert(idle.saveOnExit());
    TestSupport.assertEq(r.log(), "");
    var saved = RecorderFixtures.recording(r);
    saved.handle(SessionState.EV_PAUSE);
    saved.handle(SessionState.EV_SAVE);
    r.calls = [] as Array<String>;
    Test.assert(saved.saveOnExit());
    TestSupport.assertEq(r.log(), "");
    return true;
}

(:test)
function testFakeControllerAlsoSavesOnExit(logger as Test.Logger) as Boolean {
    // saveOnExit lives on the base class, so every controller has it.
    var c = new FakeController();
    c.handle(SessionState.EV_START);
    Test.assert(c.saveOnExit());
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    return true;
}

(:test)
function testSaveOnExitStillSavesIfStopFails(logger as Test.Logger) as Boolean {
    // At exit there is no second chance: a failed stop must not lose the
    // session (spec §1 criterion 3 outranks §4.2's state-table route).
    var r = new RecorderFixtures.TestRecorder();
    var c = RecorderFixtures.recording(r);
    r.failing = "stop";
    Test.assert(c.saveOnExit());
    TestSupport.assertEq(r.log(), "stop,save");
    TestSupport.assertEq(c.getState(), SessionState.STATE_SAVED);
    return true;
}
