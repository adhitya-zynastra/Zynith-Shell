import QtQuick
import qs.Common
import qs.Components
import qs.Services

// Settings opens here: a glance at what changes most (each a way straight to it), then every category with where
// it stands now. The window's header above greets you by name; the search in the toolbar reaches everything.
Column {
    id: root

    required property var shell

    spacing: Metrics.s6

    // ── at a glance ─────────────────────────────────────────────────────────
    Grid {
        id: glance
        width: parent.width
        // four across when they fit, else two: never three and an orphan
        columns: width >= 4 * 150 + 3 * Metrics.s3 ? 4 : 2
        columnSpacing: Metrics.s3
        rowSpacing: Metrics.s3
        readonly property real cell: (width - columnSpacing * (columns - 1)) / columns
        Repeater {
            model: [
                { id: "network", icon: Network.glyph, caption: Network.wired ? "Network" : "Wi‑Fi", value: Summaries.of("network") },
                { id: "audio", icon: Audio.glyph, caption: "Sound", value: Audio.ready ? (Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%") : "—" },
                { id: Power.present ? "native:power" : "experience", icon: Power.present ? Power.glyph : "gauge", caption: Power.present ? "Battery" : "Performance", value: Power.present ? Math.round(Power.level * 100) + "%" + (Power.charging ? " · charging" : "") : Summaries.of("experience") },
                { id: "appearance", icon: "sparkles", caption: "Surfaces", value: Summaries.cap(Material.style) }
            ]
            delegate: Item {
                id: tile
                required property var modelData
                width: glance.cell
                height: 76
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.caption + ": " + modelData.value
                Keys.onReturnPressed: root.shell.go(modelData.id)
                Keys.onSpacePressed: root.shell.go(modelData.id)
                Rectangle {
                    anchors.fill: parent
                    radius: Metrics.radiusPlate
                    color: tileArea.containsMouse ? Theme.mix(Theme.plate, Theme.hover, 0.5) : Theme.plate
                    border.width: tile.activeFocus ? 2 : 0
                    border.color: Theme.accent
                }
                Icon {
                    x: Metrics.s4
                    y: Metrics.s4
                    name: tile.modelData.icon
                    size: 16
                    tone: "accent"
                }
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: Metrics.s4 + 24
                    anchors.right: parent.right
                    anchors.rightMargin: Metrics.s3
                    y: Metrics.s4
                    role: "data"
                    tone: "faint"
                    elide: Text.ElideRight
                    text: tile.modelData.caption.toUpperCase()
                }
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: Metrics.s4
                    anchors.right: parent.right
                    anchors.rightMargin: Metrics.s4
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Metrics.s4
                    role: "title"
                    elide: Text.ElideRight
                    text: tile.modelData.value
                }
                MouseArea {
                    id: tileArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.shell.go(tile.modelData.id)
                }
            }
        }
    }

    // ── every category ──────────────────────────────────────────────────────
    SectionHead {
        width: parent.width
        index: "//"
        title: "Categories"
    }
    Grid {
        id: cats
        width: parent.width
        columns: Metrics.pageColumns(width, 3)
        columnSpacing: Metrics.s3
        rowSpacing: Metrics.s3
        readonly property real cell: (width - columnSpacing * (columns - 1)) / columns
        Repeater {
            model: Routes.categories.filter(c => c.id !== "home")
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                width: cats.cell
                height: 112
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.title
                Accessible.description: modelData.blurb
                Keys.onReturnPressed: root.shell.go(modelData.id)
                Keys.onSpacePressed: root.shell.go(modelData.id)

                Rectangle {
                    anchors.fill: parent
                    radius: Metrics.radiusPlate
                    color: cardArea.containsMouse ? Theme.mix(Theme.plate, Theme.hover, 0.5) : Theme.plate
                    border.width: card.activeFocus ? 2 : 0
                    border.color: Theme.accent
                    Behavior on color {
                        ColorAnim {}
                    }
                }
                // the category's index, set in the data voice
                Label {
                    anchors.right: parent.right
                    anchors.rightMargin: Metrics.s4
                    y: Metrics.s4
                    role: "data"
                    tone: "faint"
                    text: String(card.index + 1).padStart(2, "0")
                }
                Icon {
                    x: Metrics.s4
                    y: Metrics.s4
                    name: card.modelData.icon
                    size: 20
                    tone: cardArea.containsMouse || card.activeFocus ? "accent" : "muted"
                }
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: Metrics.s4
                    anchors.right: parent.right
                    anchors.rightMargin: Metrics.s4
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Metrics.s4
                    spacing: 2
                    Label {
                        width: parent.width
                        role: "title"
                        elide: Text.ElideRight
                        text: card.modelData.title
                    }
                    Label {
                        width: parent.width
                        role: "label"
                        tone: "faint"
                        elide: Text.ElideRight
                        text: Summaries.category(card.modelData)
                    }
                }
                MouseArea {
                    id: cardArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.shell.go(card.modelData.id)
                }
            }
        }
    }
}
