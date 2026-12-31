import "../../components/"
import "../../config/"
import "../../services" as Services
import QtQuick
import Quickshell

// An app or folder in the all-apps panel and in a folder of the dock: picture and name. It reports clicks and
// drags; the owner decides what they mean.
Item {
    id: root

    // a desktop entry id or a folder id
    property string appId
    property int iconSize: 52
    // the keyboard is on it
    property bool current: false
    property bool highlighted: false
    // an app dragged over it would be grouped with it
    property bool dropTarget: false
    property bool canDrag: false
    readonly property string name: Services.DockApps.isFolder(appId) ? Services.DockApps.folderName(appId) : (DesktopEntries.byId(appId)?.name ?? appId)

    signal clicked
    signal menuRequested(real x, real y)
    signal dragStarted
    // in window coordinates
    signal dragMoved(real x, real y)
    signal dropped
    signal dragCanceled

    Accessible.role: Accessible.Button
    Accessible.name: (Services.DockApps.isFolder(appId) ? "Folder " : "") + name
    Accessible.onPressAction: root.clicked()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: 16
        color: root.dropTarget ? Qt.alpha(Appearance.accentColor, 0.26) : (area.containsMouse || root.highlighted ? Appearance.surfaceHighColor : "transparent")
        border.width: root.dropTarget ? 1.5 : 0
        border.color: Appearance.accentColor

        Behavior on color {
            ColorAnimation {
                duration: Appearance.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Appearance.easeFade
            }
        }

        FocusRing {
            gap: -1
            visible: root.current
        }
    }

    AppIcon {
        id: picture

        anchors.horizontalCenter: parent.horizontalCenter
        y: 13
        size: root.iconSize
        appId: root.appId
        scale: root.dropTarget ? 0.86 : (area.pressed ? 0.92 : 1)
        opacity: area.dragging ? 0.3 : 1

        Behavior on scale {
            NumberAnimation {
                duration: 150
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Appearance.easeStandard
            }
        }
    }

    StyledText {
        x: 8
        y: picture.y + root.iconSize + 6
        width: parent.width - 16
        text: root.name
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 12
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }

    MouseArea {
        id: area

        property point start
        property bool dragging: false
        // this press became a drag, so its release is not a click
        property bool dragged: false

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        // a drag carries the app; the wheel scrolls
        preventStealing: root.canDrag
        onPressed: mouse => {
            start = Qt.point(mouse.x, mouse.y);
            dragged = false;
        }
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton) || !root.canDrag)
                return;
            if (!dragged) {
                if (Math.abs(mouse.x - start.x) < 10 && Math.abs(mouse.y - start.y) < 10)
                    return;
                dragged = dragging = true;
                root.dragStarted();
            }
            if (dragging) {
                const p = mapToItem(null, mouse.x, mouse.y);
                root.dragMoved(p.x, p.y);
            }
        }
        onReleased: {
            if (!dragging)
                return;
            dragging = false;
            root.dropped();
        }
        onCanceled: {
            dragging = false;
            root.dragCanceled();
        }
        onClicked: mouse => {
            if (dragged)
                return;
            if (mouse.button === Qt.RightButton)
                root.menuRequested(mouse.x, mouse.y);
            else
                root.clicked();
        }
    }
}
