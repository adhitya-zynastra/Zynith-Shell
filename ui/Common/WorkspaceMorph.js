// The workspaces' morph: one progress for every workspace along the bar, as the native WorkspacesWidget had it.
//
// Each workspace has a length (the active pill is longer) and a presence (0 while it appears or leaves). A change
// moves every length and presence from where it is now to where it goes on the same clock, and the positions are
// flowed from the lengths at every frame, so the pills stay a gap apart while one shrinks and the next grows, and
// the indicator lands on the active pill as it settles. A change mid-flight starts from the live geometry
// (interruptible); a workspace that goes away shrinks out in place, one that comes grows in.
//
//   entries   [{ key, cell, fromLen, toLen, fromOp, toOp, fromAux, toAux }]   what the morph runs between (cell: the
//             widget's data; aux: a second length that moves with it — a pill drawn shorter than its cell)
//   flow(entries, e, gap)                       the live geometry at eased progress e: { cells: [{ from, len, op, aux }], total }
//   retarget(entries, live, targets)            entries from the live geometry to targets [{ key, len, aux?, cell }]
//   settle(entries)                             the entries once the morph has landed (the ones that left are gone)
//   same(entries, targets)                      whether targets change nothing the eye sees (no morph needed)
//   span(from, to, lead, lag)                   the indicator between its old extent and the new one, leading edge
//                                               on `lead`, trailing on `lag`

.pragma library

function lerp(a, b, t) {
    return a + (b - a) * t;
}

function flow(entries, e, gap) {
    const cells = [];
    let at = 0, total = 0, before = 0;
    for (const en of entries) {
        const op = Math.max(0, Math.min(1, lerp(en.fromOp, en.toOp, e)));
        const len = Math.max(0, lerp(en.fromLen, en.toLen, e));
        const aux = Math.max(0, lerp(en.fromAux ?? en.fromLen, en.toAux ?? en.toLen, e));
        // the gap before a workspace comes and goes with it, and only once something stands before it
        at += gap * op * before;
        cells.push({ from: at, len: len, op: op, aux: aux });
        at += len;
        total = Math.max(total, at);
        before = Math.max(before, op);
    }
    return { cells: cells, total: total };
}

function retarget(entries, live, targets) {
    const now = {};
    entries.forEach((en, i) => now[en.key] = { len: live[i] ? live[i].len : en.toLen, op: live[i] ? live[i].op : en.toOp, aux: live[i] ? live[i].aux : (en.toAux ?? en.toLen), at: i, en: en });
    const wanted = {};
    for (const t of targets)
        wanted[t.key] = true;
    const out = targets.map(t => {
        const was = now[t.key];
        const aux = t.aux ?? t.len;
        return { key: t.key, cell: t.cell, fromLen: was ? was.len : 0, toLen: t.len, fromOp: was ? was.op : 0, toOp: 1, fromAux: was ? was.aux : 0, toAux: aux };
    });
    // one that leaves stays where it was (after the nearest one before it that stays) while it shrinks out
    for (let i = 0; i < entries.length; i++) {
        const en = entries[i];
        if (wanted[en.key])
            continue;
        const n = now[en.key];
        if (n.op <= 0 && n.len <= 0)
            continue;
        let at = 0;
        for (let j = i - 1; j >= 0; j--) {
            const k = out.findIndex(o => o.key === entries[j].key);
            if (k >= 0) {
                at = k + 1;
                break;
            }
        }
        out.splice(at, 0, { key: en.key, cell: en.cell, fromLen: n.len, toLen: 0, fromOp: n.op, toOp: 0, fromAux: n.aux, toAux: 0 });
    }
    return out;
}

function settle(entries) {
    return entries.filter(en => en.toOp > 0).map(en => ({ key: en.key, cell: en.cell, fromLen: en.toLen, toLen: en.toLen, fromOp: 1, toOp: 1, fromAux: en.toAux ?? en.toLen, toAux: en.toAux ?? en.toLen }));
}

function same(entries, targets) {
    if (entries.length !== targets.length)
        return false;
    for (let i = 0; i < entries.length; i++)
        if (entries[i].key !== targets[i].key || entries[i].toLen !== targets[i].len || (entries[i].toAux ?? entries[i].toLen) !== (targets[i].aux ?? targets[i].len) || entries[i].toOp !== 1)
            return false;
    return true;
}

function span(from, to, lead, lag) {
    // the edge on the side it travels to leads; the other trails (equal progress: it slides)
    const forward = to.start + to.end >= from.start + from.end;
    const start = lerp(from.start, to.start, forward ? lag : lead);
    const end = lerp(from.end, to.end, forward ? lead : lag);
    return { start: Math.min(start, end), end: Math.max(start, end) };
}
