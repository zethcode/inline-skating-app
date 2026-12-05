import Toybox.Lang;
import Toybox.Test;

// Gradients are solid segments of blended colours (restyle spec §3.2).

(:test)
function testBlendEndsAndMiddle(logger as Test.Logger) as Boolean {
    TestSupport.assertEq(Theme.blend(Theme.CYAN, Theme.YELLOW, 0.0), Theme.CYAN);
    TestSupport.assertEq(Theme.blend(Theme.CYAN, Theme.YELLOW, 1.0), Theme.YELLOW);
    TestSupport.assertEq(Theme.blend(0x000000, 0xFFFFFF, 0.5), 0x7F7F7F);
    // Each channel moves on its own, truncating toward zero:
    // 0x2E→0xF1 gives 0x8F, 0xC4 stays, 0xD6→0x0F gives 0xD6 - 99 = 0x73.
    TestSupport.assertEq(Theme.blend(0x2EC4D6, 0xF1C40F, 0.5), 0x8FC473);
    return true;
}

(:test)
function testGradientHitsEveryStop(logger as Test.Logger) as Boolean {
    var two = [Theme.CYAN, Theme.EMERALD] as Array<Number>;
    TestSupport.assertEq(Theme.gradient(two, 0, 16), Theme.CYAN);
    TestSupport.assertEq(Theme.gradient(two, 15, 16), Theme.EMERALD);
    var four = [Theme.CYAN, Theme.BLUE, Theme.ORANGE, Theme.YELLOW] as Array<Number>;
    TestSupport.assertEq(Theme.gradient(four, 0, 16), Theme.CYAN);
    TestSupport.assertEq(Theme.gradient(four, 15, 16), Theme.YELLOW);
    // Seven segments over three spans: segments 2 and 4 land on the inner stops.
    TestSupport.assertEq(Theme.gradient(four, 2, 7), Theme.BLUE);
    TestSupport.assertEq(Theme.gradient(four, 4, 7), Theme.ORANGE);
    return true;
}
