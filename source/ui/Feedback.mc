import Toybox.Attention;
import Toybox.Lang;

// What the wrist feels. One place, so a press and an auto lap feel the same
// (auto-lap spec §3.3).
module Feedback {

    function lap() as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(75, 250)]);
        }
    }
}
