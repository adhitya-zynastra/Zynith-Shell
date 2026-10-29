pragma Singleton

import QtQuick
import Quickshell

// Frame pacing of animated surfaces, recorded only while an animation runs. Read with `ipc call zynith stats`.
Singleton {
    id: root

    property var records: ({})

    function record(name: string, deltas: var): void {
        if (deltas.length === 0)
            return;
        const sorted = deltas.slice().sort((a, b) => a - b);
        const sum = deltas.reduce((a, b) => a + b, 0);
        const r = Object.assign({}, records);
        const prev = r[name] ?? {
            runs: 0,
            frames: 0,
            over20: 0,
            over33: 0,
            worst: 0,
            sum: 0,
            samples: []
        };
        // every frame of the recent runs (bounded), for the percentiles
        const samples = prev.samples.concat(deltas);
        r[name] = {
            runs: prev.runs + 1,
            frames: prev.frames + deltas.length,
            over20: prev.over20 + deltas.filter(d => d > 20).length,
            over33: prev.over33 + deltas.filter(d => d > 33.4).length,
            worst: Math.max(prev.worst, sorted[sorted.length - 1]),
            sum: prev.sum + sum,
            samples: samples.length > 4000 ? samples.slice(samples.length - 4000) : samples,
            lastMedian: sorted[Math.floor(sorted.length / 2)],
            // the last run frame by frame: where in a transition the slow frames fall (start = building, spread = drawing)
            last: deltas.map(d => Math.round(d))
        };
        records = r;
    }

    function summary(): var {
        const out = {};
        for (const k in records) {
            const v = records[k];
            const s = v.samples.slice().sort((a, b) => a - b);
            const at = q => s.length > 0 ? Number(s[Math.min(s.length - 1, Math.floor(q * s.length))].toFixed(1)) : 0;
            out[k] = {
                runs: v.runs,
                frames: v.frames,
                meanMs: Number((v.sum / Math.max(1, v.frames)).toFixed(2)),
                medianMs: at(0.5),
                p95Ms: at(0.95),
                worstMs: Number(v.worst.toFixed(1)),
                // of the recent frames (samples): a 60 Hz frame missed, two missed, three
                over16_7ms: s.filter(d => d > 16.7).length,
                over33_3ms: s.filter(d => d > 33.3).length,
                over50ms: s.filter(d => d > 50).length,
                over20ms: v.over20,
                over33ms: v.over33,
                last: v.last
            };
        }
        return out;
    }

    function reset(): void {
        records = {};
    }
}
