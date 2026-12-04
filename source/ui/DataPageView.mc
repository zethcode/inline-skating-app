import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Renders whichever PageSpec is current (addendum §3.1): header, hero value,
// three footer cells, page dots, and a brief LAP banner.
class DataPageView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _geo     as LayoutGeometry.Hero?;
    private var _statute as Boolean = false;
    private var _is24    as Boolean = true;
    private var _heroFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;
    private var _slotFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;

    // Loaded once in onLayout so onUpdate loads no resources.
    // Per page: the hero label, then the three slot labels.
    private var _labels      as Array<Array<String> > = [] as Array<Array<String> >;
    private var _titles      as Array<String> = [] as Array<String>;
    private var _paused      as String = "";
    private var _autoPaused  as String = "";
    private var _battery     as String = "";
    private var _lap         as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _geo = new LayoutGeometry.Hero(dc.getWidth(), dc.getHeight());
        var settings = System.getDeviceSettings();
        _statute = settings.distanceUnits == System.UNIT_STATUTE;
        _is24 = settings.is24Hour;
        _heroFonts = Fonts.heroList();
        _slotFonts = Fonts.slotList();

        _labels = [] as Array<Array<String> >;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            var page = _model.pages[p];
            var labels = [WatchUi.loadResource(Fields.heroLabelId(page.hero, _statute)) as String] as Array<String>;
            for (var i = 0; i < 3; i += 1) {
                labels.add(WatchUi.loadResource(Fields.slotLabelId(page.footer[i])) as String);
            }
            _labels.add(labels);
        }
        _titles = [] as Array<String>;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            _titles.add(WatchUi.loadResource(_model.pages[p].titleId) as String);
        }
        _paused     = WatchUi.loadResource(Rez.Strings.HeaderPaused) as String;
        _autoPaused = WatchUi.loadResource(Rez.Strings.HeaderAutoPaused) as String;
        _battery    = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
        _lap        = WatchUi.loadResource(Rez.Strings.LapBanner) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var s = _model.snapshot;
        var page = _model.currentPage();

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        _drawHeader(dc, g, s);
        _drawRules(dc, g);

        // Hero
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        var labels = _labels[_model.pageIndex];
        dc.drawText(g.centerX, g.heroLabelY, Fonts.LABEL, labels[0], CENTER);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        var heroText = Fields.value(page.hero, s, _statute, _is24);
        dc.drawText(g.centerX, g.heroValueY, _fit(dc, heroText, _heroFonts, g.heroMaxWidth),
            heroText, CENTER);

        // Footer
        for (var i = 0; i < 3; i += 1) {
            var id = page.footer[i];
            var x = g.cellCenterX(i);
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerLabelY, Fonts.LABEL, labels[i + 1], CENTER);
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            var text = Fields.value(id, s, _statute, _is24);
            dc.drawText(x, g.footerValueY, _fit(dc, text, _slotFonts, g.slotMaxWidth), text, CENTER);
        }

        _drawPageDots(dc, g);

        if (_model.lapBannerVisible(System.getTimer())) {
            dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, g.heroTop, g.width, 32);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(g.centerX, g.heroTop + 16, Fonts.MENU,
                _lap + " " + s.lapNumber.format("%d"), CENTER);
        }
    }

    // Largest font that fits; FitTest guarantees one always does, so the
    // smallest is only a defensive fallback.
    private function _fit(dc as Graphics.Dc, text as String,
            fonts as Array<Graphics.FontType>, maxWidth as Number) as Graphics.FontType {
        var font = Fonts.pick(dc, text, fonts, maxWidth);
        return font == null ? fonts[fonts.size() - 1] : font;
    }

    private function _drawHeader(dc as Graphics.Dc, g as LayoutGeometry.Hero, s as Snapshot) as Void {
        dc.setColor(Status.gpsColor(s.gpsQuality), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(g.headerDotX, g.headerCenterY, 6);

        var mode = Status.headerMode(s);
        var title = _titles[_model.pageIndex];
        var color = Theme.VALUE;
        if (mode == Status.HEADER_PAUSED) {
            title = _paused;
            color = Theme.WARN;
        } else if (mode == Status.HEADER_AUTO_PAUSED) {
            title = _autoPaused;
            color = Theme.WARN;
        } else if (mode == Status.HEADER_LOW_BATTERY) {
            title = _battery + " " + Format.integer(s.batteryPct) + "%";
            color = Theme.BAD;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.headerTitleX, g.headerCenterY, Fonts.LABEL, title, LEFT);

        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.headerTimeX, g.headerCenterY, Fonts.HEADER,
            Format.duration(s.elapsedMs), RIGHT);
    }

    private function _drawRules(dc as Graphics.Dc, g as LayoutGeometry.Hero) as Void {
        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, LayoutGeometry.HEADER_H, g.width, LayoutGeometry.RULE_W);
        dc.fillRectangle(0, g.heroBottom, g.width, LayoutGeometry.RULE_W);
        var dividerH = g.dotsY - 8 - g.footerTop;
        dc.fillRectangle(g.cellLeft(1) - 1, g.footerTop, LayoutGeometry.RULE_W, dividerH);
        dc.fillRectangle(g.cellLeft(2) - 1, g.footerTop, LayoutGeometry.RULE_W, dividerH);
    }

    private function _drawPageDots(dc as Graphics.Dc, g as LayoutGeometry.Hero) as Void {
        var count = _model.pages.size();
        var x = g.centerX - (count - 1) * 6;
        for (var i = 0; i < count; i += 1) {
            dc.setColor(i == _model.pageIndex ? Theme.VALUE : Theme.DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + i * 12, g.dotsY, 3);
        }
    }
}
