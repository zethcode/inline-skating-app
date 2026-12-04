import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// The decision screen (addendum §4.1): Resume / Save / Discard.
class PausedView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _geo     as LayoutGeometry.Paused?;
    private var _statute as Boolean = false;

    private var _title as String = "";
    private var _rows  as Array<String> = [] as Array<String>;
    private var _unit  as String = "";
    private var _avg   as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _geo = new LayoutGeometry.Paused(dc.getWidth(), dc.getHeight());
        _statute = System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;
        _title = WatchUi.loadResource(Rez.Strings.HeaderPaused) as String;
        _rows = [
            WatchUi.loadResource(Rez.Strings.Resume) as String,
            WatchUi.loadResource(Rez.Strings.Save) as String,
            WatchUi.loadResource(Rez.Strings.Discard) as String
        ] as Array<String>;
        _unit = WatchUi.loadResource(_statute ? Rez.Strings.UnitMi : Rez.Strings.UnitKm) as String;
        _avg  = WatchUi.loadResource(Rez.Strings.LabelAvgSpeed) as String;
    }

    // For PausedDelegate's tap handling; null until laid out or off-row.
    function rowAt(y as Number) as Number? {
        var g = _geo;
        return g == null ? null : g.rowAt(y);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var s = _model.snapshot;
        var cx = g.width / 2;

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Theme.PAUSED_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, g.width, g.bandBottom);
        dc.setColor(Theme.WARN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, g.bandLabelY, Fonts.LABEL, _title, CENTER);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, g.bandTimeY, Fonts.BIG_TIME, Format.duration(s.elapsedMs), CENTER);

        var colors = [Theme.GOOD, Theme.VALUE, Theme.BAD] as Array<Number>;
        for (var row = 0; row < 3; row += 1) {
            dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, g.rowTop(row), g.width, LayoutGeometry.RULE_W);
            dc.setColor(colors[row], Graphics.COLOR_TRANSPARENT);
            dc.drawText(g.insetX + 14, g.rowCenterY(row), Fonts.MENU, _rows[row], LEFT);
        }

        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, g.footerTop, g.width, LayoutGeometry.RULE_W);
        // A failed save takes the footer: the session is kept and Save can
        // be tapped again (real-recording spec §4.3).
        var error = _model.lastError();
        if (error != null) {
            dc.setColor(Theme.BAD, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, g.footerY, Fonts.LABEL, error, CENTER);
            return;
        }
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, g.footerY, Fonts.LABEL,
            Format.distance(s.distance, _statute) + " " + _unit + "   "
                + _avg + " " + Format.speed(s.avgSpeed, _statute),
            CENTER);
    }
}
