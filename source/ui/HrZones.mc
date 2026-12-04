import Toybox.Lang;

module HrZones {

    // `bounds` is UserProfile.getHeartRateZones(): six values, the zone-1
    // floor through max HR. Below the zone-1 floor is zone 0 — a real reading,
    // not a missing one. At or above the top bound is zone 5.
    function zoneFor(hr as Number?, bounds as Array<Number>?) as Number? {
        if (hr == null || bounds == null || bounds.size() < 6) { return null; }
        if (hr < bounds[0]) { return 0; }
        for (var zone = 1; zone <= 5; zone += 1) {
            if (hr < bounds[zone]) { return zone; }
        }
        return 5;
    }
}
