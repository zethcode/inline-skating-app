import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Shown once after a save. Any input exits the app.
class SummaryView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _w       as Number = 0;
    private var _h       as Number = 0;
    private var _statute as Boolean = false;

    private var _saved  as String = "";
    private var _labels as Array<String> = [] as Array<String>;
    private var _unit   as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _statute = System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;
        _saved = WatchUi.loadResource(Rez.Strings.Saved) as String;
        _labels = [
            WatchUi.loadResource(Rez.Strings.SummaryTime) as String,
            WatchUi.loadResource(Rez.Strings.LabelDistance) as String,
            WatchUi.loadResource(Rez.Strings.LabelAvgSpeed) as String,
            WatchUi.loadResource(Rez.Strings.SummaryAvgHr) as String,
            WatchUi.loadResource(Rez.Strings.SummaryAvgPush) as String
        ] as Array<String>;
        _unit = WatchUi.loadResource(_statute ? Rez.Strings.UnitMi : Rez.Strings.UnitKm) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = _model.snapshot;
        var inset = LayoutGeometry.CORNER_INSET;
        var values = [
            Format.duration(s.elapsedMs),
            Format.distance(s.distance, _statute) + " " + _unit,
            Format.speed(s.avgSpeed, _statute),
            Format.integer(s.avgHeartRate),
            Format.integer(s.avgPushCadence)
        ] as Array<String>;

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_w / 2, _h * 10 / 100, Fonts.MENU, _saved, CENTER);
        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, _h * 19 / 100, _w, LayoutGeometry.RULE_W);

        var top = _h * 27 / 100;
        var step = _h * 15 / 100;
        for (var i = 0; i < values.size(); i += 1) {
            var y = top + step * i;
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(inset + 14, y, Fonts.LABEL, _labels[i], LEFT);
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_w - inset - 14, y, Fonts.MENU, values[i], RIGHT);
        }
    }
}
