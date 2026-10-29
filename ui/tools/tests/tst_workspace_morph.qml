import QtQuick
import QtTest
import "../../Common/WorkspaceMorph.js" as Morph

// Common/WorkspaceMorph.js: the workspaces move on one progress, from wherever they are, and land exactly where a
// fresh layout puts them.
//   QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qmltestrunner -input tools/tests/tst_workspace_morph.qml
TestCase {
    name: "WorkspaceMorph"

    readonly property real gap: 4
    // pills: the active one 3.25 marks long, the others 1.05 (the owner's LeftBar)
    function targets(keys, active) {
        return keys.map(k => ({ key: k, len: k === active ? 32.5 : 10.5, cell: { k: k } }));
    }
    function settled(keys, active) {
        return Morph.settle(Morph.retarget([], [], targets(keys, active)));
    }
    function near(a, b, what) {
        verify(Math.abs(a - b) < 1e-6, `${what}: ${a} ≠ ${b}`);
    }
    function sameGeometry(a, b) {
        compare(a.cells.length, b.cells.length);
        for (let i = 0; i < a.cells.length; i++) {
            near(a.cells[i].from, b.cells[i].from, `cell ${i} position`);
            near(a.cells[i].len, b.cells[i].len, `cell ${i} length`);
            near(a.cells[i].op, b.cells[i].op, `cell ${i} presence`);
        }
        near(a.total, b.total, "total");
    }

    function test_settled_layout() {
        const g = Morph.flow(settled([1, 2, 3], 2), 1, gap);
        near(g.cells[0].from, 0, "first");
        near(g.cells[1].from, 10.5 + gap, "second");
        near(g.cells[2].from, 10.5 + gap + 32.5 + gap, "third");
        near(g.total, 10.5 * 2 + 32.5 + 2 * gap, "total");
    }

    function test_one_clock_constant_gaps() {
        // 1 → 3: the old pill shrinks as the new one grows; at every step the gaps stay exact
        let en = settled([1, 2, 3], 1);
        en = Morph.retarget(en, Morph.flow(en, 1, gap).cells, targets([1, 2, 3], 3));
        for (let e = 0; e <= 1.0001; e += 0.1) {
            const g = Morph.flow(en, e, gap);
            for (let i = 1; i < g.cells.length; i++)
                near(g.cells[i].from - (g.cells[i - 1].from + g.cells[i - 1].len), gap, `gap ${i} at ${e.toFixed(1)}`);
            // the lengths move together: the sum of the two that change is constant (no snap of either)
            near(g.cells[0].len + g.cells[2].len, 43, `lengths at ${e.toFixed(1)}`);
        }
        sameGeometry(Morph.flow(en, 1, gap), Morph.flow(settled([1, 2, 3], 3), 1, gap));
    }

    function test_interrupted_starts_where_it_is() {
        let en = settled([1, 2, 3, 4], 1);
        en = Morph.retarget(en, Morph.flow(en, 1, gap).cells, targets([1, 2, 3, 4], 4));
        const mid = Morph.flow(en, 0.4, gap);
        // a new change at 40%: nothing jumps (progress 0 of the new morph is the geometry on screen)
        const next = Morph.retarget(en, mid.cells, targets([1, 2, 3, 4], 2));
        sameGeometry(Morph.flow(next, 0, gap), mid);
        // and it lands where a fresh layout is
        sameGeometry(Morph.flow(next, 1, gap), Morph.flow(settled([1, 2, 3, 4], 2), 1, gap));
    }

    function test_leaving_and_coming() {
        // workspace 2 goes away (it emptied), 5 comes: 2 shrinks out in place, 5 grows in at the end
        let en = settled([1, 2, 3], 3);
        en = Morph.retarget(en, Morph.flow(en, 1, gap).cells, targets([1, 3, 5], 3));
        compare(en.map(x => x.key), [1, 2, 3, 5]);
        // at the start it is the old layout, with the newcomer not there yet (no length, no presence, no gap)
        const start = Morph.flow(en, 0, gap), old = Morph.flow(settled([1, 2, 3], 3), 1, gap);
        sameGeometry({ cells: start.cells.slice(0, 3), total: start.total }, old);
        near(start.cells[3].len, 0, "newcomer length");
        near(start.cells[3].op, 0, "newcomer presence");
        const half = Morph.flow(en, 0.5, gap);
        verify(half.cells[1].len > 0 && half.cells[1].len < 10.5, "the leaving one is shrinking");
        verify(half.cells[3].op > 0 && half.cells[3].op < 1, "the new one is fading in");
        // landed, the one that left has no length, presence or gap, and the rest are a fresh layout
        const end = Morph.flow(en, 1, gap), fresh = Morph.flow(Morph.settle(en), 1, gap);
        compare(Morph.settle(en).map(x => x.key), [1, 3, 5]);
        near(end.cells[1].len, 0, "gone");
        near(end.cells[1].op, 0, "gone");
        sameGeometry({ cells: [end.cells[0], end.cells[2], end.cells[3]], total: end.total }, fresh);
    }

    function test_first_one_leaving_leaves_no_gap() {
        let en = settled([1, 2], 2);
        en = Morph.retarget(en, Morph.flow(en, 1, gap).cells, targets([2], 2));
        const g = Morph.flow(en, 1, gap);
        near(g.cells[1].from, 0, "the one left starts at the bar's start");
        near(g.total, 32.5, "total");
    }

    function test_same_shape() {
        const en = settled([1, 2], 1);
        verify(Morph.same(en, targets([1, 2], 1)));
        verify(!Morph.same(en, targets([1, 2], 2)));
        verify(!Morph.same(en, targets([1, 2, 3], 1)));
    }

    function test_indicator_leads_and_trails() {
        const from = { start: 0, end: 32.5 }, to = { start: 60, end: 92.5 };
        // forward: the far edge leads, so it stretches, then lands exactly
        const mid = Morph.span(from, to, 0.8, 0.3);
        near(mid.end, 32.5 + (92.5 - 32.5) * 0.8, "leading edge");
        near(mid.start, 60 * 0.3, "trailing edge");
        const back = Morph.span(to, from, 0.8, 0.3);
        near(back.start, 60 - 60 * 0.8, "backward: the near edge leads");
        const end = Morph.span(from, to, 1, 1);
        near(end.start, 60, "lands");
        near(end.end, 92.5, "lands");
    }
}
