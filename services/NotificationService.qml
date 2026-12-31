pragma Singleton

import "../config"
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// One notification server for the whole shell.
// - `list`: every notification still alive (newest first), shown in the panel
// - `popups`: the transient toasts, hidden after a timeout but kept in `list`
Singleton {
    id: root

    // kept in config.json so it survives a restart
    property bool dnd: Config.notifications.dnd
    onDndChanged: {
        if (Config.notifications.dnd !== dnd)
            Config.notifications.dnd = dnd;
    }

    Connections {
        function onDndChanged() {
            root.dnd = Config.notifications.dnd;
        }

        target: Config.notifications
    }

    readonly property var list: server.trackedNotifications.values.slice().reverse()
    readonly property int count: server.trackedNotifications.values.length
    readonly property alias popups: popupModel
    // notification id -> arrival time (ms)
    property var arrivals: ({})

    function find(id) {
        return server.trackedNotifications.values.find(n => n.id === id) || null;
    }

    // A toast is first marked as leaving, so it can slide out, and removed a moment later
    function hidePopup(id) {
        for (let i = 0; i < popupModel.count; i++) {
            if (popupModel.get(i).nid === id && !popupModel.get(i).leaving) {
                popupModel.setProperty(i, "leaving", true);
                purge.restart();
                break;
            }
        }
    }

    // shows a notification as a toast; one that is on screen already gets the new text and its time again
    function present(notification) {
        if (dnd)
            return;
        const row = {
            "nid": notification.id,
            "summary": notification.summary,
            "body": notification.body,
            "appName": notification.appName,
            "appIcon": notification.appIcon,
            "image": notification.image,
            "timeout": notification.expireTimeout,
            "leaving": false,
            "revision": 0
        };
        for (let i = 0; i < popupModel.count; i++) {
            const old = popupModel.get(i);
            if (old.nid === row.nid && !old.leaving) {
                row.revision = old.revision + 1;
                popupModel.set(i, row);
                return;
            }
        }
        popupModel.append(row);
        // at most three toasts at a time: the oldest leaves the screen (it stays in the panel),
        // so the stack never runs past the window and gets cut off
        for (let i = 0; i < popupModel.count && shownPopups() > 3; i++)
            if (!popupModel.get(i).leaving)
                hidePopup(popupModel.get(i).nid);
    }

    // ids of notifications whose text or picture changed; several changes of one update are shown once
    property var updated: ({})

    function markUpdated(id) {
        updated[id] = true;
        if (!updateTimer.running)
            updateTimer.start();
    }

    Timer {
        id: updateTimer

        interval: 50
        onTriggered: {
            const ids = Object.keys(root.updated);
            root.updated = {};
            for (const id of ids) {
                const n = root.find(Number(id));
                if (!n)
                    continue;
                root.arrivals[n.id] = Date.now();
                root.present(n);
            }
        }
    }

    // the toasts still on screen and not on their way out
    function shownPopups() {
        let n = 0;
        for (let i = 0; i < popupModel.count; i++)
            if (!popupModel.get(i).leaving)
                n++;
        return n;
    }

    // removes the toasts that have finished sliding out
    Timer {
        id: purge

        // a little after the slide-out (Appearance.animNormal) has finished
        interval: Appearance.animNormal + 60
        onTriggered: {
            for (let i = popupModel.count - 1; i >= 0; i--)
                if (popupModel.get(i).leaving)
                    popupModel.remove(i);
        }
    }

    function dismiss(id) {
        hidePopup(id);
        const n = find(id);
        if (n)
            n.dismiss();
    }

    function clearAll() {
        popupModel.clear();
        server.trackedNotifications.values.slice().forEach(n => n.dismiss());
    }

    // "now", "2m", "3h", "4d" — pass the current date so bindings stay live
    function age(id, now) {
        const t = arrivals[id];
        if (!t)
            return "";
        const s = Math.max(0, Math.floor((now.getTime() - t) / 1000));
        if (s < 60)
            return "now";
        if (s < 3600)
            return Math.floor(s / 60) + "m";
        if (s < 86400)
            return Math.floor(s / 3600) + "h";
        return Math.floor(s / 86400) + "d";
    }

    // a picture file sent as the image or icon (a screenshot) rather than an app's own icon, which
    // also arrives as a path: icons live in system or theme folders or have "icon" in their name
    function isPicture(icon) {
        if (!icon || !/\.(png|jpe?g|webp|gif|bmp)$/i.test(icon))
            return false;
        const path = icon.startsWith("image://icon/") ? icon.substring("image://icon/".length) : icon;
        if (!path.startsWith("/") && !path.startsWith("file://"))
            return false;
        return !/^\/(usr|opt|nix|var\/lib|snap)\/|\/(icons?|pixmaps|hicolor|share\/applications)\/|icon|logo/i.test(path.replace("file://", ""));
    }

    function iconSource(icon) {
        if (!icon)
            return "";
        // a file sent as the image (notify-send -i /path/shot.png) comes as image://icon//path: the icon
        // provider hands back an icon-sized copy that looks blurred when shown larger, so read the file itself
        if (icon.startsWith("image://icon//"))
            return "file://" + icon.substring("image://icon/".length);
        if (icon.startsWith("/"))
            return "file://" + icon;
        if (icon.includes("://"))
            return icon;
        return Icons.path(icon, true);
    }

    ListModel {
        id: popupModel
    }

    NotificationServer {
        id: server

        bodySupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: notification => {
            notification.tracked = true;
            const id = notification.id;
            root.arrivals[id] = Date.now();
            notification.closed.connect(() => {
                root.hidePopup(id);
                delete root.arrivals[id];
            });
            // a program that replaces its notification changes this one, without a new onNotification
            for (const name of ["summary", "body", "appName", "appIcon", "image"])
                notification[name + "Changed"].connect(() => root.markUpdated(id));
            root.present(notification);
        }
    }
}
