pragma Singleton

import "../config/"
import QtQuick
import Quickshell
import Quickshell.Io

// Where the face in front of the camera is, for Octo's eyes while a face scan runs. The helper
// (scripts/face-track.py) watches the colour camera only, never the IR one Howdy scans with, keeps no
// picture and ends as soon as nothing asks for it. Screens ask with want("name", true) and say
// want("name", false) when the scan is over.
Singleton {
    id: root

    property var owners: ({})
    readonly property bool enabled: Config.idle.octoTrack ?? true
    readonly property bool wanted: enabled && !broken && Object.keys(owners).length > 0
    // a face is in view; its place as a gaze offset (see Octo.setTrack)
    property bool seen: false
    property real gazeX: 0
    property real gazeY: 0
    // the camera or Python's OpenCV could not be used: stop trying until the next scan
    property bool broken: false
    property double lastSeen: 0

    function want(key, on) {
        const o = Object.assign({}, owners);
        if (on)
            o[key] = true;
        else
            delete o[key];
        owners = o;
        if (Object.keys(o).length === 0)
            broken = false;
    }

    function take(line) {
        let m = null;
        try {
            m = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (m.error) {
            broken = true;
            seen = false;
        } else if (m.seen) {
            lastSeen = Date.now();
            // the camera does not mirror: someone on your right shows on the picture's left. Octo faces you.
            gazeX = Math.max(-90, Math.min(90, (0.5 - m.x) * 360));
            gazeY = Math.max(-64, Math.min(64, (m.y - 0.6) * 220 - 25));
            seen = true;
        } else {
            seen = false;
        }
    }

    Process {
        running: root.wanted
        command: ["python3", "-I", Quickshell.shellDir + "/scripts/face-track.py"]
        onRunningChanged: if (!running)
            root.seen = false

        stdout: SplitParser {
            onRead: line => root.take(line)
        }
    }

    // a stalled helper must not keep the eyes on an old place
    Timer {
        interval: 300
        running: root.seen
        repeat: true
        onTriggered: if (Date.now() - root.lastSeen > 900)
            root.seen = false
    }
}
