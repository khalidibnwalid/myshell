pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The brightness of the screen's backlight, read once for the whole shell. udev reports every change (the
// brightness keys, brightnessctl, the slider), so nothing is polled.
Singleton {
    id: root

    // 0-1
    property real percentage: 0
    // a first value has been read; it is not a change
    property bool known: false
    // a change came in while the last one was being read
    property bool again: false

    signal changed()

    function setBrightness(value) {
        setProc.exec(["brightnessctl", "-c", "backlight", "set", Math.round(value * 100) + "%"]);
    }

    function read() {
        if (readProc.running)
            again = true;
        else
            readProc.running = true;
    }

    Component.onCompleted: read()

    Process {
        id: setProc
    }

    Process {
        id: readProc

        // name,class,current,percent,max
        command: ["brightnessctl", "-m", "-c", "backlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\n")[0].split(",");
                const max = parseInt(f[4]);
                const now = parseInt(f[2]);
                if (isNaN(now) || !(max > 0))
                    return;
                const value = now / max;
                if (root.known && Math.abs(value - root.percentage) <= 0.005)
                    return;
                const first = !root.known;
                root.percentage = value;
                root.known = true;
                if (!first)
                    root.changed();
            }
        }
        onExited: {
            if (root.again) {
                root.again = false;
                Qt.callLater(root.read);
            }
        }
    }

    Process {
        running: true
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
        stdout: SplitParser {
            onRead: line => {
                if (/\s(change|add)\s/.test(line))
                    root.read();
            }
        }
    }
}
