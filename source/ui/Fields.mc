import Toybox.Lang;
import Toybox.WatchUi;

// A field id names one displayable value. Ids are stored in the slot settings,
// so they are frozen: new fields take new ids, a retired field leaves its id
// unused, and nothing is ever renumbered (tests/FieldsTest.mc pins them).
module Fields {

    const SPEED            = 0;
    const DISTANCE         = 1;
    const HEART_RATE       = 2;
    const AVG_SPEED        = 3;
    const PUSH_CADENCE     = 4;
    const GLIDE            = 5;
    const PUSH_INDEX       = 6;
    const BALANCE          = 7;
    const MAX_SPEED        = 8;
    const PACE             = 9;
    const MAX_HR           = 10;
    const AVG_HR           = 11;
    const HR_ZONE          = 12;
    const LAP_TIME         = 13;
    const LAP_DISTANCE     = 14;
    const LAP_AVG_SPEED    = 15;
    const CALORIES         = 16;
    const TIME_OF_DAY      = 17;
    const MAX_PUSH_CADENCE = 18;
    const COUNT            = 19;

    function value(id as Number, s as Snapshot, statute as Boolean, is24Hour as Boolean) as String {
        if (id == SPEED)            { return Format.speed(s.speed, statute); }
        if (id == DISTANCE)         { return Format.distance(s.distance, statute); }
        if (id == HEART_RATE)       { return Format.integer(s.heartRate); }
        if (id == AVG_SPEED)        { return Format.speed(s.avgSpeed, statute); }
        if (id == PUSH_CADENCE)     { return Format.integer(s.pushCadence); }
        if (id == GLIDE)            { return Format.integer(s.glideRatio); }
        if (id == PUSH_INDEX)       { return Format.integer(s.pushIndex); }
        if (id == BALANCE)          { return Format.balance(s.symmetry); }
        if (id == MAX_SPEED)        { return Format.speed(s.maxSpeed, statute); }
        if (id == PACE)             { return Format.pace(s.speed, statute); }
        if (id == MAX_HR)           { return Format.integer(s.maxHeartRate); }
        if (id == AVG_HR)           { return Format.integer(s.avgHeartRate); }
        if (id == HR_ZONE)          { return Format.integer(s.hrZone); }
        if (id == LAP_TIME)         { return Format.lapTime(s.lapElapsedMs); }
        if (id == LAP_DISTANCE)     { return Format.distance(s.lapDistance, statute); }
        if (id == LAP_AVG_SPEED)    { return Format.speed(s.lapAvgSpeed, statute); }
        if (id == CALORIES)         { return Format.integer(s.calories); }
        if (id == TIME_OF_DAY)      { return Format.timeOfDay(s.timeOfDayMin, is24Hour); }
        if (id == MAX_PUSH_CADENCE) { return Format.integer(s.maxPushCadence); }
        return Format.PLACEHOLDER;
    }

    // Full name, for the watch menu and the phone settings.
    function nameId(id as Number) as ResourceId {
        return [
            Rez.Strings.NameSpeed, Rez.Strings.NameDistance, Rez.Strings.NameHeartRate,
            Rez.Strings.NameAvgSpeed, Rez.Strings.NamePushCadence, Rez.Strings.NameGlide,
            Rez.Strings.NamePushIndex, Rez.Strings.NameBalance, Rez.Strings.NameMaxSpeed,
            Rez.Strings.NamePace, Rez.Strings.NameMaxHr, Rez.Strings.NameAvgHr,
            Rez.Strings.NameHrZone, Rez.Strings.NameLapTime, Rez.Strings.NameLapDistance,
            Rez.Strings.NameLapAvgSpeed, Rez.Strings.NameCalories, Rez.Strings.NameTimeOfDay,
            Rez.Strings.NameMaxPushCadence
        ][id] as ResourceId;
    }

    // Label above a value in the big slot; distance and speed carry the unit.
    function heroLabelId(id as Number, statute as Boolean) as ResourceId {
        if (id == SPEED)         { return statute ? Rez.Strings.HeroSpeedMph : Rez.Strings.HeroSpeedKph; }
        if (id == DISTANCE)      { return statute ? Rez.Strings.HeroDistanceMi : Rez.Strings.HeroDistanceKm; }
        if (id == AVG_SPEED)     { return statute ? Rez.Strings.HeroAvgSpeedMph : Rez.Strings.HeroAvgSpeedKph; }
        if (id == MAX_SPEED)     { return statute ? Rez.Strings.HeroMaxSpeedMph : Rez.Strings.HeroMaxSpeedKph; }
        if (id == PACE)          { return statute ? Rez.Strings.HeroPaceMi : Rez.Strings.HeroPaceKm; }
        if (id == LAP_DISTANCE)  { return statute ? Rez.Strings.HeroLapDistanceMi : Rez.Strings.HeroLapDistanceKm; }
        if (id == LAP_AVG_SPEED) { return statute ? Rez.Strings.HeroLapAvgSpeedMph : Rez.Strings.HeroLapAvgSpeedKph; }
        return [
            Rez.Strings.HeroSpeedKph, Rez.Strings.HeroDistanceKm, Rez.Strings.HeroHeartRate,
            Rez.Strings.HeroAvgSpeedKph, Rez.Strings.HeroPushCadence, Rez.Strings.HeroGlide,
            Rez.Strings.HeroPushIndex, Rez.Strings.HeroBalance, Rez.Strings.HeroMaxSpeedKph,
            Rez.Strings.HeroPaceKm, Rez.Strings.HeroMaxHr, Rez.Strings.HeroAvgHr,
            Rez.Strings.HeroHrZone, Rez.Strings.HeroLapTime, Rez.Strings.HeroLapDistanceKm,
            Rez.Strings.HeroLapAvgSpeedKph, Rez.Strings.HeroCalories, Rez.Strings.HeroTimeOfDay,
            Rez.Strings.HeroMaxPushCadence
        ][id] as ResourceId;
    }

