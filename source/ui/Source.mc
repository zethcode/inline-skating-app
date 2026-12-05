import Toybox.Lang;

// Fills the measurement fields of a Snapshot once per tick (addendum §5.2).
// FakeSource now, LiveSource (Activity.Info + SensorPipeline) later.
//
// This base class is what the release build runs until LiveSource exists:
// it reports nothing, so every value shows "--".
class Source {

    function initialize() {
    }

    function fill(s as Snapshot) as Void {
        s.clearMeasurements();
    }

    // Called on app start and stop. LiveSource turns GPS and the HR sensor on
    // and off here; sources with nothing to switch inherit these no-ops.
    function enable() as Void {
    }

    function disable() as Void {
    }

    // Called when settings may have changed while no session runs (the
    // Start screen shown again, a phone edit). LiveSource restarts GPS here
    // if the satellites choice changed (satellites spec §3.2).
    function applySettings() as Void {
    }
}
