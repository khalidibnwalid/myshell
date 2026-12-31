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

// All apps: a panel above the dock with every installed app, opened by the last button of the dock.
// Typing searches, the arrows move, Enter opens, Escape clears the search and then closes.
// Drag an app onto the dock to pin it there. Right-click (or the Menu key) offers the app's own actions and pinning it to the dock.
Scope {
    id: root

    readonly property bool open: Services.DockApps.gridScreen !== ""
    // the window stays until its fade-out is done
    property bool held: false

    onOpenChanged: {
        if (open)
            held = true;
    }

    IpcHandler {
        target: "allapps"

        function toggle(): void {
            Services.DockApps.toggleGrid("");
        }

        function open(): void {
            Services.DockApps.openGrid("");
        }

        function close(): void {
            Services.DockApps.closeGrid();
        }
    }

    // bind = $mainMod, D, global, quickshell:allapps
    GlobalShortcut {
        name: "allapps"
        onPressed: Services.DockApps.toggleGrid("")
    }

    LazyLoader {
        active: root.open || root.held

        PanelWindow {
            id: win

            readonly property bool open: root.open
            readonly property int columns: 7
            property string query: ""
            // the app whose menu is open, and where
            property var menuEntry: null
            property point menuAt: Qt.point(0, 0)

            // names that start with the search first, then names that hold every word of it, then descriptions
            readonly property var entries: {
                const all = DesktopEntries.applications.values.filter(e => !e.noDisplay).sort((a, b) => a.name.localeCompare(b.name));
                const q = query.trim().toLowerCase();
                if (q === "")
                    return all;
                const words = q.split(/\s+/);
                const rank = e => {
                    const name = e.name.toLowerCase();
                    if (name.startsWith(q))
                        return 0;
                    if (words.every(w => name.includes(w)))
                        return 1;
                    // in the description only the start of a word counts: "ti" is not "application"
                    const more = [name, e.genericName || "", e.comment || "", (e.keywords || []).join(" ")].join(" ").toLowerCase().split(/[\s,;.()\/-]+/);
                    return words.every(w => more.some(m => m.startsWith(w))) ? 2 : 3;
                };
                const found = [[], [], []];
                for (const e of all) {
                    const r = rank(e);
                    if (r < 3)
                        found[r].push(e);
                }
                return found[0].concat(found[1], found[2]);
            }

            function close() {
                Services.DockApps.closeGrid();
            }

            function launch(entry) {
                if (!entry || !open)
                    return;
                Services.DockApps.launchEntry(entry);
                close();
            }

            function clearSearch() {
                search.dirty = false;
                query = "";
                search.clear();
            }

            function openMenu(entry, item, x, y) {
                menuAt = item.mapToItem(null, x, y);
                menuEntry = entry;
                menu.current = 0;
                menu.forceActiveFocus();
            }

            function closeMenu() {
                menuEntry = null;
                grid.forceActiveFocus();
            }

            // Escape: a drag, the menu, then the search, then the panel
            function escapeKey() {
                if (Services.DockApps.gridDragId !== "")
                    Services.DockApps.gridDragId = "";
                else if (menuEntry)
                    closeMenu();
                else if (query !== "") {
                    clearSearch();
                    search.focusInput();
                } else
                    close();
            }

            color: "transparent"
            exclusiveZone: 0
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            // while it fades out, clicks already reach what is behind
            mask: open ? null : nothing
            onOpenChanged: {
                if (open) {
                    leave.stop();
                    dialog.opacity = 1;
                    dialog.scale = 1;
                    clearSearch();
                    search.focusInput();
                } else {
                    menuEntry = null;
                    dialog.opacity = 0;
                    dialog.scale = 0.96;
                    leave.restart();
                }
            }
            Component.onCompleted: {
                screen = Quickshell.screens.find(s => s.name === Services.DockApps.gridScreen) ?? Quickshell.screens[0];
                search.focusInput();
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Region {
                id: nothing
            }

            Timer {
                id: leave

                interval: Appearance.animNormal
                onTriggered: root.held = false
            }

            // a click on the bar or another screen closes it too
            HyprlandFocusGrab {
                windows: [win]
                active: win.open
                onCleared: win.close()
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: win.close()
            }

            TypeToSearch {
                id: ahead

                onTyped: text => search.append(text)
            }

            GlassDialog {
                id: dialog

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                // just above the dock (80 high, 12 from the edge)
                anchors.bottomMargin: Config.dock.enabled ? 104 : 24
                dialogWidth: Math.min(780, win.width - 32)
                minAlpha: 0.6
                transformOrigin: Item.Bottom
                Accessible.role: Accessible.Dialog
                Accessible.name: "All apps"
                onButtonClicked: win.escapeKey()
                Keys.onPressed: event => ahead.press(event)

                // clicks between the tiles do not close the panel
                MouseArea {
                    parent: dialog
                    anchors.fill: parent
                    z: -1
                    acceptedButtons: Qt.AllButtons
                }

                FieldInput {
                    id: search

                    Layout.fillWidth: true
                    implicitHeight: 44
                    icon: "search"
                    placeholder: "Search apps"
                    value: win.query
                    onEdited: text => win.query = text
                    onAccepted: {
                        if (win.query.trim() !== "")
                            win.launch(win.entries[0]);
                        else
                            grid.forceActiveFocus();
                    }
                    Keys.onDownPressed: grid.forceActiveFocus()
                }

                Rectangle {
                    Layout.fillWidth: true
                    // four rows and a part of the fifth, which shows that there is more
                    implicitHeight: Math.max(160, Math.min(520, win.height - dialog.anchors.bottomMargin - 130))
                    radius: 20
                    color: Appearance.surfaceColor

                    GridView {
                        id: grid

                        anchors.fill: parent
                        anchors.margins: 10
                        clip: true
                        activeFocusOnTab: true
                        cellWidth: Math.floor(width / win.columns)
                        cellHeight: 112
                        boundsBehavior: Flickable.StopAtBounds
                        model: win.entries
                        onModelChanged: {
                            currentIndex = count > 0 ? 0 : -1;
                            positionViewAtBeginning();
                        }
                        Accessible.role: Accessible.List
                        Accessible.name: "Apps"
                        Keys.onShortcutOverride: event => nav.override(event)
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Menu && currentItem) {
                                win.openMenu(win.entries[currentIndex], currentItem, currentItem.width / 2, currentItem.height / 2);
                                event.accepted = true;
                                return;
                            }
                            nav.press(event);
                        }

                        ListNav {
                            id: nav

                            view: grid
                            horizontal: true
                            onActivated: win.launch(win.entries[grid.currentIndex])
                            onTopReached: search.focusInput()
                        }

                        delegate: Item {
                            id: cell

                            required property var modelData
                            required property int index
                            readonly property string image: Services.DockApps.iconFor(modelData, modelData.id)

                            width: grid.cellWidth
                            height: grid.cellHeight
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.name

                            Rectangle {
                                id: tile

                                anchors.fill: parent
                                anchors.margins: 3
                                radius: 16
                                // the first match is what Enter opens
                                color: area.containsMouse || win.menuEntry === cell.modelData || (win.query !== "" && cell.index === 0) ? Appearance.surfaceHighColor : "transparent"

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Appearance.animFast
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Appearance.easeFade
                                    }
                                }

                                FocusRing {
                                    gap: -1
                                    visible: cell.GridView.isCurrentItem && grid.activeFocus
                                }
                            }

                            // an app without an icon: a plain tile with its first letter
                            Rectangle {
                                anchors.fill: picture
                                visible: cell.image === "" || picture.status === Image.Error
                                radius: 14
                                color: Appearance.surfaceHighColor

                                StyledText {
                                    anchors.centerIn: parent
                                    text: cell.modelData.name.charAt(0).toUpperCase()
                                    font.pixelSize: 22
                                    font.weight: Font.DemiBold
                                }
                            }

                            Image {
                                id: picture

                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 13
                                width: 52
                                height: 52
                                source: cell.image
                                sourceSize: Qt.size(104, 104)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                scale: area.pressed ? 0.92 : 1
                                opacity: Services.DockApps.gridDragId === cell.modelData.id ? 0.3 : 1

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
                                y: 71
                                width: parent.width - 16
                                text: cell.modelData.name
                                horizontalAlignment: Text.AlignHCenter
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: area

                                property point start
                                // this press became a drag, so its release is not a click
                                property bool dragged: false

                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: dragged && pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                // a drag carries the app; the wheel scrolls
                                preventStealing: true
                                onPressed: mouse => {
                                    start = Qt.point(mouse.x, mouse.y);
                                    dragged = false;
                                }
                                onPositionChanged: mouse => {
                                    if (!(pressedButtons & Qt.LeftButton) || !Config.dock.enabled)
                                        return;
                                    if (!dragged) {
                                        if (Math.abs(mouse.x - start.x) < 10 && Math.abs(mouse.y - start.y) < 10)
                                            return;
                                        dragged = true;
                                        ghost.source = cell.image;
                                        ghost.letter = cell.modelData.name.charAt(0).toUpperCase();
                                        Services.DockApps.gridDragId = cell.modelData.id;
                                    }
                                    const p = mapToItem(null, mouse.x, mouse.y);
                                    Services.DockApps.gridDragX = p.x;
                                    Services.DockApps.gridDragBottom = win.height - p.y;
                                }
                                onReleased: {
                                    if (dragged)
                                        Services.DockApps.dropFromGrid();
                                }
                                onCanceled: Services.DockApps.gridDragId = ""
                                onClicked: mouse => {
                                    if (dragged)
                                        return;
                                    grid.currentIndex = cell.index;
                                    if (mouse.button === Qt.RightButton)
                                        win.openMenu(cell.modelData, cell, mouse.x, mouse.y);
                                    else
                                        win.launch(cell.modelData);
                                }
                            }
                        }
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: win.entries.length === 0
                        text: "No app matches"
                        color: Appearance.mutedColor
                        font.pixelSize: 13
                    }
                }
            }

            // the app under the pointer while it is dragged
            Item {
                id: ghost

                property alias source: ghostImage.source
                property string letter

                visible: Services.DockApps.gridDragId !== ""
                x: Services.DockApps.gridDragX - width / 2
                y: win.height - Services.DockApps.gridDragBottom - height / 2
                width: 52
                height: 52

                Rectangle {
                    anchors.fill: parent
                    visible: ghostImage.status !== Image.Ready
                    radius: 14
                    color: Appearance.surfaceHighColor

                    StyledText {
                        anchors.centerIn: parent
                        text: ghost.letter
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                    }
                }

                Image {
                    id: ghostImage

                    anchors.fill: parent
                    sourceSize: Qt.size(104, 104)
                    fillMode: Image.PreserveAspectFit
                }
            }

            // a click outside the menu closes only the menu
            MouseArea {
                anchors.fill: parent
                visible: win.menuEntry !== null
                acceptedButtons: Qt.AllButtons
                onPressed: win.closeMenu()
            }

            Rectangle {
                id: menu

                property int current: 0
                readonly property var rows: {
                    const entry = win.menuEntry;
                    if (!entry)
                        return [];
                    const pinned = Services.DockApps.isPinned(entry.id);
                    const list = [{
                            "icon": "play_arrow",
                            "text": "Open",
                            "run": () => win.launch(entry)
                        }];
                    for (const action of entry.actions ?? [])
                        list.push({
                            "icon": Services.DockApps.actionIcon(action.name),
                            "text": action.name,
                            "run": () => {
                                action.execute();
                                win.close();
                            }
                        });
                    list.push({
                        "icon": "keep",
                        "text": pinned ? "Unpin from dock" : "Pin to dock",
                        "run": () => {
                            if (pinned)
                                Services.DockApps.unpin(entry.id);
                            else
                                Services.DockApps.pin(entry.id);
                            win.closeMenu();
                        }
                    });
                    return list;
                }

                visible: win.menuEntry !== null
                x: Math.max(8, Math.min(win.width - width - 8, win.menuAt.x))
                y: Math.max(8, Math.min(win.height - height - 8, win.menuAt.y))
                width: menuColumn.implicitWidth + 20
                height: menuColumn.implicitHeight + 20
                // outer radius = inner radius (14) + padding (10)
                radius: 24
                // it lies on the panel, so it is not see-through
                color: Qt.alpha(Appearance.bgColor, 1)
                border.width: 1
                border.color: Appearance.hairlineColor
                Accessible.role: Accessible.PopupMenu
                Accessible.name: win.menuEntry?.name ?? ""
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Down)
                        current = (current + 1) % rows.length;
                    else if (event.key === Qt.Key_Up)
                        current = (current + rows.length - 1) % rows.length;
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                        rows[current]?.run();
                    else if (event.key === Qt.Key_Escape)
                        win.closeMenu();
                    event.accepted = true;
                }

                ColumnLayout {
                    id: menuColumn

                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: menu.rows

                        delegate: Rectangle {
                            id: row

                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            implicitWidth: rowLayout.implicitWidth + 28
                            implicitHeight: 36
                            radius: 14
                            color: menu.current === index ? Appearance.surfaceHighColor : "transparent"
                            Accessible.role: Accessible.MenuItem
                            Accessible.name: modelData.text

                            RowLayout {
                                id: rowLayout

                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 18
                                spacing: 10

                                MaterialSymbol {
                                    icon: row.modelData.icon
                                    font.pixelSize: 18
                                    color: Appearance.fgColor
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: row.modelData.text
                                    font.pixelSize: 13
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: menu.current = row.index
                                onClicked: row.modelData.run()
                            }
                        }
                    }
                }
            }
        }
    }
}