    // Short label above a value in a small slot (70 px).
    function slotLabelId(id as Number) as ResourceId {
        return [
            Rez.Strings.SlotSpeed, Rez.Strings.SlotDistance, Rez.Strings.SlotHeartRate,
            Rez.Strings.SlotAvgSpeed, Rez.Strings.SlotPushCadence, Rez.Strings.SlotGlide,
            Rez.Strings.SlotPushIndex, Rez.Strings.SlotBalance, Rez.Strings.SlotMaxSpeed,
            Rez.Strings.SlotPace, Rez.Strings.SlotMaxHr, Rez.Strings.SlotAvgHr,
            Rez.Strings.SlotHrZone, Rez.Strings.SlotLapTime, Rez.Strings.SlotLapDistance,
            Rez.Strings.SlotLapAvgSpeed, Rez.Strings.SlotCalories, Rez.Strings.SlotTimeOfDay,
            Rez.Strings.SlotMaxPushCadence
        ][id] as ResourceId;
    }

    // Title in a STATS top cell and the SKATE unit line (restyle spec §3.4).
    // Fits 108 px in FONT_XTINY (FitTest).
    function titleId(id as Number) as ResourceId {
        return [
            Rez.Strings.TitleSpeed, Rez.Strings.TitleDistance, Rez.Strings.TitleHeartRate,
            Rez.Strings.TitleAvgSpeed, Rez.Strings.TitlePushCadence, Rez.Strings.TitleGlide,
            Rez.Strings.TitlePushIndex, Rez.Strings.TitleBalance, Rez.Strings.TitleMaxSpeed,
            Rez.Strings.TitlePace, Rez.Strings.TitleMaxHr, Rez.Strings.TitleAvgHr,
            Rez.Strings.TitleHrZone, Rez.Strings.TitleLapTime, Rez.Strings.TitleLapDistance,
            Rez.Strings.TitleLapAvgSpeed, Rez.Strings.TitleCalories, Rez.Strings.TitleTimeOfDay,
            Rez.Strings.TitleMaxPushCadence
        ][id] as ResourceId;
    }

    // The unit under a value, following the units setting; null when the
    // field has none.
    function unitId(id as Number, statute as Boolean) as ResourceId? {
        if (id == SPEED || id == AVG_SPEED || id == MAX_SPEED || id == LAP_AVG_SPEED) {
            return statute ? Rez.Strings.UnitMph : Rez.Strings.UnitKph;
        }
        if (id == DISTANCE || id == LAP_DISTANCE) {
            return statute ? Rez.Strings.UnitMiCaps : Rez.Strings.UnitKmCaps;
        }
        if (id == PACE) { return statute ? Rez.Strings.UnitMinMi : Rez.Strings.UnitMinKm; }
        if (id == HEART_RATE || id == MAX_HR || id == AVG_HR) { return Rez.Strings.UnitBpm; }
        if (id == PUSH_CADENCE || id == MAX_PUSH_CADENCE) { return Rez.Strings.UnitPushMin; }
        if (id == GLIDE)    { return Rez.Strings.UnitPercent; }
        if (id == BALANCE)  { return Rez.Strings.UnitBalance; }
        if (id == CALORIES) { return Rez.Strings.UnitKcal; }
        return null;
    }

    // The line under the SKATE hero value: Speed's unit alone, as in the
    // mockup; otherwise the title, then the unit when there is one, so the
    // four speed fields stay distinguishable (restyle spec §3.3).
    function heroLine(id as Number, statute as Boolean) as String {
        var unitRez = unitId(id, statute);
        var unit = unitRez == null ? null : WatchUi.loadResource(unitRez) as String;
        if (id == SPEED && unit != null) { return unit; }
        var title = WatchUi.loadResource(titleId(id)) as String;
        return unit == null ? title : title + " " + unit;
    }

    // Colour of a field's small-slot label, by kind (restyle spec §3.6).
    function accentColor(id as Number) as Number {
        if (id == HEART_RATE || id == MAX_HR || id == AVG_HR || id == HR_ZONE) { return Theme.RED; }
        if (id == TIME_OF_DAY) { return Theme.YELLOW; }
        if (id == LAP_TIME || id == LAP_DISTANCE || id == LAP_AVG_SPEED) { return Theme.BLUE; }
        if (id == CALORIES) { return Theme.ORANGE; }
        if (id == PUSH_CADENCE || id == MAX_PUSH_CADENCE || id == GLIDE
                || id == PUSH_INDEX || id == BALANCE) {
            return Theme.PURPLE;
        }
        return Theme.CYAN;
    }

    // The order fields appear in the picker: grouped, independent of ids.
    function pickerOrder() as Array<Number> {
        return [
            SPEED, MAX_SPEED, AVG_SPEED, PACE, DISTANCE,
            HEART_RATE, MAX_HR, AVG_HR, HR_ZONE,
            LAP_TIME, LAP_DISTANCE, LAP_AVG_SPEED,
            PUSH_CADENCE, MAX_PUSH_CADENCE, GLIDE, PUSH_INDEX, BALANCE,
            CALORIES, TIME_OF_DAY
        ] as Array<Number>;
    }
}
