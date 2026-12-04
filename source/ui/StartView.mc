import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// IDLE screen: GPS state, HR and battery, and a START hint beside the top
// button. Starting before a GPS fix is allowed (spec §11).
class StartView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model as AppModel;
    private var _w     as Number = 0;
    private var _h     as Number = 0;

    private var _title     as String = "";
    private var _searching as String = "";
    private var _ready     as String = "";
    private var _canStart  as String = "";
    private var _hint      as String = "";
    private var _hr        as String = "";
    private var _battery   as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _title     = WatchUi.loadResource(Rez.Strings.StartTitle) as String;
        _searching = WatchUi.loadResource(Rez.Strings.GpsSearching) as String;
        _ready     = WatchUi.loadResource(Rez.Strings.GpsReady) as String;
        _canStart  = WatchUi.loadResource(Rez.Strings.GpsCanStart) as String;
        _hint      = WatchUi.loadResource(Rez.Strings.StartHint) as String;
        _hr        = WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String;
        _battery   = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = _model.snapshot;
        var cx = _w / 2;
        var inset = LayoutGeometry.CORNER_INSET;

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        // START hint, level with the top button on the right edge.
        var hintY = _h * 23 / 100;
        dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_w - inset - 16, hintY, Fonts.LABEL, _hint, RIGHT);
        dc.fillPolygon([
            [_w - inset - 10, hintY - 6],
            [_w - inset - 2, hintY],
            [_w - inset - 10, hintY + 6]
        ] as Array<[Numeric, Numeric]>);

        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, _h * 37 / 100, Fonts.LABEL, _title, CENTER);

        var ready = Status.gpsReady(s.gpsQuality);
        dc.setColor(Status.gpsColor(s.gpsQuality), Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, _h * 52 / 100, Fonts.MENU, ready ? _ready : _searching, CENTER);
        if (!ready) {
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, _h * 63 / 100, Fonts.LABEL, _canStart, CENTER);
        }

        var bat = s.batteryPct;
        var batText = bat == null ? Format.PLACEHOLDER : bat.format("%d") + "%";
        dc.setColor(bat != null && bat < Status.LOW_BATTERY_PCT ? Theme.BAD : Theme.VALUE,
            Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, _h * 77 / 100, Fonts.LABEL,
            _hr + " " + Format.integer(s.heartRate) + "   " + _battery + " " + batText, CENTER);

        var error = _model.lastError();
        if (error != null) {
            dc.setColor(Theme.BAD, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, _h * 89 / 100, Fonts.LABEL, error, CENTER);
        }
    }
}
