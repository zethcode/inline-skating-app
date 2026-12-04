import Toybox.Lang;

// The only place that knows which screen belongs to which state.
// Task 9 adds build() and show(), which construct and switch to the views.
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
}
