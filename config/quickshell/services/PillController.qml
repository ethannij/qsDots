pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.services

// Controller api for entire pill
Singleton {
    id: handler

    property bool lockHeld: true

    // Default properties for pill faces
    property string activeFace: "clock"
    property string defaultFace: "clock"
    property bool pinned: false

    // Panel Properties
    property bool panelOpen: false
    property bool trayOpen: false
    property string page: "home"
    property bool launcherOpen: false
    property bool sessionMenuOpen: false
    property bool bluetoothOpen: false
    property bool wifiOpen: false
    property bool wallpaperSwitcherOpen: false
    property bool pillLock: false
    property bool settingsWindowOpen: false
    readonly property string overlay: panelOpen ? "panel" : launcherOpen ? "launcher" : bluetoothOpen ? "bluetooth" : wifiOpen ? "wifi" : wallpaperSwitcherOpen ? "wallpaperSwitcher" : "none"

    // Input handling for super key
    property bool superTap: false
    property bool superHold: false
    property double superPressedAt: 0

    // Keybinds
    Timer {
        id: holdTimer
        interval: 120
        onTriggered: {
            handler.superHold = true;
            PillController.showFace("workspaces");
        }
    }

    GlobalShortcut {
        id: launcherShortcut
        name: "launcher"
        description: "Toggle Launcher on Super Tap"

        onPressed: {
            handler.superTap = true;
            handler.superHold = false;
            handler.superPressedAt = Date.now();
            holdTimer.restart();
        }
        onReleased: {
            holdTimer.stop();
            if (!handler.superTap || handler.panelOpen || handler.superHold)
                return;
            handler.toggleLauncher();
        }
    }

    GlobalShortcut {
        name: "launcherInterrupt"
        onPressed: {
            if (!launcherShortcut.pressed)
                return;
            if (Date.now() - launcherShortcut.superPressedAt < 30)
                return;
            handler.superTap = false;
        }
    }

    // Functions for pill face control

    property bool faceHeld: false // Pinning behavior

    function showFace(name) {
        if (panelOpen || launcherOpen)
            return;

        if (faceHeld && name !== "gamebar" && name !== "agent")
            return;

        if (name === "workspaces" && !States.showWorkspaceFace)
            return;

        if (name === "clock") {
            faceTimer.stop();
            activeFace = name;
            return;
        }
        activeFace = name;
        if (panelOpen || pinned || launcherOpen)
            faceTimer.stop();
        else
            faceTimer.restart();
    }

    function dismiss() {
        if (panelOpen || pinned || launcherOpen)
            return;

        activeFace = "clock";
        faceTimer.stop();
    }

    function forceDismiss() {
        faceTimer.stop();
        activeFace = "clock";
        panelOpen = false;
    }

    function holdGamebar() {
        faceHeld = true;
        faceTimer.stop();
        activeFace = "gamebar";
    }

    function releaseGamebar() {
        faceHeld = false;
        faceTimer.restart();
        activeFace = "clock";
    }

    function holdAgent() {
        faceHeld = true;
        faceTimer.stop();
        activeFace = "agent";
    }

    function releaseAgent() {
        faceHeld = false;
        faceTimer.restart();
        activeFace = "clock";
    }

    onPinnedChanged: {
        if (panelOpen || pinned || launcherOpen)
            faceTimer.stop();
        else if (activeFace !== defaultFace)
            faceTimer.restart();
    }

    // Timer to dismiss faces
    Timer {
        id: faceTimer

        interval: 2000
        repeat: false
        onTriggered: {
            if (handler.panelOpen || handler.pinned || handler.faceHeld)
                return;

            handler.dismiss();
        }
    }

    // Functions for overlay control

    function togglePanel() {
        if (panelOpen) {
            closePanel();
        } else {
            showPanel();
        }
    }

    function showPanel() {
        if (pillLock)
            return;
        else {
            panelOpen = true;
            closeLauncher();
            faceTimer.stop();
            faceHeld = false;
        }
    }

    function closePanel() {
        panelOpen = false;
        trayOpen = false;
        sessionMenuOpen = false;
        wallpaperSwitcherOpen = false;
        faceTimer.restart();
        faceHeld = false;
    }

    function showLauncher() {
        if (pillLock)
            return;
        else {
            launcherOpen = true;
            closePanel();
            faceTimer.stop();
            faceHeld = false;
        }
        faceTimer.stop();
        faceHeld = false;
    }

    function closeLauncher() {
        launcherOpen = false;
        faceTimer.restart();
        faceHeld = false;
    }

    function showBluetooth() {
        if (pillLock)
            return;
        else {
            closePanel();
            closeLauncher();
            closeWifi();
            closeWallpaperSwitcher();
            bluetoothOpen = true;
            faceTimer.stop();
            faceHeld = false;
        }
    }

    function closeBluetooth() {
        bluetoothOpen = false;
        faceTimer.restart();
        faceHeld = false;
    }

    function showWifi() {
        if (pillLock)
            return;
        else {
            closePanel();
            closeLauncher();
            closeBluetooth();
            closeWallpaperSwitcher();
            wifiOpen = true;
            faceTimer.stop();
            faceHeld = false;
        }
    }

    function closeWifi() {
        wifiOpen = false;
        faceTimer.restart();
        faceHeld = false;
    }

    function showWallpaperSwitcher() {
        if (pillLock)
            return;
        else {
            closePanel();
            closeLauncher();
            closeBluetooth();
            closeWifi();
            wallpaperSwitcherOpen = true;
            faceTimer.stop();
            faceHeld = false;
        }
    }

    function closeWallpaperSwitcher() {
        wallpaperSwitcherOpen = false;
        faceTimer.restart();
        faceHeld = false;
    }

    function toggleWallpaperSwitcher() {
        if (wallpaperSwitcherOpen) {
            closeWallpaperSwitcher();
        } else {
            showWallpaperSwitcher();
        }
    }

    function toggleLauncher() {
        if (launcherOpen) {
            closeLauncher();
        } else {
            showLauncher();
        }
    }

    // Hyprland opens this from a Super tap. KDE calls it with qs ipc.
    IpcHandler {
        target: "launcherIpc"
        function toggleLauncher(): void {
            handler.toggleLauncher();
        }
    }

    function closeOverlay() {
        closePanel();
        closeLauncher();
        closeBluetooth();
        closeWifi();
        closeWallpaperSwitcher();
        faceTimer.restart();
        faceHeld = false;
    }
}
