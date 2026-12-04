import Toybox.Lang;
import Toybox.Position;

// Pure decisions about the status indicators, kept out of view code so they
// can be unit-tested.
module Status {

    const HEADER_PAGE        = 0;
    const HEADER_PAUSED      = 1;
    const HEADER_AUTO_PAUSED = 2;
    const HEADER_LOW_BATTERY = 3;

    const LOW_BATTERY_PCT = 15;

    // What the left side of the data-page header shows. Paused outranks a
    // low battery because it explains why the numbers have stopped moving.
    function headerMode(s as Snapshot) as Number {
        if (s.state == SessionState.STATE_PAUSED) { return HEADER_PAUSED; }
        if (s.autoPaused) { return HEADER_AUTO_PAUSED; }
        var bat = s.batteryPct;
        if (bat != null && bat < LOW_BATTERY_PCT) { return HEADER_LOW_BATTERY; }
        return HEADER_PAGE;
    }

    function gpsReady(quality as Number?) as Boolean {
        return quality != null && quality >= Position.QUALITY_USABLE;
    }

    function gpsColor(quality as Number?) as Number {
        if (gpsReady(quality)) { return Theme.GOOD; }
        if (quality != null && quality == Position.QUALITY_POOR) { return Theme.WARN; }
        return Theme.BAD;
    }
}
