import "../../components/"
import "../../config/"
import "../../services/"
import QtQuick
import QtQuick.Layouts
import Quickshell

// The prayer times of today beside the bar, with the next one marked.
PanelWindow {
    id: root

    property var barWindow
    property real anchorX: 0
    property real anchorY: 0
    property bool open: false
    readonly property bool barRight: Config.barPosition === "right"
    // beside a side bar at the pointer's height; above or below a top/bottom bar at its x
    readonly property bool horizontal: Config.barHorizontal
    readonly property real screenWidth: screen ? screen.width : 1280
    readonly property real screenHeight: screen ? screen.height : 800

    // point: centre of the bar item, in bar coordinates
    function show(point) {
        anchorX = point.x;
        anchorY = point.y;
        open = true;
        closeTimer.stop();
    }

    function hideLater() {
        closeTimer.restart();
    }

    screen: barWindow ? barWindow.screen : null
    visible: open || closeTimer.running
    anchors {
        top: Config.barPosition !== "bottom"
        bottom: Config.barPosition === "bottom"
        right: barRight
        left: !barRight
    }
    margins {
        top: horizontal ? 5 : Math.max(8, Math.min(anchorY - implicitHeight / 2, screenHeight - implicitHeight - 8))
        bottom: 5
        right: 5
        left: horizontal ? Math.max(8, Math.min(anchorX - implicitWidth / 2, screenWidth - implicitWidth - 8)) : 5
    }
    exclusiveZone: 0
    implicitWidth: 250
    implicitHeight: content.implicitHeight + 32
    color: "transparent"
    Component.onCompleted: WindowManager.registerBarPopup(root)
    Component.onDestruction: WindowManager.unregisterBarPopup(root)

    Timer {
        id: closeTimer
        interval: 180
        onTriggered: root.open = false
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        // outer radius = inner radius (14) + padding (10)
        radius: 24
        color: Appearance.panelColor
        border.width: 1
        border.color: Appearance.hairlineColor

        HoverHandler {
            onHoveredChanged: {
                if (hovered)
                    closeTimer.stop();
                else if (root.open)
                    root.hideLater();
            }
        }

        ColumnLayout {
            id: content

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                Layout.bottomMargin: 6
                spacing: 8

                StyledText {
                    Layout.fillWidth: true
                    text: PrayerTimes.placeName
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                StyledText {
                    text: PrayerTimes.next ? PrayerTimes.next.name + " " + PrayerTimes.leftText : ""
                    color: Appearance.mutedColor
                    font.pixelSize: 11
                }
            }

            Repeater {
                model: ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]

                Rectangle {
                    id: line

                    required property string modelData
                    readonly property var time: PrayerTimes.times?.[modelData] ?? null
                    readonly property bool isNext: PrayerTimes.next !== null && time !== null && PrayerTimes.next.time.getTime() === time.getTime()
                    // sunrise is no prayer; the ones that are over step back
                    readonly property bool quiet: modelData === "sunrise" || (time !== null && time <= PrayerTimes.now)

                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: 14
                    color: isNext ? Qt.alpha(Appearance.accentColor, 0.2) : "transparent"

                    StyledText {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: PrayerTimes.names[line.modelData]
                        color: line.quiet ? Appearance.mutedColor : Appearance.fgColor
                        font.pixelSize: 13
                        font.weight: line.isNext ? Font.DemiBold : Font.Normal
                    }

                    StyledText {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: line.time ? PrayerTimes.timeText(line.time) : ""
                        color: line.isNext ? Appearance.accentColor : (line.quiet ? Appearance.mutedColor : Appearance.fgColor)
                        font.pixelSize: 13
                        font.weight: line.isNext ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }
    }
}
