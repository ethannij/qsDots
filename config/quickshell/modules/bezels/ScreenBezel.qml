pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.theme
import qs.config
import qs.services

Variants {
    id: root
    model: Quickshell.screens

    PanelWindow {
        id: bezel
        visible: States.bezelOnCorners && !States.gamemode && !fullscreen

        color: "transparent"

        WlrLayershell.namespace: "quickshell:bezel"
        WlrLayershell.layer: WlrLayer.Overlay

        exclusiveZone: -1

        required property var modelData
        screen: modelData

        readonly property var hyprMonitor: {
            Hyprland.focusedMonitor
            return Hyprland.monitorFor(modelData)
        }
        readonly property bool fullscreen: hyprMonitor && hyprMonitor.activeWorkspace ? hyprMonitor.activeWorkspace.hasFullscreen : false

        anchors {
            top: States.bezelOnCorners ? true : false
            left: States.bezelOnCorners ? true : false
            right: States.bezelOnCorners ? true : false
            bottom: States.bezelOnCorners ? true : false
        }

        mask: Region {
            item: bezelContainer
            intersection: Intersection.Xor // Pass clicks through cutout
        }

        Item {
            id: bezelContainer
            anchors.fill: parent
            layer.enabled: true

            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Colors.md3.shadow
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
                blurMax: 20
                shadowBlur: 0.5
            }

            Rectangle {
                id: bezelBackground
                anchors.fill: parent
                color: "black"
                layer.enabled: true

                layer.effect: MultiEffect {
                    maskSource: bezelShape
                    maskEnabled: true
                    maskInverted: true
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }
            }

            Item {
                id: bezelShape
                anchors.fill: parent
                layer.enabled: true
                visible: false

                Rectangle {
                    id: clippingRectangle
                    anchors.fill: parent

                    anchors {
                        leftMargin: Config.bezelSize
                        rightMargin: Config.bezelSize
                        topMargin: Config.bezelSize
                        bottomMargin: Config.bezelSize
                    }

                    radius: Config.radiusPill
                }
            }
        }
        

        
    }
}
