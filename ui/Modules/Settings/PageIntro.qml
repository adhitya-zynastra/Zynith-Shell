import QtQuick
import qs.Common
import qs.Components

// A page's lead line under the window's page header: what the page is for, or where it stands now. The page
// header above already names the page, so `title` is kept only for the pages that set it.
Item {
    id: root

    property string title: ""
    property string caption: ""
    default property alias trailing: trail.data

    width: parent ? parent.width : 400
    implicitHeight: caption !== "" || trail.children.length > 0 ? Math.max(lead.implicitHeight, trail.childrenRect.height) : 0
    visible: implicitHeight > 0

    Label {
        id: lead
        anchors.left: parent.left
        anchors.right: trail.left
        anchors.rightMargin: trail.children.length > 0 ? Metrics.s4 : 0
        anchors.verticalCenter: parent.verticalCenter
        role: "body"
        tone: "muted"
        wrapMode: Text.WordWrap
        text: root.caption
    }
    Row {
        id: trail
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Metrics.s2
    }
}
