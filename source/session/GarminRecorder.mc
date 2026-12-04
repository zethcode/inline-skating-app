import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;
import Toybox.WatchUi;

// The real recorder: a thin wrapper over ActivityRecording. All decisions live
// in SessionController, which tests drive through a test Recorder instead.
// Release build only (real-recording spec §3).
(:live)
class GarminRecorder extends Recorder {

    private var _session as ActivityRecording.Session? = null;

    function initialize() {
        Recorder.initialize();
    }

    function create() as Boolean {
        try {
            _session = ActivityRecording.createSession({
                :name  => WatchUi.loadResource(Rez.Strings.AppName) as String,
                :sport => Activity.SPORT_INLINE_SKATING
            });
        } catch (e) {
            _session = null;
        }
        return _session != null;
    }

    function start() as Boolean {
        var session = _session;
        return session != null && session.start();
    }

    function stop() as Boolean {
        var session = _session;
        return session != null && session.stop();
    }

    function addLap() as Boolean {
        var session = _session;
        return session != null && session.addLap();
    }

    function save() as Boolean {
        var session = _session;
        if (session == null || !session.save()) {
            return false;
        }
        _session = null;
        return true;
    }

    function discard() as Boolean {
        var session = _session;
        if (session == null || !session.discard()) {
            return false;
        }
        _session = null;
        return true;
    }
}
