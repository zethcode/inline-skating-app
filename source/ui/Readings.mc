import Toybox.Lang;

// One tick's raw platform values, before any mapping. LiveSource fills it
// from Activity.Info, the sensor, GPS, the battery and the clock; tests build
// it by hand. Every field may be null.
class Readings {
    var timerTime        as Number? = null;   // ms, honours pauses
    var elapsedDistance  as Float?  = null;   // m
    var currentSpeed     as Float?  = null;   // m/s
    var averageSpeed     as Float?  = null;
    var maxSpeed         as Float?  = null;
    var currentHeartRate as Number? = null;   // from Activity.Info
    var averageHeartRate as Number? = null;
    var maxHeartRate     as Number? = null;
    var sensorHeartRate  as Number? = null;   // from Sensor.Info, before recording
    var calories         as Number? = null;   // kcal
    var gpsAccuracy      as Number? = null;   // Position.QUALITY_*
    var battery          as Float?  = null;   // percent
    var clockHour        as Number? = null;
    var clockMin         as Number? = null;
    var hrZones          as Array<Number>? = null;

    function initialize() {
    }
}
