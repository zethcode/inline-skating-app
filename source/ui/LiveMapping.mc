import Toybox.Lang;

// Readings -> Snapshot, with clamps (real-recording spec §5.2). Every ceiling
// is a value FitTest proves fits every slot, so a sensor glitch shows the
// maximum instead of clipping. A null reading stays null ("--"); a real zero
// stays zero.
module LiveMapping {

    const MAX_ELAPSED_MS = 359999000;   // 99:59:59
    const MAX_DISTANCE_M = 999900.0;    // 999.9 km
    const MAX_SPEED_MPS  = 55.5;        // 199.8 km/h
    const MAX_HR         = 255;
    const MAX_KCAL       = 9999;

    function apply(r as Readings, s as Snapshot) as Void {
        s.clearMeasurements();

        s.elapsedMs = clampNumber(r.timerTime, 0, MAX_ELAPSED_MS);
        s.distance  = clampFloat(r.elapsedDistance, MAX_DISTANCE_M);
        s.speed     = clampFloat(r.currentSpeed, MAX_SPEED_MPS);
        s.avgSpeed  = clampFloat(r.averageSpeed, MAX_SPEED_MPS);
        s.maxSpeed  = clampFloat(r.maxSpeed, MAX_SPEED_MPS);

        var hr = r.currentHeartRate;
        if (hr == null) {
            hr = r.sensorHeartRate;
        }
        s.heartRate    = clampNumber(hr, 0, MAX_HR);
        s.avgHeartRate = clampNumber(r.averageHeartRate, 0, MAX_HR);
        s.maxHeartRate = clampNumber(r.maxHeartRate, 0, MAX_HR);
        s.hrZone       = HrZones.zoneFor(s.heartRate, r.hrZones);
        s.calories     = clampNumber(r.calories, 0, MAX_KCAL);

        s.gpsQuality = r.gpsAccuracy;
        var battery = r.battery;
        if (battery != null) {
            s.batteryPct = clampNumber((battery + 0.5).toNumber(), 0, 100);
        }
        var hour = r.clockHour;
        var minute = r.clockMin;
        if (hour != null && minute != null) {
            s.timeOfDayMin = hour * 60 + minute;
        }
        // Push cadence, glide, push index, balance and their maxima stay null
        // until the sensor pipeline exists (sub-project 3).
    }

    function clampNumber(value as Number?, low as Number, high as Number) as Number? {
        if (value == null) { return null; }
        if (value < low) { return low; }
        if (value > high) { return high; }
        return value;
    }

    // Floats here are all non-negative quantities, so the floor is 0.
    function clampFloat(value as Float?, high as Float) as Float? {
        if (value == null) { return null; }
        if (value < 0.0) { return 0.0; }
        if (value > high) { return high; }
        return value;
    }
}
