import Toybox.Lang;

// A field id names one displayable value. Adding a phase-2 metric is adding
// an id here; pages refer to fields only by id.
module Fields {

    const SPEED        = 0;
    const DISTANCE     = 1;
    const HEART_RATE   = 2;
    const AVG_SPEED    = 3;
    const PUSH_CADENCE = 4;
    const GLIDE        = 5;
    const PUSH_INDEX   = 6;
    const BALANCE      = 7;
    const COUNT        = 8;

    function value(id as Number, s as Snapshot, statute as Boolean) as String {
        if (id == SPEED)        { return Format.speed(s.speed, statute); }
        if (id == DISTANCE)     { return Format.distance(s.distance, statute); }
        if (id == HEART_RATE)   { return Format.integer(s.heartRate); }
        if (id == AVG_SPEED)    { return Format.speed(s.avgSpeed, statute); }
        if (id == PUSH_CADENCE) { return Format.integer(s.pushCadence); }
        if (id == GLIDE)        { return Format.integer(s.glideRatio); }
        if (id == PUSH_INDEX)   { return Format.integer(s.pushIndex); }
        if (id == BALANCE)      { return Format.balance(s.symmetry); }
        return Format.PLACEHOLDER;
    }

    function labelId(id as Number, statute as Boolean) as ResourceId {
        if (id == SPEED)        { return statute ? Rez.Strings.LabelSpeedMph : Rez.Strings.LabelSpeedKph; }
        if (id == DISTANCE)     { return Rez.Strings.LabelDistance; }
        if (id == HEART_RATE)   { return Rez.Strings.LabelHeartRate; }
        if (id == AVG_SPEED)    { return Rez.Strings.LabelAvgSpeed; }
        if (id == PUSH_CADENCE) { return Rez.Strings.LabelPushCadence; }
        if (id == GLIDE)        { return Rez.Strings.LabelGlide; }
        if (id == PUSH_INDEX)   { return Rez.Strings.LabelPushIndex; }
        return Rez.Strings.LabelBalance;
    }
}
