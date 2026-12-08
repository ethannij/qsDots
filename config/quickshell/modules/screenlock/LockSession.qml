pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.modules.elements

Item {
    id: root

    property bool shown: false
    property bool expanded: false

    property real diameter: 52
    readonly property real slot: diameter * 0.84
    readonly property int iconSize: Math.round(diameter * 0.42)
    property string hoveredLabel: ""

    readonly property var actions: [
        {
            label: "Log out",
            icon: Qt.resolvedUrl(Quickshell.shellPath("modules/img/widgets/session/logout.svg")),
            cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"]
        },
        {
            label: "Restart",
            icon: Qt.resolvedUrl(Quickshell.shellPath("modules/img/widgets/session/restart.svg")),
            cmd: ["bash", "-c", "\"$HOME/.config/hypr/custom/wled-off.sh\"; systemctl reboot"]
        },
        {
            label: "Shut down",
            icon: Qt.resolvedUrl(Quickshell.shellPath("modules/img/widgets/ui/power_button.svg")),
            cmd: ["bash", "-c", "\"$HOME/.config/hypr/custom/wled-off.sh\"; systemctl poweroff"]
        },
        {
            label: "Sleep",
            icon: Qt.resolvedUrl(Quickshell.shellPath("modules/img/widgets/session/sleep.svg")),
            cmd: ["systemctl", "suspend"]
        }
    ]

    width: expanded ? slot * actions.length + Config.spaceSm * 2 : diameter
    height: diameter
    opacity: shown ? 1 : 0
    enabled: opacity > 0

    onShownChanged: if (!shown)
        expanded = false

    onExpandedChanged: if (expanded) {
        circleHovered = false;
        hoveredLabel = "";
    }

    Behavior on opacity {
        enabled: Config.animMs > 0
        NumberAnimation {
            duration: Config.animMs
            easing.type: Easing[Config.animEasingSmoothOut]
        }
    }

    Behavior on width {
        enabled: Config.animMs > 0
        NumberAnimation {
            duration: Config.animMs
            easing.type: Easing[Config.animEasingSmoothOut]
        }
    }

    HoverHandler {
        enabled: root.enabled && !root.expanded
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: root.circleHovered = hovered
    }

    property bool circleHovered: false

    TapHandler {
        enabled: root.enabled && !root.expanded
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: root.expanded = true
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        anchors.bottomMargin: Config.spaceSm
        text: root.hoveredLabel
        font: StylizedFont.tooltip
        color: Colors.md3.on_surface
        opacity: root.expanded && root.hoveredLabel !== "" ? 1 : 0

        Behavior on opacity {
            enabled: Config.animMs > 0
            NumberAnimation {
                duration: Config.animMs / 2
                easing.type: Easing[Config.animEasingSmoothOut]
            }
        }
    }

    RectangularShadow {
        anchors.fill: face
        visible: !Gamemode.active
        color: Colors.md3.shadow
        radius: face.radius
        spread: 2
        blur: 12
        opacity: 0.7
        offset: Qt.point(0, 1)
    }

    Rectangle {
        id: face
        anchors.fill: parent
        clip: true
        radius: Gamemode.active ? 0 : height / 2
        color: Colors.md3.surface
        border.width: States.colorScheme === "oled" || Gamemode.active ? Config.borderWidth : 0
        border.color: States.colorScheme === "oled" || Gamemode.active ? Colors.md3.outline_variant : "transparent"

        ColorizedIcon {
            anchors.centerIn: parent
            source: Qt.resolvedUrl(Quickshell.shellPath("modules/img/widgets/ui/power_button.svg"))
            size: root.iconSize
            opacity: root.expanded ? 0 : 1
            color: root.circleHovered && !root.expanded ? Colors.md3.primary : Colors.md3.on_surface

            Behavior on opacity {
                enabled: Config.animMs > 0
                NumberAnimation {
                    duration: Config.animMs / 2
                    easing.type: Easing[Config.animEasingSmooth]
                }
            }

            Behavior on color {
                enabled: Config.animMs > 0
                ColorAnimation {
                    duration: Config.animMs
                    easing.type: Easing[Config.animEasingSmooth]
                }
            }
        }

        Row {
            anchors.centerIn: parent
            spacing: 0
            opacity: root.expanded ? 1 : 0

            Behavior on opacity {
                enabled: Config.animMs > 0
                NumberAnimation {
                    duration: Config.animMs / 2
                    easing.type: Easing[Config.animEasingSmoothOut]
                }
            }

            Repeater {
                model: root.actions

                Item {
                    id: action
                    required property var modelData
                    width: root.slot
                    height: root.diameter

                    ColorizedIcon {
                        anchors.centerIn: parent
                        source: action.modelData.icon
                        size: root.iconSize
                        color: actionHover.hovered ? Colors.md3.primary : Colors.md3.on_surface

                        Behavior on color {
                            enabled: Config.animMs > 0
                            ColorAnimation {
                                duration: Config.animMs
                                easing.type: Easing[Config.animEasingSmooth]
                            }
                        }
                    }

                    HoverHandler {
                        id: actionHover
                        enabled: root.expanded && root.enabled
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: {
                            if (hovered)
                                root.hoveredLabel = action.modelData.label;
                            else if (root.hoveredLabel === action.modelData.label)
                                root.hoveredLabel = "";
                        }
                    }

                    TapHandler {
                        enabled: root.expanded && root.enabled
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: Quickshell.execDetached(action.modelData.cmd)
                    }
                }
            }
        }
    }
}
