pragma ComponentBehavior: Bound

import "../../components/"
import "../../config/"
import "../../services" as Services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

// Bottom dock: pinned apps, then the other running apps, then the button for all apps (AppGrid.qml).
// It shows on an empty workspace and when the pointer touches the bottom edge of the screen.
// Hover an icon for its windows, right-click for the menu. Drag one to reorder or pin it, onto the middle of
// another to make a folder, or up and off the dock to unpin it. Files dropped on an icon open with that app.
Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            // tile (60) + gap (6); outer radius = tile radius (20) + padding (10)
            readonly property int cell: 66
            readonly property int tile: 60
            readonly property int iconSize: 44
            readonly property int padding: 10
            readonly property int dockHeight: tile + 2 * padding
            readonly property int dockMargin: 12
            readonly property int separator: 15

            readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === modelData.name) ?? null
            // "home": nothing open on the workspace in front
            readonly property bool homeEmpty: (monitor?.activeWorkspace?.toplevels?.values?.length ?? 0) === 0
            // the panel with all apps is open above this dock
            readonly property bool gridOpen: Services.DockApps.gridScreen === modelData.name
            readonly property string allAppsId: Services.DockApps.allAppsId
            // set a moment after the pointer arrives, cleared a moment after it leaves
            property bool pointerReveal: false
            // the window was told the pointer left; see cursorCheck
            property bool pointerLost: true
            // pointer position in the window, for the magnification; far away when outside
            property real pointerX: -10000
            property real pointerY: -10000
            readonly property bool pointerOnDock: pointerY >= dock.y - 6 && dragId === ""
            readonly property bool revealed: homeEmpty || pointerReveal || gridOpen || menuId !== "" || dragId !== "" || folderId !== ""

            // app under the pointer whose windows are shown, and app whose menu is open
            property string previewId: ""
            property string menuId: ""
            // the folder that is open
            property string folderId: ""
            readonly property string cardId: menuId !== "" ? menuId : (folderId !== "" ? folderId : previewId)

            // drag state: the icon being moved and the order shown while it moves
            property string dragId: ""
            property var dragOrder: []
            // the pinned app or folder under the icon being moved, to be grouped with
            property string dragTarget: ""
            // the pinned icon was pulled off the dock: letting go unpins it
            property bool dragOff: false
            // how near its middle an icon must be for a drop to group instead of moving
            readonly property real groupReach: cell * 0.28
            readonly property var displayOrder: {
                if (dragId !== "")
                    return dragOrder;
                const order = Services.DockApps.order;
                if (incoming.index < 0 && incoming.target === "")
                    return order;
                const next = order.filter(id => id !== incomingId);
                if (incoming.index >= 0)
                    next.splice(incoming.index, 0, incomingId);
                return next;
            }
            // An app dragged here from the all-apps panel: the icon it would be grouped with, or its place among
            // the pins (-1: not over the dock). Worked out from the dock as it is without the app, so the gap
            // that opens under the pointer does not change the answer.
            readonly property string incomingId: gridOpen ? Services.DockApps.gridDragId : ""
            readonly property var incoming: {
                const none = {
                    "index": -1,
                    "target": ""
                };
                if (incomingId === "" || Services.DockApps.gridDragBottom > dockHeight + dockMargin + 8)
                    return none;
                const others = Services.DockApps.order.filter(id => id !== incomingId).length;
                const pins = Services.DockApps.pins.filter(id => id !== incomingId);
                const size = others * cell + (pins.length > 0 && others - (pins.indexOf(allAppsId) < 0 ? 1 : 0) > pins.length ? separator : 0);
                const x = Services.DockApps.gridDragX - (width - size) / 2;
                if (x < -cell || x > size + cell)
                    return none;
                const slot = Math.floor(x / cell);
                if (slot < 0 || slot >= pins.length)
                    return {
                        "index": slot < 0 ? 0 : pins.length,
                        "target": ""
                    };
                const off = x - (slot + 0.5) * cell;
                if (Math.abs(off) < groupReach && Services.DockApps.canGroup(pins[slot], incomingId))
                    return {
                        "index": -1,
                        "target": pins[slot]
                    };
                return {
                    "index": off > 0 ? slot + 1 : slot,
                    "target": ""
                };
            }
            onIncomingChanged: {
                if (!gridOpen)
                    return;
                Services.DockApps.gridDropIndex = incoming.index;
                Services.DockApps.gridDropTarget = incoming.target;
            }
            // the icon that would become a folder, or take the app in
            readonly property string groupTarget: dragId !== "" ? dragTarget : incoming.target
            // pinned icons sit left of the separator; a running app dragged in among them counts already
            readonly property int displayPinned: {
                const pinned = Services.DockApps.pinnedCount;
                if (incoming.index >= 0 || incoming.target !== "")
                    return Services.DockApps.pins.filter(id => id !== incomingId).length + (incoming.index >= 0 ? 1 : 0);
                if (dragId === allAppsId)
                    return dragOrder.filter(id => id !== allAppsId && Services.DockApps.isPinned(id)).length + (buttonAmongPins ? 1 : 0);
                if (dragId !== "" && !Services.DockApps.isPinned(dragId) && dragOrder.indexOf(dragId) < pinned)
                    return pinned + 1;
                return pinned;
            }
            // the all-apps button being dragged is among the pins; further right, or after the last pin with
            // nothing else running, it goes to the end
            readonly property bool buttonAmongPins: {
                const pins = Services.DockApps.pins.filter(id => id !== allAppsId).length;
                const at = dragOrder.indexOf(allAppsId);
                return at < pins || (at === pins && dragOrder.length > pins + 1);
            }
            // between the pins and the running apps, not before the all-apps button alone
            readonly property bool showSeparator: displayPinned > 0 && displayPinned < displayOrder.length - (displayOrder.indexOf(allAppsId) >= displayPinned ? 1 : 0)

            function slotX(slot) {
                return slot * cell + (showSeparator && slot >= displayPinned ? separator : 0);
            }

            // 1 for an icon under the pointer, easing to 0 about two icons away; x in the strip
            function nearness(x) {
                if (!pointerOnDock)
                    return 0;
                const centre = dock.x + strip.x + x + cell / 2;
                const t = Math.max(0, 1 - Math.abs(pointerX - centre) / (cell * 1.9));
                return t * t * (3 - 2 * t);
            }

            // the pointer rests on an icon: its card shows after a moment
            function hoverIcon(id) {
                previewTimer.target = id;
                // once a card is showing, moving along the dock switches at once
                if (previewId !== "" && menuId === "" && folderId === "" && dragId === "")
                    previewId = id;
                else
                    previewTimer.restart();
            }

            function closeCards() {
                previewId = "";
                menuId = "";
                folderId = "";
            }

            // the icon being moved is at x in the strip: it changes places once it is past the middle of another
            // icon, and is over that icon while it is on the middle
            function moveDragged(x) {
                const centre = slot => slotX(slot) + cell / 2;
                // a pinned app stays among the pins; the all-apps button goes anywhere
                const last = dragId !== allAppsId && Services.DockApps.isPinned(dragId) ? Services.DockApps.pinnedCount - 1 : dragOrder.length - 1;
                const from = dragOrder.indexOf(dragId);
                let to = from;
                for (let i = from + 1; i <= last; i++)
                    if (x > centre(i) + groupReach)
                        to = i;
                for (let i = from - 1; i >= 0 && to <= from; i--)
                    if (x < centre(i) - groupReach)
                        to = i;
                if (to !== from) {
                    const next = dragOrder.slice();
                    next.splice(from, 1);
                    next.splice(to, 0, dragId);
                    dragOrder = next;
                }
                const under = dragOrder.findIndex((id, i) => id !== dragId && Math.abs(x - centre(i)) < groupReach);
                const id = under >= 0 ? dragOrder[under] : "";
                dragTarget = id !== "" && Services.DockApps.isPinned(id) && Services.DockApps.canGroup(id, dragId) ? id : "";
            }

            function endDrag() {
                dragId = "";
                dragTarget = "";
                dragOff = false;
            }

            screen: modelData
            visible: Config.dock.enabled
            color: "transparent"
            exclusiveZone: 0
            // the name of an open folder can be typed
            WlrLayershell.keyboardFocus: folderId !== "" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            implicitHeight: 480
            onRevealedChanged: {
                if (!revealed)
                    closeCards();
            }
            // the panel covers the dock, so the pointer is no longer on it
            onGridOpenChanged: {
                if (gridOpen) {
                    revealTimer.stop();
                    previewTimer.stop();
                    pointerReveal = false;
                    closeCards();
                }
            }

            anchors {
                bottom: true
                left: true
                right: true
            }

            // input: the bottom edge always, the dock and its card only while they show
            mask: Region {
                item: edgeStrip

                Region {
                    item: win.revealed ? dockHit : null
                }

                Region {
                    item: card.visible ? cardHit : null
                }
            }

            // click anywhere else to close the menu
            HyprlandFocusGrab {
                windows: [win]
                active: win.menuId !== "" || win.folderId !== ""
                onCleared: win.closeCards()
            }

            Timer {
                id: revealTimer

                interval: 90
                onTriggered: win.pointerReveal = true
            }

            Timer {
                id: hideTimer

                interval: 320
                onTriggered: cursorCheck.running = true
            }

            // The compositor also reports "pointer left" when the dock's input area changes
            // under a pointer that is not moving (the dock sliding in, a card opening).
            // So before hiding, ask where the pointer really is.
            Process {
                id: cursorCheck

                command: ["hyprctl", "cursorpos"]

                stdout: StdioCollector {
                    onStreamFinished: {
                        const m = this.text.match(/(-?\d+),\s*(-?\d+)/);
                        if (!m || !win.pointerLost) {
                            return;
                        }
                        // pointer in window coordinates; the window sits at the bottom of the screen
                        // the window is pushed aside by a left bar and sits above a bottom bar
                        const barLeft = Config.barPosition === "left";
                        const barBottom = Config.barPosition === "bottom";
                        const x = parseInt(m[1]) - win.modelData.x - (barLeft ? win.modelData.width - win.width : 0);
                        const y = parseInt(m[2]) - win.modelData.y - (win.modelData.height - win.height - (barBottom ? Config.barSize : 0));
                        const inside = item => x >= item.x && x <= item.x + item.width && y >= item.y && y <= item.y + item.height;
                        if (win.pointerReveal && (inside(dockHit) || (card.visible && inside(cardHit))))
                            hideTimer.restart();
                        else
                            win.pointerReveal = false;
                    }
                }
            }

            Timer {
                id: previewTimer

                property string target: ""

                interval: 160
                onTriggered: {
                    if (win.menuId === "" && win.folderId === "" && win.dragId === "")
                        win.previewId = target;
                }
            }

            Item {
                anchors.fill: parent

                // the pointer only reaches the window inside the mask
                HoverHandler {
                    onPointChanged: {
                        win.pointerX = point.position.x;
                        win.pointerY = point.position.y;
                    }
                    onHoveredChanged: {
                        win.pointerLost = !hovered;
                        if (!hovered) {
                            win.pointerX = -10000;
                            win.pointerY = -10000;
                        }
                        if (hovered) {
                            hideTimer.stop();
                            if (!win.pointerReveal)
                                revealTimer.restart();
                        } else {
                            revealTimer.stop();
                            previewTimer.stop();
                            hideTimer.restart();
                        }
                    }
                }
            }

            // a file dragged to the bottom edge brings the dock up too
            DropArea {
                anchors.fill: parent
                keys: ["text/uri-list"]
                onEntered: drag => {
                    drag.accepted = false;
                    win.pointerReveal = true;
                    hideTimer.restart();
                }
            }

            Item {
                id: edgeStrip

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 2
            }

            // the dock and the strip below it, so the pointer can travel from the edge onto it
            Item {
                id: dockHit

                x: dock.x - 10
                y: dock.y - 8
                width: dock.width + 20
                height: win.height - y
            }

            // the card and the gap between it and the dock
            Item {
                id: cardHit

                x: card.x
                y: card.y
                width: card.width
                height: dock.y - card.y
            }

            // --- dock ---
            Rectangle {
                id: dock

                anchors.horizontalCenter: parent.horizontalCenter
                y: win.height - win.dockHeight - win.dockMargin
                width: strip.width + 2 * win.padding - (win.cell - win.tile)
                height: win.dockHeight
                radius: 20 + win.padding
                color: Appearance.panelColor
                border.width: 1
                border.color: Appearance.hairlineColor
                opacity: win.revealed ? 1 : 0

                // soft light from the top edge, like the glass it sits on
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: parent.radius - 1

                    gradient: Gradient {
                        GradientStop {
                            position: 0
                            color: Qt.alpha(Appearance.fgColor, 0.07)
                        }

                        GradientStop {
                            position: 0.55
                            color: "transparent"
                        }
                    }
                }

                transform: Translate {
                    y: win.revealed ? 0 : win.dockHeight + win.dockMargin + 6

                    Behavior on y {
                        NumberAnimation {
                            duration: Appearance.animNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Appearance.easeOut
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Appearance.animFast
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Appearance.easeFade
                    }
                }

                Behavior on width {
                    NumberAnimation {
                        duration: Appearance.animNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Appearance.easeStandard
                    }
                }

                Item {
                    id: strip

                    x: win.padding - (win.cell - win.tile) / 2
                    width: win.slotX(win.displayOrder.length)
                    height: parent.height

                    Rectangle {
                        visible: win.showSeparator
                        x: win.displayPinned * win.cell + (win.separator - width) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 30
                        color: Appearance.hairlineColor

                        Behavior on x {
                            NumberAnimation {
                                duration: Appearance.animNormal
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Appearance.easeStandard
                            }
                        }
                    }

                    Repeater {
                        // ids only, so an icon keeps its item while the order changes around it
                        model: ScriptModel {
                            values: Services.DockApps.order
                        }

                        delegate: Item {
                            id: icon

                            required property string modelData
                            readonly property var app: Services.DockApps.apps[modelData] ?? null
                            readonly property int windowCount: app?.windows?.length ?? 0
                            readonly property bool appFocused: (app?.windows ?? []).some(w => w.activated)
                            readonly property bool dragging: win.dragId === modelData
                            readonly property int slot: Math.max(0, win.displayOrder.indexOf(modelData))
                            property real dragX: 0
                            property real dragY: 0
                            readonly property bool grouping: win.groupTarget === modelData || fileDrop.containsDrag
                            readonly property int unread: Services.DockApps.unread[modelData] ?? 0
                            readonly property real nearness: win.nearness(x)

                            x: dragging ? dragX : win.slotX(slot)
                            y: dragging ? dragY : 0
                            z: dragging ? 10 : 0
                            // while it is dragged from the all-apps panel onto another icon
                            opacity: win.displayOrder.indexOf(modelData) < 0 ? 0 : 1
                            width: win.cell
                            height: strip.height

                            Behavior on x {
                                enabled: !icon.dragging

                                NumberAnimation {
                                    duration: Appearance.animNormal
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Appearance.easeStandard
                                }
                            }

                            HoverHandler {
                                id: iconHover

                                onHoveredChanged: {
                                    if (hovered)
                                        win.hoverIcon(icon.modelData);
                                }
                            }

                            // tile: surface on hover, accent tint for the app that has the focus
                            Rectangle {
                                id: tileBg

                                readonly property bool hot: (iconHover.hovered || win.cardId === icon.modelData) && !icon.dragging

                                anchors.centerIn: parent
                                width: win.tile
                                height: win.tile
                                radius: 20
                                color: icon.grouping ? Qt.alpha(Appearance.accentColor, 0.36) : icon.appFocused ? Qt.alpha(Appearance.accentColor, hot ? 0.26 : 0.18) : (hot ? Appearance.surfaceHighColor : "transparent")
                                border.width: icon.appFocused || icon.grouping ? 1.5 : 0
                                border.color: Qt.alpha(Appearance.accentColor, icon.grouping ? 1 : 0.5)
                                opacity: icon.dragging ? 0 : 1

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Appearance.animFast
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Appearance.easeFade
                                    }
                                }

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Appearance.animFast
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Appearance.easeFade
                                    }
                                }
                            }

                            AppIcon {
                                id: picture

                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: icon.windowCount > 0 ? -3 : 0
                                size: win.iconSize
                                appId: icon.modelData
                                active: icon.modelData === win.allAppsId && win.gridOpen
                                opacity: icon.dragging && win.dragOff ? 0.5 : 1
                                scale: icon.grouping ? 0.8 : icon.dragging ? (win.dragTarget !== "" ? 0.8 : 1.14) : (iconArea.pressed ? 0.92 : 1 + 0.24 * icon.nearness)

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Appearance.easeStandard
                                    }
                                }

                                Behavior on anchors.verticalCenterOffset {
                                    NumberAnimation {
                                        duration: Appearance.animFast
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Appearance.easeStandard
                                    }
                                }
                            }

                            // notifications that came since the app was last in front
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.horizontalCenterOffset: 20
                                y: 12
                                width: Math.max(18, badge.implicitWidth + 9)
                                height: 18
                                radius: 9
                                color: Appearance.accentColor
                                visible: icon.unread > 0 && !icon.dragging

                                StyledText {
                                    id: badge

                                    anchors.centerIn: parent
                                    text: icon.unread > 99 ? "99+" : icon.unread
                                    color: Appearance.accentContrastColor
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                            }

                            // pulled off the dock
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: -height
                                width: offLabel.implicitWidth + 20
                                height: 28
                                radius: 14
                                color: Qt.alpha(Appearance.bgColor, 0.9)
                                border.width: 1
                                border.color: Appearance.hairlineColor
                                visible: icon.dragging && win.dragOff

                                StyledText {
                                    id: offLabel

                                    anchors.centerIn: parent
                                    text: "Unpin"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }

                            DropArea {
                                id: fileDrop

                                anchors.fill: parent
                                keys: ["text/uri-list"]
                                onEntered: drag => {
                                    if (!Services.DockApps.takesFiles(icon.modelData))
                                        drag.accepted = false;
                                }
                                onDropped: drop => {
                                    const urls = drop.urls.map(u => u.toString()).filter(u => u !== "");
                                    if (urls.length === 0)
                                        return;
                                    drop.acceptProposedAction();
                                    Services.DockApps.openFiles(icon.modelData, urls);
                                }
                            }

                            // running: a small dot inside the tile, an accent bar when focused
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: tileBg.bottom
                                anchors.bottomMargin: 4
                                width: icon.appFocused ? 16 : 4
                                height: 4
                                radius: 2
                                color: icon.appFocused ? Appearance.accentColor : Appearance.mutedColor
                                opacity: icon.windowCount > 0 && !icon.dragging ? 1 : 0

                                Behavior on width {
                                    NumberAnimation {
                                        duration: Appearance.animNormal
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Appearance.easeStandard
                                    }
                                }

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Appearance.animFast
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Appearance.easeFade
                                    }
                                }
                            }

                            MouseArea {
                                id: iconArea

                                property real pressX: 0

                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                preventStealing: true
                                onPressed: mouse => pressX = mapToItem(strip, mouse.x, mouse.y).x
                                onPositionChanged: mouse => {
                                    if (!(pressedButtons & Qt.LeftButton))
                                        return;
                                    const p = mapToItem(strip, mouse.x, mouse.y);
                                    if (!icon.dragging) {
                                        if (Math.abs(p.x - pressX) < 10 && p.y > -10)
                                            return;
                                        // start dragging
                                        win.closeCards();
                                        win.dragOrder = Services.DockApps.order.slice();
                                        icon.dragX = icon.x;
                                        icon.dragY = 0;
                                        win.dragId = icon.modelData;
                                    }
                                    icon.dragX = Math.max(-win.cell / 2, Math.min(strip.width - win.cell / 2, p.x - win.cell / 2));
                                    // it leaves the dock only upwards, once it is clearly above it
                                    icon.dragY = p.y < 0 ? p.y - strip.height / 2 : 0;
                                    win.dragOff = p.y < -30 && icon.modelData !== win.allAppsId && Services.DockApps.isPinned(icon.modelData);
                                    if (p.y < 0)
                                        win.dragTarget = "";
                                    else
                                        win.moveDragged(icon.dragX + win.cell / 2);
                                }
                                onReleased: mouse => {
                                    if (icon.dragging) {
                                        const index = win.dragOrder.indexOf(icon.modelData);
                                        const id = icon.modelData;
                                        const target = win.dragTarget;
                                        const off = win.dragOff;
                                        const among = id === win.allAppsId ? win.buttonAmongPins : index < win.displayPinned;
                                        win.endDrag();
                                        if (off)
                                            Services.DockApps.unpin(id);
                                        else if (target !== "")
                                            Services.DockApps.group(target, id, false);
                                        else if (among)
                                            // dropping among the pins reorders, or pins a running app there
                                            Services.DockApps.pin(id, index);
                                        else if (id === win.allAppsId)
                                            // back to the end of the dock
                                            Services.DockApps.unpin(id);
                                        return;
                                    }
                                    if (!containsMouse)
                                        return;
                                    if (icon.modelData === win.allAppsId) {
                                        if (mouse.button === Qt.LeftButton)
                                            Services.DockApps.toggleGrid(win.modelData.name);
                                        return;
                                    }
                                    if (mouse.button === Qt.RightButton) {
                                        win.previewId = "";
                                        win.menuId = win.menuId === icon.modelData ? "" : icon.modelData;
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        Services.DockApps.launch(icon.modelData);
                                    } else if (Services.DockApps.isFolder(icon.modelData)) {
                                        const open = win.folderId === icon.modelData;
                                        win.closeCards();
                                        win.folderId = open ? "" : icon.modelData;
                                    } else {
                                        win.closeCards();
                                        Services.DockApps.activate(icon.modelData);
                                    }
                                }
                                onCanceled: win.endDrag()
                            }
                        }
                    }

                }
            }

            // --- card above the hovered icon: its windows, or its menu ---
            Rectangle {
                id: card

                readonly property var app: Services.DockApps.apps[win.cardId] ?? null
                readonly property real iconCentre: dock.x + strip.x + win.slotX(Math.max(0, win.displayOrder.indexOf(app?.folderId || win.cardId))) + win.cell / 2

                visible: win.revealed && win.cardId !== "" && app !== null && win.dragId === ""
                x: Math.max(8, Math.min(win.width - width - 8, iconCentre - width / 2))
                y: dock.y - 10 - height
                width: cardLoader.implicitWidth + 20
                height: cardLoader.implicitHeight + 20
                // outer radius = inner radius (14) + padding (10)
                radius: 24
                color: Appearance.panelColor
                border.width: 1
                border.color: Appearance.hairlineColor

                Loader {
                    id: cardLoader

                    anchors.centerIn: parent
                    active: card.visible
                    sourceComponent: win.menuId !== "" ? menuComponent : (win.folderId !== "" ? folderComponent : previewComponent)
                }
            }

            // windows of the app, live; just the name when it is not running
            Component {
                id: previewComponent

                RowLayout {
                    spacing: 6

                    StyledText {
                        visible: (card.app?.windows?.length ?? 0) === 0
                        Layout.margins: 2
                        Layout.leftMargin: 8
                        Layout.rightMargin: 8
                        text: card.app?.name ?? ""
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    Repeater {
                        model: (card.app?.windows ?? []).slice(0, 5)

                        delegate: Rectangle {
                            id: thumb

                            required property var modelData
                            readonly property var size: modelData.lastIpcObject?.size ?? [16, 10]
                            readonly property real previewHeight: 118
                            readonly property real previewWidth: Math.max(110, Math.min(230, previewHeight * size[0] / Math.max(1, size[1])))

                            implicitWidth: previewWidth + 12
                            implicitHeight: previewHeight + 36
                            radius: 14
                            color: thumbHover.hovered ? Appearance.surfaceHighColor : "transparent"

                            HoverHandler {
                                id: thumbHover
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Services.DockApps.focusWindow(thumb.modelData);
                                    win.closeCards();
                                }
                            }

                            ClippingRectangle {
                                x: 6
                                y: 6
                                width: thumb.previewWidth
                                height: thumb.previewHeight
                                radius: 8
                                color: Appearance.surfaceColor

                                ScreencopyView {
                                    anchors.fill: parent
                                    captureSource: thumb.modelData.wayland
                                    live: true
                                }
                            }

                            StyledText {
                                x: 8
                                y: thumb.previewHeight + 11
                                width: thumb.previewWidth - 4
                                text: thumb.modelData.title || card.app?.name || ""
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignLeft
                                font.pixelSize: 12
                            }

                            Rectangle {
                                x: thumb.width - width - 10
                                y: 10
                                width: 24
                                height: 24
                                radius: 12
                                visible: thumbHover.hovered
                                color: Qt.alpha(Appearance.bgColor, 0.8)

                                IconButton {
                                    anchors.fill: parent
                                    size: 24
                                    iconSize: 15
                                    icon: "close"
                                    onClicked: {
                                        if (thumb.modelData.wayland)
                                            thumb.modelData.wayland.close();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Component {
                id: folderComponent

                DockFolder {
                    folderId: win.folderId
                    onOpened: id => {
                        win.closeCards();
                        Services.DockApps.activate(id);
                    }
                    onMenuRequested: id => win.menuId = id
                    onClosed: win.closeCards()
                }
            }

            Component {
                id: menuComponent

                ColumnLayout {
                    id: menu

                    readonly property string appId: win.menuId
                    readonly property int windowCount: card.app?.windows?.length ?? 0

                    spacing: 2

                    component MenuRow: Rectangle {
                        id: row

                        property string icon
                        property string text

                        signal clicked()

                        Layout.fillWidth: true
                        implicitWidth: rowLayout.implicitWidth + 28
                        implicitHeight: 36
                        radius: 14
                        color: rowArea.containsMouse ? Appearance.surfaceHighColor : "transparent"

                        RowLayout {
                            id: rowLayout

                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 18
                            spacing: 10

                            MaterialSymbol {
                                icon: row.icon
                                font.pixelSize: 18
                                color: Appearance.fgColor
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: row.text
                                font.pixelSize: 13
                            }
                        }

                        MouseArea {
                            id: rowArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                row.clicked();
                                win.menuId = "";
                            }
                        }
                    }

                    StyledText {
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Layout.topMargin: 2
                        Layout.bottomMargin: 4
                        text: card.app?.name ?? ""
                        color: Appearance.mutedColor
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MenuRow {
                        visible: !!card.app?.entry
                        icon: menu.windowCount > 0 ? "open_in_new" : "play_arrow"
                        text: menu.windowCount > 0 ? "New window" : "Open"
                        onClicked: Services.DockApps.launch(menu.appId)
                    }

                    // the app's own actions from its desktop entry (Firefox: New private window, ...)
                    Repeater {
                        model: card.app?.entry?.actions ?? []

                        MenuRow {
                            required property var modelData

                            icon: Services.DockApps.actionIcon(modelData.name)
                            text: modelData.name
                            onClicked: modelData.execute()
                        }
                    }

                    MenuRow {
                        visible: card.app?.folder ?? false
                        icon: "folder_open"
                        text: "Open or rename"
                        onClicked: win.folderId = menu.appId
                    }

                    MenuRow {
                        visible: card.app?.folder ?? false
                        icon: "folder_off"
                        text: "Ungroup"
                        onClicked: Services.DockApps.ungroup(menu.appId)
                    }

                    MenuRow {
                        visible: card.app?.folder ?? false
                        icon: "keep_off"
                        text: "Remove from dock"
                        onClicked: Services.DockApps.unpin(menu.appId)
                    }

                    MenuRow {
                        visible: (card.app?.folderId ?? "") !== ""
                        icon: "drive_file_move"
                        text: "Take out of folder"
                        onClicked: Services.DockApps.pin(menu.appId, Services.DockApps.pins.indexOf(card.app.folderId) + 1)
                    }

                    MenuRow {
                        visible: (card.app?.folderId ?? "") !== ""
                        icon: "keep_off"
                        text: "Remove from dock"
                        onClicked: Services.DockApps.unpin(menu.appId)
                    }

                    MenuRow {
                        // only apps with a desktop entry can be started again from the dock
                        visible: !!card.app?.entry && card.app.folderId === ""
                        icon: card.app?.pinned ? "keep_off" : "keep"
                        text: card.app?.pinned ? "Unpin from dock" : "Pin to dock"
                        onClicked: card.app?.pinned ? Services.DockApps.unpin(menu.appId) : Services.DockApps.pin(menu.appId)
                    }

                    MenuRow {
                        visible: menu.windowCount > 0
                        icon: "close"
                        text: menu.windowCount > 1 ? "Close all windows" : "Close window"
                        onClicked: Services.DockApps.closeAll(menu.appId)
                    }
                }
            }
        }
    }
}
