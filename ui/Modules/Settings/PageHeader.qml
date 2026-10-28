import QtQuick
import qs.Common
import qs.Components

// The head of a page: where it sits (its category, indexed), its name in the display voice, one line on what it
// is for, and the strata behind it. It scrolls with the page; the window's toolbar takes over its name once it
// has gone (`collapsed`).
Item {
    id: root

    property string eyebrow: ""
    property string title: ""
    property string blurb: ""
    property int seed: 1
    // the page's scroll position and the last move's direction (deeper +1, back -1): the strata's parallax
    property real scroll: 0
    property real travel: 0
    // a person, a picture: whatever a page puts beside its name (Home: the account)
    default property alias aside: asideSlot.data
    readonly property bool collapsed: scroll > height - 24
    readonly property real textWidth: Math.max(titleText.implicitWidth, blurbText.visible ? Math.min(blurbText.implicitWidth, 560) : 0, eyebrowText.implicitWidth)

    implicitHeight: Math.max(blurb !== "" || asideSlot.width > 0 ? 152 : 112, words.implicitHeight + Metrics.s6 * 2)

    Strata {
        id: strata
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        // beside the words, never under them: the room the title and its line leave
        width: Math.min(520, Math.max(0, parent.width - textWidth - asideSlot.width - Metrics.s7))
        visible: width >= 140
        seed: root.seed
        scroll: root.scroll
        travel: root.travel
        opacity: Math.max(0, 1 - root.scroll / root.height)
    }

    Row {
        id: words
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Metrics.s5
        Item {
            id: asideSlot
            width: childrenRect.width
            height: childrenRect.height
            anchors.verticalCenter: parent.verticalCenter
        }
        Column {
            width: parent.width - (asideSlot.width > 0 ? asideSlot.width + parent.spacing : 0)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Metrics.s2
            Label {
                id: eyebrowText
                visible: root.eyebrow !== ""
                role: "data"
                tone: "accent"
                text: root.eyebrow
            }
            Text {
                id: titleText
                width: parent.width
                text: root.title
                color: Theme.ink
                font.family: Type.display
                font.pixelSize: Type.display2
                font.weight: Font.Medium
                font.letterSpacing: -0.5
                wrapMode: Text.WordWrap
                Accessible.role: Accessible.Heading
                Accessible.name: root.title
            }
            Label {
                id: blurbText
                visible: root.blurb !== ""
                width: Math.min(parent.width, 560)
                role: "body"
                tone: "muted"
                wrapMode: Text.WordWrap
                text: root.blurb
            }
        }
    }
}
