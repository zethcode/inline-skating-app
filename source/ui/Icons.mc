import Toybox.Graphics;
import Toybox.Lang;

// Header and footer icons, drawn rather than loaded so they cost no resource
// memory (restyle spec §3.1). Each fills a `size` × `size` box whose top-left
// corner is (x, y); coordinates are laid out on a 14 px grid and scaled.
module Icons {

    const SKATE = 0;   // an inline skate
    const BARS  = 1;   // three rising bars
    const HEART = 2;

    function draw(dc as Graphics.Dc, kind as Number, x as Number, y as Number,
            size as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (kind == SKATE) {
            dc.fillPolygon([
                _p(x, y, size, 2, 0), _p(x, y, size, 7, 0), _p(x, y, size, 8, 5),
                _p(x, y, size, 13, 7), _p(x, y, size, 13, 8), _p(x, y, size, 2, 8)
            ] as Array<[Numeric, Numeric]>);
            var r = size / 7;
            for (var i = 0; i < 3; i += 1) {
                var c = _p(x, y, size, 3 + 4 * i, 11);
                dc.fillCircle(c[0], c[1], r);
            }
        } else if (kind == BARS) {
            for (var i = 0; i < 3; i += 1) {
                var top = _p(x, y, size, 1 + 5 * i, 8 - 4 * i);
                dc.fillRectangle(top[0], top[1], size * 3 / 14, y + size - top[1]);
            }
        } else {
            var r = size / 4;
            var left = _p(x, y, size, 4, 4);
            var right = _p(x, y, size, 10, 4);
            dc.fillCircle(left[0], left[1], r);
            dc.fillCircle(right[0], right[1], r);
            dc.fillPolygon([
                _p(x, y, size, 1, 5), _p(x, y, size, 13, 5), _p(x, y, size, 7, 13)
            ] as Array<[Numeric, Numeric]>);
        }
    }

    // Point (gx, gy) of the 14 px grid, scaled into the box at (x, y).
    function _p(x as Number, y as Number, size as Number, gx as Number, gy as Number) as [Number, Number] {
        return [x + gx * size / 14, y + gy * size / 14];
    }
}
