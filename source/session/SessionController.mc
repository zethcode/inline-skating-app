import Toybox.Lang;
import Toybox.WatchUi;

// Real recording (real-recording spec §4.1): applies the state table and
// makes the matching Recorder call. A failed call leaves the state unchanged
// and explains itself through getLastError(); success clears the error.
class SessionController extends Controller {

    private var _recorder  as Recorder;
    private var _state     as Number = SessionState.STATE_IDLE;
    private var _lastError as String? = null;

    function initialize(recorder as Recorder) {
        Controller.initialize();
        _recorder = recorder;
    }

    function handle(event as Number) as Boolean {
        var next = SessionState.next(_state, event);
        if (next == null) {
            return false;               // refused by the table: no recorder call
        }
        if (!_apply(event)) {
            return false;
        }
        _state = next as Number;
        _lastError = null;
        return true;
    }

    // The base route (pause, then save, through the state table) first. If the
    // pause itself fails there is no second chance at exit, so try the save
    // directly rather than lose the session (spec §1 criterion 3).
    function saveOnExit() as Boolean {
        if (Controller.saveOnExit()) {
            return true;
        }
        if (_state == SessionState.STATE_RECORDING && _recorder.save()) {
            _state = SessionState.STATE_SAVED;
            return true;
        }
        return false;
    }

    function getState() as Number {
        return _state;
    }

    function getLastError() as String? {
        return _lastError;
    }

    private function _apply(event as Number) as Boolean {
        if (event == SessionState.EV_START) {
            if (!_recorder.create() || !_recorder.start()) {
                _lastError = WatchUi.loadResource(Rez.Strings.ErrStartFailed) as String;
                return false;
            }
            return true;
        }
        if (event == SessionState.EV_PAUSE)   { return _recorder.stop(); }
        if (event == SessionState.EV_RESUME)  { return _recorder.start(); }
        if (event == SessionState.EV_LAP)     { return _recorder.addLap(); }
        if (event == SessionState.EV_DISCARD) { return _recorder.discard(); }
        if (event == SessionState.EV_SAVE) {
            if (!_recorder.save()) {
                _lastError = WatchUi.loadResource(Rez.Strings.ErrSaveFailed) as String;
                return false;
            }
            return true;
        }
        return false;
    }
}
