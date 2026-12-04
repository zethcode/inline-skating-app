import Toybox.Graphics;

// Font roles. Sizes were chosen from measured venusq metrics and are
// guarded by tests/FitTest.mc: change a font here and FitTest says whether
// the widest real values still fit.
module Fonts {
    const HERO     = Graphics.FONT_NUMBER_THAI_HOT;  // 75 px tall on venusq
    const FOOTER   = Graphics.FONT_NUMBER_MILD;      // 35 px tall
    const BIG_TIME = Graphics.FONT_NUMBER_MEDIUM;    // 47 px tall
    const HEADER   = Graphics.FONT_MEDIUM;
    const MENU     = Graphics.FONT_MEDIUM;
    const LABEL    = Graphics.FONT_XTINY;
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
}
