pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import qs.config

Item {
    id: root

    property string text: ""
    property var model: []
    property string textRole: ""
    property string direction: "right"
    property int labelWidth: 100
    property int itemWidth: 200
    property int radius: 10
    property int menuRadius: 6
    property int borderWidth: 0
    property color borderColor: "transparent"
    property color labelColor: Colors.md3.secondary
    property color itemColor: Colors.role.muted
    property color itemHoverColor: Colors.md3.primary
    property int menuPadding: 0
    property font labelFont: StylizedFont.body
    property font itemFont: StylizedFont.tooltip
    property int labelAlignment: Text.AlignLeft
    property bool opened: false

    signal selected(var modelData)

    function labelFor(value) {
        if (root.textRole !== "" && value !== null && value !== undefined)
            return value[root.textRole] ?? "";
        return value ?? "";
    }

    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight
    z: opened ? 2 : 0

    Rectangle {
        id: button
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: label.width + Config.spaceSm
        implicitHeight: label.implicitHeight + Config.spaceSm
        color: Colors.role.raised
        radius: root.radius
        border.width: root.borderWidth
        border.color: root.borderColor
        z: 1

        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            elide: Text.ElideRight
            clip: true
            width: root.labelWidth
            horizontalAlignment: root.labelAlignment
            color: root.labelColor
            font: root.labelFont
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.opened = !root.opened
        }
    }

    Rectangle {
        id: menu
        // The root is only as tall as the button. A child drawn past that is
        // never hit-tested, so the open list has to live on the window.
        width: column.implicitWidth + root.menuPadding * 2
        height: column.implicitHeight + root.menuPadding * 2
        color: Colors.role.raised
        visible: root.opened && placed
        enabled: visible
        radius: root.menuRadius
        z: root.opened ? 100 : 0

        property bool placed: false

        function place() {
            if (!root.opened || parent === null || parent === root || width <= 0 || height <= 0)
                return;
            const p = button.mapToItem(parent, 0, 0);
            if (root.direction === "left")
                x = p.x - width;
            else if (root.direction === "down" || root.direction === "up")
                x = p.x + (button.width - width) / 2;
            else
                x = p.x + button.width;

            if (root.direction === "down")
                y = p.y + button.height + Config.spaceSm;
            else if (root.direction === "up")
                y = p.y - height - Config.spaceSm;
            else
                y = p.y + (button.height - height) / 2;
            placed = true;
        }

        function syncOpen() {
            if (!root.opened) {
                placed = false;
                if (parent !== root)
                    parent = root;
                return;
            }
            const overlay = Window.window ? Window.window.contentItem : null;
            if (overlay && parent !== overlay)
                parent = overlay;
            place();
        }

        onParentChanged: place()
        onWidthChanged: if (root.opened)
            place()
        onHeightChanged: if (root.opened)
            place()

        Connections {
            target: root
            function onOpenedChanged() {
                menu.syncOpen();
            }
            function onDirectionChanged() {
                menu.place();
            }
        }

        Connections {
            target: button
            function onXChanged() {
                menu.place();
            }
            function onYChanged() {
                menu.place();
            }
            function onWidthChanged() {
                menu.place();
            }
            function onHeightChanged() {
                menu.place();
            }
        }

        // Padding sits outside the column, so it needs its own eater.
        MouseArea {
            anchors.fill: parent
            z: -1
            onPressed: mouse => mouse.accepted = true
        }

        Column {
            id: column
            anchors.fill: parent
            anchors.margins: root.menuPadding
            spacing: 0

            Repeater {
                id: entries
                model: root.model

                Item {
                    id: entry
                    required property var modelData
                    required property int index
                    implicitWidth: root.itemWidth
                    implicitHeight: menuText.implicitHeight + (index < entries.count - 1 ? Config.spaceSm : 0)
                    width: implicitWidth
                    height: implicitHeight

                    Text {
                        id: menuText
                        width: parent.width
                        text: root.labelFor(entry.modelData)
                        color: menuHover.hovered ? root.itemHoverColor : root.itemColor
                        font: root.itemFont
                        elide: Text.ElideRight
                        clip: true
                    }

                    TapHandler {
                        onTapped: {
                            root.selected(entry.modelData);
                            root.opened = false;
                        }
                    }

                    HoverHandler {
                        id: menuHover
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
    }
}
