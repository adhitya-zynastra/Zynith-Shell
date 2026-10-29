// Whole-pixel strips that lie inside a drawn shape, for a compositor region (blur behind a surface).
//
// A region is a union of integer rectangles; the shape on screen is anti-aliased. A region that reaches past the
// drawn shape by even one pixel shows the compositor's backdrop there (with niri's xray blur: the blurred
// wallpaper) beside the surface — a staircase of dark or pale pixels along a rounded corner, a line along an edge
// on a fractional position. These strips never do: every rectangle is inside the shape (the native shell's
// Surface::tessellateRoundedRect did the same). The anti-aliased rim outside them shows what is behind the
// surface, as an anti-aliased edge should.
//
// Shapes, in the window's (logical) coordinates:
//   rounded(x, y, w, h, [tl, tr, br, bl])   a rectangle with per-corner radii (as Glass draws it)
//   fillet(x, y, w, h, cx, cy, r)           a w×h square less the disc of radius r centred on (cx, cy), one of its
//                                           corners (a concave fillet joining two surfaces)
// Each returns [{ x, y, w, h }] in whole pixels, consecutive equal rows merged.

.pragma library

function merge(rows) {
    const out = [];
    for (const r of rows) {
        const last = out[out.length - 1];
        if (last && last.x === r.x && last.w === r.w && last.y + last.h === r.y)
            last.h += r.h;
        else
            out.push({ x: r.x, y: r.y, w: r.w, h: r.h });
    }
    return out;
}

// how far a corner of radius r cuts into a row whose nearest point to the corner's tip lies `d` in from the edge
function cut(r, d) {
    if (r <= 0 || d >= r)
        return 0;
    const dy = r - Math.max(0, d);
    return r - Math.sqrt(Math.max(0, r * r - dy * dy));
}

function rounded(x, y, w, h, corners) {
    if (!(w > 0) || !(h > 0))
        return [];
    const max = Math.min(w, h) / 2;
    const clamp = r => Math.max(0, Math.min(max, r || 0));
    const tl = clamp(corners[0]), tr = clamp(corners[1]), br = clamp(corners[2]), bl = clamp(corners[3]);
    const top = Math.ceil(y), bottom = Math.floor(y + h);
    const rows = [];
    for (let py = top; py < bottom; py++) {
        // the row's edge nearer the shape's top (for the top corners) or bottom (for the bottom ones) is where the
        // curve cuts deepest into it
        const fromTop = py - y, fromBottom = y + h - (py + 1);
        const left = x + Math.max(cut(tl, fromTop), cut(bl, fromBottom));
        const right = x + w - Math.max(cut(tr, fromTop), cut(br, fromBottom));
        const l = Math.ceil(left - 1e-6), r = Math.floor(right + 1e-6);
        if (r > l)
            rows.push({ x: l, y: py, w: r - l, h: 1 });
    }
    return merge(rows);
}

function fillet(x, y, w, h, cx, cy, r) {
    if (!(w > 0) || !(h > 0))
        return [];
    const top = Math.ceil(y), bottom = Math.floor(y + h);
    // the disc's centre is at the square's left or right side: the filled part of a row is on the other side
    const centreLeft = Math.abs(cx - x) < Math.abs(cx - (x + w));
    const rows = [];
    for (let py = top; py < bottom; py++) {
        // the disc is widest at the point of the row nearest its centre
        const near = Math.max(py, Math.min(py + 1, cy));
        const dy = Math.abs(near - cy);
        const half = dy < r ? Math.sqrt(r * r - dy * dy) : 0;
        let l, rr;
        if (centreLeft) {
            l = Math.ceil(Math.max(x, cx + half) - 1e-6);
            rr = Math.floor(x + w + 1e-6);
        } else {
            l = Math.ceil(x - 1e-6);
            rr = Math.floor(Math.min(x + w, cx - half) + 1e-6);
        }
        if (rr > l)
            rows.push({ x: l, y: py, w: rr - l, h: 1 });
    }
    return merge(rows);
}
