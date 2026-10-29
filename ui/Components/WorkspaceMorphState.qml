import QtQuick
import qs.Common
import qs.Services
import "../Common/WorkspaceMorph.js" as Morph

// A row of workspaces on one clock (Common/WorkspaceMorph.js), for the workspaces widgets: give it the targets in
// order along the bar, draw `live`. Each change runs from the geometry on screen to the new one on the spatial curve;
// one that lands nothing visible (a label, an app, a window count) only moves the data over. Delegates keyed on
// `entries.length` keep their items across a switch (a model given a fresh array rebuilt every pill, so nothing
// ever animated).
QtObject {
    id: root

    // [{ key, len, aux?, cell }]
    property var targets: []
    property real gap: 0
    // false: a change lands at once (reduced motion, a hidden widget, the widget's own setting)
    property bool animate: true

    property var entries: []
    property real progress: 1
    readonly property var live: Morph.flow(entries, Motion.along(Motion.spatialCurve, progress), gap)
    readonly property bool running: clock.running

    // before the entries move to new targets (the live geometry is still the old morph's), and once one has landed
    signal retargeting
    signal landed

    readonly property NumberAnimation clock: NumberAnimation {
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: Motion.spatial
        onFinished: root.land()
    }
    // frame pacing while it runs (Diagnostics; costs nothing at rest)
    property string pacingName: "workspaces-morph"
    property var frameDeltas: []
    readonly property FrameAnimation pacing: FrameAnimation {
        running: root.clock.running
        onTriggered: root.frameDeltas.push(frameTime * 1000)
        onRunningChanged: if (!running && root.frameDeltas.length > 1) {
            Diagnostics.record(root.pacingName, root.frameDeltas.slice(1));
            root.frameDeltas = [];
        }
    }
    function land(): void {
        entries = Morph.settle(entries);
        progress = 1;
        landed();
    }
    onTargetsChanged: {
        if (Morph.same(entries, targets)) {
            entries = entries.map((en, i) => Object.assign({}, en, { cell: targets[i].cell }));
            return;
        }
        const first = entries.length === 0;
        retargeting();
        clock.stop();
        entries = Morph.retarget(entries, live.cells, targets);
        if (first || Motion.reduced || !animate) {
            land();
            return;
        }
        progress = 0;
        clock.start();
    }
}
