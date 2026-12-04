# Surfaces and motion: the rules the shell keeps

Three things broke when the shell moved from the native C++ surfaces to Quickshell, and each came back as a rule
here. They are written down because each failure looked like a tuning problem (a border, a delay, an easing) and
none was.

## A blur region is the shape as drawn, committed with its frame

niri's Glass is an *xray* blur: inside a surface's blur region the compositor shows the blurred wallpaper, outside
it the real windows behind. So the region must be exactly the drawn shape, in every frame.

**Inside the shape.** Quickshell 0.3.1 builds an item's region as `QRegion(int(x), int(y), ceil(w), ceil(h))` and
cuts rounded corners with `QRegion::Ellipse`, whose pixels straddle the curve; radii are integers (17.5 becomes
17). All three reach past the card: a dark or pale staircase along every rounded corner, plainest over a bright
browser. `Components/BlurRegion.qml` therefore builds the region itself, from whole-pixel strips
(`Common/RegionStrips.js`) that lie strictly inside the shape — per row, the curve's inset at the row's edge nearest
the corner, rounded inward — as the native `Surface::tessellateRoundedRect` did. The concave fillets that join a
panel to its bar are built the same way (`RegionStrips.fillet`).

**In the same commit as its frame.** Quickshell's `BackgroundEffect` sends the region when the GUI thread
polishes. Under the threaded render loop the GUI thread prepares frame N+1 while the render thread is still
presenting frame N, so the region could ride the commit of the frame before it. Frame bursts in the test VM showed
both failures on a growing panel: the blurred wallpaper a frame ahead of the card (frosted overshoot), or — with the
old `BackdropBox`, which shrank the region to the overlap of two frames to hide that — a band of card with nothing
blurred under it, grey over a white window. With `QSG_RENDER_LOOP=basic` the region and the card matched exactly,
which located the cause. The threaded loop stays (it measured 26 → 18.6 % of a core with the visualizers live,
`31a28bb`); instead `Zynith.Native`'s `BlurSurface` owns the window's `ext_background_effect_surface_v1`, takes the
region the frame was built with at `beforeSynchronizing` (the GUI thread is blocked) and sends it from the render
thread at `beforeRendering`, before the frame is presented. QtWayland commits a window's surface from the GUI thread
only on map, unmap and configure (`qwaylandwindow.cpp`, Qt 6.11), never per frame, so the region always travels with
its buffer. It reads one QPA call for the window's `wl_surface`; the RPM pins Qt to the version it was built against.

So `BackdropBox` is now simply the surface's rectangle, and a surface keeps its material from its first frame to its
last: a bar slides fully past the screen edge in its own material instead of fading (a blur cannot fade, and dropped
as the fade began it left a grey sheet), and an attached panel's fillets are blurred while they move.

`tst_region_strips.qml` checks that no strip pixel leaves the shape and no fully covered pixel is left out;
`tst_backdrop_box.qml` that the box is the rectangle in every frame.

*Blur (not Glass):* niri blurs what is behind each surface and clips each surface's blur at its own region, so where
a bar and its panel meet over busy content (text right under the joint) the two blurs differ by a step. That is the
compositor's per-surface blur; Glass and Solid are seamless.

## A panel grows out of a bar that has arrived, joined in every frame

The native `PanelManager` asked the bar to reveal and started the panel's slide only on the bar's settled callback.
The port lost that gate: hovering a hidden bar's media icon opened the panel while the bar was still sliding in and
growing, so the panel was laid against geometry the bar had not reached, floated detached (no join, its own corners
and shadow), jumped sideways when the bar finished growing, and joined only at the end. On close, the bar began
hiding as the close started, while the panel was still going back into it.

1. `BarWindow.settled` — fully revealed and not resizing — is published as `PanelRouter.settledBars[bar@screen]`,
   with the bar's resting geometry and the opener's current position published first.
2. `PanelLayer` maps the panel's window only once that bar has settled (mapping a window and building its page held
   the GUI thread ~100 ms in the VM, a freeze in the middle of the bar's slide), and `PanelSurface.barReady` holds
   the entrance until then. Nothing is timed: a bar already at rest opens at once.
3. While a panel is open, `PanelRouter.follow()` keeps it on the widget that opened it, not on its distance from the
   bar's start, so a bar that grows does not slide a centred panel sideways.
4. `PanelLayer` publishes the surface on screen, closing included (`PanelRouter.surfaces`); the bar stays out until
   that surface is gone, then slides away.

The seam is worked out from the shape on screen in each frame (`Common/Joint.js`), not from the card it is growing
into: at each end of the joint a *drawer* (the bar runs past the panel: a fillet on the bar's edge), a *t* (the
panel runs past the bar: a fillet beside the bar's end, the panel's own corner taking the rest of the overhang, the
bar's corner square) or *flush*. Every radius is a continuous function of the geometry, so the island-style capsule
hangs from the bar on its fillets from its first frame and the seam never opens as it widens past the bar's ends —
the fillets used to wait for the second half of the entrance. `tst_joint.qml` sweeps an edge through the bar's end
and checks no radius jumps.

A dependency cycle (`attached` → `cardStart` → `cardY` → `extent` → `attached`) closed for one evaluation whenever
a kept panel window moved from one bar's edge to another's; QML kept the value worked out with the panel floating,
and the panel stood 5 px off its bar. `cardStart`/`cardEnd` are now worked out on their own.

A panel's height is the page's height as the page reports it (`PanelSurface.pageHeight`, set on
`implicitHeightChanged`), not read inside the geometry bindings. On a new window the page's layout has not run, and
a layout works out its size when first asked: read inside `cardHeight` (itself first asked for by the window's
`span`), the page laid itself out during the read and announced its real height while both bindings were still
using the old one. QML broke the loop and kept the stale value — the `span` and `cardHeight` loops logged on every
panel opened on a fresh window, which with power saver on is every open (closed windows are not kept), and a power
menu 100 px short of the screen.

## The workspaces morph on one clock

The native `WorkspacesWidget` moved every pill on one progress: widths lerped from where they were, positions
re-flowed from the current widths each frame, the gap constant. In the port the pills were a `Repeater` over a fresh
array, so every niri event rebuilt them at their new size and nothing moved (the classic widget — styles regular,
minimal, focus_hint); the other widget gave each cell its own glide and drew the visible pill at its target length.

`Common/WorkspaceMorph.js` restores the single clock, and `Components/WorkspaceMorphState.qml` runs it for both
widgets: `retarget` takes every length and presence from the live geometry to the new one (a change mid-flight
starts where things are), `flow` lays them out at the eased progress, one that leaves shrinks out in place and one
that comes grows in, and the indicator (`span`) travels between its old extent and the new one, landing on the
active pill as the pills settle. Delegates are keyed on the entry count, so a switch keeps its items. Reduced motion
lands at once. `tst_workspace_morph.qml` covers constant gaps through a morph, an interrupted morph, workspaces
leaving and arriving, and the indicator's lead and trail.

## Measuring

`zynith-ui ipc call zynith stats` reports, per animated surface (`panel-open`, `panel-close`, `bar-reveal`,
`bar-hide`, `workspaces-morph`, …), the median, p95 and worst frame and how many frames missed one, two and three
60 Hz intervals. Frames are recorded only while an animation runs.
