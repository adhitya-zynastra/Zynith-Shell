import QtQuick
import qs.Common
import qs.Components

// A one-line text field: a well with an edge that lights when it has the keys and turns to the error colour when
// `problem` says the text cannot be used. `committed` on Enter or when the keys leave a changed field.
Item {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property string problem: ""
    property bool enabled: true
    property int maximumLength: 255
    readonly property bool editing: input.activeFocus
    signal committed(string text)
    signal edited(string text)

    function focusField(): void {
        input.forceActiveFocus();
    }

    implicitHeight: 38
    implicitWidth: 280
    opacity: enabled ? 1 : 0.5
    Accessible.role: Accessible.EditableText
    Accessible.name: placeholder

    Rectangle {
        anchors.fill: parent
        radius: Metrics.radiusControl
        color: Theme.well
        border.width: input.activeFocus || root.problem !== "" ? 2 : Metrics.hairline
        border.color: root.problem !== "" ? Theme.danger : input.activeFocus ? Theme.accent : Theme.hairline
        Behavior on border.color {
            ColorAnim {}
        }
    }
    TextInput {
        id: input
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Metrics.s4
        anchors.rightMargin: Metrics.s4
        anchors.verticalCenter: parent.verticalCenter
        enabled: root.enabled
        color: Theme.ink
        selectionColor: Theme.accentSoft
        selectedTextColor: Theme.ink
        font.family: Type.ui
        font.pixelSize: Type.body
        maximumLength: root.maximumLength
        clip: true
        activeFocusOnTab: true
        onTextEdited: root.edited(text)
        Keys.onReturnPressed: root.committed(text)
        Keys.onEnterPressed: root.committed(text)
        Label {
            visible: input.text === ""
            anchors.verticalCenter: parent.verticalCenter
            role: "body"
            tone: "faint"
            text: root.placeholder
        }
    }
}
