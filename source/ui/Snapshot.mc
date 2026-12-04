import Toybox.Lang;

// Everything a view may draw. One instance, allocated once by AppModel,
// refilled in place every tick. A null measurement renders as "--".
class Snapshot {

    // Owned by AppModel, never by a Source.
    var state      as Number  = SessionState.STATE_IDLE;
    var autoPaused as Boolean = false;
    var lapNumber  as Number  = 0;

    // Measurements, filled by a Source. Units: ms, m/s, m, bpm, percent.
    var elapsedMs      as Number? = null;
    var speed          as Float?  = null;
    var distance       as Float?  = null;
    var heartRate      as Number? = null;
    var avgSpeed       as Float?  = null;
    var avgHeartRate   as Number? = null;
    var gpsQuality     as Number? = null;   // Position.QUALITY_* value
    var batteryPct     as Number? = null;
    var pushCadence    as Number? = null;   // pushes per minute
    var glideRatio     as Number? = null;   // percent
    var pushIndex      as Number? = null;   // 0-100 index, never watts
    var symmetry       as Number? = null;   // left share in percent, 50 balanced
    var avgPushCadence as Number? = null;
    var maxSpeed       as Float?  = null;
    var maxHeartRate   as Number? = null;
    var hrZone         as Number? = null;   // 0-5, see HrZones
    var calories       as Number? = null;   // kcal
    var timeOfDayMin   as Number? = null;   // minutes since midnight
    var maxPushCadence as Number? = null;

    // Filled by AppModel from elapsed and distance, not by a Source.
    var lapElapsedMs   as Number? = null;
    var lapDistance    as Float?  = null;
    var lapAvgSpeed    as Float?  = null;

    function initialize() {
    }

    function clearMeasurements() as Void {
        elapsedMs      = null;
        speed          = null;
        distance       = null;
        heartRate      = null;
        avgSpeed       = null;
        avgHeartRate   = null;
        gpsQuality     = null;
        batteryPct     = null;
        pushCadence    = null;
        glideRatio     = null;
        pushIndex      = null;
        symmetry       = null;
        avgPushCadence = null;
        maxSpeed       = null;
        maxHeartRate   = null;
        hrZone         = null;
        calories       = null;
        timeOfDayMin   = null;
        maxPushCadence = null;
        lapElapsedMs   = null;
        lapDistance    = null;
        lapAvgSpeed    = null;
    }
}
