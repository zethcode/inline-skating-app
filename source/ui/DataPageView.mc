import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Renders whichever page is current (pages-v2 spec §2, restyle spec §3): the
// header with its page icon, gradient rules, the top region for the page's
// kind (HERO, DUO or the HEART band), the footer cells, the page dots, and a
// brief LAP banner.
class DataPageView extends WatchUi.View {

    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT   = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT  = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RULE_SEGMENTS = 16;

    private var _model   as AppModel;
    private var _geo     as LayoutGeometry.Hero?;
    private var _statute as Boolean = false;
    private var _is24    as Boolean = true;
    private var _heroFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;
    private var _duoFonts  as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;
    private var _slotFonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;

    // Loaded once in onLayout so onUpdate loads no resources. Per page: the
    // text under its top values (the SKATE line, or STATS titles), the STATS
    // units (null: none), and the labels under its footer values.
    private var _topTitles  as Array<Array<String> > = [] as Array<Array<String> >;
    private var _topUnits   as Array<Array<String?> > = [] as Array<Array<String?> >;
    private var _footLabels as Array<Array<String> > = [] as Array<Array<String> >;
    private var _titles     as Array<String> = [] as Array<String>;
    private var _paused     as String = "";
    private var _autoPaused as String = "";
    private var _battery    as String = "";
    private var _lap        as String = "";
    private var _auto       as String = "";
    private var _unit       as String = "";   // km or mi, for the AUTO banner
    private var _zone       as String = "";

    function initialize(model as AppModel) {
        View.initialize();
        _model = model;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _geo = new LayoutGeometry.Hero(dc.getWidth(), dc.getHeight());
        _statute = FieldSettings.statute();
        _is24 = System.getDeviceSettings().is24Hour;
        _heroFonts = Fonts.heroList();
        _duoFonts = Fonts.duoList();
        _slotFonts = Fonts.slotList();

        _topTitles = [] as Array<Array<String> >;
        _topUnits = [] as Array<Array<String?> >;
        _footLabels = [] as Array<Array<String> >;
        _titles = [] as Array<String>;
        for (var p = 0; p < _model.pages.size(); p += 1) {
            var page = _model.pages[p];
            var titles = [] as Array<String>;
            var units = [] as Array<String?>;
            for (var i = 0; i < page.top.size(); i += 1) {
                var id = page.top[i];
                if (page.kind == Pages.HERO) {
                    titles.add(Fields.heroLine(id, _statute));
                    units.add(null);
                } else {
                    titles.add(WatchUi.loadResource(Fields.titleId(id)) as String);
                    var unit = Fields.unitId(id, _statute);
                    units.add(unit == null ? null : WatchUi.loadResource(unit) as String);
                }
            }
            var foot = [] as Array<String>;
            for (var i = 0; i < page.footer.size(); i += 1) {
                foot.add(WatchUi.loadResource(Fields.slotLabelId(page.footer[i])) as String);
            }
            _topTitles.add(titles);
            _topUnits.add(units);
            _footLabels.add(foot);
            _titles.add(WatchUi.loadResource(page.titleId) as String);
        }
        _paused     = WatchUi.loadResource(Rez.Strings.HeaderPaused) as String;
        _autoPaused = WatchUi.loadResource(Rez.Strings.HeaderAutoPaused) as String;
        _battery    = WatchUi.loadResource(Rez.Strings.HeaderBattery) as String;
        _lap        = WatchUi.loadResource(Rez.Strings.LapBanner) as String;
        _auto       = WatchUi.loadResource(Rez.Strings.AutoLapBanner) as String;
        _unit       = WatchUi.loadResource(_statute ? Rez.Strings.UnitMi : Rez.Strings.UnitKm) as String;
        _zone       = WatchUi.loadResource(Rez.Strings.HeartZone) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var g = _geo;
        if (g == null) { return; }
        var s = _model.snapshot;
        var page = _model.currentPage();
        var p = _model.pageIndex;

        dc.setColor(Theme.VALUE, Graphics.COLOR_BLACK);
        dc.clear();

        _drawHeader(dc, g, s, page.kind);

        if (page.kind == Pages.HEART) {
            _drawHeartBand(dc, g, s);
        } else if (page.kind == Pages.DUO) {
            for (var i = 0; i < 2; i += 1) {
                _drawDuoCell(dc, g, g.duoCenterX(i), page.top[i], _topTitles[p][i], _topUnits[p][i], s);
            }
        } else {
            _drawHero(dc, g, _topTitles[p][0], Fields.value(page.top[0], s, _statute, _is24));
        }

        var foot = _footLabels[p];
        var cells = page.footer.size();
        for (var i = 0; i < cells; i += 1) {
            var id = page.footer[i];
            var x = cells == 3 ? g.cellCenterX(i) : g.duoCenterX(i);
            var text = Fields.value(id, s, _statute, _is24);
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerValueY, _fit(dc, text, _slotFonts, g.slotMaxWidth), text, CENTER);
            _drawFootLabel(dc, g, x, foot[i], Fields.accentColor(id), page.kind == Pages.HEART);
        }

