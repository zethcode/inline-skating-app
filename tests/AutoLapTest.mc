import Toybox.Lang;
import Toybox.Test;

// Auto-lap by a learned loop, on its own (auto-lap spec §2, §4).

(:test)
function testAutoLapLearnsTheLoopFromTwoPresses(logger as Test.Logger) as Boolean {
    var a = new AutoLap();
    TestSupport.assertEq(a.state(), AutoLap.OFF);
    TestSupport.assertEq(a.loopM(), null);
    Test.assert(!a.onManualLap(1000.0));
    TestSupport.assertEq(a.state(), AutoLap.LEARNING);
    Test.assert(a.onManualLap(1412.0));                 // this press turns it on
    TestSupport.assertEq(a.state(), AutoLap.ON);
    TestSupport.assertEq(a.loopM(), 412.0);
    return true;
}

(:test)
function testShortLoopRestartsLearning(logger as Test.Logger) as Boolean {
    // A double press must not lap every few metres: under 100 m, the second
    // press just becomes the new learning start.
    var a = new AutoLap();
    a.onManualLap(1000.0);
    Test.assert(!a.onManualLap(1050.0));
    TestSupport.assertEq(a.state(), AutoLap.LEARNING);
    Test.assert(!a.onManualLap(1149.0));                // 99 m after 1050
    TestSupport.assertEq(a.state(), AutoLap.LEARNING);
    Test.assert(a.onManualLap(1249.0));                 // 100 m after 1149
    TestSupport.assertEq(a.loopM(), 100.0);
    return true;
}

(:test)
function testAutoLapIsDueOnlyWhenOnAndAtTheBoundary(logger as Test.Logger) as Boolean {
    var a = new AutoLap();
    Test.assert(!a.due(1000000.0));                     // off
    a.onManualLap(1000.0);
    Test.assert(!a.due(1000000.0));                     // learning
    a.onManualLap(1412.0);                              // next boundary 1824
    Test.assert(!a.due(1823.5));
    Test.assert(a.due(1824.0));
    Test.assert(a.due(2000.0));
    Test.assert(!a.due(null));                          // no distance reading
    return true;
}

(:test)
function testLateAutoLapDoesNotCompound(logger as Test.Logger) as Boolean {
    // The tick fires up to a second late; the next boundary is the previous
    // boundary plus one loop, not where the lap actually fired.
    var a = new AutoLap();
    a.onManualLap(1000.0);
    a.onManualLap(1412.0);                              // boundary 1824
    a.onAutoLap();                                      // fired at, say, 1831
    Test.assert(!a.due(2235.5));
    Test.assert(a.due(2236.0));
    return true;
}

(:test)
function testPressWhileOnResyncsTheCount(logger as Test.Logger) as Boolean {
    var a = new AutoLap();
    a.onManualLap(1000.0);
    a.onManualLap(1412.0);
    Test.assert(!a.onManualLap(2000.0));                // already on: not "turned on"
    TestSupport.assertEq(a.state(), AutoLap.ON);
    TestSupport.assertEq(a.loopM(), 412.0);             // loop unchanged
    Test.assert(!a.due(2411.5));
    Test.assert(a.due(2412.0));
    return true;
}

(:test)
function testPressWithoutDistanceChangesNothing(logger as Test.Logger) as Boolean {
    var a = new AutoLap();
    Test.assert(!a.onManualLap(null));
    TestSupport.assertEq(a.state(), AutoLap.OFF);
    a.onManualLap(1000.0);
    Test.assert(!a.onManualLap(null));
    TestSupport.assertEq(a.state(), AutoLap.LEARNING);  // learning start kept
    Test.assert(a.onManualLap(1412.0));
    a.onManualLap(null);                                // on: boundary kept at 1824
    Test.assert(!a.due(1823.5));
    Test.assert(a.due(1824.0));
    return true;
}
