import Toybox.Lang;
import Toybox.Test;

// When GPS picks up a new satellites choice (satellites spec §2, §3.2).

(:test)
module SatellitesFixtures {
    // Counts applySettings() calls; otherwise an empty source.
    class CountingSource extends Source {
        var applied as Number = 0;

        function initialize() {
            Source.initialize();
        }

        function applySettings() as Void {
            applied += 1;
        }
    }
}

(:test)
function testSettingsChangeAppliesSatellitesOnlyBeforeASession(logger as Test.Logger) as Boolean {
    var src = new SatellitesFixtures.CountingSource();
    var m = new AppModel(new FakeController(), src);
    m.settingsChanged();
    TestSupport.assertEq(src.applied, 1);              // idle: GPS restarts if needed
    m.send(SessionState.EV_START);
    m.settingsChanged();
    TestSupport.assertEq(src.applied, 1);              // recording: no restart mid-skate
    return true;
}

(:test)
function testStartScreenAppliesSatellites(logger as Test.Logger) as Boolean {
    // Back from the ⚙ menu, the Start screen is shown again.
    var src = new SatellitesFixtures.CountingSource();
    var m = new AppModel(new FakeController(), src);
    var view = new StartView(m);
    view.onShow();
    TestSupport.assertEq(src.applied, 1);
    return true;
}

(:test)
function testBaseSourceApplySettingsIsANoOp(logger as Test.Logger) as Boolean {
    // The fake source has no GPS to restart; calling it changes nothing.
    var src = new FakeSource(Scenario.NORMAL, 1);
    src.applySettings();
    return true;
}
