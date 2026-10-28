import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Components
import qs.Services
import Zynith.Native

// Your account's name and picture — the ones the login screen shows, kept by the system (AccountsService), changed
// here through it and polkit. A change is shown as saved only after the system has taken it and reading the account
// back shows it; otherwise the page says what happened. The username, password and sign-in are not changed here.
// Apart from that: a nickname Zynith alone uses to greet you.
// search: Full name | Your account's name, shown on the login screen | Full name
// search: Account picture | Your account's picture, shown on the login screen | Choose picture…
// search: Remove account picture | Take the picture off your account | Remove picture
// search: Name Zynith greets you by | A nickname for Zynith only | Name Zynith greets you by
Column {
    id: root

    spacing: Metrics.s5

    // the last answer for each kind of change, from Account.finished
    property string nameStatus: "idle"
    property string nameMessage: ""
    property string pictureStatus: "idle"
    property string pictureMessage: ""
    // a picture chosen and checked, waiting for "Use this picture"
    property string candidate: ""
    property bool removeArmed: false

    readonly property bool usable: Account.available
    readonly property string legacy: About.legacyAvatar

    Connections {
        target: Account
        function onFinished(operation: string, ok: bool, message: string): void {
            if (operation === "name") {
                root.nameStatus = ok ? "ok" : "error";
                root.nameMessage = ok ? "Saved to your account. The login screen shows it from the next time it appears." : message;
                if (ok)
                    nameField.text = Account.realName;
            } else {
                root.pictureStatus = ok ? "ok" : "error";
                root.pictureMessage = ok ? (Account.iconUrl !== "" ? "Saved to your account. The login screen shows it from the next time it appears." : "Your account has no picture now.") : message;
                if (ok) {
                    root.candidate = "";
                    // the picture now lives with the account: a Zynith-only picture from before would hide it
                    if (root.legacy !== "")
                        Config.setProfile("avatar", "");
                }
            }
        }
    }

    // a new action starts clean: the other one's old error is no longer news
    function clearStale(): void {
        if (nameStatus === "error")
            nameStatus = "idle";
        if (pictureStatus === "error")
            pictureStatus = "idle";
    }
    function saveName(): void {
        clearStale();
        const problem = Account.setRealName(nameField.text);
        if (problem !== "") {
            nameStatus = "error";
            nameMessage = problem;
            return;
        }
        nameStatus = "busy";
        nameMessage = "Saving to your account… your system may ask for your password.";
    }
    function choose(path: string): void {
        clearStale();
        const p = path.startsWith("file://") ? decodeURIComponent(path.slice(7)) : path;
        const problem = Account.checkImage(p);
        if (problem !== "") {
            candidate = "";
            pictureStatus = "error";
            pictureMessage = problem;
            return;
        }
        candidate = p;
        pictureStatus = "idle";
    }
    function usePicture(path: string): void {
        clearStale();
        const problem = Account.setPicture(path);
        if (problem !== "") {
            pictureStatus = "error";
            pictureMessage = problem;
            return;
        }
        pictureStatus = "busy";
        pictureMessage = "Saving to your account… your system may ask for your password.";
    }
    function removePicture(): void {
        removeArmed = false;
        clearStale();
        const problem = Account.removePicture();
        if (problem !== "") {
            pictureStatus = "error";
            pictureMessage = problem;
            return;
        }
        pictureStatus = "busy";
        pictureMessage = "Removing the picture from your account…";
    }

    // the file chooser: a separate program, so Settings never reads a folder you did not pick from
    Process {
        id: chooser
        command: ["zenity", "--file-selection", "--title=Choose a picture for your account", "--file-filter=Pictures | *.png *.jpg *.jpeg *.webp *.gif *.bmp *.tif *.tiff *.avif *.PNG *.JPG *.JPEG"]
        stdout: StdioCollector {
            id: chosen
        }
        stderr: StdioCollector {
            id: chooserErrors
        }
        // 0: a file was chosen; 1: cancelled (nothing changes); anything else: the chooser itself failed
        onExited: (code, status) => {
            if (code === 0 && chosen.text.trim() !== "")
                root.choose(chosen.text.trim());
            else if (code !== 1) {
                root.pictureStatus = "error";
                root.pictureMessage = "The file chooser did not open" + (chooserErrors.text.trim() ? ": " + chooserErrors.text.trim().split("\n").pop() : " (exit " + code + ").");
            }
        }
    }

    // ── the account service is not there: say so, change nothing ──
    Rectangle {
        visible: Account.state === "unavailable"
        width: parent.width
        height: missing.implicitHeight + Metrics.s5 * 2
        radius: Metrics.radiusPlate
        color: Theme.alpha(Theme.danger, 0.10)
        border.width: 1
        border.color: Theme.alpha(Theme.danger, 0.4)
        Column {
            id: missing
            x: Metrics.s5
            y: Metrics.s5
            width: parent.width - Metrics.s5 * 2
            spacing: Metrics.s2
            Label {
                role: "body"
                font.weight: Font.DemiBold
                text: "Your name and picture can't be changed from here"
            }
            Label {
                width: parent.width
                role: "label"
                tone: "muted"
                wrapMode: Text.WordWrap
                text: Account.unavailableReason + " Zynith changes them only through the system's account service, so the login screen and every app agree; without it, nothing is changed."
            }
            ActionButton {
                icon: "refresh"
                text: "Try again"
                onClicked: Account.refresh()
            }
        }
    }

    // ── a picture Zynith alone showed, from before ──
    Rectangle {
        visible: root.legacy !== "" && root.usable
        width: parent.width
        height: legacyCol.implicitHeight + Metrics.s5 * 2
        radius: Metrics.radiusPlate
        color: Theme.accentSoft
        Row {
            x: Metrics.s5
            y: Metrics.s5
            width: parent.width - Metrics.s5 * 2
            spacing: Metrics.s4
            Avatar {
                size: 44
                source: About.avatar
                name: About.accountName
            }
            Column {
                id: legacyCol
                width: parent.width - 44 - Metrics.s4
                spacing: Metrics.s2
                Label {
                    width: parent.width
                    role: "body"
                    font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                    text: "Zynith is showing a picture of its own, not your account's"
                }
                Label {
                    width: parent.width
                    role: "label"
                    tone: "muted"
                    wrapMode: Text.WordWrap
                    text: "It was set in an earlier version, which kept pictures in Zynith only — so the login screen never showed it."
                }
                Flow {
                    width: parent.width
                    spacing: Metrics.s2
                    ActionButton {
                        icon: "check"
                        text: "Make it my account picture"
                        primary: true
                        onClicked: root.usePicture(root.legacy.replace(/^file:\/\//, ""))
                    }
                    ActionButton {
                        icon: "x"
                        text: "Show my account picture instead"
                        onClicked: Config.setProfile("avatar", "")
                    }
                }
            }
        }
    }

    // ── the account: picture and name ──
    Card {
        width: parent.width
        caption: "YOUR ACCOUNT"
        opacity: root.usable ? 1 : 0.55
        enabled: root.usable

        Item {
            width: parent.width
            // side by side, or (narrow) the name under the picture
            readonly property bool stacked: width < 560
            height: stacked ? pictureCol.implicitHeight + Metrics.s5 + nameCol.implicitHeight : Math.max(pictureCol.implicitHeight, nameCol.implicitHeight)

            Column {
                id: pictureCol
                width: 168
                spacing: Metrics.s3
                // the picture as it is now, or the one chosen, waiting
                Item {
                    width: 120
                    height: 120
                    anchors.horizontalCenter: parent.horizontalCenter
                    Avatar {
                        anchors.fill: parent
                        size: 120
                        source: root.candidate !== "" ? "file://" + root.candidate : Account.iconUrl
                        name: Account.realName || Account.userName
                    }
                    Rectangle {
                        visible: root.candidate !== ""
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.accent
                    }
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "label"
                    tone: root.candidate !== "" ? "accent" : "faint"
                    text: root.candidate !== "" ? "Preview — not saved yet" : Account.iconUrl !== "" ? "Your picture" : "No picture"
                }
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Metrics.s2
                    // choosing, then confirming
                    ActionButton {
                        visible: root.candidate === ""
                        objectName: "choosePicture"
                        icon: "photo"
                        text: "Choose picture…"
                        onClicked: {
                            root.pictureStatus = "idle";
                            chooser.running = true;
                        }
                    }
                    ActionButton {
                        visible: root.candidate !== ""
                        objectName: "usePicture"
                        icon: "check"
                        text: "Use this picture"
                        primary: true
                        onClicked: root.usePicture(root.candidate)
                    }
                    ActionButton {
                        visible: root.candidate !== ""
                        icon: "x"
                        text: "Cancel"
                        onClicked: {
                            root.candidate = "";
                            root.pictureStatus = "idle";
                        }
                    }
                    // removing asks twice
                    ActionButton {
                        visible: root.candidate === "" && Account.iconUrl !== ""
                        icon: "trash"
                        text: root.removeArmed ? "Remove — are you sure?" : "Remove picture"
                        danger: true
                        onClicked: root.removeArmed ? root.removePicture() : root.removeArmed = true
                    }
                }
            }

            Column {
                id: nameCol
                x: parent.stacked ? 0 : pictureCol.width + Metrics.s6
                y: parent.stacked ? pictureCol.implicitHeight + Metrics.s5 : 0
                width: parent.stacked ? parent.width : parent.width - x
                spacing: Metrics.s3

                Label {
                    role: "body"
                    font.weight: Font.Medium
                    text: "Full name"
                }
                Label {
                    width: parent.width
                    role: "label"
                    tone: "faint"
                    wrapMode: Text.WordWrap
                    text: "How the login screen, the lock screen and other apps name you."
                }
                TextEntry {
                    id: nameField
                    objectName: "fullName"
                    width: Math.min(parent.width, 420)
                    placeholder: "Your full name"
                    text: Account.realName
                    problem: text !== Account.realName ? Account.checkName(text) : ""
                    onCommitted: if (saveButton.ready)
                        root.saveName()
                    Connections {
                        target: Account
                        // the account changed elsewhere while the field was untouched: show the new name
                        function onAccountChanged(): void {
                            if (!nameField.editing && root.nameStatus !== "busy")
                                nameField.text = Account.realName;
                        }
                    }
                }
                Label {
                    visible: nameField.problem !== ""
                    width: parent.width
                    role: "label"
                    tone: "danger"
                    wrapMode: Text.WordWrap
                    text: nameField.problem
                }
                Row {
                    spacing: Metrics.s2
                    ActionButton {
                        id: saveButton
                        objectName: "saveName"
                        ready: nameField.text.trim() !== Account.realName && nameField.problem === "" && !Account.busy
                        hint: Account.busy ? "A change is still being saved" : "Nothing to save yet"
                        icon: "check"
                        text: "Save name"
                        primary: true
                        onClicked: root.saveName()
                    }
                    ActionButton {
                        visible: nameField.text !== Account.realName
                        icon: "arrow-back-up"
                        text: "Revert"
                        onClicked: {
                            nameField.text = Account.realName;
                            root.nameStatus = "idle";
                        }
                    }
                }
                StatusLine {
                    width: parent.width
                    status: root.nameStatus
                    text: root.nameMessage
                    actionText: "Try again"
                    onAction: root.saveName()
                }
                StatusLine {
                    width: parent.width
                    status: root.pictureStatus
                    text: root.pictureMessage
                    actionText: root.candidate !== "" ? "Try again" : ""
                    onAction: root.usePicture(root.candidate)
                }

                Rectangle {
                    width: parent.width
                    height: Metrics.hairline
                    color: Theme.hairline
                }
                // what this page never changes
                Row {
                    spacing: Metrics.s3
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "data"
                        tone: "faint"
                        text: "USERNAME"
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "body"
                        font.family: Type.mono
                        text: Account.userName || About.user
                    }
                }
                Label {
                    width: parent.width
                    role: "label"
                    tone: "faint"
                    wrapMode: Text.WordWrap
                    text: "Your username, password and how you sign in are not changed here. Name and picture go through your system's account service (AccountsService), which may ask for your password."
                }
            }
        }
    }

    // ── Zynith only ──
    Card {
        width: parent.width
        caption: "IN ZYNITH ONLY"
        Label {
            width: parent.width
            role: "body"
            font.weight: Font.Medium
            text: "Name Zynith greets you by"
        }
        Label {
            width: parent.width
            role: "label"
            tone: "faint"
            wrapMode: Text.WordWrap
            text: "A nickname for Settings and the Control Panel. Your account and the login screen keep your full name. Empty: your full name."
        }
        Row {
            spacing: Metrics.s2
            TextEntry {
                id: nickField
                objectName: "nickname"
                width: Math.min(root.width - Metrics.s5 * 2 - clearNick.width - Metrics.s2, 320)
                placeholder: Account.realName || About.user
                text: About.nickname
                onCommitted: t => Config.setProfile("name", t.trim())
                onEditingChanged: if (!editing && text.trim() !== About.nickname)
                    Config.setProfile("name", text.trim())
            }
            ActionButton {
                id: clearNick
                visible: About.nickname !== ""
                anchors.verticalCenter: parent.verticalCenter
                icon: "x"
                text: "Use full name"
                onClicked: {
                    nickField.text = "";
                    Config.setProfile("name", "");
                }
            }
        }
    }
}
