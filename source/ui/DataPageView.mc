import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Renders whichever page is current (pages-v2 spec §2): the header, the top
// region for the page's kind (HERO, DUO or the HEART band), the footer
// cells, the page dots, and a brief LAP banner.
class DataPageView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _model   as AppModel;
    private var _geo     as LayoutGeometry.Hero?;
    private var _statute as Boolean = false;
    private var _is24    as Boolean = true;
    private var _heroFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;
    private var _duoFonts  as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;
    private var _slotFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;

    // Loaded once in onLayout so onUpdate loads no resources. Per page: the
    // labels over its top values, and over its footer values.
    private var _topLabels  as Array<Array<String> > = [] as Array<Array<String> >;
    private var _footLabels as Array<Array<String> > = [] as Array<Array<String> >;
    private var _titles     as Array<String> = [] as Array<String>;
    private var _paused     as String = "";
    private var _autoPaused as String = "";
    private var _battery    as String = "";
    private var _lap        as String = "";
    private var _zone       as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        var g = new LayoutGeometry.Hero(dc.getWidth(), dc.getHeight());
        _geo = g;
        _statute = FieldSettings.statute();
        _is24 = System.getDeviceSettings().is24Hour;
        _heroFonts = Fonts.heroList();
        _duoFonts = Fonts.duoList();
        _slotFonts = Fonts.slotList();

        _topLabels = [] as Array<Array<String> >;
        _footLabels = [] as Array<Array<String> >;
        _titles = [] as Array<String>;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            var page = _model.pages[p];
            var top = [] as Array<String>;
            for (var i = 0; i < page.top.size(); i += 1) {
                top.add(_topLabel(dc, g, page.kind, page.top[i]));
            }
            var foot = [] as Array<String>;
            for (var i = 0; i < page.footer.size(); i += 1) {
                foot.add(WatchUi.loadResource(Fields.slotLabelId(page.footer[i])) as String);
            }
            _topLabels.add(top);
            _footLabels.add(foot);
            _titles.add(WatchUi.loadResource(page.titleId) as String);
        }
        _paused     = WatchUi.loadResource(Rez.Strings.HeaderPaused) as String;
        _autoPaused = WatchUi.loadResource(Rez.Strings.HeaderAutoPaused) as String;
        _battery    = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
        _lap        = WatchUi.loadResource(Rez.Strings.LapBanner) as String;
        _zone       = WatchUi.loadResource(Rez.Strings.HeartZone) as String;
    }

    // HERO uses the full label. A DUO cell uses it when it fits the cell,
    // otherwise the short slot label (pages-v2 spec §2).
    private function _topLabel(dc as Graphics.Dc, g as LayoutGeometry.Hero, kind as Number,
            id as Number) as String {
        var full = WatchUi.loadResource(Fields.heroLabelId(id, _statute)) as String;
        if (kind != Pages.DUO || dc.getTextWidthInPixels(full, Fonts.LABEL) <= g.duoMaxWidth) {
            return full;
        }
        return WatchUi.loadResource(Fields.slotLabelId(id)) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var s = _model.snapshot;
        var page = _model.currentPage();
        var top = _topLabels[_model.pageIndex];
        var foot = _footLabels[_model.pageIndex];

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        _drawHeader(dc, g, s);

        if (page.kind == Pages.HEART) {
            _drawHeartBand(dc, g, s);
        } else if (page.kind == Pages.DUO) {
            for (var i = 0; i < 2; i += 1) {
                _drawValue(dc, g.duoCenterX(i), g.heroLabelY, g.duoValueY, top[i],
                    Fields.value(page.top[i], s, _statute, _is24), _duoFonts, g.duoMaxWidth);
            }
        } else {
            _drawValue(dc, g.centerX, g.heroLabelY, g.heroValueY, top[0],
                Fields.value(page.top[0], s, _statute, _is24), _heroFonts, g.heroMaxWidth);
        }

        var cells = page.footer.size();
        for (var i = 0; i < cells; i += 1) {
            var x = cells == 3 ? g.cellCenterX(i) : g.duoCenterX(i);
            _drawValue(dc, x, g.footerLabelY, g.footerValueY, foot[i],
                Fields.value(page.footer[i], s, _statute, _is24), _slotFonts, g.slotMaxWidth);
        }

        _drawRules(dc, g, page);
        _drawPageDots(dc, g);

        if (_model.lapBannerVisible(System.getTimer())) {
            dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, g.heroTop, g.width, 32);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(g.centerX, g.heroTop + 16, Fonts.MENU,
                _lap + " " + s.lapNumber.format("%d"), CENTER);
        }
    }

    private function _drawValue(dc as Graphics.Dc, x as Number, labelY as Number, valueY as Number,
            label as String, text as String, fonts as Array<Graphics.FontType>, maxWidth as Number) as Void {
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, labelY, Fonts.LABEL, label, CENTER);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, valueY, _fit(dc, text, fonts, maxWidth), text, CENTER);
    }

    // The top region filled with the current zone's colour, the zone over the
    // heart rate in a colour that reads on it.
    private function _drawHeartBand(dc as Graphics.Dc, g as LayoutGeometry.Hero, s as Snapshot) as Void {
        var zone = s.hrZone;
        dc.setColor(Status.zoneColor(zone), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, g.heroTop, g.width, g.heroBottom - g.heroTop);
        dc.setColor(Status.zoneTextColor(zone), Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.centerX, g.heroLabelY, Fonts.LABEL, _zone + " " + Format.integer(zone), CENTER);
        var hr = Format.integer(s.heartRate);
        dc.drawText(g.centerX, g.heroValueY, _fit(dc, hr, _heroFonts, g.heroMaxWidth), hr, CENTER);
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
        var time = Format.duration(s.elapsedMs);
        dc.fillCircle(g.headerDotX(dc.getTextWidthInPixels(time, Fonts.HEADER)), g.headerCenterY,
            LayoutGeometry.GPS_DOT_R);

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
        dc.drawText(g.headerTimeX, g.headerCenterY, Fonts.HEADER, time, RIGHT);
    }

    private function _drawRules(dc as Graphics.Dc, g as LayoutGeometry.Hero, page as PageSpec) as Void {
        dc.setColor(Theme.RULE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, LayoutGeometry.HEADER_H, g.width, LayoutGeometry.RULE_W);
        dc.fillRectangle(0, g.heroBottom, g.width, LayoutGeometry.RULE_W);
        var footerH = g.dotsY - 8 - g.footerTop;
        var halfX = g.insetX + g.duoCellWidth - 1;
        if (page.kind == Pages.DUO) {
            dc.fillRectangle(halfX, g.heroTop, LayoutGeometry.RULE_W, g.heroBottom - g.heroTop);
        }
        if (page.footer.size() == 3) {
            dc.fillRectangle(g.cellLeft(1) - 1, g.footerTop, LayoutGeometry.RULE_W, footerH);
            dc.fillRectangle(g.cellLeft(2) - 1, g.footerTop, LayoutGeometry.RULE_W, footerH);
        } else {
            dc.fillRectangle(halfX, g.footerTop, LayoutGeometry.RULE_W, footerH);
        }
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