        _drawRules(dc, g, page);
        _drawPageDots(dc, g);

        if (_model.lapBannerVisible(System.getTimer())) {
            dc.setColor(Theme.GOOD, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, g.heroTop, g.width, LayoutGeometry.BANNER_H);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(g.centerX, g.heroTop + LayoutGeometry.BANNER_H / 2, Fonts.MENU,
                Format.lapBanner(_lap, _auto, _unit, s.lapNumber, _model.armedLoopM(), _statute), CENTER);
        }
    }

    // SKATE: the italic value with speed lines either side, the unit line
    // under it (restyle spec §3.3).
    private function _drawHero(dc as Graphics.Dc, g as LayoutGeometry.Hero, line as String,
            text as String) as Void {
        var font = _fit(dc, text, _heroFonts, g.heroMaxWidth);
        _drawSpeedLines(dc, g, g.speedLineLength(dc.getTextWidthInPixels(text, font)));
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.centerX, g.heroNumY, font, text, CENTER);
        dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.centerX, g.heroUnitY, Fonts.LABEL, line, CENTER);
    }

    // Three bars per side, `len` px from the inset inward; each is four solid
    // steps, tallest and brightest at the inner end.
    private function _drawSpeedLines(dc as Graphics.Dc, g as LayoutGeometry.Hero, len as Number) as Void {
        if (len == 0) { return; }
        for (var row = -1; row <= 1; row += 1) {
            var thick = row == 0 ? LayoutGeometry.SPEED_THICK : LayoutGeometry.SPEED_THICK - 1;
            var barLen = row == 0 ? len : len * 2 / 3;
            var cy = g.heroNumY + row * LayoutGeometry.SPEED_ROW;
            var inner = g.insetX + len;
            for (var k = 0; k < 4; k += 1) {
                var from = inner - barLen * (k + 1) / 4;
                var to = inner - barLen * k / 4;
                var h = thick - k;
                dc.setColor(Theme.blend(Theme.SPEED_LINE, Theme.SPEED_EDGE, k / 3.0),
                    Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(from, cy - h / 2, to - from, h);
                dc.fillRectangle(g.width - to, cy - h / 2, to - from, h);
            }
        }
    }

    // STATS top cell: value, title, unit; without a unit, value and title
    // centred (restyle spec §3.4).
    private function _drawDuoCell(dc as Graphics.Dc, g as LayoutGeometry.Hero, x as Number, id as Number,
            title as String, unit as String?, s as Snapshot) as Void {
        var text = Fields.value(id, s, _statute, _is24);
        var valueY = unit == null ? g.duoPairValueY : g.duoValueY;
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, valueY, _fit(dc, text, _duoFonts, g.duoMaxWidth), text, CENTER);
        dc.setColor(Fields.accentColor(id), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, unit == null ? g.duoPairTitleY : g.duoTitleY, Fonts.LABEL, title, CENTER);
        if (unit != null) {
            dc.setColor(Theme.LABEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.duoUnitY, Fonts.LABEL, unit, CENTER);
        }
    }

    // A footer label in its field's colour; on HEART, after a small heart,
    // the pair centred in the cell.
    private function _drawFootLabel(dc as Graphics.Dc, g as LayoutGeometry.Hero, x as Number,
            label as String, color as Number, heart as Boolean) as Void {
        if (!heart) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, g.footerLabelY, Fonts.LABEL, label, CENTER);
            return;
        }
        var icon = LayoutGeometry.FOOT_ICON + LayoutGeometry.FOOT_ICON_GAP;
        var left = x - (icon + dc.getTextWidthInPixels(label, Fonts.LABEL)) / 2;
        Icons.draw(dc, Icons.HEART, left, g.footerLabelY - LayoutGeometry.FOOT_ICON / 2,
            LayoutGeometry.FOOT_ICON, color);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + icon, g.footerLabelY, Fonts.LABEL, label, LEFT);
    }

    // The top region filled with the current zone's colour, the zone over the
    // heart rate in a colour that reads on it, and the zone strip under it.
    private function _drawHeartBand(dc as Graphics.Dc, g as LayoutGeometry.Hero, s as Snapshot) as Void {
        var zone = s.hrZone;
        dc.setColor(Status.zoneColor(zone), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, g.heroTop, g.width, g.heroBottom - g.heroTop);
        dc.setColor(Status.zoneTextColor(zone), Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.centerX, g.heroLabelY, Fonts.LABEL, _zone + " " + Format.integer(zone), CENTER);
        var hr = Format.integer(s.heartRate);
        dc.drawText(g.centerX, g.heroValueY, _fit(dc, hr, _heroFonts, g.heroMaxWidth), hr, CENTER);

        var h = LayoutGeometry.ZONE_STRIP_H;
        for (var z = 1; z <= 5; z += 1) {
            dc.setColor(Status.zoneColor(z), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(g.zoneSegLeft(z - 1), g.heroBottom, g.zoneSegWidth, h);
        }
        if (zone != null && zone >= 1 && zone <= 5) {
            dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
            dc.drawRectangle(g.zoneSegLeft(zone - 1), g.heroBottom, g.zoneSegWidth, h);
        }
    }

    // Largest font that fits; FitTest guarantees one always does, so the
    // smallest is only a defensive fallback.
    private function _fit(dc as Graphics.Dc, text as String,
            fonts as Array<Graphics.FontType>, maxWidth as Number) as Graphics.FontType {
        var font = Fonts.pick(dc, text, fonts, maxWidth);
        return font == null ? fonts[fonts.size() - 1] : font;
    }

    private function _drawHeader(dc as Graphics.Dc, g as LayoutGeometry.Hero, s as Snapshot,
            kind as Number) as Void {
        var size = LayoutGeometry.ICON_SIZE;
        Icons.draw(dc, kind, g.insetX, g.headerCenterY - size / 2, size, _pageColor(kind));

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

        var time = Format.duration(s.elapsedMs);
        dc.setColor(Status.gpsColor(s.gpsQuality), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(g.headerDotX(dc.getTextWidthInPixels(time, Fonts.HEADER)), g.headerCenterY,
            LayoutGeometry.GPS_DOT_R);
        dc.setColor(Theme.VALUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.headerTimeX, g.headerCenterY, Fonts.HEADER, time, RIGHT);
    }

    // Icon kinds follow page kinds: SKATE, BARS, HEART.
    private function _pageColor(kind as Number) as Number {
        if (kind == Pages.DUO) { return Theme.BLUE; }
        if (kind == Pages.HEART) { return Theme.GREEN; }
        return Theme.CYAN;
    }

    // Gradient rules under the header and under the top region (HEART has
    // its zone strip there instead), then the dividers (restyle spec §3.2).
    private function _drawRules(dc as Graphics.Dc, g as LayoutGeometry.Hero, page as PageSpec) as Void {
        var stats = [Theme.CYAN, Theme.BLUE, Theme.ORANGE, Theme.YELLOW] as Array<Number>;
        var divider = Theme.YELLOW;
        if (page.kind == Pages.HEART) {
            _drawGradient(dc, g, LayoutGeometry.HEADER_H, [Theme.GREEN, Theme.CYAN] as Array<Number>);
            divider = Theme.RULE;
        } else if (page.kind == Pages.DUO) {
            _drawGradient(dc, g, LayoutGeometry.HEADER_H, stats);
            _drawGradient(dc, g, g.heroBottom, stats);
        } else {
            _drawGradient(dc, g, LayoutGeometry.HEADER_H, [Theme.CYAN, Theme.EMERALD] as Array<Number>);
            _drawGradient(dc, g, g.heroBottom, [Theme.CYAN, Theme.YELLOW] as Array<Number>);
        }

        var top = g.dividerTop(page.kind == Pages.HEART);
        var footerH = g.dividerBottom - top;
        var halfX = g.insetX + g.duoCellWidth - 1;
        if (page.kind == Pages.DUO) {
            dc.setColor(Theme.ORANGE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(halfX, g.heroTop, LayoutGeometry.RULE_W, g.heroBottom - g.heroTop);
        }
        dc.setColor(divider, Graphics.COLOR_TRANSPARENT);
        if (page.footer.size() == 3) {
            dc.fillRectangle(g.cellLeft(1) - 1, top, LayoutGeometry.RULE_W, footerH);
            dc.fillRectangle(g.cellLeft(2) - 1, top, LayoutGeometry.RULE_W, footerH);
        } else {
            dc.fillRectangle(halfX, top, LayoutGeometry.RULE_W, footerH);
        }
    }

    private function _drawGradient(dc as Graphics.Dc, g as LayoutGeometry.Hero, y as Number,
            stops as Array<Number>) as Void {
        for (var i = 0; i < RULE_SEGMENTS; i += 1) {
            var x = g.width * i / RULE_SEGMENTS;
            dc.setColor(Theme.gradient(stops, i, RULE_SEGMENTS), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, y, g.width * (i + 1) / RULE_SEGMENTS - x, LayoutGeometry.RULE_W);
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
