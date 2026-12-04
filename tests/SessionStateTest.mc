import Toybox.Lang;
import Toybox.Test;

(:test)
module SessionStateFixtures {
    function allEvents() as Array<Number> {
    return [
        SessionState.EV_START, SessionState.EV_PAUSE, SessionState.EV_RESUME,
        SessionState.EV_LAP, SessionState.EV_SAVE, SessionState.EV_DISCARD
    ] as Array<Number>;
    }
}

(:test)
function testStartFromIdle(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_IDLE, SessionState.EV_START),
        SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testIdleAcceptsOnlyStart(logger as Test.Logger) as Boolean {
    var events = SessionStateFixtures.allEvents();
    for (var i = 0; i < events.size(); i += 1) {
        if (events[i] != SessionState.EV_START) {
            TestSupport.assertEq(SessionState.next(SessionState.STATE_IDLE, events[i]), null);
        }
    }
    return true;
}

(:test)
function testPauseResumeCycle(logger as Test.Logger) as Boolean {
    var s = SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_PAUSE);
    TestSupport.assertEq(s, SessionState.STATE_PAUSED);
    s = SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_RESUME);
    TestSupport.assertEq(s, SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testLapKeepsRecording(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_LAP),
        SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testSaveAndDiscardFromPaused(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_SAVE),
        SessionState.STATE_SAVED);
    TestSupport.assertEq(
        SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_DISCARD),
        SessionState.STATE_DISCARDED);
    return true;
}

(:test)
function testRecordingRefusesSaveDiscardResumeStart(logger as Test.Logger) as Boolean {
    // Ending a session must go through the Paused screen.
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_SAVE), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_DISCARD), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_RESUME), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_RECORDING, SessionState.EV_START), null);
    return true;
}

(:test)
function testPausedRefusesPauseLapStart(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_PAUSE), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_LAP), null);
    TestSupport.assertEq(SessionState.next(SessionState.STATE_PAUSED, SessionState.EV_START), null);
    return true;
}

(:test)
function testTerminalStatesAcceptNothing(logger as Test.Logger) as Boolean {
    var events = SessionStateFixtures.allEvents();
    for (var i = 0; i < events.size(); i += 1) {
        TestSupport.assertEq(SessionState.next(SessionState.STATE_SAVED, events[i]), null);
        TestSupport.assertEq(SessionState.next(SessionState.STATE_DISCARDED, events[i]), null);
    }
    return true;
}

(:test)
function testIsActive(logger as Test.Logger) as Boolean {
    Test.assert(SessionState.isActive(SessionState.STATE_RECORDING));
    Test.assert(SessionState.isActive(SessionState.STATE_PAUSED));
    Test.assert(!SessionState.isActive(SessionState.STATE_IDLE));
    Test.assert(!SessionState.isActive(SessionState.STATE_SAVED));
    Test.assert(!SessionState.isActive(SessionState.STATE_DISCARDED));
    return true;
}
