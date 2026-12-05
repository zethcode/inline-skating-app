import Toybox.Application;
import Toybox.Lang;

// The 8 slot choices, stored as app properties so the watch menu and the
// Garmin Connect phone settings edit the same values (spec §5.1).
// Slot order: page 0 big, left, middle, right; then page 1 the same.
module FieldSettings {

    const SLOT_COUNT = 8;

    function keys() as Array<String> {
        return [
            "Page0Hero", "Page0Slot0", "Page0Slot1", "Page0Slot2",
            "Page1Hero", "Page1Slot0", "Page1Slot1", "Page1Slot2"
        ] as Array<String>;
    }

    // Today's layout. Must match resources/properties/properties.xml.
    function defaults() as Array<Number> {
        return [
            Fields.SPEED, Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED,
            Fields.PUSH_CADENCE, Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE
        ] as Array<Number>;
    }

    // Anything that is not a valid field id falls back to that slot's
    // default, so a bad edit can never break a page.
    function slotIds(raw as Array) as Array<Number> {
        var ids = defaults();
        for (var slot = 0; slot < SLOT_COUNT && slot < raw.size(); slot += 1) {
            var value = raw[slot];
            if (value instanceof Number && value >= 0 && value < Fields.COUNT) {
                ids[slot] = value;
            }
        }
        return ids;
    }

    function read() as Array<Number> {
        var names = keys();
        var raw = [] as Array;
        for (var slot = 0; slot < SLOT_COUNT; slot += 1) {
            raw.add(readRaw(names[slot]));
        }
        return slotIds(raw);
    }

    function readRaw(key as String) as Object? {
        try {
            return Application.Properties.getValue(key);
        } catch (e) {
            return null;
        }
    }

    function write(slot as Number, fieldId as Number) as Void {
        Application.Properties.setValue(keys()[slot], fieldId);
    }

    // Distance units: an app setting, default km (pages-v2 spec §3). The
    // watch's own unit setting is deliberately not consulted.
    const UNITS_KEY = "DistanceUnits";
    const UNITS_KM  = 0;
    const UNITS_MI  = 1;

    // Anything but an explicit "miles" reads as km.
    function statuteFrom(raw as Object?) as Boolean {
        return raw instanceof Number && raw == UNITS_MI;
    }

    function statute() as Boolean {
        return statuteFrom(readRaw(UNITS_KEY));
    }

    function setStatute(statute as Boolean) as Void {
        Application.Properties.setValue(UNITS_KEY, statute ? UNITS_MI : UNITS_KM);
    }

    // Data fields only; units are left as they are.
    function resetDefaults() as Void {
        var names = keys();
        var ids = defaults();
        for (var slot = 0; slot < SLOT_COUNT; slot += 1) {
            Application.Properties.setValue(names[slot], ids[slot]);
        }
    }
}
