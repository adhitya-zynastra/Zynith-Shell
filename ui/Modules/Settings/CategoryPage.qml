import QtQuick
import qs.Common
import qs.Components
import qs.Services

// A category's own page: its pages as rows, each saying where it stands now. Pages kept for Advanced are counted
// at the foot, with the switch that shows them, so nothing is hidden without saying so.
Column {
    id: root

    required property var shell
    readonly property var pages: Routes.pagesOf(shell.cat, shell.advanced)
    readonly property int hidden: shell.cat.pages.length - pages.length

    spacing: Metrics.s5

    Rectangle {
        width: parent.width
        height: list.implicitHeight + Metrics.s3 * 2
        radius: Metrics.radiusPlate
        color: Theme.plate
        Column {
            id: list
            x: Metrics.s3
            y: Metrics.s3
            width: parent.width - Metrics.s3 * 2
            spacing: 2
            Repeater {
                model: root.pages
                delegate: NavRow {
                    required property var modelData
                    width: list.width
                    icon: modelData.icon
                    title: modelData.title
                    summary: Summaries.of(modelData.id) || (modelData.section ? "Native shell settings" : "")
                    onActivated: root.shell.go(modelData.id)
                }
            }
        }
    }

    Row {
        visible: root.hidden > 0
        spacing: Metrics.s4
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            tone: "faint"
            text: root.hidden + (root.hidden === 1 ? " more page" : " more pages") + " with Advanced settings on"
        }
        Chip {
            anchors.verticalCenter: parent.verticalCenter
            icon: "adjustments"
            text: "Show them"
            onClicked: Config.setSettingsAdvanced(true)
        }
    }
}
