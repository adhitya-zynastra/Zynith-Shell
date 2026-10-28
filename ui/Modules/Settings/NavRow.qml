import QtQuick
import qs.Common
import qs.Components

// A row that leads somewhere: a glyph, what is there, where it stands now, and a chevron. The whole row is the
// target, by pointer or by keyboard (Tab to it, Enter or Space to open).
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string summary: ""
    property bool current: false
    property bool chevron: true
    signal activated

    implicitHeight: Math.max(52, text.implicitHeight + Metrics.s4 * 2)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.description: summary
    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()
    Keys.onSpacePressed: activated()

    Rectangle {
        anchors.fill: parent
        radius: Metrics.radiusControl
        color: root.current ? Theme.accentSoft : area.containsMouse ? Theme.hover : "transparent"
        Behavior on color {
            ColorAnim {}
        }
    }
    // the keyboard's place: an accent edge, never only a colour change
    Rectangle {
        anchors.fill: parent
        radius: Metrics.radiusControl
        color: "transparent"
        border.width: root.activeFocus ? 2 : 0
        border.color: Theme.accent
    }
    Icon {
        id: glyph
        visible: root.icon !== ""
        x: Metrics.s4
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 18
        tone: root.current ? "accent" : "muted"
    }
    Column {
        id: text
        anchors.left: glyph.visible ? glyph.right : parent.left
        anchors.leftMargin: Metrics.s4
        anchors.right: arrow.left
        anchors.rightMargin: Metrics.s3
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Label {
            width: parent.width
            role: "body"
            font.weight: Font.Medium
            elide: Text.ElideRight
            text: root.title
        }
        Label {
            visible: root.summary !== ""
            width: parent.width
            role: "label"
            tone: "faint"
            elide: Text.ElideRight
            text: root.summary
        }
    }
    Icon {
        id: arrow
        visible: root.chevron
        anchors.right: parent.right
        anchors.rightMargin: Metrics.s4
        anchors.verticalCenter: parent.verticalCenter
        name: "chevron-right"
        size: 14
        tone: "faint"
        // a nudge toward where it leads
        transform: Translate {
            x: area.containsMouse && !Motion.reduced ? 2 : 0
            Behavior on x {
                Anim {}
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
