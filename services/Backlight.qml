import QtQuick
import Quickshell

// The screen's brightness for one place that shows it; the reading is shared (BacklightState)
Scope {
    id: root

    readonly property real percentage: BacklightState.percentage

    signal changed()

    function setBrightness(value) {
        BacklightState.setBrightness(value);
    }

    Connections {
        function onChanged() {
            root.changed();
        }

        target: BacklightState
    }
}
