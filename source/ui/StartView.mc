import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// IDLE screen: GPS state, HR and battery, and a START hint beside the top
// button. Starting before a GPS fix is allowed (spec §11).
class StartView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model as AppModel;
    private var _geo   as LayoutGeometry.Start?;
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
        _geo = new LayoutGeometry.Start(_w, _h);
        _title     = WatchUi.loadResource(Rez.Strings.StartTitle) as String;
        _searching = WatchUi.loadResource(Rez.Strings.GpsSearching) as String;
        _ready     = WatchUi.loadResource(Rez.Strings.GpsReady) as String;
        _canStart  = WatchUi.loadResource(Rez.Strings.GpsCanStart) as String;
        _hint      = WatchUi.loadResource(Rez.Strings.StartHint) as String;
        _hr        = WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String;
        _battery   = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
    }

    // Each return to the Start screen picks up field changes made in the
    // watch menu or the phone app (configurable-fields §5.1).
    function onShow() as Void {
        _model.reloadPages();
        _model.source().applySettings();   // satellites spec §2
    }

    // For StartDelegate's tap handling; false until laid out.
    function gearHit(x as Number, y as Number) as Boolean {
        var g = _geo;
        return g != null && g.gearHit(x, y);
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

        _drawGear(dc);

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

    // A simple cog: a ring with four teeth, drawn so no icon resource is needed.
    private function _drawGear(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var x = g.gearX;
        var y = g.gearY;
        var r = g.gearRadius;
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 3, y - r - 3, 6, 2 * r + 6);
        dc.fillRectangle(x - r - 3, y - 3, 2 * r + 6, 6);
        dc.fillCircle(x, y, r);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r / 2);
    }
}
