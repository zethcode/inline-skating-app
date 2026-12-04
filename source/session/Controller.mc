import Toybox.Lang;
import Toybox.WatchUi;

// The contract every controller implements (addendum §5.2); plan T8's
// SessionController will extend this class.
//
// This base class is also what the release build runs until the real
// controller exists: it refuses to start and says why, rather than pretending
// to record (spec §11).
class Controller {

    function initialize() {
    }

    // Applies `event` (SessionState.EV_*). Returns false when refused.
    function handle(event as Number) as Boolean {
        return false;
    }

    function getState() as Number {
        return SessionState.STATE_IDLE;
    }

    // A human-readable reason the last action failed, or null.
    function getLastError() as String? {
        return WatchUi.loadResource(Rez.Strings.ErrNoRecorder) as String;
    }
}
