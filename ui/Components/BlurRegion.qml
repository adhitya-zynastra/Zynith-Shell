import QtQuick
import Zynith.Native
import qs.Services
import "../Common/RegionStrips.js" as Strips

// Asks the compositor to blur behind `item` (ext-background-effect) when the policy allows blur.
// niri applies its global blur settings to the region; nothing is blurred inside the shell.
//
// The region is built here, from whole-pixel strips that lie inside the shape as drawn (Common/RegionStrips.js),
// not from Quickshell's rounded Region: that one rounds an item's position toward zero and its size up, and cuts
// its corners with Qt's ellipse pixels, so it reached up to a pixel past the card's edges and corners. With niri's
// xray Glass, whatever the region covers shows the blurred wallpaper, so that pixel showed as a dark or pale
// staircase beside every rounded corner, plainest over a bright window (the media panel over a browser).
// It reaches the compositor through Zynith.Native's BlurSurface, in the same commit as the frame it was built with
// (Quickshell's BackgroundEffect sent it from the GUI thread, a frame ahead of or behind the picture while a surface
// moved: wallpaper past a growing card's edge, or a band of card with nothing blurred under it).
QtObject {
    id: root

    // the window it blurs behind (kept for the callers; the window is found from `item`)
    required property var window
    property Item item
    property real radius: 0
    // per corner, [top-left, top-right, bottom-right, bottom-left] as Glass takes them (null: radius for all):
    // the blur has the shape the surface has, or it shows as frosted corners past a rounded card
    property var corners: null
    // the compositor's blur cannot fade: kept while its item fades or scales, it outlives it as a frosted box
    // the item's size. With followOpacity, the blur is there only while the item is shown and (all but) opaque,
    // so it goes at the start of a fade-out and comes as a fade-in lands.
    property bool followOpacity: false
    property real shownAt: 0.98
    // whether the surface wants its backdrop now (an OSD leaving lets it go as its fade starts: the blur cannot fade)
    property bool active: true
    // whose visibility and opacity count (the item itself, unless it only marks where: Components/BackdropBox)
    property Item gate: item
    readonly property bool shown: active && (items.length > 0 || (item !== null && gate !== null && gate.visible && (!followOpacity || gate.opacity >= shownAt)))

    // more shapes in the window's coordinates: [{ x, y, w, h, cutX, cutY, cut }] — a square, less the circle
    // whose bounding square is cut (an attached panel's fillets)
    property var extra: []
    // several separate shapes instead of one item (a stack of notification cards: one region over the whole stack
    // blurred the gaps between the cards too); each is a rounded rect of `radius`, following its item
    property var items: []

    // every strip, in the window's coordinates
    readonly property var strips: {
        if (!shown)
            return [];
        const out = [];
        const radii = corners ?? [radius, radius, radius, radius];
        for (const it of (items.length > 0 ? items : [item])) {
            if (!it)
                continue;
            // geometry read here so the strips follow the item; mapped, so an item inside the window is placed right
            const w = it.width, h = it.height;
            it.x;
            it.y;
            const p = it.mapToItem(null, 0, 0);
            out.push(...Strips.rounded(p.x, p.y, w, h, items.length > 0 ? [radius, radius, radius, radius] : radii));
        }
        for (const e of extra)
            out.push(...Strips.fillet(e.x, e.y, e.w, e.h, e.cutX + e.cut / 2, e.cutY + e.cut / 2, e.cut / 2));
        return out;
    }
    // the window's blur: any of its items names it
    readonly property BlurSurface surface: BlurSurface {
        item: root.item ?? root.items[0] ?? null
        strips: Material.blur ? root.strips : []
    }
}
