import Toybox.Lang;
import Toybox.Application;
import Toybox.Position;

// Scenario ids; the values match resources-prototype/settings/settings.xml.
(:fake_data)
module Scenario {
    const NORMAL      = 0;
    const NULLS       = 1;
    const EXTREMES    = 2;
    const GPS_LOST    = 3;
    const LOW_BATTERY = 4;
}

// Prototype only: scripted, deterministic values. Each fill() is one tick.
// Time only advances while recording and not auto-paused, like the real
// timer (spec §6.4).
(:fake_data)
class FakeSource extends Source {

    const TEN_HOURS_MS     = 36000000;
    const CLOCK_START_MIN  = 14 * 60 + 5;    // the fake clock starts at 14:05
    const KCAL_PER_MIN     = 10;

    private var _scenario  as Number;
    private var _scale     as Number;
    private var _tick      as Number = 0;
    private var _elapsedMs as Number = 0;
    private var _distanceM as Float  = 0.0;
    private var _maxSpeed  as Float  = 0.0;
    private var _maxHr     as Number = 0;
    private var _maxPush   as Number = 0;

    // Reads the scenario chosen in the simulator's app-settings editor.
    static function fromProperties() as FakeSource {
        var source = new FakeSource(Scenario.NORMAL, 1);
        source.reload();
        return source;
    }

    function initialize(scenario as Number, timeScale as Number) {
        Source.initialize();
        _scenario = scenario;
        _scale = timeScale;
    }

    // Called on every settings change. Only a change to the fake's own
    // settings restarts the script; a data-field edit must not reset the
    // session (lap values would go negative against the old lap start).
    function reload() as Void {
        var scenario = Application.Properties.getValue("FakeScenario") as Number;
        var scale = (Application.Properties.getValue("FakeTenX") as Boolean) ? 10 : 1;
        if (scenario != _scenario || scale != _scale) {
            reset(scenario, scale);
        }
    }

    function reset(scenario as Number, timeScale as Number) as Void {
        _scenario  = scenario;
        _scale     = timeScale;
        _tick      = 0;
        _elapsedMs = 0;
        _distanceM = 0.0;
        _maxSpeed  = 0.0;
        _maxHr     = 0;
        _maxPush   = 0;
    }

    function fill(s as Snapshot) as Void {
        _tick += 1;
        var moving = s.state == SessionState.STATE_RECORDING && !s.autoPaused;
        if (moving) {
            _elapsedMs += 1000 * _scale;
        }

        s.clearMeasurements();
        if (_scenario == Scenario.EXTREMES) {
            _fillExtremes(s);
            return;
        }

        s.elapsedMs = _elapsedMs;
        if (_scenario == Scenario.NULLS) {
            return;
        }

        var speed = moving ? 5.5 + 0.1 * _wave(20) : 0.0;
        _distanceM += speed * _scale;
        s.speed      = speed;
        s.distance   = _distanceM;
        var hr = moving ? 135 + _wave(30) : 96;
        s.heartRate  = hr;
        s.hrZone     = HrZones.zoneFor(hr, _zones());
        s.timeOfDayMin = CLOCK_START_MIN + (_tick * _scale) / 60;
        s.gpsQuality = _gps();
        s.batteryPct = _scenario == Scenario.LOW_BATTERY ? 12 : 78;

        if (_elapsedMs > 0) {
            s.avgSpeed     = _distanceM / (_elapsedMs / 1000.0);
            s.avgHeartRate = 141;
        }

        if (s.state != SessionState.STATE_IDLE) {
            if (speed > _maxSpeed) { _maxSpeed = speed; }
            if (hr > _maxHr) { _maxHr = hr; }
            s.maxSpeed     = _maxSpeed;
            s.maxHeartRate = _maxHr;
            s.calories     = _elapsedMs / 60000 * KCAL_PER_MIN;

            var push = moving ? 52 + _wave(16) : 0;
            if (push > _maxPush) { _maxPush = push; }
            s.pushCadence    = push;
            s.maxPushCadence = _maxPush;
            s.glideRatio     = 60 + _wave(10);
            s.pushIndex      = 65 + _wave(12);
            s.symmetry       = 46 + _wave(8);
            s.avgPushCadence = 56;
        }
    }

    // The widest value every field can show; FitTest checks these fit.
    private function _fillExtremes(s as Snapshot) as Void {
        s.elapsedMs      = TEN_HOURS_MS + _elapsedMs;
        s.speed          = 55.5;        // 199.8 km/h
        s.distance       = 100000.0;    // 100.0 km
        s.heartRate      = 199;
        s.avgSpeed       = 55.5;
        s.avgHeartRate   = 199;
        s.gpsQuality     = Position.QUALITY_GOOD;
        s.batteryPct     = 100;
        s.pushCadence    = 199;
        s.glideRatio     = 100;
        s.pushIndex      = 100;
        s.symmetry       = 0;           // "0:100"
        s.avgPushCadence = 199;
        s.maxSpeed       = 55.5;
        s.maxHeartRate   = 199;
        s.hrZone         = 5;
        s.calories       = 9999;
        s.timeOfDayMin   = 23 * 60 + 59;
        s.maxPushCadence = 199;
    }

    // Plausible profile zones: the zone-1 floor through max HR.
    private function _zones() as Array<Number> {
        return [100, 120, 140, 160, 175, 195] as Array<Number>;
    }

    private function _gps() as Number {
        if (_scenario == Scenario.GPS_LOST) {
            return (_tick / 10) % 2 == 0 ? Position.QUALITY_GOOD : Position.QUALITY_NOT_AVAILABLE;
        }
        return _tick <= 5 ? Position.QUALITY_POOR : Position.QUALITY_GOOD;
    }

    // Triangle wave over `period` ticks: 0 up to period/2 and back.
    private function _wave(period as Number) as Number {
        var t = _tick % period;
        var half = period / 2;
        return t <= half ? t : period - t;
    }
}
