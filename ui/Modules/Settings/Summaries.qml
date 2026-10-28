pragma Singleton

import QtQuick
import Quickshell
import qs.Common
import qs.Services
import Zynith.Native

// Where each page stands now, in a few words, for the rows that lead to it (Home and a category's page list).
// Read from the services the pages themselves use; nothing here polls or keeps a service awake on its own.
Singleton {
    function pct(v: real): string {
        return Math.round(v * 100) + "%";
    }
    function cap(s: string): string {
        return s ? s.charAt(0).toUpperCase() + s.slice(1) : "";
    }

    function of(id: string): string {
        switch (id) {
        case "appearance":
            return cap(Material.style) + (Config.appearance.accent && Config.appearance.accent !== "wallpaper" ? " · custom accent" : " · colours from the wallpaper");
        case "wallpaper":
            return Wallpapers.mode === "live" ? "Live wallpaper" : (Wallpapers.current.split("/").pop() || "Still image");
        case "animation":
            return ExperiencePolicy.reducedMotion ? "Reduced motion" : cap(Motion.style) + " · " + Motion.speed.toFixed(1) + "×";
        case "notifications":
            return Config.notifications.dnd ? "Do not disturb" : "Popups " + (Config.notifications.location ?? "top-right").replace("-", " ");
        case "bars":
            return Config.bars.length + (Config.bars.length === 1 ? " bar" : " bars");
        case "widgets":
            return Config.widgets.length + (Config.widgets.length === 1 ? " widget" : " widgets") + " on the desktop";
        case "control":
            return ControlSections.flat(ControlSections.arrangement(Config.controlPanel ?? {})).length + " sections";
        case "launcher":
            return cap(Config.launcher?.layout ?? "list") + " · " + (Config.launcher?.density ?? "comfortable");
        case "osd":
            return cap(Config.osd.position ?? "bottom") + " · " + ((Config.osd.durationMs ?? 1400) / 1000).toFixed(1) + " s";
        case "audio":
            return Audio.ready ? (Audio.muted ? "Muted · " : pct(Audio.volume) + " · ") + Audio.sinkName : "No output device";
        case "media":
            return Media.present ? (Media.playing ? "Playing: " : "Paused: ") + Media.title : "Nothing playing";
        case "network":
            return !Network.available ? "Unavailable" : Network.connected ? Network.name : Network.wifiEnabled ? "Not connected" : "Wi‑Fi off";
        case "bluetooth":
            return Bluetooth.available ? Bluetooth.summary : "No adapter";
        case "experience":
            return ExperiencePolicy.levelLabels[ExperiencePolicy.level] ?? cap(ExperiencePolicy.level);
        case "native:power":
            return Power.present ? pct(Power.level) + (Power.charging ? " · charging" : Power.onBattery ? " · on battery" : "") : "Plugged in";
        case "accounts":
            return Account.available ? (Account.realName || Account.userName) : "Account service unavailable";
        case "about":
            return "Zynith " + About.zynithVersion;
        default:
            return "";
        }
    }

    // a category's line: the first of its pages that has something to say
    function category(cat: var): string {
        if (!cat)
            return "";
        for (const id of cat.pages) {
            const s = of(id);
            if (s !== "")
                return s;
        }
        return cat.blurb ?? "";
    }
}
