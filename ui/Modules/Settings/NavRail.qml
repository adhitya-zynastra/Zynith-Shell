import QtQuick
import qs.Common
import qs.Components
import qs.Services

// The persistent navigation: who is signed in (to Accounts), the categories, and under the open one its pages.
// `full` names everything; `compact` is a strip of glyphs for a narrower window (the toolbar's breadcrumbs then
// carry the names). The current category is lit on its edge — Zynith's signal for "you are here". Up and Down
// move along it; Enter opens.
Rectangle {
    id: root

    required property var shell
    property string mode: "full"
    // over the page (the narrow window's drawer): opaque, so nothing under it reads through
    property bool floating: false
    readonly property bool full: mode === "full"
    signal navigated

    implicitWidth: full ? 256 : 68
    color: floating ? Theme.mix(Theme.surfaceLow, Theme.surface, 0.4) : Theme.alpha(Theme.surfaceLow, shell.sheetAlpha)

    function step(item: Item, forward: bool): void {
        const next = item.nextItemInFocusChain(forward);
        if (next && root.contains(root.mapFromItem(next, 0, 0)))
            next.forceActiveFocus(Qt.TabFocusReason);
    }
    function open(id: string): void {
        shell.go(id);
        navigated();
    }

    // the edge between the rail and the page
    Rectangle {
        anchors.right: parent.right
        width: Metrics.hairline
        height: parent.height
        color: Theme.hairline
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.topMargin: Metrics.s5
        anchors.bottomMargin: foot.height
        contentHeight: column.implicitHeight + Metrics.s5
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        WheelScroll {
            flick: flick
        }

        Column {
            id: column
            x: root.full ? Metrics.s4 : Metrics.s3
            width: root.width - x * 2
            spacing: 2

            // ── who: the account, as the login screen shows it ──
            Item {
                id: who
                width: parent.width
                height: root.full ? 60 : 52
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: "Your account: " + About.accountName
                Keys.onReturnPressed: root.open("accounts")
                Keys.onSpacePressed: root.open("accounts")
                Keys.onDownPressed: root.step(who, true)
                Rectangle {
                    anchors.fill: parent
                    radius: Metrics.radiusControl
                    color: whoArea.containsMouse ? Theme.hover : "transparent"
                    border.width: who.activeFocus ? 2 : 0
                    border.color: Theme.accent
                }
                Avatar {
                    id: face
                    x: root.full ? Metrics.s2 : (parent.width - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    size: root.full ? 40 : 36
                    source: About.avatar
                    name: About.accountName || About.user
                }
                Column {
                    visible: root.full
                    anchors.left: face.right
                    anchors.leftMargin: Metrics.s3
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Label {
                        width: parent.width
                        role: "body"
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        text: About.accountName || About.user
                    }
                    Label {
                        width: parent.width
                        role: "label"
                        tone: "faint"
                        elide: Text.ElideRight
                        text: "Zynith Settings"
                    }
                }
                MouseArea {
                    id: whoArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.open("accounts")
                }
            }
            Item {
                width: 1
                height: Metrics.s4
            }

            // ── the categories ──
            Repeater {
                model: Routes.categories
                delegate: Column {
                    id: entry
                    required property var modelData
                    required property int index
                    width: column.width
                    readonly property bool current: root.shell.category === modelData.id
                    // Advanced pages only with Advanced on, or the one you are on
                    readonly property var pages: Routes.pagesOf(modelData, true).filter(p => p.id !== "home" && (root.shell.advanced || !p.advanced || p.id === root.shell.page))

                    Item {
                        id: catItem
                        width: parent.width
                        height: 40
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: entry.modelData.title
                        Keys.onReturnPressed: root.open(entry.modelData.id)
                        Keys.onSpacePressed: root.open(entry.modelData.id)
                        Keys.onUpPressed: root.step(catItem, false)
                        Keys.onDownPressed: root.step(catItem, true)

                        Rectangle {
                            anchors.fill: parent
                            radius: Metrics.radiusControl
                            color: entry.current ? Theme.accentSoft : catArea.containsMouse ? Theme.hover : "transparent"
                            Behavior on color {
                                ColorAnim {}
                            }
                            border.width: catItem.activeFocus ? 2 : 0
                            border.color: Theme.accent
                        }
                        // the signal: light on the leading edge of where you are
                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: entry.current ? 18 : 0
                            radius: 1.5
                            color: Theme.accent
                            Behavior on height {
                                Anim {
                                    role: "spatialFast"
                                }
                            }
                        }
                        Icon {
                            id: catIcon
                            x: root.full ? Metrics.s4 : (parent.width - width) / 2
                            anchors.verticalCenter: parent.verticalCenter
                            name: entry.modelData.icon
                            size: 18
                            tone: entry.current ? "accent" : "muted"
                        }
                        Label {
                            visible: root.full
                            anchors.left: catIcon.right
                            anchors.leftMargin: Metrics.s3
                            anchors.right: parent.right
                            anchors.rightMargin: Metrics.s3
                            anchors.verticalCenter: parent.verticalCenter
                            role: "body"
                            font.weight: entry.current ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                            text: entry.modelData.title
                        }
                        MouseArea {
                            id: catArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.open(entry.modelData.id)
                        }
                    }

                    // the open category's pages, when there is more than one
                    Column {
                        visible: root.full && entry.current && entry.pages.length > 1
                        width: parent.width
                        topPadding: 2
                        bottomPadding: Metrics.s2
                        Repeater {
                            model: parent.visible ? entry.pages : []
                            delegate: Item {
                                id: pageItem
                                required property var modelData
                                readonly property bool here: root.shell.page === modelData.id
                                width: parent.width
                                height: 32
                                activeFocusOnTab: true
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.title
                                Keys.onReturnPressed: root.open(modelData.id)
                                Keys.onSpacePressed: root.open(modelData.id)
                                Keys.onUpPressed: root.step(pageItem, false)
                                Keys.onDownPressed: root.step(pageItem, true)
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.leftMargin: Metrics.s6 + Metrics.s2
                                    radius: Metrics.radiusControl
                                    color: pageArea.containsMouse ? Theme.hover : "transparent"
                                    border.width: pageItem.activeFocus ? 2 : 0
                                    border.color: Theme.accent
                                }
                                Rectangle {
                                    x: Metrics.s6 + 1
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 1
                                    height: parent.height
                                    color: pageItem.here ? Theme.accent : Theme.hairline
                                }
                                Label {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Metrics.s6 + Metrics.s4
                                    anchors.right: parent.right
                                    anchors.rightMargin: Metrics.s3
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "label"
                                    tone: pageItem.here ? "ink" : "muted"
                                    font.weight: pageItem.here ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                    text: pageItem.modelData.title
                                }
                                MouseArea {
                                    id: pageArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.open(pageItem.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── the foot: the Advanced gate ──
    Item {
        id: foot
        anchors.bottom: parent.bottom
        width: parent.width
        height: 56
        Rectangle {
            x: Metrics.s4
            width: parent.width - Metrics.s4 * 2
            height: Metrics.hairline
            color: Theme.hairline
        }
        Label {
            visible: root.full
            anchors.left: parent.left
            anchors.leftMargin: Metrics.s5
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            tone: "muted"
            text: "Advanced settings"
        }
        Toggle {
            anchors.right: root.full ? parent.right : undefined
            anchors.rightMargin: Metrics.s5
            anchors.horizontalCenter: root.full ? undefined : parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            checked: root.shell.advanced
            Accessible.name: "Advanced settings"
            onToggled: Config.setSettingsAdvanced(!root.shell.advanced)
        }
    }
}
