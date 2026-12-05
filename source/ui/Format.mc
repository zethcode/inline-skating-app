import Toybox.Lang;

// Value -> display string. Every "--" in the UI comes from here.
module Format {

    const PLACEHOLDER = "--";

    const MPS_TO_KPH = 3.6;
    const MPS_TO_MPH = 2.23694;
    const M_TO_KM    = 0.001;
    const M_TO_MILE  = 0.000621371;

    // At and above this value "%.2f" would print six characters ("100.00"),
    // which does not fit a footer cell on a 240 px screen (FitTest).
    const TWO_DECIMALS_BELOW = 99.995;

    const M_PER_KM   = 1000.0;
    const M_PER_MILE = 1609.344;

    // Below this speed pace is meaningless (stopped or nearly), so it shows
    // "--". It also caps the slowest pace shown at 53:39 per mile.
    const MIN_PACE_MPS = 0.5;

    // A lap of ten hours or more drops its seconds: "10:00:01" is 76 px even
    // in the smallest font and does not fit a small slot (FitTest).
    const LAP_SECONDS_BELOW_MS = 36000000;

    function duration(ms as Number?) as String {
        if (ms == null) { return PLACEHOLDER; }

        var total   = ms / 1000;
        var hours   = total / 3600;
        var minutes = (total % 3600) / 60;
        var seconds = total % 60;

        if (hours > 0) {
            return Lang.format("$1$:$2$:$3$", [
                hours.format("%d"), minutes.format("%02d"), seconds.format("%02d")
            ]);
        }
        return Lang.format("$1$:$2$", [
            minutes.format("%d"), seconds.format("%02d")
        ]);
    }

    function speed(mps as Float?, statute as Boolean) as String {
        if (mps == null) { return PLACEHOLDER; }
        var v = statute ? mps * MPS_TO_MPH : mps * MPS_TO_KPH;
        return v.format("%.1f");
    }

    function distance(m as Float?, statute as Boolean) as String {
        if (m == null) { return PLACEHOLDER; }
        var v = statute ? m * M_TO_MILE : m * M_TO_KM;
        if (v < TWO_DECIMALS_BELOW) {
            return v.format("%.2f");
        }
        return v.format("%.1f");
    }

    function integer(value as Number?) as String {
        if (value == null) { return PLACEHOLDER; }
        return value.format("%d");
    }

    // Symmetry is the left share in percent; 50 is balanced.
    // ":" is used because the number fonts are guaranteed to contain it.
    function balance(leftPct as Number?) as String {
        if (leftPct == null) { return PLACEHOLDER; }
        return leftPct.format("%d") + ":" + (100 - leftPct).format("%d");
    }

    // Minutes and seconds per km, or per mile when `statute`.
    function pace(mps as Float?, statute as Boolean) as String {
        if (mps == null || mps < MIN_PACE_MPS) { return PLACEHOLDER; }
        var perUnit = (statute ? M_PER_MILE : M_PER_KM) / mps;
        var total = (perUnit + 0.5).toNumber();
        return (total / 60).format("%d") + ":" + (total % 60).format("%02d");
    }

    // `minutes` since midnight. 24-hour pads the hour ("09:05"); 12-hour does
    // not ("9:05"). No AM/PM: the number fonts have no letters.
    function timeOfDay(minutes as Number?, is24Hour as Boolean) as String {
        if (minutes == null) { return PLACEHOLDER; }
        var hour = (minutes / 60) % 24;
        var minute = minutes % 60;
        if (is24Hour) {
            return hour.format("%02d") + ":" + minute.format("%02d");
        }
        var hour12 = hour % 12;
        if (hour12 == 0) { hour12 = 12; }
        return hour12.format("%d") + ":" + minute.format("%02d");
    }

    function lapTime(ms as Number?) as String {
        if (ms == null || ms < LAP_SECONDS_BELOW_MS) { return duration(ms); }
        var minutes = ms / 60000;
        return (minutes / 60).format("%d") + ":" + (minutes % 60).format("%02d");
    }

    // The lap banner (auto-lap spec §2): "LAP n", or after the press that
    // turned auto-lap on, `auto` with the learned loop. Labels and unit are
    // loaded by the caller, so drawing loads no resources.
    function lapBanner(lap as String, auto as String, unit as String, lapNumber as Number,
            loopM as Float?, statute as Boolean) as String {
        if (loopM == null) {
            return lap + " " + lapNumber.format("%d");
        }
        return auto + " " + distance(loopM, statute) + " " + unit;
    }
}
