import Toybox.Lang;

// The only place that knows pixel positions. Everything is derived from the
// screen size so a new device is a jungle entry, not a view rewrite.
module LayoutGeometry {

    const HEADER_H       = 38;   // header strip height
    const RULE_W         = 2;    // divider thickness
    const CORNER_INSET   = 8;    // clears the Venu Sq's rounded corners
    const HERO_SHARE_PCT = 57;   // hero's share of the space below the header
    const TEXT_PAD       = 4;    // breathing room inside a value's region
    const BANNER_H       = 32;   // the LAP banner across the top region

    // Restyle (restyle spec §3). Sizes in px.
    const ICON_SIZE    = 14;   // header page icon, a square at the left inset
    const GPS_DOT_R    = 3;
    const DOT_GAP      = 3;    // between the GPS dot and the time
    const ZONE_STRIP_H = 6;    // HEART: zone strip under the band
    const ZONE_GAP     = 2;    // between zone segments
    const SPEED_GAP    = 6;    // speed lines stop this far from the value
    const SPEED_MIN    = 8;    // a shorter speed line is not drawn
    const SPEED_ROW    = 16;   // rows above and below the middle speed line
    const SPEED_THICK  = 5;    // the middle line's inner end; others 4
    const FOOT_ICON    = 10;   // HEART footer heart
    const FOOT_ICON_GAP = 3;

    // Data pages: header, top region, three-cell footer, page dots.
    class Hero {
        var width         as Number;
        var height        as Number;
        var centerX       as Number;
        var insetX        as Number;
        var headerCenterY as Number;
        var headerTitleX  as Number;
        var headerTimeX   as Number;   // right edge of the elapsed time
        var heroTop       as Number;
        var heroBottom    as Number;
        var heroLabelY    as Number;   // HEART: "ZONE n"
        var heroValueY    as Number;   // HEART: the heart rate
        var heroNumY      as Number;   // SKATE: the italic value
        var heroUnitY     as Number;   // SKATE: the unit line under it
        var footerTop     as Number;
        var footerValueY  as Number;
        var footerLabelY  as Number;   // under the value
        var cellWidth     as Number;
        var dotsY         as Number;
        var heroMaxWidth  as Number;   // widest a big-slot value may draw
        var slotMaxWidth  as Number;   // widest a small-slot value may draw
        var duoCellWidth  as Number;   // STATS: each of the two top cells
        var duoMaxWidth   as Number;
        var duoValueY     as Number;   // STATS cell with a unit: value,
        var duoTitleY     as Number;   //   title,
        var duoUnitY      as Number;   //   unit
        var duoPairValueY as Number;   // STATS cell without a unit: value,
        var duoPairTitleY as Number;   //   title
        var zoneSegWidth  as Number;
        var dividerBottom as Number;   // footer dividers end here

        function initialize(w as Number, h as Number) {
            width  = w;
            height = h;
            centerX = w / 2;
            insetX  = CORNER_INSET;
            headerCenterY = HEADER_H / 2;
            headerTitleX  = insetX + ICON_SIZE + 4;
            headerTimeX   = w - insetX - 4;

            heroTop    = HEADER_H + RULE_W;
            var heroH  = (h - heroTop) * HERO_SHARE_PCT / 100;
            heroBottom = heroTop + heroH;
            heroLabelY = heroTop + heroH / 8;
            heroValueY = heroTop + heroH * 2 / 3;
            // Offsets from measured venusq font heights (italic 73, XTINY 26,
            // NUMBER_HOT 57); FitTest proves the boxes never overlap.
            heroNumY   = heroTop + 41;
            heroUnitY  = heroBottom - 21;
            duoValueY     = heroTop + 30;
            duoTitleY     = heroBottom - 42;
            duoUnitY      = heroBottom - 16;
            duoPairValueY = heroTop + 43;
            duoPairTitleY = heroBottom - 29;

            footerTop    = heroBottom + RULE_W;
            footerValueY = footerTop + 23;
            footerLabelY = footerValueY + 31;
            cellWidth    = (w - 2 * insetX) / 3;
            dotsY        = h - 7;
            heroMaxWidth = w - 2 * insetX - TEXT_PAD;
            slotMaxWidth = cellWidth - TEXT_PAD;
            duoCellWidth = (w - 2 * insetX) / 2;
            duoMaxWidth  = duoCellWidth - TEXT_PAD;
            zoneSegWidth = (w - 2 * insetX + ZONE_GAP) / 5 - ZONE_GAP;
            dividerBottom = dotsY - 8;
        }

