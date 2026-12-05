import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;

// Which satellite systems GPS uses (satellites spec). An app setting like
// distance units: the watch's own satellite setting applies to native
// activities, not to this app. The menu uses it in both builds; only
// LiveSource turns GPS on with it.
module Satellites {

    const KEY = "Satellites";

    // The options enableLocationEvents takes (without :mode).
    typedef Request as {
        :acquisitionType as Position.LocationAcquisitionType,
        :constellations as Array<Position.Constellation>,
        :configuration as Position.Configuration
    };

    const GPS         = 0;
    const GPS_GLONASS = 1;
    const GPS_GALILEO = 2;
    const DEFAULT     = GPS_GLONASS;

    // Anything but 0, 1 or 2 reads as the default.
    function fromRaw(raw as Object?) as Number {
        if (raw instanceof Number && raw >= GPS && raw <= GPS_GALILEO) {
            return raw;
        }
        return DEFAULT;
    }

    function read() as Number {
        return fromRaw(FieldSettings.readRaw(KEY));
    }

    function write(choice as Number) as Void {
        Application.Properties.setValue(KEY, choice);
    }

    // The menu's tap order: the default first.
    function next(choice as Number) as Number {
        if (choice == GPS_GLONASS) { return GPS_GALILEO; }
        if (choice == GPS_GALILEO) { return GPS; }
        return GPS_GLONASS;
    }

    function nameId(choice as Number) as ResourceId {
        if (choice == GPS) { return Rez.Strings.SatellitesGps; }
        if (choice == GPS_GALILEO) { return Rez.Strings.SatellitesGalileo; }
        return Rez.Strings.SatellitesGlonass;
    }

    function configuration(choice as Number) as Position.Configuration {
        if (choice == GPS) { return Position.CONFIGURATION_GPS; }
        if (choice == GPS_GALILEO) { return Position.CONFIGURATION_GPS_GALILEO; }
        return Position.CONFIGURATION_GPS_GLONASS;
    }

    function constellations(choice as Number) as Array<Position.Constellation> {
        if (choice == GPS) {
            return [Position.CONSTELLATION_GPS] as Array<Position.Constellation>;
        }
        return [Position.CONSTELLATION_GPS,
            choice == GPS_GALILEO ? Position.CONSTELLATION_GALILEO : Position.CONSTELLATION_GLONASS
        ] as Array<Position.Constellation>;
    }

    // The enableLocationEvents request: `:configuration` on Connect IQ
    // 3.3.6+ where the watch supports it, `:constellations` otherwise.
    function options(choice as Number, useConfiguration as Boolean) as Request {
        if (useConfiguration) {
            return {
                :acquisitionType => Position.LOCATION_CONTINUOUS,
                :configuration   => configuration(choice)
            };
        }
        return {
            :acquisitionType => Position.LOCATION_CONTINUOUS,
            :constellations  => constellations(choice)
        };
    }
}
