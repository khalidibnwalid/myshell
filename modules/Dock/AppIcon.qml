import "../../components/"
import "../../config/"
import "../../services" as Services
import QtQuick
import Quickshell

// The picture of an app: its icon, or its first letter when it has none. A folder shows its first four apps.
Item {
    id: root

    // a desktop entry id, a window class, a folder id, or the all-apps button of the dock
    property string appId
    property int size: 52
    // the all-apps button while its panel is open
    property bool active: false
    readonly property bool button: appId === Services.DockApps.allAppsId
    readonly property bool folder: Services.DockApps.isFolder(appId)
    readonly property var entry: folder ? null : DesktopEntries.byId(appId)
    readonly property string source: folder || button || appId === "" ? "" : Services.DockApps.iconFor(entry, appId)

    width: size
    height: size

    Rectangle {
        anchors.fill: parent
        visible: root.folder || root.source === "" || picture.status === Image.Error
        radius: root.size * 0.28
        color: root.active ? Appearance.accentColor : Appearance.surfaceHighColor

        Behavior on color {
            ColorAnimation {
                duration: Appearance.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Appearance.easeFade
            }
        }

        MaterialSymbol {
            anchors.centerIn: parent
            visible: root.button
            icon: "apps"
            font.pixelSize: root.size * 0.64
            color: root.active ? Appearance.accentContrastColor : Appearance.fgColor
        }

        StyledText {
            anchors.centerIn: parent
            visible: !root.folder && !root.button
            text: (root.entry?.name || root.appId).charAt(0).toUpperCase()
            font.pixelSize: root.size * 0.42
            font.weight: Font.DemiBold
        }

        Grid {
            anchors.centerIn: parent
            visible: root.folder
            columns: 2
            spacing: root.size * 0.06

            Repeater {
                model: root.folder ? (Services.DockApps.folders[root.appId]?.apps ?? []).slice(0, 4) : []

                Image {
                    required property string modelData

                    width: root.size * 0.36
                    height: width
                    source: Services.DockApps.iconFor(DesktopEntries.byId(modelData), modelData)
                    sourceSize: Qt.size(width * 2, width * 2)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
            }
        }
    }

    Image {
        id: picture

        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }
}
