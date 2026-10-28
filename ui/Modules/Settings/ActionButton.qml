import QtQuick
import qs.Common
import qs.Components

// A button for an action: a filled accent plate when it is the page's main action (`primary`), a quiet well
// otherwise, the error colour for one that takes something away (`danger`). Reachable by Tab, pressed with Enter
// or Space; `ready: false` keeps it shown but inert, saying why through `hint`.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property bool ready: true
    property string hint: ""
    signal clicked

    implicitWidth: row.implicitWidth + Metrics.s5 * 2
    implicitHeight: 36
    activeFocusOnTab: ready
    opacity: ready ? 1 : 0.45
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.description: hint
    function press(): void {
        if (ready)
            clicked();
    }
    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()
    Keys.onSpacePressed: press()

    Rectangle {
        anchors.fill: parent
        radius: Metrics.radiusControl
        color: root.primary ? (area.pressed ? Qt.darker(Theme.accent, 1.15) : area.containsMouse && root.ready ? Qt.lighter(Theme.accent, 1.08) : Theme.accent) : root.danger ? Theme.alpha(Theme.danger, area.containsMouse && root.ready ? 0.22 : 0.14) : area.containsMouse && root.ready ? Theme.mix(Theme.well, Theme.hover, 0.6) : Theme.well
        border.width: root.activeFocus ? 2 : root.primary ? 0 : Metrics.hairline
        border.color: root.activeFocus ? (root.primary ? Theme.ink : Theme.accent) : root.danger ? Theme.alpha(Theme.danger, 0.5) : Theme.hairline
        Behavior on color {
            ColorAnim {}
        }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Metrics.s2
        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: 15
            color: root.primary ? Theme.onAccent : root.danger ? Theme.danger : Theme.ink
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            font.weight: Font.DemiBold
            color: root.primary ? Theme.onAccent : root.danger ? Theme.danger : Theme.ink
            text: root.text
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.press()
    }
}
