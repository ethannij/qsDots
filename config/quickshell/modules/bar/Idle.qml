import Quickshell
import QtQuick
import qs.modules.elements
import qs.theme
import qs.config


Item {
    id: root
    implicitWidth: indicator.implicitWidth
    implicitHeight: indicator.implicitHeight

    ColorizedIcon {
        id: indicator
        source: Qt.resolvedUrl(Quickshell.shellPath("modules/img/widgets/idle/idle.svg"))
        color: hover.hovered ? Colors.md3.primary : Colors.md3.tertiary
        size: Config.barHeight * 0.5

        Behavior on color {
          ColorAnimation {
            duration: Config.animMs
            easing.type: Easing[Config.animEasingSmooth]
          }
        }
      }

    HoverHandler {
        id: hover
        cursorShape: Qt.arrowCursor
    }
    TapHandler {
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: Quickshell.execDetached(["qs", "ipc", "call", "inhibitIdleIpc", "toggleIdle"])
    }
}