        // Left edge of footer cell `i` (0..2); cells 1 and 2 have a divider here.
        function cellLeft(i as Number) as Number {
            return insetX + cellWidth * i;
        }

        function cellCenterX(i as Number) as Number {
            return cellLeft(i) + cellWidth / 2;
        }

        // STATS top cells and the HEART footer: two halves (i = 0, 1).
        function duoCenterX(i as Number) as Number {
            return insetX + duoCellWidth * i + duoCellWidth / 2;
        }

        // Centre of the GPS dot, left of a time `timeWidth` px wide.
        function headerDotX(timeWidth as Number) as Number {
            return headerTimeX - timeWidth - DOT_GAP - GPS_DOT_R;
        }

        // Length of each side's speed lines, from the inset inward, for a
        // centred value `valueWidth` px wide; 0 when there is no room.
        function speedLineLength(valueWidth as Number) as Number {
            var len = centerX - valueWidth / 2 - SPEED_GAP - insetX;
            return len < SPEED_MIN ? 0 : len;
        }

        // Where the footer dividers start: right after the rule, or below the
        // zone strip on HEART.
        function dividerTop(heart as Boolean) as Number {
            return heart ? heroBottom + ZONE_STRIP_H : footerTop;
        }

        // Left edge of HEART zone segment `i` (0..4, zone i + 1).
        function zoneSegLeft(i as Number) as Number {
            return insetX + (zoneSegWidth + ZONE_GAP) * i;
        }
    }

    // Start screen: the settings gear, top-left, level with the START hint.
    class Start {
        var gearX      as Number;
        var gearY      as Number;
        var gearRadius as Number = 11;
        private var _hitRight  as Number;
        private var _hitBottom as Number;

        function initialize(w as Number, h as Number) {
            gearX = CORNER_INSET + 22;
            gearY = h * 23 / 100;
            // A generous corner target: a sweaty finger needs room.
            _hitRight = w * 35 / 100;
            _hitBottom = h * 42 / 100;
        }

        function gearHit(x as Number, y as Number) as Boolean {
            return x < _hitRight && y < _hitBottom;
        }
    }

    const ROW_RESUME  = 0;
    const ROW_SAVE    = 1;
    const ROW_DISCARD = 2;

    // Paused screen: amber band, three tappable rows, one footer line.
    class Paused {
        var width      as Number;
        var insetX     as Number;
        var bandBottom as Number;
        var bandLabelY as Number;
        var bandTimeY  as Number;
        var rowHeight  as Number;
        var footerTop  as Number;
        var footerY    as Number;

        function initialize(w as Number, h as Number) {
            width      = w;
            insetX     = CORNER_INSET;
            bandBottom = h * 78 / 240;
            bandLabelY = bandBottom * 19 / 100;
            bandTimeY  = bandBottom * 67 / 100;
            rowHeight  = h * 44 / 240;
            footerTop  = bandBottom + 3 * rowHeight;
            footerY    = footerTop + (h - footerTop) / 2;
        }

        function rowTop(row as Number) as Number {
            return bandBottom + rowHeight * row;
        }

        function rowCenterY(row as Number) as Number {
            return rowTop(row) + rowHeight / 2;
        }

        // Which row a tap at `y` hit, or null for the band and footer.
        function rowAt(y as Number) as Number? {
            if (y < bandBottom || y >= footerTop) { return null; }
            return (y - bandBottom) / rowHeight;
        }
    }
}
