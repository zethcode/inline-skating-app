import Toybox.Lang;

// The six recording calls SessionController makes, each returning whether it
// worked. GarminRecorder wraps ActivityRecording; tests use their own.
// This base records nothing and reports success.
class Recorder {

    function initialize() {
    }

    // Creates the session. False if the platform refused.
    function create() as Boolean { return true; }

    function start() as Boolean { return true; }
    function stop() as Boolean { return true; }
    function addLap() as Boolean { return true; }
    function save() as Boolean { return true; }
    function discard() as Boolean { return true; }
}
