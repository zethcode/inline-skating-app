import Toybox.Activity;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.System;
import Toybox.UserProfile;

// Reads the watch into Readings each tick and hands them to LiveMapping, where
// every decision is made and tested. Release build only (real-recording spec
// §3, §5). One Readings object is reused, so a tick allocates nothing here.
(:live)
class LiveSource extends Source {

    private var _readings as Readings;
    private var _zones    as Array<Number>? = null;
    private var _satellites as Number? = null;   // the choice GPS runs with

    function initialize() {
        Source.initialize();
        _readings = new Readings();
    }

    // GPS and HR start on the Start screen, so a fix is usually ready by START.
    function enable() as Void {
        _startGps();
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        try {
            _zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
        } catch (e) {
            _zones = null;   // zone shows "--"; everything else is unaffected
        }
    }

    // A new satellites choice restarts GPS; the same one leaves it alone.
    function applySettings() as Void {
        if (_satellites != null && Satellites.read() != _satellites) {
            _startGps();
        }
    }

    // GPS with the chosen satellite systems (satellites spec §2), in the form
    // this watch's Connect IQ accepts. If the request is refused, GPS only.
    private function _startGps() as Void {
        var choice = Satellites.read();
        var useConfiguration = (Position has :hasConfigurationSupport)
            && Position.hasConfigurationSupport(Satellites.configuration(choice));
        try {
            Position.enableLocationEvents(Satellites.options(choice, useConfiguration), null);
        } catch (e) {
            Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, null);
        }
        _satellites = choice;
    }

    function disable() as Void {
        _satellites = null;
        Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
        Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
    }

    function fill(s as Snapshot) as Void {
        var r = _readings;
        var info = Activity.getActivityInfo();
        if (info != null) {
            r.timerTime        = info.timerTime;
            r.elapsedDistance  = info.elapsedDistance;
            r.currentSpeed     = info.currentSpeed;
            r.averageSpeed     = info.averageSpeed;
            r.maxSpeed         = info.maxSpeed;
            r.currentHeartRate = info.currentHeartRate;
            r.averageHeartRate = info.averageHeartRate;
            r.maxHeartRate     = info.maxHeartRate;
            r.calories         = info.calories;
        } else {
            r.timerTime        = null;
            r.elapsedDistance  = null;
            r.currentSpeed     = null;
            r.averageSpeed     = null;
            r.maxSpeed         = null;
            r.currentHeartRate = null;
            r.averageHeartRate = null;
            r.maxHeartRate     = null;
            r.calories         = null;
        }
        r.sensorHeartRate = Sensor.getInfo().heartRate;
        r.gpsAccuracy     = Position.getInfo().accuracy as Number;
        r.battery         = System.getSystemStats().battery;
        var clock = System.getClockTime();
        r.clockHour = clock.hour;
        r.clockMin  = clock.min;
        r.hrZones   = _zones;
        LiveMapping.apply(r, s);
    }
}
