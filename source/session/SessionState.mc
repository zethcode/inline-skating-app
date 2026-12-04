import Toybox.Lang;

// Native Garmin flow (addendum §4.1). PAUSED is the decision state:
// save and discard are reachable only from it.
module SessionState {

    const STATE_IDLE      = 0;
    const STATE_RECORDING = 1;
    const STATE_PAUSED    = 2;
    const STATE_SAVED     = 3;
    const STATE_DISCARDED = 4;

    const EV_START   = 0;
    const EV_PAUSE   = 1;
    const EV_RESUME  = 2;
    const EV_LAP     = 3;
    const EV_SAVE    = 4;
    const EV_DISCARD = 5;

    // Returns the state resulting from applying `event` to `state`,
    // or null when the transition is not permitted.
    function next(state as Number, event as Number) as Number? {
        if (state == STATE_IDLE) {
            if (event == EV_START) { return STATE_RECORDING; }
            return null;
        }
        if (state == STATE_RECORDING) {
            if (event == EV_PAUSE) { return STATE_PAUSED; }
            if (event == EV_LAP)   { return STATE_RECORDING; }
            return null;
        }
        if (state == STATE_PAUSED) {
            if (event == EV_RESUME)  { return STATE_RECORDING; }
            if (event == EV_SAVE)    { return STATE_SAVED; }
            if (event == EV_DISCARD) { return STATE_DISCARDED; }
            return null;
        }
        // SAVED and DISCARDED are terminal.
        return null;
    }

    function isActive(state as Number) as Boolean {
        return state == STATE_RECORDING || state == STATE_PAUSED;
    }
}
