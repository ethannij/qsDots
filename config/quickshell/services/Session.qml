pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.local/state/quickshell/session.json"
    readonly property string liveSignature: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    
    property bool newSession: false
    property bool ready: false
    property bool settling: false
    property bool allowWrites: false
    property bool suppressWatch: false
    
    function markReady() {
        if (ready || settling || !file.loaded)
            return;
        settling = true;
        // Adapter loads before reading
        Qt.callLater(() => {
            const changed = root.liveSignature !== "" && adapter.signature !== root.liveSignature
            if (changed)
                root.newSession = true;
            root.allowWrites = true;
            if (changed)
                adapter.signature = root.liveSignature;
            root.ready = true;
        })
    }

    function noteMissing() {
        if (ready || settling)
            return;
        settling = true;
        if (root.liveSignature === "") {
            root.ready = true;
            return;
        }

        root.newSession = true;
        root.allowWrites = true;
        adapter.signature = root.liveSignature;
        root.suppressWatch = true;
        suppressWatchTimer.restart();
        file.writeAdapter()
        root.ready = true;
    }

    Timer {
        id: suppressWatchTimer
        interval: 400
        onTriggered: root.suppressWatch = false;
    }

    Timer {
        id: saveTimer
        interval: 75
        onTriggered: {
            if (!file.loaded || !root.allowWrites)
                return;
            root.suppressWatch = true;
            suppressWatchTimer.restart();
            file.writeAdapter();
        }
    }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        onFileChanged: {
            if (root.suppressWatch)
                return;
            root.allowWrites = true;
            reload();
        }

        onLoadedChanged: {
            if (!loaded)
                return;
            if (!root.settling)
                root.markReady()
            else
                Qt.callLater(() => { root.allowWrites = true; })
        }

        onAdapterUpdated: {
            if (loaded && root.allowWrites)
                saveTimer.restart();
        }

        onSaved: {
            root.suppressWatch = true
            suppressWatchTimer.restart();
        }

        onSaveFailed: {
            root.suppressWatch = false;
            suppressWatchTimer.stop();
        }

        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound)
                root.noteMissing();
        }

        JsonAdapter {
            id: adapter
            property string signature: ""
        }
    }

}
