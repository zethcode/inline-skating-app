import Toybox.Lang;
import Toybox.Test;

// Helpers for tests. The module is (:test)-annotated so none of it reaches
// a release build, even though `tests` is on the source path.
(:test)
module TestSupport {

    // Test.assertEqual rejects nullable arguments under -l 3; this accepts them.
    function assertEq(actual as Object?, expected as Object?) as Void {
        if (actual == null || expected == null) {
            Test.assertMessage(actual == expected,
                "expected " + expected + " but got " + actual);
            return;
        }
        Test.assertEqualMessage(actual as Object, expected as Object,
            "expected " + expected + " but got " + actual);
    }
}
