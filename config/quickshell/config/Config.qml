pragma Singleton
import Quickshell
import qs.services

Singleton {
    // Animations
    readonly property int animMsClose: animMs === 0 ? 0 : 180
    readonly property int animMs: Gamemode.active ? 0 : 250
    readonly property int ttlMs: 1500
    readonly property int holdMs: 200
    readonly property string animEasingOut: "OutBack"
    readonly property string animEasingIn: "InBack"
    readonly property string animEasing: "InOutBack"
    // Cubics for color / height / other non-overshoot motion. Prefer these for
    // ColorAnimation — Back easings interpolate through invalid RGB values.
    readonly property string animEasingSmooth: "InOutCubic"
    readonly property string animEasingSmoothIn: "InCubic"
    readonly property string animEasingSmoothOut: "OutCubic"

    // Spacing scale
    readonly property int spaceXs: 2
    readonly property int spaceSm: 5
    readonly property int spaceMd: 10
    readonly property int spaceLg: 16
    readonly property int spaceXl: 20

    // Bar
    readonly property int barHeight: 36
    readonly property int barMarginH: Gamemode.active ? 0 : 14
    readonly property int barMarginV: Gamemode.active ? 0 : spaceMd
    readonly property int barItemGap: spaceXs
    readonly property int barVerticalPadding: barMarginV * 2

    // Control Panel
    readonly property int controlPanelW: 680
    readonly property int controlPanelH: 700
    readonly property int controlPanelPadding: spaceMd
    readonly property int controlPanelHeaderHeight: 40
    readonly property int controlPanelHeaderInset: spaceMd
    readonly property int controlPanelBodyTopGap: 12
    readonly property int controlPanelFooterInset: spaceMd
    readonly property int controlPanelFooterBottomInset: spaceMd
    readonly property int controlPanelStatsSpacing: spaceLg

    // Clock
    readonly property string clockFormat: "h:mm AP"
    readonly property string twentyFourHourClockFormat: "HH:mm"
    readonly property string dateFormat: "MMM, dd"

    // Workspaces
    readonly property int workspaceCount: States.workspaceCount
    readonly property int workspaceSpacing: 7
    readonly property int workspacePadH: 18
    readonly property real workspaceItemGap: widgetSpacing / 3
    readonly property real workspaceCollapsedExtraWidth: workspacePadH * 1.5
    readonly property real workspaceExpandedExtraWidth: workspacePadH * 3
    
    // Bar Widgets (Volume, Battery, etc.)
    readonly property int widgetSpacing: spaceXs
    readonly property int moduleGap: widgetSpacing * 2
    readonly property int trayIconSize: 16
    readonly property int borderWidth: 1
    readonly property int radiusPill: Gamemode.active ? 0 : 12
    readonly property int radiusBox: Gamemode.active ? 0 : 8
    readonly property double volumeStep: 0.05
    readonly property int volumeMin: 0
    readonly property int volumeMax: 1

    // HoverTip
    readonly property int hoverTipPadH: 10
    readonly property int hoverTipPadV: 5

    readonly property int pillPadH: spaceMd
    readonly property int shellPadH: spaceMd
    readonly property int pillPadV: spaceSm
    readonly property int shellPadV: 4

    // Session menu
    readonly property int sessionMenuPadding: spaceMd
    readonly property int sessionMenuEntrySpacing: spaceXs

    // Feature Toggles
    readonly property bool showClock: true

    // Icon Sizes
    readonly property int iconSize: 30
    readonly property int barIconSize: 18

    // Wallpaper
    readonly property string wallpaperDirectory: States.wallpaperDirectory
    readonly property int wallpaperCycleSeconds: States.wallpaperCycleSeconds

    // Bezel
    readonly property int bezelSize: 0
}
