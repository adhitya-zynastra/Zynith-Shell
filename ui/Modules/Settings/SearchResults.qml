import QtQuick
import qs.Common
import qs.Components

// What the search field finds, over the page: the pages first, then the settings themselves (each opens its page
// at that setting). Up and Down in the field move the selection, Enter opens it, Escape clears the search.
Rectangle {
    id: root

    property string query: ""
    property var pages: []
    property var settings: []
    property bool loadingNative: false
    property int selected: 0
    readonly property var all: pages.map(p => ({ kind: "page", item: p })).concat(settings.map(s => ({ kind: "setting", item: s })))
    signal chosen(var hit)

    onQueryChanged: selected = 0
    function move(delta: int): void {
        if (all.length > 0)
            selected = (selected + delta + all.length) % all.length;
    }
    function accept(): void {
        if (all.length > 0)
            chosen(all[Math.min(selected, all.length - 1)]);
    }

    color: Theme.alpha(Theme.surface, 0.985)

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: list.implicitHeight + Metrics.s6 * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        WheelScroll {
            flick: flick
        }

        Column {
            id: list
            x: Math.max(Metrics.s5, (flick.width - width) / 2)
            y: Metrics.s6
            width: Math.min(flick.width - Metrics.s5 * 2, 760)
            spacing: 2

            Label {
                role: "data"
                tone: "faint"
                bottomPadding: Metrics.s2
                text: root.all.length === 0 ? "NOTHING FOUND FOR “" + root.query.toUpperCase() + "”" : root.all.length + (root.all.length === 1 ? " RESULT" : " RESULTS")
            }
            Label {
                visible: root.all.length === 0
                width: parent.width
                role: "body"
                tone: "muted"
                wrapMode: Text.WordWrap
                text: root.loadingNative ? "Still reading the shell's own settings…" : "Try another word: a setting's name, what it does, or the thing it changes (\"volume\", \"picture\", \"battery\")."
            }

            Repeater {
                model: root.all
                delegate: Item {
                    id: hit
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === root.selected
                    readonly property bool groupStart: index === 0 || root.all[index - 1].kind !== modelData.kind
                    width: list.width
                    height: (groupStart ? 30 : 0) + row.height

                    Label {
                        visible: hit.groupStart
                        y: 8
                        role: "data"
                        tone: "faint"
                        text: hit.modelData.kind === "page" ? "PAGES" : "SETTINGS"
                    }
                    Item {
                        id: row
                        y: hit.groupStart ? 30 : 0
                        width: parent.width
                        height: Math.max(48, words.implicitHeight + Metrics.s3 * 2)
                        Rectangle {
                            anchors.fill: parent
                            radius: Metrics.radiusControl
                            color: hit.sel ? Theme.accentSoft : area.containsMouse ? Theme.hover : "transparent"
                        }
                        Rectangle {
                            visible: hit.sel
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 18
                            radius: 1.5
                            color: Theme.accent
                        }
                        Icon {
                            id: glyph
                            x: Metrics.s4
                            anchors.verticalCenter: parent.verticalCenter
                            name: hit.modelData.kind === "page" ? hit.modelData.item.icon : "adjustments"
                            size: 16
                            tone: hit.sel ? "accent" : "faint"
                        }
                        Column {
                            id: words
                            anchors.left: glyph.right
                            anchors.leftMargin: Metrics.s4
                            anchors.right: parent.right
                            anchors.rightMargin: Metrics.s4
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Label {
                                width: parent.width
                                role: "body"
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                text: hit.modelData.item.title
                            }
                            Label {
                                width: parent.width
                                role: "label"
                                tone: "faint"
                                elide: Text.ElideRight
                                text: {
                                    const it = hit.modelData.item;
                                    if (hit.modelData.kind === "page")
                                        return Routes.categoryOf(it.id).title;
                                    const where = Routes.categoryOf(it.route.id).title + "  ›  " + it.route.title + (it.group ? "  ›  " + it.group : "");
                                    return it.subtitle ? where + "  —  " + it.subtitle : where;
                                }
                            }
                        }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.chosen(hit.modelData)
                        }
                    }
                    // keep the selection in view as the keys move it
                    onSelChanged: {
                        if (!sel)
                            return;
                        const y0 = hit.mapToItem(list, 0, row.y).y + list.y;
                        if (y0 < flick.contentY + Metrics.s4)
                            flick.contentY = Math.max(0, y0 - Metrics.s6);
                        else if (y0 + row.height > flick.contentY + flick.height - Metrics.s4)
                            flick.contentY = Math.min(flick.contentHeight - flick.height, y0 + row.height - flick.height + Metrics.s6);
                    }
                }
            }
        }
    }
}
