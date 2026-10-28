import QtQuick
import qs.Common
import qs.Components

// How a change stands, in one line: working on it, done, or what went wrong (with a way to try again). Only a
// change that has really happened is ever shown as done — the page sets `status` from the system's answer.
Item {
    id: root

    // "idle" | "busy" | "ok" | "error"
    property string status: "idle"
    property string text: ""
    property string actionText: ""
    signal action

    visible: status !== "idle" && text !== ""
    implicitHeight: visible ? Math.max(28, words.implicitHeight) : 0
    width: parent ? parent.width : 300
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    Icon {
        id: glyph
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        size: 16
        name: root.status === "busy" ? "refresh" : root.status === "ok" ? "circle-check" : "alert-triangle"
        tone: root.status === "error" ? "danger" : root.status === "ok" ? "accent" : "muted"
        RotationAnimation on rotation {
            running: root.status === "busy" && !Motion.reduced
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 900
        }
    }
    Label {
        id: words
        anchors.left: glyph.right
        anchors.leftMargin: Metrics.s3
        anchors.right: act.left
        anchors.rightMargin: act.visible ? Metrics.s3 : 0
        anchors.verticalCenter: parent.verticalCenter
        role: "label"
        tone: root.status === "error" ? "danger" : "muted"
        wrapMode: Text.WordWrap
        text: root.text
    }
    Chip {
        id: act
        visible: root.actionText !== "" && root.status === "error"
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        icon: "refresh"
        text: root.actionText
        onClicked: root.action()
    }
}
