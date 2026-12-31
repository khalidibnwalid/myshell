import "../../components/"
import "../../config/"
import "../../services/"
import QtQuick

// The next prayer in the bar, only while prayer times are switched on: a mosque and the time, in the accent
// colour during the last half hour. Hover it for all times of the day, click for its settings.
Rectangle {
    id: root

    property var barWindow
    readonly property bool horizontal: Config.barHorizontal
    readonly property bool soon: PrayerTimes.minutesLeft <= 30

    visible: PrayerTimes.next !== null
    implicitWidth: horizontal ? row.implicitWidth + 22 : 36
    implicitHeight: horizontal ? 32 : col.implicitHeight + 18
    radius: 18
    color: area.containsMouse ? Appearance.surfaceHighColor : Appearance.surfaceColor
    scale: area.pressed ? 0.94 : 1
    Accessible.role: Accessible.Button
    Accessible.name: PrayerTimes.next ? PrayerTimes.next.name + " at " + PrayerTimes.timeText(PrayerTimes.next.time) : ""

    Behavior on color {
        ColorAnimation {
            duration: Appearance.animFast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.easeFade
        }
    }

    component Glyph: MaterialSymbol {
        icon: "mosque"
        fill: 1
        font.pixelSize: 16
        color: root.soon ? Appearance.accentColor : Appearance.fgColor
    }

    component Clock: StyledText {
        // no room for AM and PM on a side bar; the popup has them
        text: PrayerTimes.next ? PrayerTimes.timeText(PrayerTimes.next.time).replace(/ ?[AP]M$/i, "") : ""
        font.pixelSize: 11
        font.weight: Font.Bold
        color: root.soon ? Appearance.accentColor : Appearance.fgColor
        font.features: {
            "tnum": 1
        }
    }

    Row {
        id: row

        visible: root.horizontal
        anchors.centerIn: parent
        spacing: 5

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: PrayerTimes.next?.name ?? ""
            font.pixelSize: 11
        }

        Clock {
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Column {
        id: col

        visible: !root.horizontal
        anchors.centerIn: parent
        spacing: 2

        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Clock {
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: popup.show(root.mapToItem(null, root.width / 2, root.height / 2))
        onExited: popup.hideLater()
        onClicked: {
            popup.open = false;
            WindowManager.openSettings("prayer");
        }
    }

    PrayerPopup {
        id: popup

        barWindow: root.barWindow
    }
}
