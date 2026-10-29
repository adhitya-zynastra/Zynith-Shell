// Where an attached panel meets its bar, worked out from the panel as it is drawn in this frame.
//
// A panel grows out of its bar (Common/Emerge.js): it starts as a capsule narrower than the bar and ends as a card
// that may run past the bar's ends. At each end of the joint the two outlines meet one of three ways —
//   drawer  the bar runs past the panel: a concave fillet on the bar's edge, beside the panel
//   t       the panel runs past the bar: a concave fillet beside the bar's end, on the panel's edge; the panel's own
//           corner there rounds outwards with what is left of the overhang
//   flush   they end together: neither
// and every radius is a continuous function of the geometry, so the seam is whole in every frame of a growth, a
// resize or a close — none of it is timed (the fillets used to arrive over the second half of the entrance, the
// seam closing only as the panel landed).
//
//   joint(s0, s1, depth, b0, b1, joinRadius, cardRadius, barDepth)
//     s0, s1: the panel's drawn extent along the bar; depth: how deep it is drawn (away from the bar)
//     b0, b1: the bar's extent along its edge; barDepth: the bar's own depth (a t fillet sits beside it)
//   → { start: { kind, r, corner, barRoom }, end: { … } }
//     r: the fillet's radius (0: none); corner: the panel's own radius at that bar-side corner; barRoom: the most the
//     bar's own inner corner at that end may round (square under a t fillet; beside a drawer, what the fillet leaves)

.pragma library

function side(d, depth, joinRadius, cardRadius, barDepth) {
    // d: how far the bar runs past the panel at this end (negative: how far the panel runs past the bar); each radius
    // goes to 0 as the ends meet, so no band is needed around flush
    // (the room past the meeting point is shared: the fillet takes up to half, the rounded corner beyond it the rest)
    if (d > 0) {
        const r = Math.max(0, Math.min(joinRadius, d / 2, depth));
        return { kind: "drawer", r: r, corner: 0, barRoom: d - r };
    }
    if (d < 0) {
        const over = -d;
        const r = Math.max(0, Math.min(joinRadius, over / 2, barDepth));
        return { kind: "t", r: r, corner: Math.max(0, Math.min(cardRadius, over - r)), barRoom: 0 };
    }
    return { kind: "flush", r: 0, corner: 0, barRoom: 0 };
}

function joint(s0, s1, depth, b0, b1, joinRadius, cardRadius, barDepth) {
    return {
        start: side(s0 - b0, depth, joinRadius, cardRadius, barDepth),
        end: side(b1 - s1, depth, joinRadius, cardRadius, barDepth)
    };
}
