//@ pragma UseQApplication

import QtQuick
import Quickshell
import qs.modules
import qs.modules.screenlock
import qs.services
import qs.modules.windows
import qs.modules.bezels

ShellRoot {
    id: root

    ControlBar {
        id: bar
        lockHeld: lock.locked && lock.covering
    }

    Lockscreen {
        id: lock
        barWidth: bar.pillWidth
        barHeight: bar.pillHeight
        clockShift: bar.clockShift
    }

    SettingsWindow {
        id: settingsWindow
    }

    ScreenBezel {
        id: screenBezel
    }

    Connections {
        target: Session
        function onReadyChanged() {
            if (Session.ready && Session.newSession)
                lock.lock();
        }
    }

    Window {
        id: testWindow
        width: sampleText.width + 20
        height: sampleText.height + 20
        visible: false
        title: "TestWindow"

        Rectangle {
            anchors.fill: parent

            color: "black"

            Text {
                id: sampleText
                anchors.centerIn: parent

                color: "white"
                text: Quickshell.processId + " " + Quickshell.launchTime
            }
        }
    }
}
