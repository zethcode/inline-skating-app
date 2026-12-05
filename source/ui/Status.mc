import Toybox.Graphics;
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

    function zoneColor(zone as Number?) as Number {
        if (zone == null) { return Theme.ZONE_NONE; }
        if (zone == 0) { return Theme.ZONE_0; }
        if (zone == 1) { return Theme.ZONE_1; }
        if (zone == 2) { return Theme.ZONE_2; }
        if (zone == 3) { return Theme.ZONE_3; }
        if (zone == 4) { return Theme.ZONE_4; }
        if (zone == 5) { return Theme.ZONE_5; }
        return Theme.ZONE_NONE;
    }

    // Black reads best on the bright zone colours, white on the dark ones.
    function zoneTextColor(zone as Number?) as Number {
        return zone != null && zone >= 1 && zone <= 5 ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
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
