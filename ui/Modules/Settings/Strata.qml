import QtQuick
import QtQuick.Shapes
import qs.Common

// The page header's decoration: ridgelines, like the contour of a far horizon, drawn from a seed (each category its
// own range) in the theme's own tones. Nothing in it is read; it only gives the header depth. Three layers sit at
// different depths: as the page scrolls (`scroll`, px) and as you go deeper or back (`travel`, -1..1) the near
// layer moves most and the far one least — the parallax. Under reduced motion it holds still.
Item {
    id: root

    property int seed: 1
    property real scroll: 0
    property real travel: 0
    readonly property real depth: Motion.reduced ? 0 : 1

    clip: true

    // a small deterministic generator: the same seed draws the same range every time
    function rng(n: int): var {
        let s = (n * 2654435761) >>> 0;
        return () => {
            s = (s ^ (s << 13)) >>> 0;
            s = (s ^ (s >>> 17)) >>> 0;
            s = (s ^ (s << 5)) >>> 0;
            return s / 4294967296;
        };
    }
    // one ridgeline: a few soft hills summed, sampled across the width
    function ridge(rand: var, w: real, base: real, amp: real): var {
        const waves = [0, 1, 2].map(i => ({ f: (1 + i * 1.7 + rand()) * Math.PI * 2 / w, p: rand() * 6.3, a: amp / (1 + i * 0.9) }));
        const pts = [];
        const steps = 56;
        for (let i = 0; i <= steps; i++) {
            const x = w * i / steps;
            let y = base;
            for (const v of waves)
                y -= v.a * (0.5 + 0.5 * Math.sin(x * v.f + v.p));
            pts.push(Qt.point(x, y));
        }
        return pts;
    }

    // far, middle, near: fewer and fainter lines far away
    Repeater {
        model: [
            { lines: 5, rate: 0.10, shift: 10, tone: Theme.inkFaint, alpha: 0.22, top: 0.30 },
            { lines: 4, rate: 0.22, shift: 22, tone: Theme.inkMuted, alpha: 0.26, top: 0.45 },
            { lines: 3, rate: 0.38, shift: 38, tone: Theme.accent, alpha: 0.42, top: 0.62 }
        ]
        delegate: Shape {
            id: layer
            required property var modelData
            required property int index
            width: root.width
            height: root.height
            // the parallax: scrolling lifts a layer by its rate; travelling slides it by its shift
            y: -root.scroll * modelData.rate * root.depth
            x: -root.travel * modelData.shift * root.depth
            opacity: modelData.alpha
            preferredRendererType: Shape.CurveRenderer
            asynchronous: true

            readonly property var lines: {
                const rand = root.rng(root.seed * 7 + index + 1);
                const out = [];
                for (let i = 0; i < modelData.lines; i++) {
                    const base = root.height * (modelData.top + i * (0.55 - modelData.top * 0.4) / modelData.lines);
                    out.push(root.ridge(rand, root.width + 80, base, root.height * (0.10 + 0.05 * index)));
                }
                return out;
            }
            // at most five lines a layer (the far one)
            ShapePath {
                strokeColor: layer.lines.length > 0 ? layer.modelData.tone : "transparent"
                strokeWidth: 1
                fillColor: "transparent"
                PathPolyline {
                    path: layer.lines[0] ?? []
                }
            }
            ShapePath {
                strokeColor: layer.lines.length > 1 ? layer.modelData.tone : "transparent"
                strokeWidth: 1
                fillColor: "transparent"
                PathPolyline {
                    path: layer.lines[1] ?? []
                }
            }
            ShapePath {
                strokeColor: layer.lines.length > 2 ? layer.modelData.tone : "transparent"
                strokeWidth: 1
                fillColor: "transparent"
                PathPolyline {
                    path: layer.lines[2] ?? []
                }
            }
            ShapePath {
                strokeColor: layer.lines.length > 3 ? layer.modelData.tone : "transparent"
                strokeWidth: 1
                fillColor: "transparent"
                PathPolyline {
                    path: layer.lines[3] ?? []
                }
            }
            ShapePath {
                strokeColor: layer.lines.length > 4 ? layer.modelData.tone : "transparent"
                strokeWidth: 1
                fillColor: "transparent"
                PathPolyline {
                    path: layer.lines[4] ?? []
                }
            }
        }
    }
}
