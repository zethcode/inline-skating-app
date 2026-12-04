import Toybox.Application;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// AppBase lifecycle only: build the model, run the 1 Hz tick, hand the first
// screen to Navigator.
class InlineSkateApp extends Application.AppBase {

    private var _model as AppModel?;
    private var _timer as Timer.Timer?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        var model = new AppModel(makeController(), makeSource());
        model.tick();
        _model = model;

        var timer = new Timer.Timer();
        timer.start(method(:onTick), 1000, true);
        _timer = timer;
    }

    function onStop(state as Dictionary?) as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
        }
    }

    function onTick() as Void {
        var model = _model;
        if (model != null) {
            model.tick();
        }
        WatchUi.requestUpdate();
    }

    function onSettingsChanged() as Void {
        var model = _model;
        if (model != null) {
            reloadSource(model.source());
            // A phone edit to the data fields applies before the next session,
            // never in the middle of one.
            if (model.state() == SessionState.STATE_IDLE) {
                model.reloadPages();
            }
        }
        WatchUi.requestUpdate();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return Navigator.build(_model as AppModel);
    }
}

// Exactly one of each pair survives compilation: monkey.jungle excludes
// :fake_data, prototype.jungle excludes :live (addendum §5.4).

(:fake_data)
function makeController() as Controller {
    return new FakeController();
}

(:fake_data)
function makeSource() as Source {
    return FakeSource.fromProperties();
}

(:fake_data)
function reloadSource(source as Source) as Void {
    (source as FakeSource).reload();
}

(:live)
function makeController() as Controller {
    return new Controller();
}

(:live)
function makeSource() as Source {
    return new Source();
}

(:live)
function reloadSource(source as Source) as Void {
}
