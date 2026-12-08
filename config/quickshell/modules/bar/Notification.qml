import QtQuick
import qs.theme
import qs.config
import qs.modules.elements
import qs.services

PillShape {
    id: root

    cursorShape: Qt.ArrowCursor

    readonly property var notif: Notifications.latest

    Text {
        text: {
            if (!root.notif)
                return "No notifications"
            const app = root.notif.appName || ""
            const summary = root.notif.summary || ""
            const icon = root.notif.icon || ""
            if (summary && icon)
                return icon + ": " + summary + " 󰂚"
            return (summary || app || icon || "Notification") + " 󰂚"
        }

        elide: Text.ElideRight
        maximumLineCount: 1
        width: Math.min(implicitWidth, 600)

        font: StylizedFont.body
        color: root.hovered ? Colors.md3.primary : Colors.md3.tertiary

        Behavior on color {
          ColorAnimation {
            duration: Config.animMs
            easing.type: Easing[Config.animEasingSmooth]
          }
        }
    }

    onTapped: {
        if (root.notif) {
            PillController.panelOpen = true
            PillController.page = "notifications"
        }
    }

    onTappedAlternate: {
        PillController.forceDismiss();
    }
}
