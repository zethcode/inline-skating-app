import Toybox.Lang;
import Toybox.WatchUi;

// The contract every controller implements (addendum §5.2). SessionController
// records for real; FakeController drives the prototype.
//
// This base class refuses to start and says why, rather than pretending to
// record (spec §11). No shipping build uses it directly any more.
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

    // Called when the app is closed by the system. Uses the state table rather
    // than bypassing it: a recording session is paused first, then saved
    // (real-recording spec §4.2). Does nothing when there is no session.
    function saveOnExit() as Boolean {
        if (getState() == SessionState.STATE_RECORDING && !handle(SessionState.EV_PAUSE)) {
            return false;
        }
        if (getState() == SessionState.STATE_PAUSED) {
            return handle(SessionState.EV_SAVE);
        }
        return true;
    }

    // A human-readable reason the last action failed, or null.
    function getLastError() as String? {
        return WatchUi.loadResource(Rez.Strings.ErrNoRecorder) as String;
    }
}
