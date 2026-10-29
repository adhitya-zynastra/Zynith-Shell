import QtQuick

// Where a surface's compositor backdrop goes, in the window's coordinates: the surface as drawn, in every frame,
// moving or not. (It used to be the overlap of this frame's rectangle and the last one's, in motion: the region
// reached the compositor a frame out of step with the picture, so a region set to the surface frosted past an edge
// as it grew. Zynith.Native's BlurSurface now commits the region with the frame it was built with, and the overlap
// only left a band of surface unblurred along every moving edge.)
//
//   rect: the surface as drawn, in window coordinates (x, y, w, h — with its transforms applied)
//   moving: the rectangle is animating (kept for the callers; the box is the rectangle either way)
// (an empty item: it draws nothing; BlurRegion's `gate` says whose opacity counts)
Item {
    property var rect: ({ x: 0, y: 0, w: 0, h: 0 })
    property bool moving: false

    x: rect.x
    y: rect.y
    width: Math.max(0, rect.w)
    height: Math.max(0, rect.h)
}
