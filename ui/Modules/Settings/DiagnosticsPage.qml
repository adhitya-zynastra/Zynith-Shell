import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Components
import qs.Services
import Zynith.Native

// Is everything Zynith leans on there, and how smoothly has it been drawing: the system services, the shell's own
// pieces, the animated surfaces' frame pacing (read from the running shell on request), and where the logs are.
// A plain-text report gathers it for a bug report — versions and states only, nothing about you or your files.
// search: Service status | Whether the account service, niri, the native shell, PipeWire and others answer | SERVICES
// search: Frame pacing | How smoothly animations have drawn | FRAME PACING
// search: Copy a diagnostics report | Versions and states for a bug report | Copy a report
// search: Logs | Where the shell and Settings write their logs | LOGS AND REPORT
Column {
    id: root

    spacing: Metrics.s5

    readonly property var checks: [
        { name: "Account service", detail: "AccountsService: your name and picture", ok: Account.available, state: Account.available ? "Running" : Account.state === "loading" ? "Checking…" : "Unavailable" },
        { name: "Compositor", detail: "niri: windows, workspaces, outputs", ok: Workspaces.niri, state: Workspaces.niri ? "Connected" : "Not connected" },
        { name: "Native shell", detail: "zynith-shell: services, lock screen, wallpaper", ok: SettingsIndex.ready, state: SettingsIndex.ready ? "Answering" : SettingsIndex.loading ? "Asking…" : "Not answering" },
        { name: "Sound", detail: "PipeWire: devices and levels", ok: Audio.ready, state: Audio.ready ? "Ready" : "No output device" },
        { name: "Network", detail: "NetworkManager", ok: Network.available, state: Network.available ? (Network.connected ? "Connected" : "Running, offline") : "Unavailable" },
        { name: "Bluetooth", detail: "BlueZ", ok: Bluetooth.available, state: Bluetooth.available ? (Bluetooth.enabled ? "On" : "Off") : "No adapter" },
        { name: "Power", detail: "UPower and power profiles", ok: true, state: Power.present ? Math.round(Power.level * 100) + "% battery" : "No battery" }
    ]

    // frame pacing, asked of the running shell (Settings is a separate process and draws none of those surfaces)
    property var pacing: null
    property string pacingError: ""
    Process {
        id: statsProc
        command: [Paths.uiScript, "ipc", "stats"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.pacing = JSON.parse(text);
                    root.pacingError = "";
                } catch (e) {
                    root.pacing = null;
                    root.pacingError = "The shell did not answer. Is Zynith running?";
                }
            }
        }
    }

    function report(): string {
        const lines = ["Zynith " + About.zynithVersion, "OS: " + About.os, "Kernel: " + About.kernel, "niri: " + About.niriVersion, "Quickshell: " + About.quickshellVersion, "Surfaces: " + Material.style + ", experience " + ExperiencePolicy.level + (Motion.reduced ? ", reduced motion" : ""), ""];
        for (const c of checks)
            lines.push(c.name + ": " + c.state);
        if (pacing) {
            lines.push("");
            for (const k in pacing)
                lines.push(k + ": " + pacing[k].frames + " frames, mean " + pacing[k].meanMs + " ms, worst " + pacing[k].worstMs + " ms, " + pacing[k].over20ms + " over 20 ms");
        }
        return lines.join("\n");
    }

    PageIntro {
        caption: root.checks.filter(c => !c.ok).length === 0 ? "Everything Zynith leans on is answering." : root.checks.filter(c => !c.ok).length + " of " + root.checks.length + " need a look."
    }

    Card {
        width: parent.width
        caption: "SERVICES"
        Repeater {
            model: root.checks
            delegate: Item {
                required property var modelData
                width: parent.width
                height: 44
                Rectangle {
                    id: dot
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: parent.modelData.ok ? Theme.accent : Theme.danger
                }
                Column {
                    anchors.left: dot.right
                    anchors.leftMargin: Metrics.s4
                    anchors.right: stateLabel.left
                    anchors.rightMargin: Metrics.s3
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Label {
                        width: parent.width
                        role: "body"
                        elide: Text.ElideRight
                        text: parent.parent.modelData.name
                    }
                    Label {
                        width: parent.width
                        role: "label"
                        tone: "faint"
                        elide: Text.ElideRight
                        text: parent.parent.modelData.detail
                    }
                }
                Label {
                    id: stateLabel
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    role: "data"
                    tone: parent.modelData.ok ? "muted" : "danger"
                    text: parent.modelData.state.toUpperCase()
                }
            }
        }
    }

    Card {
        width: parent.width
        caption: "FRAME PACING"
        Label {
            width: parent.width
            role: "label"
            tone: "faint"
            wrapMode: Text.WordWrap
            text: "How smoothly the shell's animated surfaces have drawn since it started: recorded only while something moves. Under 16.7 ms a frame is 60 per second."
        }
        ActionButton {
            icon: "refresh"
            text: statsProc.running ? "Reading…" : root.pacing ? "Read again" : "Read from the shell"
            onClicked: statsProc.running = true
        }
        Label {
            visible: root.pacingError !== ""
            role: "label"
            tone: "danger"
            text: root.pacingError
        }
        Label {
            visible: root.pacing !== null && Object.keys(root.pacing).length === 0
            role: "label"
            tone: "muted"
            text: "Nothing has animated yet."
        }
        Repeater {
            model: root.pacing ? Object.keys(root.pacing) : []
            delegate: Item {
                required property string modelData
                readonly property var r: root.pacing[modelData]
                width: parent.width
                height: 30
                Label {
                    anchors.left: parent.left
                    anchors.right: nums.left
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    elide: Text.ElideRight
                    text: parent.modelData
                }
                Label {
                    id: nums
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    role: "data"
                    tone: parent.r.worstMs > 33.4 ? "danger" : "muted"
                    text: parent.r.meanMs + " MS MEAN · " + parent.r.worstMs + " WORST · " + parent.r.frames + " FRAMES"
                }
            }
        }
    }

    Card {
        width: parent.width
        caption: "LOGS AND REPORT"
        Repeater {
            model: [["Shell log", "zynith-ui log"], ["Settings log", Paths.runtime + "/settings.log"]]
            delegate: Item {
                required property var modelData
                width: parent.width
                height: 30
                Label {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    text: parent.modelData[0]
                }
                Label {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    tone: "muted"
                    font.family: Type.mono
                    text: parent.modelData[1]
                }
            }
        }
        Row {
            spacing: Metrics.s3
            ActionButton {
                id: copy
                icon: "clipboard"
                text: copied.running ? "Copied" : "Copy a report"
                onClicked: {
                    Quickshell.clipboardText = root.report();
                    copied.restart();
                }
                Timer {
                    id: copied
                    interval: 2000
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                tone: "faint"
                text: "Versions and states only — no names, files or addresses."
            }
        }
    }
}
