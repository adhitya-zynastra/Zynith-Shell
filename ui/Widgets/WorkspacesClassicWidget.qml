import QtQuick
import Quickshell
import Zynith.Native
import qs.Common
import qs.Components
import qs.Services

// The native shell's workspaces, reproduced one to one (styles regular · minimal · focus_hint) — the baseline.
// The workspaces: pills that stretch for the active one (regular), dots (minimal), or a quiet line that
// only marks focus (focus_hint); their numbers or names, their windows' app icons, all as configured.
// Left click on a workspace goes there (reserved); the wheel switches (its actions).
// A switch morphs as the native widget did, on one clock (Components/WorkspaceMorphState): the old pill shortens as
// the new one stretches, the rest flow along a constant gap, a workspace that comes or goes grows in or shrinks out,
// and a switch mid-flight starts from where everything is. (The pills were a Repeater over a fresh array: every niri
// event rebuilt them at their new size, so nothing moved — the switch was a cut.)
BarItem {
    id: root

    readonly property var sets: Workspaces.forScreen(screen, opt("show_all_outputs") === true).filter(w => !(opt("hide_when_empty") === true && w.windows === 0 && !w.active))
    readonly property string style: opt("style") ?? "regular"
    readonly property real unit: 6 * (opt("pill_scale") ?? 1) * sizeScale
    readonly property bool labels: opt("show_labels") !== false
    readonly property bool onFocusedOnly: opt("focused_output_only") === true
    shown: sets.length > 0 && !(onFocusedOnly && Workspaces.focusedOutput !== (screen?.name ?? ""))
    pad: Metrics.s2
    spacing: 0
    readonly property real gap: Metrics.s1 * 1.5

    // windowList() is a call, asked again only when the windows' shape changes (opened, closed, moved, focus
    // moved) — never for a title — and only when icons are shown
    readonly property var windows: {
        NiriState.windowsRevision;
        NiriState.focusedId;
        return opt("show_icons") === true ? NiriState.windowList() : [];
    }
    function iconsFor(id: var): var {
        return windows.filter(w => w.workspaceId === id).slice(0, 4).map(w => {
            const entry = DesktopEntries.heuristicLookup(w.appId);
            return Quickshell.iconPath(entry?.icon ?? w.appId, true);
        }).filter(s => s !== "");
    }

    // each workspace: its data, its pill's length and its cell's (a dot is drawn shorter than the cell it sits in)
    function labelOf(w: var): string {
        if (!labels || (opt("labels_only_when_occupied") === true && w.windows === 0 && !w.active))
            return "";
        const raw = opt("label_source") === "name" && w.name !== "" ? w.name : String(w.idx);
        return raw.slice(0, opt("max_label_chars") ?? 1);
    }
    readonly property var cells: sets.map(w => {
        const label = labelOf(w);
        const icons = opt("show_icons") !== false && style === "regular" ? iconsFor(w.key) : [];
        const length = style === "minimal" ? unit : unit * (w.active ? (opt("active_pill_size") ?? 2.2) : (opt("inactive_pill_size") ?? 1)) * 2 + (label !== "" ? 10 : 0) + icons.length * (unit * 2 + 2);
        return { w: w, label: label, icons: icons, length: length, cell: Math.max(length, unit * 2) };
    })
    readonly property WorkspaceMorphState morph: WorkspaceMorphState {
        targets: root.cells.map(c => ({ key: c.w.key, len: c.cell, aux: c.length, cell: c }))
        gap: root.gap
        animate: root.visible
    }

    Item {
        id: track
        implicitWidth: root.vertical ? root.cross - 4 : root.morph.live.total
        implicitHeight: root.vertical ? root.morph.live.total : root.cross - 4

        Repeater {
            model: root.morph.entries.length

            delegate: Item {
                id: mark

                required property int index
                readonly property var cellData: root.morph.entries[index]?.cell ?? ({ w: ({}), label: "", icons: [] })
                readonly property var at: root.morph.live.cells[index] ?? ({ from: 0, len: 0, op: 0, aux: 0 })
                readonly property var modelData: cellData.w
                readonly property bool current: modelData.active ?? false
                readonly property bool occupied: (modelData.windows ?? 0) > 0
                readonly property bool hot: hover.containsMouse && root.opt("change_color_on_hover") !== false
                // as the native workspaces: focused, urgent, occupied in their colours; empty in its colour at
                // empty_opacity (native 0.55)
                readonly property color tint: modelData.urgent ? Theme.colour(root.opt("urgent_color") ?? "error") : current || hot ? Theme.colour(root.opt("focused_color") ?? "primary") : occupied ? Theme.colour(root.opt("occupied_color") ?? "secondary") : Theme.alpha(Theme.colour(root.opt("empty_color") ?? "secondary"), root.opt("empty_opacity") ?? 0.55)
                readonly property string label: cellData.label
                readonly property var icons: cellData.icons

                x: root.vertical ? 0 : at.from
                y: root.vertical ? at.from : 0
                width: root.vertical ? track.width : at.len
                height: root.vertical ? at.len : track.height
                opacity: at.op

                Rectangle {
                    anchors.centerIn: parent
                    visible: root.style !== "focus_hint" || mark.current
                    width: root.vertical ? (root.style === "minimal" ? root.unit : root.unit * 2.4) : mark.at.aux
                    height: root.vertical ? mark.at.aux : (root.style === "minimal" ? root.unit : root.unit * 2.4)
                    // capsule_radius (native): px, held to round; -1 round
                    radius: (root.opt("capsule_radius") ?? -1) >= 0 ? Math.min(root.opt("capsule_radius"), Math.min(width, height) / 2) : Math.min(width, height) / 2
                    color: root.style === "focus_hint" ? "transparent" : mark.tint
                    border.width: root.style === "focus_hint" ? 1.5 : 0
                    border.color: mark.tint

                    Behavior on color {
                        ColorAnim {}
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 2
                        visible: !root.vertical
                        Text {
                            visible: mark.label !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: mark.label
                            font.family: root.family
                            font.pixelSize: Math.round(9 * root.fontScale * root.sizeScale)
                            font.bold: mark.current
                            color: mark.current && root.style !== "focus_hint" ? Theme.onAccent : mark.tint
                        }
                        Repeater {
                            model: mark.icons
                            delegate: Image {
                                required property string modelData
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.unit * 2
                                height: width
                                sourceSize.width: width * 2
                                sourceSize.height: height * 2
                                source: modelData
                                asynchronous: true
                            }
                        }
                    }
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // left click goes there; the other buttons and the wheel are the widget's actions
                    acceptedButtons: Qt.LeftButton
                    onClicked: mark.modelData.activate()
                }
            }
        }
    }
}
