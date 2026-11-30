pragma Singleton

import QtQuick
import Quickshell

// What Octo's ears hear, for the live view in Settings > Assistant. The page sets `active` while it is shown;
// only then does the voice daemon (modules/Assistant/Voice.qml) send every spoken segment, also the ones that
// are not for Octo. Kept in memory only, newest first, and gone as soon as the page closes.
Singleton {
    id: root

    property bool active: false
    // [{ text, wake, note }]
    property var lines: []
    // 0..1, how far above the room's noise the microphone is
    property real level: 0

    function add(text, wake, note) {
        lines = [
            {
                "text": text,
                "wake": wake,
                "note": note
            }
        ].concat(lines).slice(0, 8);
    }

    onActiveChanged: {
        if (!active) {
            lines = [];
            level = 0;
        }
    }
}
