import Toybox.Lang;

// The only place that knows pixel positions. Everything is derived from the
// screen size so a new device is a jungle entry, not a view rewrite.
module LayoutGeometry {

    const HEADER_H       = 38;   // header strip height
    const RULE_W         = 2;    // divider thickness
    const CORNER_INSET   = 8;    // clears the Venu Sq's rounded corners
    const HERO_SHARE_PCT = 57;   // hero's share of the space below the header
    const TEXT_PAD       = 4;    // breathing room inside a value's region

    // Data pages: header, hero, three-cell footer, page dots.
    class Hero {
        var width         as Number;
        var height        as Number;
        var centerX       as Number;
        var insetX        as Number;
        var headerCenterY as Number;
        var headerDotX    as Number;
        var headerTitleX  as Number;
        var headerTimeX   as Number;
        var heroTop       as Number;
        var heroBottom    as Number;
        var heroLabelY    as Number;
        var heroValueY    as Number;
        var footerTop     as Number;
        var footerLabelY  as Number;
        var footerValueY  as Number;
        var cellWidth     as Number;
        var dotsY         as Number;
        var heroMaxWidth  as Number;   // widest a big-slot value may draw
        var slotMaxWidth  as Number;   // widest a small-slot value may draw
        var duoCellWidth  as Number;   // STATS: each of the two top cells
        var duoMaxWidth   as Number;
        var duoValueY     as Number;

        function initialize(w as Number, h as Number) {
            width  = w;
            height = h;
            centerX = w / 2;
            insetX  = CORNER_INSET;
            headerCenterY = HEADER_H / 2;
            headerDotX    = insetX + 8;
            headerTitleX  = insetX + 20;
            headerTimeX   = w - insetX - 6;   // right-justified

            heroTop    = HEADER_H + RULE_W;
            var heroH  = (h - heroTop) * HERO_SHARE_PCT / 100;
            heroBottom = heroTop + heroH;
            heroLabelY = heroTop + heroH / 8;
            heroValueY = heroTop + heroH * 2 / 3;

            footerTop = heroBottom + RULE_W;
            var footerH  = h - footerTop;
            footerLabelY = footerTop + footerH * 18 / 100;
            footerValueY = footerTop + footerH * 60 / 100;
            cellWidth    = (w - 2 * insetX) / 3;
            dotsY        = h - 7;
            heroMaxWidth = w - 2 * insetX - TEXT_PAD;
            slotMaxWidth = cellWidth - TEXT_PAD;
            duoCellWidth = (w - 2 * insetX) / 2;
            duoMaxWidth  = duoCellWidth - TEXT_PAD;
            duoValueY    = heroTop + heroH * 3 / 5;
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
