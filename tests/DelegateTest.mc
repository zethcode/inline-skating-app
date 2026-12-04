import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Input paths that must never lose a session. Only paths that do not switch
// views are exercised here; view switching and taps are covered by the
// simulator walkthrough (docs/prototype-walkthrough.md), because the SDK does
// not let tests construct KeyEvent or ClickEvent.
(:test)
module DelegateFixtures {
    function recording() as AppModel {
        var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
        m.send(SessionState.EV_START);
        return m;
    }
}

(:test)
function testBottomButtonWhileRecordingLapsAndNeverExits(logger as Test.Logger) as Boolean {
    var m = DelegateFixtures.recording();
    var d = new DataDelegate(m);
    Test.assert(d.handleKey(WatchUi.KEY_ESC));   // consumed
    TestSupport.assertEq(m.snapshot.lapNumber, 1);
    TestSupport.assertEq(m.state(), SessionState.STATE_RECORDING);
    Test.assert(d.onBack());                                        // also consumed
    return true;
}

(:test)
function testHoldBottomDoesNothingMidSession(logger as Test.Logger) as Boolean {
    var m = DelegateFixtures.recording();
    Test.assert(new DataDelegate(m).onMenu());
    TestSupport.assertEq(m.state(), SessionState.STATE_RECORDING);
    return true;
}

(:test)
function testDiscardNeedsAnExplicitYes(logger as Test.Logger) as Boolean {
    var m = DelegateFixtures.recording();
    m.send(SessionState.EV_PAUSE);
    var d = new DiscardConfirmDelegate(m);
    Test.assert(d.onResponse(WatchUi.CONFIRM_NO));
    TestSupport.assertEq(m.state(), SessionState.STATE_PAUSED);   // session intact
    return true;
}

(:test)
function testStartScreenBottomButtonExitsOnlyWithoutSession(logger as Test.Logger) as Boolean {
    var m = new AppModel(new FakeController(), new FakeSource(Scenario.NORMAL, 1));
    // Not consumed: the framework's default back behaviour exits the app.
    Test.assert(!new StartDelegate(m, new StartView(m)).handleKey(WatchUi.KEY_ESC));
    TestSupport.assertEq(m.state(), SessionState.STATE_IDLE);
    return true;
}
