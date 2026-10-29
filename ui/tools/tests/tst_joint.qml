import QtQuick
import QtTest
import "../../Common/Joint.js" as Joint

// Common/Joint.js: an attached panel's joint with its bar is whole in every frame — a fillet wherever the outlines
// meet, its radius continuous as the panel grows past the bar's ends, fitting the room it has.
//   QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qmltestrunner -input tools/tests/tst_joint.qml
TestCase {
    name: "Joint"

    readonly property real join: 18
    readonly property real card: 18
    readonly property real bar: 34

    function near(a, b, what) {
        verify(Math.abs(a - b) < 1e-6, `${what}: ${a} ≠ ${b}`);
    }

    function test_capsule_under_a_wider_bar_is_a_drawer_from_the_first_frame() {
        // the seed: a 32 px capsule, 26 deep, in the middle of a 173 px bar
        const j = Joint.joint(940, 972, 26, 873, 1046, join, card, bar);
        compare(j.start.kind, "drawer");
        compare(j.end.kind, "drawer");
        near(j.start.r, 18, "start fillet");
        near(j.end.r, 18, "end fillet");
        near(j.start.corner, 0, "square where it hangs from the bar");
    }

    function test_a_shallow_shape_takes_fillets_no_deeper_than_itself() {
        const j = Joint.joint(940, 972, 6, 873, 1046, join, card, bar);
        near(j.start.r, 6, "fillet as deep as the shape");
    }

    function test_the_card_running_past_the_bar_is_a_t() {
        // at rest: the 460 px media card under the 173 px bar
        const j = Joint.joint(730, 1190, 238, 873, 1046, join, card, bar);
        compare(j.start.kind, "t");
        compare(j.end.kind, "t");
        near(j.start.r, 18, "fillet beside the bar");
        near(j.start.corner, 18, "the card's own corner");
    }

    function test_radii_are_continuous_through_the_bar_ends() {
        // the panel's start edge sweeps from inside the bar's span to well past it: no radius jumps anywhere
        let last = null;
        for (let s0 = 900; s0 >= 800; s0 -= 0.25) {
            const j = Joint.joint(s0, 1000, 120, 873, 1046, join, card, bar);
            if (last) {
                verify(Math.abs(j.start.r - last.r) <= 0.51, `fillet jumps at ${s0}: ${last.r} → ${j.start.r}`);
                verify(Math.abs(j.start.corner - last.corner) <= 0.51, `corner jumps at ${s0}: ${last.corner} → ${j.start.corner}`);
                verify(Math.abs(Math.min(17, j.start.barRoom) - Math.min(17, last.barRoom)) <= 0.51, `the bar's corner jumps at ${s0}: ${last.barRoom} → ${j.start.barRoom}`);
            }
            last = j.start;
        }
    }

    function test_fillet_and_corner_share_the_overhang() {
        // 10 px past the bar's end: the fillet and the card's corner together never need more than that
        const j = Joint.joint(863, 1000, 120, 873, 1046, join, card, bar);
        compare(j.start.kind, "t");
        verify(j.start.r + j.start.corner <= 10 + 1e-6, "fits the overhang");
        verify(j.start.r > 0, "a fillet");
    }

    function test_beside_a_drawer_the_bar_corner_keeps_what_the_fillet_leaves() {
        // the panel's side 10 px in from the bar's end: fillet and the bar's own rounding share those 10 px
        const j = Joint.joint(883, 1000, 120, 873, 1046, join, card, bar);
        compare(j.start.kind, "drawer");
        verify(j.start.r + j.start.barRoom <= 10 + 1e-6, "fits beside the panel");
        verify(j.start.r > 0 && j.start.barRoom > 0, "both");
    }
    function test_under_a_t_the_bar_corner_is_square() {
        near(Joint.joint(863, 1000, 120, 873, 1046, join, card, bar).start.barRoom, 0, "square");
    }

    function test_flush_has_neither() {
        const j = Joint.joint(873, 1046, 120, 873, 1046, join, card, bar);
        compare(j.start.kind, "flush");
        near(j.start.r, 0, "no fillet");
        near(j.end.corner, 0, "square");
    }

    function test_a_thin_bar_limits_a_t_fillet() {
        const j = Joint.joint(700, 1200, 200, 873, 1046, join, card, 12);
        near(j.start.r, 12, "no taller than the bar");
    }
}
