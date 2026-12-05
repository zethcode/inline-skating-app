import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Font roles. Sizes were chosen from measured venusq metrics and are
// guarded by tests/FitTest.mc: change a font here and FitTest says whether
// the widest real values still fit. Data-page values use heroList() and
// slotList() below, which step down to fit.
module Fonts {
    const BIG_TIME = Graphics.FONT_NUMBER_MEDIUM;    // 47 px tall
    const HEADER   = Graphics.FONT_MEDIUM;
    const MENU     = Graphics.FONT_MEDIUM;
    const LABEL    = Graphics.FONT_XTINY;

    // How far the italic hero digits' ink leans past their advances, as
    // printed by tools/make_bmfont.py. getTextWidthInPixels cannot see it.
    const HERO_INK_LEFT  = 1;
    const HERO_INK_RIGHT = 3;

    // A value steps down this list until it fits (configurable-fields §5.2):
    // the italic hero font first (restyle spec §2), then upright. Loads the
    // italic font, so call it once per layout, not per frame.
    function heroList() as Array<Graphics.FontType> {
        return [
            WatchUi.loadResource(Rez.Fonts.HeroItalic) as Graphics.FontResource,
            Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM
        ] as Array<Graphics.FontType>;
    }

    // STATS' two top cells (108 px each on a 240 px screen).
    function duoList() as Array<Graphics.FontType> {
        return [
            Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD
        ] as Array<Graphics.FontType>;
    }

    function slotList() as Array<Graphics.FontType> {
        return [Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM] as Array<Graphics.FontType>;
    }

    // The first font in `fonts` that draws `text` within `maxWidth`, or null
    // when none does. FitTest proves null never happens for a real value.
    function pick(dc as Graphics.Dc, text as String, fonts as Array<Graphics.FontType>,
            maxWidth as Number) as Graphics.FontType? {
        for (var i = 0; i < fonts.size(); i += 1) {
            if (dc.getTextWidthInPixels(text, fonts[i]) <= maxWidth) {
                return fonts[i];
            }
        }
        return null;
    }
}

// Colours. Maximum contrast on black; no thin or dim text for values.
module Theme {
    const VALUE     = Graphics.COLOR_WHITE;
    const LABEL     = 0xAAAAAA;
    const RULE      = 0x333333;
    const DIM       = 0x555555;
    const GOOD      = 0x2ECC40;
    const WARN      = 0xFFAA00;
    const BAD       = 0xFF3B30;
    const PAUSED_BG = 0x3A2A00;

    // HEART band, Garmin's zone colours (pages-v2 spec §2).
    const ZONE_NONE = 0x222222;   // no HR reading
    const ZONE_0    = 0x3A3A3A;   // below zone 1
    const ZONE_1    = 0x8E8E8E;
    const ZONE_2    = 0x1E88E5;
    const ZONE_3    = 0x43A047;
    const ZONE_4    = 0xFB8C00;
    const ZONE_5    = 0xE53935;

    // Restyle accents (restyle spec §3).
    const CYAN       = 0x2EC4D6;   // SKATE icon; speed and distance labels
    const BLUE       = 0x3B9BF5;   // STATS icon; lap labels
    const GREEN      = 0x4CD964;   // HEART icon
    const EMERALD    = 0x2ECC71;   // SKATE header rule
    const YELLOW     = 0xF1C40F;   // footer dividers; time labels
    const ORANGE     = 0xFF7A33;   // STATS top divider; energy labels
    const RED        = 0xFF4D5E;   // heart labels
    const PURPLE     = 0xB388FF;   // technique labels
    const SPEED_LINE = 0x0E5960;   // speed lines, inner end
    const SPEED_EDGE = 0x06282B;   // speed lines, at the screen edge

    // `a` to `b` by `t` (0.0..1.0), per RGB channel. The screen has no alpha,
    // so every gradient is solid segments of these colours.
    function blend(a as Number, b as Number, t as Float) as Number {
        var out = 0;
        for (var shift = 16; shift >= 0; shift -= 8) {
            var ca = (a >> shift) & 0xFF;
            var cb = (b >> shift) & 0xFF;
            out = (out << 8) | (ca + ((cb - ca) * t).toNumber());
        }
        return out;
    }

    // Colour of segment `i` of `n` (n >= 2) across evenly spaced `stops`; the
    // first and last segments are exactly the end stops.
    function gradient(stops as Array<Number>, i as Number, n as Number) as Number {
        var spans = stops.size() - 1;
        var pos = i.toFloat() * spans / (n - 1);
        var k = pos.toNumber();
        if (k >= spans) { return stops[spans]; }
        return blend(stops[k], stops[k + 1], pos - k);
    }
}
