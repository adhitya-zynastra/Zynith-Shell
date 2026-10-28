import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Components
import qs.Services

// Zynith Settings. Quiet Precision: the page is plain, legible and dense where it must be; depth is spent only
// where it orients you — the strata behind a page's name moving at their own rates as you scroll and as you go
// deeper or back, and pages arriving from the side you are travelling toward.
//
// Navigation is two levels: a category (the rail) and its pages. Every place has an address (`zynith-ui settings
// <page or category>`), a way back (the toolbar's back button, Alt+Left, Escape), and a breadcrumb. Search finds
// pages and individual settings, and opens a setting where it lives, marked. The layout follows the window: a full
// rail, a strip of glyphs, or (narrow) a drawer behind the menu button.
FloatingWindow {
    id: win

    title: "Zynith Settings"
    implicitWidth: 1080
    implicitHeight: 720
    // Settings is read, so it takes the material with restraint: Solid opaque; Glass and Blur a little denser than
    // the panels (never under 0.78). Behind it niri puts the wallpaper (Glass, xray) or the blurred desktop (Blur).
    readonly property real sheetAlpha: Material.solid ? 1 : Math.max(0.78, Material.fillAlpha + 0.12)
    color: "transparent"

    // ── where you are ───────────────────────────────────────────────────────
    property string category: "home"
    property string page: "home"
    property var history: []
    // the last move's direction: +1 deeper or sideways forward, -1 back (pages arrive from that side)
    property int travel: 0
    readonly property var cat: Routes.category(category) ?? Routes.categories[0]
    readonly property var pageSpec: page !== "" ? Routes.find(page) : null
    readonly property bool advanced: Config.settingsAdvanced
    readonly property bool canGoBack: history.length > 0 || category !== "home"
    // every change of place moves the page in (the loader alone would miss pages that share a component)
    onCategoryChanged: transition.restart()
    onPageChanged: transition.restart()

    function here(): var {
        return { category: category, page: page };
    }
    // go to a page or a category (an id from Routes); `quiet` keeps it out of the history (deep links)
    function go(id: string, quiet: bool): void {
        const to = Routes.resolve(id);
        if (to.category === category && to.page === page) {
            pageFlick.contentY = 0;
            return;
        }
        if (!quiet)
            history = history.concat([here()]).slice(-40);
        travel = depthOf(to) >= depthOf(here()) ? 1 : -1;
        focusTitle = "";
        category = to.category;
        page = to.page;
    }
    function depthOf(p: var): int {
        return p.category === "home" ? 0 : p.page === "" || Routes.category(p.category).pages.length === 1 ? 1 : 2;
    }
    // back along the way you came; with nowhere left, up a level
    function back(): void {
        let to;
        if (history.length > 0) {
            to = history[history.length - 1];
            history = history.slice(0, -1);
        } else if (category === "home") {
            return;
        } else if (page !== "" && Routes.category(category).pages.length > 1) {
            to = { category: category, page: "" };
        } else {
            to = { category: "home", page: "home" };
        }
        travel = -1;
        focusTitle = "";
        category = to.category;
        page = to.page;
    }

    // ── layout ──────────────────────────────────────────────────────────────
    readonly property string railMode: width >= 920 ? "full" : width >= 640 ? "compact" : "drawer"
    property bool drawerOpen: false
    onRailModeChanged: if (railMode !== "drawer")
        drawerOpen = false

    // ── search ──────────────────────────────────────────────────────────────
    property string query: ""
    readonly property bool searching: query.trim() !== ""
    readonly property var pageMatches: searching ? Routes.search(query).filter(r => advanced || !r.advanced) : []
    readonly property var settingMatches: query.trim().length >= 2 ? SettingsIndex.search(query) : []
    // a native setting found by search: its page shows it alone until the filter is cleared
    property string focusTitle: ""
    Component.onCompleted: {
        SettingsIndex.load();
        const start = Routes.resolve(Quickshell.env("ZYNITH_SETTINGS_ROUTE") || "home");
        category = start.category;
        page = start.page;
    }
    function openHit(hit: var): void {
        toolbarSearch.text = "";
        if (hit.kind === "page") {
            go(hit.item.id);
            return;
        }
        const s = hit.item;
        go(s.route.id);
        if (s.native) {
            focusTitle = s.title;
        } else {
            spotlight.target = s.anchor ?? s.title;
            spotlight.seek.restart();
        }
    }

    onClosed: Qt.quit()

    IpcHandler {
        target: "settings"
        function open(route: string): void {
            win.go(route, true);
        }
        function back(): void {
            win.back();
        }
        // where Settings stands (testing): the place, the layout, the search
        function state(): string {
            return JSON.stringify({ category: win.category, page: win.page, history: win.history.length, rail: win.railMode, drawer: win.drawerOpen, width: win.width, height: win.height, query: win.query, focus: win.focusedItem ? String(win.focusedItem) + (win.focusedItem.objectName ? "#" + win.focusedItem.objectName : "") : "", reduced: Motion.reduced, spotlight: spotlight.found });
        }
        // the whole current page, as an image of this window's own content only (for documentation)
        function capture(path: string): void {
            body.grabToImage(r => r.saveToFile(path));
        }
        function captureWindow(path: string): void {
            win.contentItem.grabToImage(r => r.saveToFile(path));
        }
        // what the search box would find (for testing): pages and settings, as JSON
        function search(text: string): string {
            toolbarSearch.text = text;
            return JSON.stringify({ pages: win.pageMatches.map(r => r.id), settings: win.settingMatches.map(h => h.title + " → " + h.route.id) });
        }
        function goTo(text: string, n: int): void {
            const hits = SettingsIndex.search(text);
            if (hits.length > n)
                win.openHit({ kind: "setting", item: hits[n] });
        }
        // scrolling diagnostics: the page's position and size, and since resetScroll the time the page first moved
        // (ms since the epoch) and its frame pacing while moving
        function scrollStats(): string {
            const f = win.scrollFrames.slice(1);
            const sorted = f.slice().sort((a, b) => a - b);
            return JSON.stringify({ route: win.page || win.category, contentY: Math.round(pageFlick.contentY), contentHeight: Math.round(pageFlick.contentHeight), height: Math.round(pageFlick.height), movedAt: win.scrollMovedAt, frames: f.length, meanMs: f.length ? Number((f.reduce((a, b) => a + b, 0) / f.length).toFixed(2)) : 0, p95Ms: f.length ? Number(sorted[Math.floor(f.length * 0.95)].toFixed(1)) : 0, worstMs: f.length ? Number(sorted[f.length - 1].toFixed(1)) : 0, over20: f.filter(d => d > 20).length });
        }
        function resetScroll(): void {
            win.scrollMovedAt = 0;
            win.scrollFrames = [];
        }
        function scrollTop(): void {
            pageFlick.contentY = 0;
        }
        function scrollBy(dy: int): void {
            pageFlick.contentY = Math.max(0, Math.min(pageFlick.contentHeight - pageFlick.height, pageFlick.contentY + dy));
        }
        // scrolls the page so a named control is in view (testing: before driving the pointer to it)
        function reveal(name: string): string {
            const it = win.findItem(pageLoader.item, i => i.objectName === name);
            if (!it || !it.visible)
                return "null";
            win.ensureVisible(it);
            return "ok";
        }
        // where a named control is, in window coordinates (testing: drive the real pointer to it)
        function rectOf(name: string): string {
            const it = win.findItem(win.contentItem, i => i.objectName === name);
            if (!it || !it.visible)
                return "null";
            const p = it.mapToItem(win.contentItem, 0, 0);
            return JSON.stringify({ x: Math.round(p.x), y: Math.round(p.y), w: Math.round(it.width), h: Math.round(it.height) });
        }
        // presses a named control as Enter would (testing: the logic, apart from where the pointer lands)
        function press(name: string): string {
            const it = win.findItem(win.contentItem, i => i.objectName === name);
            if (!it || !it.visible)
                return "null";
            if (it.press !== undefined)
                it.press();
            else
                it.clicked();
            return "ok";
        }
        function captureSidebar(path: string): void {
            rail.grabToImage(r => r.saveToFile(path));
        }
        // frame pacing of the last page change (testing: ms per frame while it moved)
        function transitionStats(): string {
            const f = win.transitionFrames.slice(1);
            const sorted = f.slice().sort((a, b) => a - b);
            return JSON.stringify({ frames: f.length, meanMs: f.length ? Number((f.reduce((a, b) => a + b, 0) / f.length).toFixed(2)) : 0, worstMs: f.length ? Number(sorted[f.length - 1].toFixed(1)) : 0, over20: f.filter(d => d > 20).length });
        }
    }

    // the first item under `root` (depth first) that `test` accepts
    function findItem(root: Item, test: var): Item {
        if (!root)
            return null;
        if (test(root))
            return root;
        for (const c of root.children) {
            const f = findItem(c, test);
            if (f)
                return f;
        }
        return null;
    }
    // scroll the page so `it` sits a third of the way down, unless it is already comfortably in view
    function ensureVisible(it: Item): void {
        const y = it.mapToItem(pageFlick.contentItem, 0, 0).y;
        if (y < pageFlick.contentY + 72 || y + it.height > pageFlick.contentY + pageFlick.height - 40)
            pageFlick.contentY = Math.max(0, Math.min(pageFlick.contentHeight - pageFlick.height, y - pageFlick.height / 3));
    }
    // the keyboard walks into a page: the page follows it
    readonly property Item focusedItem: backdrop.Window.activeFocusItem
    onFocusedItemChanged: {
        const it = focusedItem;
        if (it && it !== pageFlick && body.contains(body.mapFromItem(it, 0, 0)) && it.mapToItem(body, 0, 0).y > 0)
            ensureVisible(it);
    }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Theme.alpha(Theme.surface, win.sheetAlpha)
    }
    BlurRegion {
        window: win
        item: backdrop
    }

    // ── keys that work anywhere ─────────────────────────────────────────────
    Shortcut {
        sequences: [StandardKey.Find, "Ctrl+K"]
        onActivated: toolbarSearch.focusField()
    }
    Shortcut {
        sequences: ["Alt+Left", StandardKey.Back]
        onActivated: win.back()
    }
    Shortcut {
        sequence: "Escape"
        enabled: !toolbarSearch.editing
        onActivated: win.drawerOpen ? win.drawerOpen = false : win.back()
    }
    Shortcut {
        // "/" to search, while no text field has the keys
        sequence: "/"
        enabled: !(win.focusedItem && win.focusedItem.cursorPosition !== undefined)
        onActivated: toolbarSearch.focusField()
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton
        onClicked: win.back()
    }

    // ── the rail ────────────────────────────────────────────────────────────
    NavRail {
        id: rail
        visible: win.railMode !== "drawer"
        shell: win
        mode: win.railMode === "full" ? "full" : "compact"
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: visible ? implicitWidth : 0
    }

    // ── the content: toolbar over the scrolling page ────────────────────────
    Item {
        id: content
        anchors.left: rail.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        // the toolbar: menu (narrow), back, where you are, search
        Item {
            id: toolbar
            z: 3
            width: parent.width
            height: 56
            readonly property bool narrow: width < 560
            Rectangle {
                anchors.fill: parent
                color: Theme.alpha(Theme.surface, win.sheetAlpha)
                opacity: pageFlick.contentY > 4 || win.searching ? 1 : 0
                Behavior on opacity {
                    Anim {
                        role: "effects"
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Metrics.hairline
                    color: Theme.hairline
                }
            }
            Row {
                id: lead
                x: Metrics.s4
                anchors.verticalCenter: parent.verticalCenter
                spacing: Metrics.s1
                IconButton {
                    visible: win.railMode === "drawer"
                    icon: "menu-2"
                    tone: "muted"
                    Accessible.name: "Categories"
                    onClicked: win.drawerOpen = true
                }
                IconButton {
                    id: backButton
                    icon: "arrow-left"
                    tone: win.canGoBack ? "muted" : "faint"
                    opacity: win.canGoBack ? 1 : 0.4
                    Accessible.name: "Back"
                    onClicked: win.back()
                }
            }
            // Home › Category › Page: each step a way back up
            Row {
                id: crumbs
                anchors.left: lead.right
                anchors.leftMargin: Metrics.s3
                anchors.right: searchSlot.left
                anchors.rightMargin: Metrics.s4
                anchors.verticalCenter: parent.verticalCenter
                spacing: Metrics.s2
                clip: true
                readonly property var steps: {
                    const s = [{ id: "home", title: "Home" }];
                    if (win.category !== "home") {
                        s.push({ id: win.category, title: win.cat.title });
                        if (win.page !== "" && win.cat.pages.length > 1)
                            s.push({ id: win.page, title: win.pageSpec?.title ?? "" });
                    }
                    // narrow: only the last two steps
                    return toolbar.narrow ? s.slice(-2) : s;
                }
                Repeater {
                    model: crumbs.steps
                    delegate: Row {
                        id: crumb
                        required property var modelData
                        required property int index
                        readonly property bool last: index === crumbs.steps.length - 1
                        spacing: Metrics.s2
                        Icon {
                            visible: crumb.index > 0
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevron-right"
                            size: 12
                            tone: "faint"
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "label"
                            tone: crumb.last ? "ink" : crumbArea.containsMouse ? "accent" : "muted"
                            font.weight: crumb.last ? Font.DemiBold : Font.Normal
                            text: crumb.modelData.title
                            MouseArea {
                                id: crumbArea
                                anchors.fill: parent
                                anchors.margins: -4
                                enabled: !crumb.last
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.go(crumb.modelData.id === win.category ? (win.cat.pages.length > 1 ? win.category : "home") : crumb.modelData.id)
                            }
                        }
                    }
                }
            }
            Item {
                id: searchSlot
                anchors.right: parent.right
                anchors.rightMargin: Metrics.s4
                anchors.verticalCenter: parent.verticalCenter
                // narrow: a glyph until it is wanted, then the whole toolbar's width
                readonly property bool folded: toolbar.narrow && !toolbarSearch.editing && toolbarSearch.text === ""
                width: folded ? 34 : toolbar.narrow ? toolbar.width - lead.width - Metrics.s4 * 3 : Math.min(320, Math.max(220, toolbar.width * 0.34))
                height: 34
                Behavior on width {
                    Anim {
                        role: "spatialFast"
                    }
                }
                SearchField {
                    id: toolbarSearch
                    anchors.fill: parent
                    visible: !searchSlot.folded
                    placeholder: "Search settings  (Ctrl+F)"
                    onTextChanged: win.query = text
                    onMoved: d => results.move(d)
                    onAccepted: results.accept()
                    onEscaped: pageFlick.forceActiveFocus()
                    Accessible.name: "Search settings"
                }
                IconButton {
                    visible: searchSlot.folded
                    anchors.centerIn: parent
                    icon: "search"
                    tone: "muted"
                    Accessible.name: "Search settings"
                    onClicked: toolbarSearch.focusField()
                }
            }
        }

        Flickable {
            id: pageFlick
            anchors.fill: parent
            // search results take the page's place rather than lying over it
            visible: !win.searching
            contentHeight: body.height + Metrics.s7 * 2
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            activeFocusOnTab: false
            WheelScroll {
                flick: pageFlick
            }
            onContentYChanged: {
                if (win.scrollMovedAt === 0)
                    win.scrollMovedAt = Date.now();
                scrollActive.restart();
            }
            // the keyboard scrolls the page when nothing in it has the keys
            Keys.onPressed: event => {
                const page = pageFlick.height - 80;
                const to = { [Qt.Key_PageDown]: page, [Qt.Key_PageUp]: -page, [Qt.Key_Down]: 48, [Qt.Key_Up]: -48 }[event.key];
                if (to !== undefined) {
                    pageFlick.contentY = Math.max(0, Math.min(pageFlick.contentHeight - pageFlick.height, pageFlick.contentY + to));
                    event.accepted = true;
                } else if (event.key === Qt.Key_Home) {
                    pageFlick.contentY = 0;
                    event.accepted = true;
                } else if (event.key === Qt.Key_End) {
                    pageFlick.contentY = Math.max(0, pageFlick.contentHeight - pageFlick.height);
                    event.accepted = true;
                }
            }

            // the page: centred, never wider than reads well
            Column {
                id: body
                x: Math.max(Metrics.s5, (pageFlick.width - width) / 2) + slide
                y: toolbar.height
                width: Math.min(pageFlick.width - Metrics.s5 * 2, 900)
                spacing: Metrics.s6
                property real slide: 0

                PageHeader {
                    id: header
                    width: parent.width
                    seed: Routes.categories.findIndex(c => c.id === win.category) + 1
                    scroll: pageFlick.contentY
                    travel: transition.travel
                    eyebrow: win.category === "home" ? "" : String(Routes.categories.findIndex(c => c.id === win.category)).padStart(2, "0") + "  /  " + win.cat.title.toUpperCase()
                    title: win.category === "home" ? homeTitle : win.pageSpec && (win.cat.pages.length === 1 || win.page !== "") ? win.pageSpec.title : win.cat.title
                    blurb: win.category === "home" ? "Search for any setting, or start from a category." : win.page !== "" && win.cat.pages.length > 1 ? "" : win.cat.blurb
                    readonly property string homeTitle: {
                        const h = Time.now.getHours();
                        const greet = h < 5 ? "Still up" : h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening";
                        const first = About.displayName.split(/[\s.]+/).filter(p => p.length > 1)[0] ?? "";
                        return first ? greet + ", " + first : greet;
                    }
                    Avatar {
                        visible: win.category === "home"
                        width: visible ? 72 : 0
                        size: 72
                    }
                }
                // a setting reached by search on a native page: say which, and the way back to the whole page
                Chip {
                    visible: win.focusTitle !== ""
                    icon: "x"
                    text: "Showing “" + win.focusTitle + "” · show the whole page"
                    onClicked: win.focusTitle = ""
                }
                Loader {
                    id: pageLoader
                    width: parent.width
                    sourceComponent: win.page === "" || !win.pageSpec ? categoryPage : win.pageSpec.section ? nativePage : routePage
                }
            }

            // the found setting, marked where it sits (it scrolls with the page)
            Rectangle {
                id: spotlight
                property string target: ""
                property bool found: false
                property alias seek: seekTimer
                x: 0
                y: 0
                width: 0
                height: 0
                radius: Metrics.radiusControl
                color: Theme.accentSoft
                border.width: 2
                border.color: Theme.accent
                opacity: 0
                visible: opacity > 0
                function place(): bool {
                    const it = win.findItem(pageLoader.item, i => i.visible && (i.title === target || (i.text === target && i.width > 0)));
                    if (!it)
                        return false;
                    // a whole row when the match is a row's label
                    const row = it.title === target ? it : (it.parent && it.parent.parent ? it.parent.parent : it);
                    win.ensureVisible(row);
                    const p = row.mapToItem(pageFlick.contentItem, 0, 0);
                    x = p.x - Metrics.s2;
                    y = p.y - Metrics.s1;
                    width = row.width + Metrics.s2 * 2;
                    height = row.height + Metrics.s1 * 2;
                    return true;
                }
                Timer {
                    id: seekTimer
                    // the page may still be loading its parts: look a few times
                    interval: 60
                    repeat: true
                    property int tries: 0
                    onRunningChanged: if (running)
                        tries = 0
                    onTriggered: {
                        if (spotlight.place()) {
                            stop();
                            spotlight.found = true;
                            glow.restart();
                        } else if (++tries > 25) {
                            stop();
                            spotlight.found = false;
                        }
                    }
                }
                SequentialAnimation {
                    id: glow
                    NumberAnimation {
                        target: spotlight
                        property: "opacity"
                        to: 1
                        duration: Math.max(1, Motion.ms(180))
                    }
                    PauseAnimation {
                        duration: 1600
                    }
                    NumberAnimation {
                        target: spotlight
                        property: "opacity"
                        to: 0
                        duration: Math.max(1, Motion.ms(600))
                    }
                }
            }
        }

        // what search finds, over the page
        SearchResults {
            id: results
            anchors.fill: parent
            anchors.topMargin: toolbar.height
            visible: win.searching
            query: win.query
            pages: win.pageMatches
            settings: win.settingMatches
            loadingNative: SettingsIndex.loading
            onChosen: hit => win.openHit(hit)
        }
    }

    // a page arrives from the side you are travelling toward; the strata settle after it
    SequentialAnimation {
        id: transition
        property real travel: 0
        ScriptAction {
            script: {
                transition.travel = win.travel;
                body.slide = win.travel * 24 * (Motion.reduced ? 0 : 1);
                body.opacity = Motion.reduced ? 1 : 0;
                pageFlick.contentY = 0;
                win.transitionFrames = [];
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: body
                property: "slide"
                to: 0
                duration: Motion.enter
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.enterCurve
            }
            NumberAnimation {
                target: body
                property: "opacity"
                to: 1
                duration: Motion.contentIn
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.enterCurve
            }
            NumberAnimation {
                target: transition
                property: "travel"
                to: 0
                duration: Motion.spatialSlow
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.spatialSlowCurve
            }
        }
    }
    property var transitionFrames: []
    FrameAnimation {
        running: transition.running
        onTriggered: win.transitionFrames.push(frameTime * 1000)
    }

    property double scrollMovedAt: 0
    property var scrollFrames: []
    Timer {
        id: scrollActive
        interval: 120
    }
    FrameAnimation {
        running: scrollActive.running
        onTriggered: win.scrollFrames.push(frameTime * 1000)
    }

    // ── narrow: the rail as a drawer ────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha("#000000", 0.35)
        opacity: win.drawerOpen ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            Anim {
                role: "effects"
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: win.drawerOpen = false
        }
    }
    NavRail {
        id: drawer
        visible: win.railMode === "drawer" && x > -width
        shell: win
        mode: "full"
        floating: true
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.min(implicitWidth + 24, win.width - 56)
        x: win.drawerOpen ? 0 : -width - 8
        Behavior on x {
            Anim {
                role: "spatialFast"
            }
        }
        onNavigated: win.drawerOpen = false
    }

    // ── the last change, and the way back ──────────────────────────────────
    // Every setting changed here can be taken back: the bar names it for a few seconds after a change, and
    // Undo (or Ctrl+Z, outside a text field) puts the value before it back — one step per press, newest first.
    property string lastChange: ""
    property string undone: ""
    Connections {
        target: Config
        function onChanged(label: string): void {
            win.undone = "";
            win.lastChange = label;
            undoShown.restart();
        }
    }
    // on the Bars page, Undo and Redo are the bar editor's own (bar edits are whole-file writes of their own history)
    function undo(): void {
        if (win.page === "bars") {
            BarEdits.undo();
            return;
        }
        const label = Config.undo();
        if (label === "")
            return;
        win.undone = label;
        win.lastChange = "";
        undoShown.restart();
    }
    Shortcut {
        sequences: [StandardKey.Undo]
        onActivated: win.undo()
    }
    Shortcut {
        sequences: [StandardKey.Redo, "Ctrl+Y"]
        enabled: win.page === "bars"
        onActivated: BarEdits.redo()
    }
    Timer {
        id: undoShown
        interval: 10000
        onTriggered: {
            win.lastChange = "";
            win.undone = "";
        }
    }
    Rectangle {
        id: undoBar
        readonly property bool shown: win.lastChange !== "" || win.undone !== ""
        x: content.x + (content.width - width) / 2
        y: win.height - height - Metrics.s5 + (shown ? 0 : height + Metrics.s6)
        width: undoRow.implicitWidth + Metrics.s5 * 2
        height: 40
        radius: height / 2
        color: Theme.mix(Theme.surfaceHigh, Theme.base, 0.2)
        border.width: 1
        border.color: Theme.alpha(Theme.ink, 0.1)
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on y {
            NumberAnimation {
                duration: Motion.spatialFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.spatialFastCurve
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.focus
            }
        }
        Row {
            id: undoRow
            anchors.centerIn: parent
            spacing: Metrics.s4
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                text: win.undone !== "" ? "Put back: " + win.undone : "Changed: " + win.lastChange
            }
            Label {
                visible: win.lastChange !== "" && Config.history.length > 0
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                tone: "accent"
                text: "Undo"
                font.weight: Font.DemiBold
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.undo()
                }
            }
        }
    }

    // ── pages ───────────────────────────────────────────────────────────────
    // a category's own page: its pages, each with where it stands now
    Component {
        id: categoryPage
        CategoryPage {
            shell: win
        }
    }
    // a native section's own page
    Component {
        id: nativePage
        NativePage {
            route: win.pageSpec
            focusTitle: win.focusTitle
        }
    }
    // a Zynith page, and under it the native settings on the same subject
    Component {
        id: routePage
        Column {
            spacing: Metrics.s7
            Loader {
                width: parent.width
                active: win.focusTitle === ""
                visible: active
                sourceComponent: ({
                        home: homePage,
                        accounts: accountsPage,
                        audio: soundPage,
                        diagnostics: diagnosticsPage,
                        experience: experiencePage,
                        appearance: appearancePage,
                        animation: animationPage,
                        wallpaper: wallpaperPage,
                        lock: lockPage,
                        bars: barsPage,
                        control: controlPage,
                        widgets: widgetsPage,
                        osd: osdPage,
                        shell: shellPage,
                        launcher: launcherPage,
                        notifications: notificationsPage,
                        media: mediaPage,
                        surfaces: surfacesPage,
                        window: windowPage,
                        network: networkPage,
                        bluetooth: bluetoothPage,
                        plugins: pluginsPage,
                        displays: displaysPage,
                        about: aboutPage
                    })[win.page] ?? homePage
                onLoaded: {
                    // a page may send you to another (the native settings page to Zynith's own)
                    if (item.navigate !== undefined)
                        item.navigate.connect(r => win.go(r));
                }
            }
            Repeater {
                model: win.pageSpec?.native ?? []
                delegate: NativeBlock {
                    required property var modelData
                    width: parent.width
                    entry: modelData
                    query: win.focusTitle
                    advanced: win.advanced || win.focusTitle !== ""
                }
            }
        }
    }

    Component {
        id: homePage
        HomePage {
            shell: win
        }
    }
    Component {
        id: accountsPage
        AccountsPage {}
    }
    Component {
        id: soundPage
        SoundPage {}
    }
    Component {
        id: diagnosticsPage
        DiagnosticsPage {}
    }
    Component {
        id: displaysPage
        DisplaysPage {}
    }
    Component {
        id: experiencePage
        ExperiencePage {}
    }
    Component {
        id: appearancePage
        AppearancePage {}
    }
    Component {
        id: barsPage
        BarsPage {}
    }
    Component {
        id: windowPage
        WindowPage {}
    }
    Component {
        id: aboutPage
        AboutPage {}
    }
    Component {
        id: animationPage
        AnimationPage {}
    }
    Component {
        id: wallpaperPage
        WallpaperPage {}
    }
    Component {
        id: lockPage
        LockPage {}
    }
    Component {
        id: controlPage
        ControlPanelPage {}
    }
    Component {
        id: widgetsPage
        WidgetsPage {}
    }
    Component {
        id: osdPage
        OsdPage {}
    }
    Component {
        id: shellPage
        ShellSettingsPage {}
    }
    Component {
        id: launcherPage
        LauncherPage {}
    }
    Component {
        id: notificationsPage
        NotificationsPage {}
    }
    Component {
        id: mediaPage
        MediaPage {}
    }
    Component {
        id: surfacesPage
        SurfacesPage {}
    }
    Component {
        id: networkPage
        NetworkPage {}
    }
    Component {
        id: bluetoothPage
        BluetoothPage {}
    }
    Component {
        id: pluginsPage
        PluginsPage {}
    }
}
