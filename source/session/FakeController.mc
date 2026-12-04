import Toybox.Lang;

// Prototype only: walks the real transition table and records nothing.
(:fake_data)
class FakeController extends Controller {

    private var _state as Number = SessionState.STATE_IDLE;

    function initialize() {
        Controller.initialize();
    }

    function handle(event as Number) as Boolean {
        var next = SessionState.next(_state, event);
        if (next == null) {
            return false;
        }
        _state = next as Number;
        return true;
    }

    function getState() as Number {
        return _state;
    }

    function getLastError() as String? {
        return null;
    }
}
