pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// What the dock shows: the pinned apps (in the user's order), then every running
// app that is not pinned. Windows are grouped by app. A pin can also be a folder of apps ("folder:..."),
// and the all-apps panel has folders of its own; both kinds are kept in `folders`.
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell"
    // desktop entry ids and folder ids, in dock order
    property var pins: []
    property bool loaded: false

    // the button for all apps is an item of the dock like the others: last, or among the pins once it was dragged there
    readonly property string allAppsId: "*all-apps"
    // folder id -> { name, apps: [desktop entry ids] }, and the ones shown in the all-apps panel
    property var folders: ({})
    property var gridFolders: []

    // id -> { id, entry, name, icon, pinned, windows: [HyprlandToplevel] }. A folder has `folder: true`, its
    // `members` and all their windows; an app inside one has its `folderId`.
    readonly property var apps: {
        const map = {};
        // re-evaluate when the list of installed apps changes
        DesktopEntries.applications.values;
        const add = (id, entry, name, more) => {
            map[id] = Object.assign({
                "id": id,
                "entry": entry,
                "name": entry?.name || name,
                "icon": iconFor(entry, name),
                "pinned": false,
                "folder": false,
                "folderId": "",
                "windows": []
            }, more);
        };
        add(allAppsId, null, "All apps", {
            "pinned": isPinned(allAppsId)
        });
        for (const id of pins) {
            if (id === allAppsId)
                continue;
            if (!isFolder(id)) {
                add(id, DesktopEntries.byId(id), id, {
                    "pinned": true
                });
                continue;
            }
            const members = folders[id]?.apps ?? [];
            map[id] = {
                "id": id,
                "entry": null,
                "name": folderName(id),
                "icon": "",
                "pinned": true,
                "folder": true,
                "folderId": "",
                "members": members,
                "windows": []
            };
            for (const m of members)
                add(m, DesktopEntries.byId(m), m, {
                    "folderId": id
                });
        }
        for (const t of Hyprland.toplevels.values) {
            const cls = windowClass(t) === "" ? "" : windowId(t);
            if (cls === "")
                continue;
            const entry = DesktopEntries.heuristicLookup(cls);
            const id = entry?.id || cls;
            if (!map[id])
                add(id, entry, cls, {});
            map[id].windows.push(t);
            if (map[id].folderId !== "")
                map[map[id].folderId].windows.push(t);
        }
        return map;
    }
    // dock order: pins first, then the other running apps in the order they were opened, then the all-apps button
    readonly property var order: pins.concat(Object.keys(apps).filter(id => id !== allAppsId && !apps[id].pinned && apps[id].folderId === ""), isPinned(allAppsId) ? [] : [allAppsId])
    readonly property int pinnedCount: pins.length

    // The shell's own windows share one app id, so each app (Processes, Timer…) is told apart by its title and
    // has its own desktop entry (installed by scripts/install-apps.py).
    function windowId(toplevel) {
        const cls = windowClass(toplevel);
        const app = Apps.byTitle(toplevel.title);
        if (app && (cls.endsWith("noctalia-qs") || cls === "quickshell"))
            return "quickshell-" + app.id;
        return cls;
    }

    function windowClass(toplevel) {
        return toplevel.wayland?.appId || toplevel.lastIpcObject?.class || "";
    }

    function iconFor(entry, fallback) {
        return Icons.path(entry?.icon || fallback, true) || Icons.path("application-x-executable", true);
    }

    function isPinned(id) {
        return pins.indexOf(id) >= 0;
    }

    // pins the app at `index` (end of the pins when omitted); moves it if already pinned or in a dock folder
    function pin(id, index) {
        leaveDock(id, index === undefined ? -1 : index, "");
        save();
    }

    function unpin(id) {
        if (isFolder(id))
            forgetFolder(id);
        leaveDock(id, -2, "");
        save();
    }

    // takes the app out of the pins and dock folders, then puts it at `index` (-1: the end, -2: nowhere)
    function leaveDock(id, index, keepFolder) {
        const inside = folderOf(id, false);
        if (inside !== "" && inside !== keepFolder)
            takeOut(inside, id);
        const rest = pins.filter(p => p !== id);
        if (index > -2)
            rest.splice(index < 0 ? rest.length : Math.min(rest.length, index), 0, id);
        pins = rest;
    }

    // --- folders ---
    function isFolder(id) {
        return String(id).startsWith("folder:");
    }

    function folderName(id) {
        return (folders[id]?.name ?? "").trim() || "Folder";
    }

    // the folder of the dock (or of the all-apps panel) that holds the app, or ""
    function folderOf(id, inGrid) {
        return (inGrid ? gridFolders : pins.filter(isFolder)).find(f => (folders[f]?.apps ?? []).indexOf(id) >= 0) ?? "";
    }

    // an app can be dropped on another app or on a folder; a folder cannot go into one
    function canGroup(target, id) {
        return target !== id && !isFolder(id) && !!DesktopEntries.byId(id) && (isFolder(target) || !!DesktopEntries.byId(target));
    }

    // what both apps are for, as the first name of a new folder
    function sharedName(a, b) {
        const names = [["Game", "Games"], ["Development", "Development"], ["Graphics", "Graphics"], ["AudioVideo", "Media"], ["Audio", "Media"], ["Video", "Media"], ["Office", "Office"], ["Network", "Internet"], ["Education", "Education"], ["Settings", "Settings"], ["System", "System"], ["Utility", "Utilities"]];
        const first = DesktopEntries.byId(a)?.categories ?? [];
        const second = DesktopEntries.byId(b)?.categories ?? [];
        return (names.find(n => first.indexOf(n[0]) >= 0 && second.indexOf(n[0]) >= 0) ?? ["", "Folder"])[1];
    }

    function setFolder(id, value) {
        const next = Object.assign({}, folders);
        if (value)
            next[id] = value;
        else
            delete next[id];
        folders = next;
    }

    function forgetFolder(id) {
        gridFolders = gridFolders.filter(f => f !== id);
        setFolder(id, null);
        saveFolders();
    }

    // drops an app on another one (they become a folder) or on a folder (it joins it)
    function group(target, id, inGrid) {
        if (!canGroup(target, id) || folderOf(id, inGrid) === target)
            return;
        if (inGrid) {
            const old = folderOf(id, true);
            if (old !== "")
                takeOut(old, id);
        } else {
            leaveDock(id, -2, "");
        }
        if (isFolder(target)) {
            setFolder(target, {
                "name": folders[target].name,
                "apps": folders[target].apps.concat([id])
            });
        } else {
            const folder = "folder:" + Date.now().toString(36);
            setFolder(folder, {
                "name": sharedName(target, id),
                "apps": [target, id]
            });
            if (inGrid)
                gridFolders = gridFolders.concat([folder]);
            else
                pins = pins.map(p => p === target ? folder : p);
        }
        save();
        saveFolders();
    }

    // takes an app out of a folder; a folder with one app left is that app again
    function takeOut(folder, id) {
        const left = (folders[folder]?.apps ?? []).filter(a => a !== id);
        if (left.length > 1) {
            setFolder(folder, {
                "name": folders[folder].name,
                "apps": left
            });
            saveFolders();
            return;
        }
        pins = pins.map(p => p === folder ? left[0] : p).filter(p => p !== undefined);
        forgetFolder(folder);
        save();
    }

    // the apps of a folder stand on their own again, in its place
    function ungroup(folder) {
        const members = folders[folder]?.apps ?? [];
        const at = pins.indexOf(folder);
        if (at >= 0) {
            const next = pins.slice();
            next.splice(at, 1, ...members);
            pins = next;
            save();
        }
        forgetFolder(folder);
    }

    function renameFolder(folder, name) {
        if (!folders[folder])
            return;
        setFolder(folder, {
            "name": name,
            "apps": folders[folder].apps
        });
        saveFolders();
    }

    // an uninstalled app leaves the dock and every folder
    function forgetApp(id) {
        const inGrid = folderOf(id, true);
        if (inGrid !== "")
            takeOut(inGrid, id);
        leaveDock(id, -2, "");
        save();
    }

    function saveFolders() {
        foldersFile.setText(JSON.stringify({
            "folders": folders,
            "grid": gridFolders
        }) + "\n");
    }

    FileView {
        id: foldersFile

        path: root.stateDir + "/app-folders.json"
        blockLoading: true
        printErrors: false
    }

    // --- the app in use: what was used last, and which notifications were seen ---
    readonly property string focusedId: {
        const t = Hyprland.activeToplevel;
        if (!t || windowClass(t) === "")
            return "";
        const cls = windowId(t);
        return DesktopEntries.heuristicLookup(cls)?.id || cls;
    }
    // desktop entry ids, the last used first
    property var recent: []

    // "" for a window without a desktop entry; follows the list of apps, which is read after the first window
    readonly property string usedId: {
        DesktopEntries.applications.values;
        const entry = DesktopEntries.byId(focusedId);
        return entry && !entry.noDisplay ? entry.id : "";
    }

    onFocusedIdChanged: markSeen()
    onUsedIdChanged: noteUsed()

    function noteUsed() {
        if (usedId === "" || recent[0] === usedId)
            return;
        recent = [usedId].concat(recent.filter(id => id !== usedId)).slice(0, 14);
        recentTimer.restart();
    }

    Timer {
        id: recentTimer

        interval: 3000
        onTriggered: recentFile.setText(JSON.stringify(root.recent) + "\n")
    }

    FileView {
        id: recentFile

        path: root.stateDir + "/recent-apps.json"
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        try {
            const data = JSON.parse(foldersFile.text());
            folders = data.folders ?? {};
            gridFolders = (data.grid ?? []).filter(f => folders[f]);
        } catch (e) {}
        try {
            const data = JSON.parse(recentFile.text());
            if (Array.isArray(data))
                recent = recent.concat(data.filter(id => recent.indexOf(id) < 0)).slice(0, 14);
        } catch (e) {}
        // the window in front when the shell starts does not count as a change
        noteUsed();
    }

    // --- badges: notifications of an app that came since it was last in front ---
    // ids of notifications already seen
    property var seen: ({})
    // app or folder id -> how many
    readonly property var unread: {
        const out = {};
        for (const n of NotificationService.list) {
            if (seen[n.id])
                continue;
            const id = senderOf(n);
            if (id === "")
                continue;
            out[id] = (out[id] || 0) + 1;
            const folder = folderOf(id, false);
            if (folder !== "")
                out[folder] = (out[folder] || 0) + 1;
        }
        return out;
    }

    function senderOf(n) {
        const hint = (n.desktopEntry || "").replace(/\.desktop$/, "");
        const entry = (hint !== "" ? DesktopEntries.byId(hint) || DesktopEntries.heuristicLookup(hint) : null) || (n.appName ? DesktopEntries.heuristicLookup(n.appName) : null);
        return entry?.id ?? "";
    }

    function markSeen() {
        const next = {};
        let changed = false;
        for (const n of NotificationService.list) {
            if (seen[n.id])
                next[n.id] = true;
            else if (focusedId !== "" && senderOf(n) === focusedId)
                next[n.id] = changed = true;
        }
        if (changed || Object.keys(next).length !== Object.keys(seen).length)
            seen = next;
    }

    Connections {
        function onListChanged() {
            root.markSeen();
        }

        target: NotificationService
    }

    // --- files dropped on an icon ---
    // the app says in its desktop entry that it opens files
    function takesFiles(id) {
        return /%[fFuU]/.test(DesktopEntries.byId(id)?.execString ?? "");
    }

    function openFiles(id, urls) {
        Quickshell.execDetached(["gtk-launch", id + ".desktop"].concat(urls));
    }

    function launch(id) {
        const entry = apps[id]?.entry;
        if (entry)
            entry.execute();
    }

    // starts any installed app; through the launcher's list, so it counts for the order of its results
    function launchEntry(entry) {
        const app = Search.allApps.find(a => a.id === entry.id);
        if (app)
            app.execute();
        else
            entry.execute();
    }

    // symbol for an action of a desktop entry ("New private window")
    function actionIcon(name) {
        if (/private|incognito/i.test(name))
            return "visibility_off";
        if (/window/i.test(name))
            return "open_in_new";
        return /tab|page/i.test(name) ? "tab" : "bolt";
    }

    // --- the panel with all apps (modules/Dock/AppGrid.qml) ---
    // the screen it is open on; "" = closed
    property string gridScreen: ""
    // an app being dragged from the panel: its id and the pointer, from the left and the bottom of the
    // panel's window (the dock's window has the same edges). The dock answers with the place it would get.
    property string gridDragId: ""
    property real gridDragX: 0
    property real gridDragBottom: 0
    property int gridDropIndex: -1
    // the pinned app or folder under it, to be grouped with
    property string gridDropTarget: ""

    // the drag ended: pinned at its place, or grouped, when it is over the dock
    function dropFromGrid() {
        if (gridDragId !== "" && gridDropTarget !== "")
            group(gridDropTarget, gridDragId, false);
        else if (gridDragId !== "" && gridDropIndex >= 0)
            pin(gridDragId, gridDropIndex);
        gridDragId = "";
    }

    // "" = the screen in use
    function openGrid(screen) {
        gridScreen = screen || Hyprland.focusedMonitor?.name || Quickshell.screens[0].name;
    }

    function closeGrid() {
        gridDragId = "";
        gridScreen = "";
    }

    function toggleGrid(screen) {
        if (gridScreen !== "")
            closeGrid();
        else
            openGrid(screen);
    }

    function focusWindow(toplevel) {
        if (toplevel.wayland)
            toplevel.wayland.activate();
        else
            HyprCommand.focusWindow("0x" + toplevel.address);
    }

    // Click on a dock icon: launch when nothing is open, otherwise focus the app,
    // moving on to its next window when one of them already has the focus.
    function activate(id) {
        const app = apps[id];
        if (!app)
            return;
        if (app.windows.length === 0) {
            launch(id);
            return;
        }
        const current = app.windows.findIndex(w => w.activated);
        focusWindow(app.windows[(current + 1) % app.windows.length]);
    }

    function closeAll(id) {
        for (const w of apps[id]?.windows ?? []) {
            if (w.wayland)
                w.wayland.close();
        }
    }

    function save() {
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/dock.json\"", "sh", stateDir, JSON.stringify(pins)]);
    }

    Process {
        command: ["cat", root.stateDir + "/dock.json"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    if (Array.isArray(data))
                        root.pins = data.filter(id => typeof id === "string" && (!root.isFolder(id) || root.folders[id]));
                } catch (e) {
                    // first run: start with the apps launched most often from the search
                    root.seedPending = true;
                    root.seed();
                }
                root.loaded = true;
            }
        }
    }

    property bool seedPending: false

    function seed() {
        const usage = Search.usageData || {};
        const top = Object.keys(usage).sort((a, b) => usage[b] - usage[a]).slice(0, 5);
        if (!seedPending || top.length === 0)
            return;
        seedPending = false;
        pins = top;
    }

    // the usage file may load after ours
    Connections {
        function onUsageDataChanged() {
            root.seed();
        }

        target: Search
    }
}
