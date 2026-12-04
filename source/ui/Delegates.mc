import Toybox.Attention;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Input per screen, exactly as addendum §4.2. Physical keys are read in
// onKey so a screen tap can never be mistaken for the top button. Every
// delegate that exists while a session exists consumes the bottom button,
// so it can never exit the app mid-session.

class StartDelegate extends WatchUi.BehaviorDelegate {

    private var _model as AppModel;
    private var _view  as StartView;

    function initialize(model as AppModel, view as StartView) {
        BehaviorDelegate.initialize();
        _model = model;
        _view = view;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        return handleKey(evt.getKey());
    }

    // Public so tests can drive it: the SDK does not let tests build a KeyEvent.
    function handleKey(key as WatchUi.Key) as Boolean {
        if (key == WatchUi.KEY_ENTER) {
            if (_model.send(SessionState.EV_START)) {
                Navigator.show(_model);
            } else {
                WatchUi.requestUpdate();   // StartView shows lastError()
            }
            return true;
        }
        // Bottom button falls through to onBack: no session yet, so exit.
        return false;
    }

    // Tapping the gear opens the Data fields menu; anything else does nothing.
    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var xy = evt.getCoordinates();
        if (_view.gearHit(xy[0], xy[1])) {
            _openFieldMenu();
        }
        return true;
    }

    // Holding the bottom button. The ⚙ tap is the guaranteed way in; whether a
    // hold reaches here before a short press exits is a walkthrough check.
    function onMenu() as Boolean {
        _openFieldMenu();
        return true;
    }

    private function _openFieldMenu() as Void {
        WatchUi.pushView(FieldMenus.root(), new FieldRootDelegate(), WatchUi.SLIDE_UP);
    }
}

class DataDelegate extends WatchUi.BehaviorDelegate {

    private var _model as AppModel;

    function initialize(model as AppModel) {
        BehaviorDelegate.initialize();
        _model = model;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        return handleKey(evt.getKey());
    }

    function handleKey(key as WatchUi.Key) as Boolean {
        var state = _model.state();

        if (key == WatchUi.KEY_ENTER) {
            if (state == SessionState.STATE_RECORDING) {
                _model.send(SessionState.EV_PAUSE);
            } else if (state == SessionState.STATE_PAUSED) {
                _model.send(SessionState.EV_RESUME);
            }
            Navigator.show(_model);
            return true;
        }

        if (key == WatchUi.KEY_ESC) {
            if (state == SessionState.STATE_RECORDING) {
                if (_model.send(SessionState.EV_LAP)) {
                    _model.markLap(System.getTimer());
                    if (Attention has :vibrate) {
                        Attention.vibrate([new Attention.VibeProfile(75, 250)]);
                    }
                }
                WatchUi.requestUpdate();
            } else if (state == SessionState.STATE_PAUSED) {
                _model.pausedMenuVisible = true;
                Navigator.show(_model);
            }
            return true;
        }
        return false;
    }

    function onNextPage() as Boolean {
        _model.nextPage();
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() as Boolean {
        _model.previousPage();
        WatchUi.requestUpdate();
        return true;
    }

    function onBack() as Boolean { return true; }
    function onMenu() as Boolean { return true; }
    function onTap(evt as WatchUi.ClickEvent) as Boolean { return true; }
}

class PausedDelegate extends WatchUi.BehaviorDelegate {

    private var _model as AppModel;
    private var _view  as PausedView;

    function initialize(model as AppModel, view as PausedView) {
        BehaviorDelegate.initialize();
        _model = model;
        _view = view;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        return handleKey(evt.getKey());
    }

    function handleKey(key as WatchUi.Key) as Boolean {
        if (key == WatchUi.KEY_ENTER) {
            _resume();
            return true;
        }
        if (key == WatchUi.KEY_ESC) {
            // Back to the data pages, still paused.
            _model.pausedMenuVisible = false;
            Navigator.show(_model);
            return true;
        }
        return false;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var row = _view.rowAt(evt.getCoordinates()[1]);
        if (row == LayoutGeometry.ROW_RESUME) {
            _resume();
        } else if (row == LayoutGeometry.ROW_SAVE) {
            if (_model.send(SessionState.EV_SAVE)) {
                Navigator.show(_model);
            } else {
                WatchUi.requestUpdate();   // the Paused footer shows why
            }
        } else if (row == LayoutGeometry.ROW_DISCARD) {
            var prompt = WatchUi.loadResource(Rez.Strings.ConfirmDiscard) as String;
            WatchUi.pushView(new WatchUi.Confirmation(prompt),
                new DiscardConfirmDelegate(_model), WatchUi.SLIDE_IMMEDIATE);
        }
        return true;
    }

    function onBack() as Boolean { return true; }
    function onMenu() as Boolean { return true; }
    function onNextPage() as Boolean { return true; }
    function onPreviousPage() as Boolean { return true; }

    private function _resume() as Void {
        _model.send(SessionState.EV_RESUME);
        Navigator.show(_model);
    }
}

// Only an explicit "yes" discards. "No", a dismissal, or a timeout pops back
// to the Paused screen with the session intact.
class DiscardConfirmDelegate extends WatchUi.ConfirmationDelegate {

    private var _model as AppModel;

    function initialize(model as AppModel) {
        ConfirmationDelegate.initialize();
        _model = model;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES && _model.send(SessionState.EV_DISCARD)) {
            System.exit();
        }
        return true;
    }
}

class SummaryDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        System.exit();
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        System.exit();
    }
}
