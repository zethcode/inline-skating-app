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
}
