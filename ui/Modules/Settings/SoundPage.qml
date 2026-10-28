import QtQuick
import qs.Common
import qs.Components
import qs.Services
import qs.Modules.Panels

// Sound: where it goes and where it comes from, each app's own level, what is recording, and EasyEffects' profiles
// when it runs — the Control Panel's sound page itself (one module, one source of truth: PipeWire), at full size.
// search: Output device | Speakers or headphones: where sound plays
// search: Volume | How loud the output is
// search: Microphone | Which microphone listens, and how loud
// search: App volumes | Each app's own level
// search: Notification sounds | Which notifications make a sound | Notification sounds
Column {
    id: root

    signal navigate(string id)

    spacing: Metrics.s5

    PageIntro {
        caption: Audio.ready ? "Playing through " + Audio.sinkName + (Audio.micReady ? " · listening through " + (Audio.source?.nickname || Audio.source?.description || "the microphone") : "") : "No output device is ready."
    }

    Rectangle {
        width: parent.width
        height: module.height + Metrics.s5 * 2
        radius: Metrics.radiusPlate
        color: Theme.plate
        AudioModule {
            id: module
            x: Metrics.s5
            y: Metrics.s5
            width: parent.width - Metrics.s5 * 2
            expanded: true
        }
    }

    // sounds of their own live with what makes them
    Rectangle {
        width: parent.width
        height: links.implicitHeight + Metrics.s3 * 2
        radius: Metrics.radiusPlate
        color: Theme.plate
        Column {
            id: links
            x: Metrics.s3
            y: Metrics.s3
            width: parent.width - Metrics.s3 * 2
            spacing: 2
            NavRow {
                width: parent.width
                icon: "bell"
                title: "Notification sounds"
                summary: "Which notifications make a sound, and how loud"
                onActivated: root.navigate("notifications")
            }
            NavRow {
                width: parent.width
                icon: "music"
                title: "Players & visualizer"
                summary: Summaries.of("media")
                onActivated: root.navigate("media")
            }
        }
    }
}
