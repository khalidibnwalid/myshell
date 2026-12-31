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
// The apps used last are on top, then folders, then the rest by name. Typing searches, the arrows move, Enter
// opens, Escape goes back one step. Drag an app onto another one to make a folder, or onto the dock to pin it.
// Right-click (or the Menu key) offers the app's own actions, pinning and uninstalling.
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
            // the folder that is open, "" = all apps
            property string openFolder: ""
            readonly property bool inFolder: openFolder !== "" && !!Services.DockApps.folders[openFolder]
            // the app or folder whose menu is open, and where
            property string menuId: ""
            property point menuAt: Qt.point(0, 0)
            // while an app is dragged: the tile it would be grouped with, or the way out of its folder
            property string dropTarget: ""
            property bool dropOut: false

            readonly property var installed: DesktopEntries.applications.values.filter(e => !e.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
            readonly property var recent: inFolder || query.trim() !== "" ? [] : Services.DockApps.recent.filter(id => installed.some(e => e.id === id)).slice(0, columns)

            // ids of the apps and folders shown. A search looks in folders too: names that start with it first, then
            // names that hold every word of it, then descriptions
            readonly property var entries: {
                if (inFolder)
                    return Services.DockApps.folders[openFolder].apps;
                const q = query.trim().toLowerCase();
                if (q === "") {
                    const folders = Services.DockApps.gridFolders;
                    const inside = [].concat(...folders.map(f => Services.DockApps.folders[f]?.apps ?? []));
                    return folders.concat(installed.filter(e => inside.indexOf(e.id) < 0).map(e => e.id));
                }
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
                for (const e of installed) {
                    const r = rank(e);
                    if (r < 3)
                        found[r].push(e.id);
                }
                return found[0].concat(found[1], found[2]);
            }

            function close() {
                Services.DockApps.closeGrid();
            }

            // opens an app or a folder
            function launch(id) {
                if (!id || !open)
                    return;
                if (Services.DockApps.isFolder(id)) {
                    clearSearch();
                    openFolder = id;
                    grid.forceActiveFocus();
                    return;
                }
                const entry = DesktopEntries.byId(id);
                if (!entry)
                    return;
                Services.DockApps.launchEntry(entry);
                close();
            }

            function clearSearch() {
                search.dirty = false;
                query = "";
                search.clear();
            }

            // back from a folder to all apps, on that folder
            function leaveFolder() {
                const from = openFolder;
                openFolder = "";
                Qt.callLater(() => {
                    grid.currentIndex = Math.max(0, entries.indexOf(from));
                    grid.forceActiveFocus();
                });
            }

            function toTop() {
                grid.currentIndex = grid.count > 0 ? 0 : -1;
                grid.positionViewAtBeginning();
            }

            // the keyboard goes below the search box
            function enterList() {
                if (recent.length > 0)
                    grid.headerItem.focusRow();
                else
                    grid.forceActiveFocus();
            }

            function openMenu(id, item, x, y) {
                menuAt = item.mapToItem(null, x, y);
                menuId = id;
                menu.current = 0;
                menu.forceActiveFocus();
            }

            function closeMenu() {
                menuId = "";
                grid.forceActiveFocus();
            }

            function cancelRemoval() {
                Services.AppRemoval.cancel();
                grid.forceActiveFocus();
            }

            // Escape: one step back at a time
            function escapeKey() {
                if (Services.DockApps.gridDragId !== "")
                    Services.DockApps.gridDragId = "";
                else if (menuId !== "")
                    closeMenu();
                else if (inFolder)
                    leaveFolder();
                else if (query !== "") {
                    clearSearch();
                    search.focusInput();
                } else
                    close();
            }

            // --- dragging an app: onto another tile, out of its folder, or onto the dock ---
            function dragStart(id) {
                if (Services.DockApps.isFolder(id))
                    return;
                dropTarget = "";
                dropOut = false;
                Services.DockApps.gridDragId = id;
            }

            function dragTo(x, y) {
                const id = Services.DockApps.gridDragId;
                if (id === "")
                    return;
                Services.DockApps.gridDragX = x;
                Services.DockApps.gridDragBottom = win.height - y;
                const bar = folderBar.mapFromItem(null, x, y);
                dropOut = inFolder && folderBar.contains(bar);
                dropTarget = "";
                const view = grid.mapFromItem(null, x, y);
                if (inFolder || query !== "" || !grid.contains(view))
                    return;
                const at = grid.contentItem.mapFromItem(null, x, y);
                const tile = grid.itemAt(at.x, at.y);
                if (!tile || Math.abs(at.x - tile.x - tile.width / 2) > tile.width * 0.32)
                    return;
                if (Services.DockApps.canGroup(tile.modelData, id))
                    dropTarget = tile.modelData;
            }

            function drop() {
                const id = Services.DockApps.gridDragId;
                if (id !== "" && dropTarget !== "")
                    Services.DockApps.group(dropTarget, id, true);
                else if (id !== "" && dropOut)
                    Services.DockApps.takeOut(openFolder, id);
                else
                    Services.DockApps.dropFromGrid();
                dragEnd();
            }

            function dragEnd() {
                Services.DockApps.gridDragId = "";
                dropTarget = "";
                dropOut = false;
            }

            onQueryChanged: Qt.callLater(toTop)
            onOpenFolderChanged: Qt.callLater(toTop)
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
                    openFolder = "";
                    clearSearch();
                    search.focusInput();
                } else {
                    menuId = "";
                    Services.AppRemoval.cancel();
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

                onTyped: text => {
                    win.openFolder = "";
                    search.append(text);
                }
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
                    visible: !win.inFolder
                    implicitHeight: 44
                    icon: "search"
                    placeholder: "Search apps"
                    value: win.query
                    onEdited: text => win.query = text
                    onAccepted: {
                        if (win.query.trim() !== "")
                            win.launch(win.entries[0]);
                        else
                            win.enterList();
                    }
                    Keys.onDownPressed: win.enterList()
                }

                // an open folder: the way back and its name. An app dropped here leaves the folder
                Rectangle {
                    id: folderBar

                    Layout.fillWidth: true
                    visible: win.inFolder
                    implicitHeight: 44
                    radius: 22
                    color: win.dropOut ? Qt.alpha(Appearance.accentColor, 0.26) : "transparent"
                    border.width: Services.DockApps.gridDragId !== "" ? 1.5 : 0
                    border.color: win.dropOut ? Appearance.accentColor : Appearance.outlineColor

                    StyledText {
                        anchors.centerIn: parent
                        visible: Services.DockApps.gridDragId !== ""
                        text: "Drop here to take it out of the folder"
                        font.pixelSize: 13
                    }

                    RowLayout {
                        anchors.fill: parent
                        visible: Services.DockApps.gridDragId === ""
                        spacing: 8

                        IconButton {
                            icon: "arrow_back"
                            size: 44
                            Accessible.role: Accessible.Button
                            Accessible.name: "All apps"
                            onClicked: win.leaveFolder()
                        }

                        FieldInput {
                            Layout.fillWidth: true
                            implicitHeight: 44
                            value: win.inFolder ? Services.DockApps.folderName(win.openFolder) : ""
                            Accessible.name: "Folder name"
                            onEdited: text => Services.DockApps.renameFolder(win.openFolder, text)
                            onAccepted: grid.forceActiveFocus()
                            Keys.onDownPressed: grid.forceActiveFocus()
                        }
                    }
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
                        // ids, so a tile stays in place while others change
                        model: ScriptModel {
                            values: win.entries
                        }
                        Accessible.role: Accessible.List
                        Accessible.name: win.inFolder ? Services.DockApps.folderName(win.openFolder) : "Apps"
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
                            onTopReached: {
                                if (win.recent.length > 0)
                                    grid.headerItem.focusRow();
                                else if (!win.inFolder)
                                    search.focusInput();
                            }
                        }

                        // the apps used last, in one row above the others
                        header: Column {
                            function focusRow() {
                                grid.positionViewAtBeginning();
                                recentRow.forceActiveFocus();
                            }

                            width: grid.width
                            visible: win.recent.length > 0
                            height: visible ? implicitHeight : 0

                            StyledText {
                                leftPadding: 10
                                topPadding: 4
                                bottomPadding: 4
                                text: "Recently used"
                                color: Appearance.mutedColor
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            ListView {
                                id: recentRow

                                width: parent.width
                                height: grid.cellHeight
                                orientation: ListView.Horizontal
                                interactive: false
                                activeFocusOnTab: true
                                model: ScriptModel {
                                    values: win.recent
                                }
                                Accessible.role: Accessible.List
                                Accessible.name: "Recently used"
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Down)
                                        grid.forceActiveFocus();
                                    else if (event.key === Qt.Key_Up)
                                        search.focusInput();
                                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                        win.launch(win.recent[currentIndex]);
                                    else if (event.key === Qt.Key_Menu && currentItem)
                                        win.openMenu(win.recent[currentIndex], currentItem, currentItem.width / 2, currentItem.height / 2);
                                    else
                                        return;
                                    event.accepted = true;
                                }

                                delegate: AppTile {
                                    required property string modelData
                                    required property int index

                                    width: grid.cellWidth
                                    height: grid.cellHeight
                                    appId: modelData
                                    canDrag: true
                                    current: ListView.isCurrentItem && recentRow.activeFocus
                                    onClicked: win.launch(modelData)
                                    onMenuRequested: (x, y) => win.openMenu(modelData, this, x, y)
                                    onDragStarted: win.dragStart(modelData)
                                    onDragMoved: (x, y) => win.dragTo(x, y)
                                    onDropped: win.drop()
                                    onDragCanceled: win.dragEnd()
                                }
                            }

                            StyledText {
                                leftPadding: 10
                                topPadding: 8
                                bottomPadding: 4
                                text: "All apps"
                                color: Appearance.mutedColor
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }

                        delegate: AppTile {
                            required property string modelData
                            required property int index

                            width: grid.cellWidth
                            height: grid.cellHeight
                            appId: modelData
                            canDrag: !Services.DockApps.isFolder(modelData)
                            current: GridView.isCurrentItem && grid.activeFocus
                            // the first match is what Enter opens
                            highlighted: win.menuId === modelData || (win.query !== "" && index === 0)
                            dropTarget: win.dropTarget === modelData
                            onClicked: {
                                grid.currentIndex = index;
                                win.launch(modelData);
                            }
                            onMenuRequested: (x, y) => {
                                grid.currentIndex = index;
                                win.openMenu(modelData, this, x, y);
                            }
                            onDragStarted: win.dragStart(modelData)
                            onDragMoved: (x, y) => win.dragTo(x, y)
                            onDropped: win.drop()
                            onDragCanceled: win.dragEnd()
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
            AppIcon {
                visible: appId !== ""
                appId: Services.DockApps.gridDragId
                x: Services.DockApps.gridDragX - width / 2
                y: win.height - Services.DockApps.gridDragBottom - height / 2
                scale: win.dropTarget !== "" || Services.DockApps.gridDropTarget !== "" ? 0.7 : 1

                Behavior on scale {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Appearance.easeStandard
                    }
                }
            }

            // a click outside the menu closes only the menu
            MouseArea {
                anchors.fill: parent
                visible: win.menuId !== ""
                acceptedButtons: Qt.AllButtons
                onPressed: win.closeMenu()
            }

            Rectangle {
                id: menu

                property int current: 0
                readonly property var rows: {
                    const id = win.menuId;
                    const apps = Services.DockApps;
                    const row = (icon, text, run) => ({
                                "icon": icon,
                                "text": text,
                                "run": run
                            });
                    if (id === "")
                        return [];
                    if (apps.isFolder(id))
                        return [row("folder_open", "Open or rename", () => {
                                win.closeMenu();
                                win.launch(id);
                            }), row("folder_off", "Ungroup", () => {
                                win.closeMenu();
                                apps.ungroup(id);
                            })];
                    const entry = DesktopEntries.byId(id);
                    if (!entry)
                        return [];
                    const list = [row("play_arrow", "Open", () => win.launch(id))];
                    for (const action of entry.actions ?? [])
                        list.push(row(apps.actionIcon(action.name), action.name, () => {
                            action.execute();
                            win.close();
                        }));
                    if (win.inFolder)
                        list.push(row("drive_file_move", "Take out of folder", () => {
                            win.closeMenu();
                            apps.takeOut(win.openFolder, id);
                        }));
                    const docked = apps.isPinned(id) || apps.folderOf(id, false) !== "";
                    list.push(row(docked ? "keep_off" : "keep", docked ? "Unpin from dock" : "Pin to dock", () => {
                        if (docked)
                            apps.unpin(id);
                        else
                            apps.pin(id);
                        win.closeMenu();
                    }));
                    if (Services.AppRemoval.offered(entry))
                        list.push(row("delete", "Uninstall…", () => {
                            win.closeMenu();
                            Services.AppRemoval.inspect(entry);
                        }));
                    return list;
                }

                visible: win.menuId !== ""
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
                Accessible.name: "App menu"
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

            // --- uninstall? ---
            MouseArea {
                anchors.fill: parent
                visible: Services.AppRemoval.entry !== null
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                onWheel: wheel => wheel.accepted = true
                onClicked: win.cancelRemoval()
            }

            Loader {
                anchors.centerIn: dialog
                active: Services.AppRemoval.entry !== null && !Services.AppRemoval.checking && win.open

                sourceComponent: UninstallDialog {
                    onButtonClicked: key => {
                        if (key !== "remove") {
                            win.cancelRemoval();
                            return;
                        }
                        // the password prompt comes next, so the panel makes room
                        Services.AppRemoval.remove();
                        win.close();
                    }
                }
            }
        }
    }
}
