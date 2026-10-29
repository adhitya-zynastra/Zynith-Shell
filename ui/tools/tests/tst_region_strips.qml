import QtQuick
import QtTest
import "../../Common/RegionStrips.js" as Strips

// Common/RegionStrips.js: a compositor region made of whole-pixel strips that never reaches past the drawn shape
// (so no backdrop shows beside a rounded corner) and leaves out no pixel the shape fully covers.
//   QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qmltestrunner -input tools/tests/tst_region_strips.qml
TestCase {
    name: "RegionStrips"

    // inside a rectangle with per-corner radii [tl tr br bl]
    function insideRounded(px, py, s) {
        const eps = 1e-6;
        if (px < s.x - eps || px > s.x + s.w + eps || py < s.y - eps || py > s.y + s.h + eps)
            return false;
        const max = Math.min(s.w, s.h) / 2;
        const r = s.c.map(v => Math.min(max, Math.max(0, v)));
        const centres = [[s.x + r[0], s.y + r[0], r[0]], [s.x + s.w - r[1], s.y + r[1], r[1]], [s.x + s.w - r[2], s.y + s.h - r[2], r[2]], [s.x + r[3], s.y + s.h - r[3], r[3]]];
        const inBox = [px < centres[0][0] && py < centres[0][1], px > centres[1][0] && py < centres[1][1], px > centres[2][0] && py > centres[2][1], px < centres[3][0] && py > centres[3][1]];
        for (let i = 0; i < 4; i++)
            if (inBox[i] && Math.hypot(px - centres[i][0], py - centres[i][1]) > centres[i][2] + eps)
                return false;
        return true;
    }
    function insideFillet(px, py, f) {
        const eps = 1e-6;
        if (px < f.x - eps || px > f.x + f.w + eps || py < f.y - eps || py > f.y + f.h + eps)
            return false;
        return Math.hypot(px - f.cx, py - f.cy) >= f.r - eps;
    }
    // every pixel of every strip lies inside: its four corners do (the shapes are convex enough per pixel)
    function checkInside(strips, inside) {
        for (const s of strips) {
            verify(Number.isInteger(s.x) && Number.isInteger(s.y) && Number.isInteger(s.w) && Number.isInteger(s.h), "whole pixels");
            for (let py = s.y; py < s.y + s.h; py++)
                for (let px = s.x; px < s.x + s.w; px++)
                    for (const [ox, oy] of [[0, 0], [1, 0], [0, 1], [1, 1]])
                        verify(inside(px + ox, py + oy), `pixel ${px},${py} reaches outside the shape`);
        }
    }
    // and none is missing: a pixel with all four corners inside the shape is in a strip
    function checkTight(strips, inside, x0, y0, x1, y1) {
        const covered = {};
        for (const s of strips)
            for (let py = s.y; py < s.y + s.h; py++)
                for (let px = s.x; px < s.x + s.w; px++)
                    covered[px + "," + py] = true;
        for (let py = Math.floor(y0); py < Math.ceil(y1); py++)
            for (let px = Math.floor(x0); px < Math.ceil(x1); px++) {
                const full = [[0, 0], [1, 0], [0, 1], [1, 1]].every(([ox, oy]) => inside(px + ox, py + oy));
                if (full)
                    verify(covered[px + "," + py] === true, `pixel ${px},${py} is fully inside but left out`);
            }
    }

    function test_rounded_shapes_data() {
        return [
            { tag: "panel, whole pixels", s: { x: 10, y: 35, w: 460, h: 238, c: [0, 0, 18, 18] } },
            { tag: "fractional position and radius", s: { x: 4.3, y: 0.6, w: 127.4, h: 35, c: [0, 0, 17.5, 17] } },
            { tag: "a capsule (radius half the height)", s: { x: 2.5, y: 3.25, w: 80, h: 30, c: [15, 15, 15, 15] } },
            { tag: "radii larger than the shape allows", s: { x: 0, y: 0, w: 20, h: 12, c: [40, 40, 40, 40] } },
            { tag: "square", s: { x: 1.5, y: 1.5, w: 10, h: 10, c: [0, 0, 0, 0] } }
        ];
    }
    function test_rounded_shapes(data) {
        const s = data.s;
        const strips = Strips.rounded(s.x, s.y, s.w, s.h, s.c);
        verify(strips.length > 0);
        checkInside(strips, (px, py) => insideRounded(px, py, s));
        checkTight(strips, (px, py) => insideRounded(px, py, s), s.x, s.y, s.x + s.w, s.y + s.h);
    }

    function test_fillets_data() {
        // a square with the disc centred on one of its corners (the four orientations), fractional too
        return [
            { tag: "disc at bottom right", f: { x: 0, y: 0, w: 18, h: 18, cx: 18, cy: 18, r: 18 } },
            { tag: "disc at bottom left", f: { x: 0, y: 0, w: 18, h: 18, cx: 0, cy: 18, r: 18 } },
            { tag: "disc at top right", f: { x: 0, y: 0, w: 18, h: 18, cx: 18, cy: 0, r: 18 } },
            { tag: "disc at top left, fractional", f: { x: 3.4, y: 7.7, w: 12.5, h: 12.5, cx: 3.4, cy: 7.7, r: 12.5 } }
        ];
    }
    function test_fillets(data) {
        const f = data.f;
        const strips = Strips.fillet(f.x, f.y, f.w, f.h, f.cx, f.cy, f.r);
        verify(strips.length > 0);
        checkInside(strips, (px, py) => insideFillet(px, py, f));
        checkTight(strips, (px, py) => insideFillet(px, py, f), f.x, f.y, f.x + f.w, f.y + f.h);
    }

    function test_rows_merge() {
        // a plain rectangle is one strip; a rounded one has one strip for its whole straight middle
        compare(Strips.rounded(0, 0, 100, 40, [0, 0, 0, 0]).length, 1);
        const r = Strips.rounded(0, 0, 100, 100, [10, 10, 10, 10]);
        verify(r.some(s => s.h >= 80), "the straight middle is one strip");
    }
    function test_empty() {
        compare(Strips.rounded(0, 0, 0, 10, [0, 0, 0, 0]).length, 0);
        compare(Strips.rounded(0, 0, 0.4, 0.4, [0, 0, 0, 0]).length, 0);
        compare(Strips.fillet(0, 0, 0, 0, 0, 0, 0).length, 0);
    }
}
