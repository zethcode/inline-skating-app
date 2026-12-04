import Toybox.Lang;
import Toybox.WatchUi;

// The only place that knows which screen belongs to which state. Uses
// switchToView so the view stack never grows; the Discard confirmation is the
// one pushed view.
module Navigator {

    const SCREEN_START   = 0;
    const SCREEN_DATA    = 1;
    const SCREEN_PAUSED  = 2;
    const SCREEN_SUMMARY = 3;

    function screenFor(model as AppModel) as Number {
        var state = model.state();
        if (state == SessionState.STATE_RECORDING) { return SCREEN_DATA; }
        if (state == SessionState.STATE_PAUSED) {
            return model.pausedMenuVisible ? SCREEN_PAUSED : SCREEN_DATA;
        }
        if (state == SessionState.STATE_SAVED) { return SCREEN_SUMMARY; }
        return SCREEN_START;
    }

    function build(model as AppModel) as [WatchUi.Views, WatchUi.InputDelegates] {
        var screen = screenFor(model);
        if (screen == SCREEN_DATA) {
            return [new DataPageView(model), new DataDelegate(model)];
        }
        if (screen == SCREEN_PAUSED) {
            var view = new PausedView(model);
            return [view, new PausedDelegate(model, view)];
        }
        if (screen == SCREEN_SUMMARY) {
            return [new SummaryView(model), new SummaryDelegate()];
        }
        var start = new StartView(model);
        return [start, new StartDelegate(model, start)];
    }

    function show(model as AppModel) as Void {
        var pair = build(model);
        WatchUi.switchToView(pair[0], pair[1], WatchUi.SLIDE_IMMEDIATE);
    }
}
