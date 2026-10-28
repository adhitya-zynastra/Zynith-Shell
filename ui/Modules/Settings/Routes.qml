pragma Singleton

import QtQuick
import Quickshell

// The Settings map as data: the sidebar, search and deep links (`zynith-ui settings <route>`) all read it.
//
// Every one of the native shell's settings has a place here, as the native Settings window had them:
// a Zynith page carries the native settings of its subject under it (`native`: a registry section, or some of
// its groups; `owner` names the [surfaces] key whose native surface those settings shape, shown folded and
// marked while Zynith draws that surface), and every other native section is a page of its own (`section`).
Singleton {
    // The categories, in the rail's order. A category lists its pages (the first opens a deep link to the
    // category when it has only one); pages marked `advanced` show once "Advanced settings" is on, and search
    // finds them regardless.
    readonly property var categories: [
        { id: "home", title: "Home", icon: "layout-grid", blurb: "Your desktop at a glance.", pages: ["home"] },
        { id: "personalization", title: "Personalization", icon: "palette", blurb: "How Zynith looks: surfaces, colour, wallpaper and motion.",
            pages: ["appearance", "wallpaper", "animation", "lock", "native:templates"] },
        { id: "desktop", title: "Desktop & Layout", icon: "layout-dashboard", blurb: "Bars, panels, widgets, the launcher and how windows tile.",
            pages: ["bars", "control", "widgets", "launcher", "osd", "window", "native:corners", "native:dock", "native:panels", "native:screenshot"] },
        { id: "notifications", title: "Notifications", icon: "bell", blurb: "Popups, the notification centre, sounds and do not disturb.", pages: ["notifications"] },
        { id: "sound", title: "Sound", icon: "volume", blurb: "Speakers and microphones, app volumes, players and the visualizer.", pages: ["audio", "media"] },
        { id: "connectivity", title: "Connectivity", icon: "wifi", blurb: "Wi‑Fi, Bluetooth and what Zynith may reach on the network.", pages: ["network", "bluetooth", "native:security"] },
        { id: "devices", title: "Devices & Displays", icon: "device-desktop", blurb: "Screens, keyboard shortcuts, night light and brightness.",
            pages: ["displays", "native:keybinds", "native:location", "native:services"] },
        { id: "power", title: "Power & Performance", icon: "bolt", blurb: "Battery, idle and sleep, and how much the desktop spends.", pages: ["experience", "native:power", "native:system"] },
        { id: "accounts", title: "Accounts", icon: "user", blurb: "Your name and picture, as the login screen shows them.", pages: ["accounts"] },
        { id: "system", title: "About & Diagnostics", icon: "info-circle", blurb: "Versions, health, and the shell's own switches.",
            pages: ["about", "diagnostics", "surfaces", "plugins", "native:hooks", "native:shell", "shell"] }
    ]

    // native: the native shell's settings on the page's subject — `title` names them for a person, `owner` marks
    // those shaping a native surface Zynith draws instead (shown only with Advanced on: they change nothing
    // while Zynith draws it), `advanced` keeps a block for Advanced, `exclude` drops settings a Zynith control
    // on the same page already owns
    readonly property var routes: [
        { id: "home", title: "Home", icon: "layout-grid", keywords: "overview start summary" },
        { id: "accounts", title: "Your account", icon: "user", keywords: "account profile picture avatar photo name full name real name login screen greeter nickname user" },
        { id: "audio", title: "Output & input", icon: "volume", keywords: "sound audio volume speakers headphones microphone mic input output device apps mixer mute" },
        { id: "diagnostics", title: "Diagnostics", icon: "activity", keywords: "diagnostics logs frame pacing performance memory troubleshooting report health services status" },

        { id: "network", title: "Wi‑Fi", icon: "wifi", keywords: "network wireless" },
        { id: "bluetooth", title: "Bluetooth", icon: "bluetooth", keywords: "devices pairing" },

        { id: "appearance", title: "Appearance", icon: "adjustments-horizontal", keywords: "theme colours palette tint accent glass blur border radius contrast text size font scale dark light",
            native: [{ section: "appearance", title: "Light, dark and the wallpaper palette" }, { section: "personalization", groups: ["Glass"], title: "Glass on the lock screen and session menu", advanced: true }] },
        { id: "wallpaper", title: "Wallpaper", icon: "photo", keywords: "live poster overview folder transition monitors automation directories",
            native: [{ section: "wallpaper", title: "Wallpapers, transitions and rotation" }, { section: "personalization", groups: ["Wallpaper Browser"], owner: "wallpaper" }] },
        { id: "animation", title: "Animations", icon: "sparkles", keywords: "motion speed easing reduced window animations niri",
            native: [{ section: "personalization", groups: ["Motion"], title: "Window animations", exclude: ["shell.animation.enabled", "shell.animation.speed"] }] },
        { id: "bars", title: "Bars", icon: "layers-intersect", keywords: "bar edge anchor widgets autohide smart capsule",
            native: [{ section: "bar", owner: "bar" }] },
        { id: "widgets", title: "Desktop widgets", icon: "layout-dashboard", keywords: "desktop widgets clock editor place grid",
            native: [{ section: "desktop", groups: ["Widgets"], owner: "desktop_widgets" }] },
        { id: "control", title: "Control Panel", icon: "adjustments-horizontal", keywords: "modules quick settings control center dashboard",
            native: [{ section: "control-center", owner: "control_center" }, { section: "personalization", groups: ["Control Center"], owner: "control_center" }] },
        { id: "notifications", title: "Notifications", icon: "bell", keywords: "popups dnd sound grouping location toasts history filtering sounds",
            native: [{ section: "personalization", groups: ["Sounds"], title: "Sounds" }, { section: "notifications", owner: "notifications" }, { section: "personalization", groups: ["Notifications"], owner: "notifications" }] },
        { id: "osd", title: "On-screen display", icon: "message", keywords: "osd volume brightness popup card kinds",
            native: [{ section: "osd", owner: "osd" }, { section: "personalization", groups: ["OSD"], owner: "osd" }] },
        { id: "launcher", title: "Launcher", icon: "search", keywords: "apps search position density providers calculator emoji",
            native: [{ section: "launcher", groups: ["Providers"], title: "What the launcher searches" }, { section: "launcher", groups: ["Launcher"], owner: "launcher" }, { section: "personalization", groups: ["Launcher"], owner: "launcher" }] },
        { id: "lock", title: "Lock screen", icon: "lock", keywords: "lock redaction authentication password",
            native: [{ section: "security", groups: ["Lock Screen", "Authentication"], title: "Lock screen and sign-in" }] },
        { id: "media", title: "Media", icon: "music", keywords: "visualizer spectrum player lyrics",
            native: [{ section: "services", groups: ["Media", "Audio"], title: "Players and audio" }] },

        { id: "window", title: "Window behaviour", icon: "device-desktop", keywords: "scrolling tiling columns niri layout overview backdrop",
            native: [{ section: "niri", title: "niri" }] },
        { id: "native:keybinds", title: "Keyboard shortcuts", icon: "keyboard", keywords: "shortcuts keys bindings", section: "keybinds" },

        { id: "displays", title: "Displays", icon: "device-desktop", keywords: "display monitor screen output orientation rotate rotation portrait landscape flip transform" },
        { id: "experience", title: "Performance", icon: "gauge", keywords: "performance efficiency battery power saver visualizer previews background reduce motion" },
        { id: "native:power", title: "Power & idle", icon: "power", keywords: "session panel idle suspend lock timeout", section: "power" },
        { id: "native:location", title: "Location, weather & night light", icon: "map-pin", keywords: "location weather night light units city", section: "location" },
        { id: "about", title: "About Zynith", icon: "info-circle", keywords: "version hardware kernel quickshell niri" },

        // behind "Advanced settings"
        { id: "native:templates", title: "Theme templates", icon: "palette", advanced: true, keywords: "matugen templates gtk qt community built-in", section: "templates" },
        { id: "native:corners", title: "Screen & hot corners", icon: "layout-sidebar-right", advanced: true, keywords: "hot corners screen corners rounded actions", section: "desktop", groups: ["Screen Corners", "Hot Corners"] },
        { id: "native:dock", title: "Dock", icon: "layout-bottombar", advanced: true, keywords: "dock pinned apps magnification autohide", section: "dock" },
        { id: "native:panels", title: "Native panels", icon: "layout-sidebar", advanced: true, keywords: "clipboard polkit panel wallpaper panel effects", section: "panels" },
        { id: "native:screenshot", title: "Screenshots", icon: "screenshot", advanced: true, keywords: "screenshot capture annotation output region", section: "screenshot" },
        { id: "surfaces", title: "Zynith or native surfaces", icon: "layers-intersect", advanced: true, keywords: "native surfaces rollback owner zynith ui" },
        { id: "native:shell", title: "Shell", icon: "settings", advanced: true, keywords: "general keyboard layout clipboard window switcher", section: "shell" },
        { id: "native:system", title: "System monitor & battery", icon: "cpu", advanced: true, keywords: "battery screen time poll intervals thresholds monitor", section: "system" },
        { id: "native:services", title: "Calendar & brightness", icon: "calendar", advanced: true, keywords: "calendar brightness ddc services", section: "services", groups: ["Calendar", "Brightness"] },
        { id: "native:security", title: "Privacy & security", icon: "shield", advanced: true, keywords: "network privacy security", section: "security", groups: ["Network", "Privacy"] },
        { id: "native:hooks", title: "Hooks", icon: "terminal-2", advanced: true, keywords: "hooks lifecycle theme network power commands", section: "hooks" },
        { id: "plugins", title: "Plugins", icon: "apps", advanced: true, keywords: "luau capabilities permissions" },
        { id: "shell", title: "Every native setting", icon: "list", advanced: true, keywords: "native zynith-shell every setting registry all shell settings" }
    ]

    function find(id: string): var {
        return routes.find(r => r.id === id) ?? routes[0];
    }
    function category(id: string): var {
        return categories.find(c => c.id === id) ?? null;
    }
    // the category a page lives in
    function categoryOf(pageId: string): var {
        return categories.find(c => c.pages.includes(pageId)) ?? categories[0];
    }
    // the pages a category shows, Advanced ones only when asked for
    function pagesOf(cat: var, advanced: bool): var {
        return (cat?.pages ?? []).map(id => find(id)).filter(r => advanced || !r.advanced);
    }
    // a deep link (`zynith-ui settings <id>`): a page, a category, or a category with one page (that page)
    function resolve(id: string): var {
        const page = routes.find(r => r.id === id);
        if (page)
            return { category: categoryOf(page.id).id, page: page.id };
        const cat = category(id);
        if (cat)
            return { category: cat.id, page: cat.pages.length === 1 ? cat.pages[0] : "" };
        return { category: "home", page: "home" };
    }
    // where a native setting lives: the route that shows its section and group
    function routeFor(section: string, group: string): var {
        for (const r of routes) {
            if (r.section === section && (!(r.groups?.length > 0) || r.groups.includes(group)))
                return r;
            for (const n of (r.native ?? []))
                if (n.section === section && (!(n.groups?.length > 0) || n.groups.includes(group)))
                    return r;
        }
        return find("shell");
    }
    // pages and categories by name, keywords or category: every word must match
    function search(text: string): var {
        const words = text.trim().toLowerCase().split(/\s+/).filter(w => w !== "");
        if (words.length === 0)
            return [];
        const hay = r => (r.title + " " + categoryOf(r.id).title + " " + (r.keywords ?? "")).toLowerCase();
        const hits = routes.filter(r => r.id !== "home" && words.every(w => hay(r).includes(w)));
        hits.sort((a, b) => (b.title.toLowerCase().startsWith(words[0]) ? 1 : 0) - (a.title.toLowerCase().startsWith(words[0]) ? 1 : 0));
        return hits;
    }
}
