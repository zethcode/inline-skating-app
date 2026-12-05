import Toybox.Lang;

// Auto-lap by a learned loop (auto-lap spec §2). Off until the first press;
// a second press at least MIN_LOOP_M later makes the distance between them
// the loop; from then on a lap is due whenever the distance reaches the next
// boundary. Pure: the model feeds it total distances in metres.
//
// Only due() knows what "back at the start line" means, so a position-based
// version would replace it and leave the rest alone.
class AutoLap {

    static const OFF      = 0;
    static const LEARNING = 1;
    static const ON       = 2;

    static const MIN_LOOP_M = 100.0;

    private var _state  as Number = OFF;
    private var _startM as Float  = 0.0;    // where learning began
    private var _loopM  as Float? = null;
    private var _nextM  as Float  = 0.0;    // the next boundary, when ON

    function initialize() {
    }

    function state() as Number {
        return _state;
    }

    // The learned loop in metres; null until ON.
    function loopM() as Float? {
        return _loopM;
    }

    // A lap from the bottom button at total distance `distanceM`. Returns
    // true when this press turned auto-lap on. Without a distance reading
    // nothing changes: there is nothing to learn or re-sync from.
    function onManualLap(distanceM as Float?) as Boolean {
        if (distanceM == null) { return false; }
        var loop = _loopM;
        if (_state == ON && loop != null) {
            _nextM = distanceM + loop;
            return false;
        }
        if (_state == LEARNING && distanceM - _startM >= MIN_LOOP_M) {
            loop = distanceM - _startM;
            _loopM = loop;
            _nextM = distanceM + loop;
            _state = ON;
            return true;
        }
        _state = LEARNING;
        _startM = distanceM;
        return false;
    }

    function due(distanceM as Float?) as Boolean {
        return _state == ON && distanceM != null && distanceM >= _nextM;
    }

    // An auto lap was recorded: the next boundary is one loop on from this
    // one, however late the lap fired.
    function onAutoLap() as Void {
        var loop = _loopM;
        if (_state == ON && loop != null) {
            _nextM += loop;
        }
    }
}
