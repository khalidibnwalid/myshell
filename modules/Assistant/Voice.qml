import "../../config/"
import "../../services/"
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Octo's ears. Runs scripts/octo-voice/daemon.py while Settings > Assistant > Voice is on: say "Octo", then what
// you want ("open Sound settings", "go to workspace 3", "open the timer"). The daemon only understands the
// sentences it is given and answers with one of four things this file knows how to do; nothing it hears is
// ever run as a command. Everything stays on this computer.
Scope {
    id: root

    required property var assistant
    readonly property bool enabled: Config.assistant.voice
    readonly property string home: Quickshell.env("HOME") + "/.cache/quickshell/voice"
    // an exit we did not ask for: try again a few times, then leave it off until it is toggled
    property int restarts: 0
    property bool pause: false
    property bool failed: false

    // "better" or "light" (Settings > Assistant); a change restarts the daemon with the other model
    readonly property string model: Config.assistant.voiceModel === "light" ? "light" : "better"
    onModelChanged: {
        if (daemon.running)
            pause = true;
    }

    onEnabledChanged: {
        restarts = 0;
        failed = false;
        pause = false;
    }

    // the pages and apps it can open, sent whenever they change
    function entities() {
        return JSON.stringify({
            "type": "entities",
            "pages": WindowManager.settingsIndex.map(p => ({
                        "key": p.key,
                        "name": p.name,
                        "keywords": p.keywords || ""
                    })),
            "apps": Apps.enabled.map(a => ({
                        "id": a.id,
                        "name": a.name,
                        "keywords": a.keywords || []
                    }))
        }) + "\n";
    }

    function send() {
        if (daemon.running)
            daemon.write(entities());
    }

    // the live view in Settings is open (or not): the daemon sends the words it would otherwise drop
    function sendPreview() {
        if (daemon.running)
            daemon.write(JSON.stringify({
                "type": "preview",
                "on": VoicePreview.active
            }) + "\n");
    }

    // does what the daemon recognised; every value is checked here
    function run(c) {
        if (c.intent === "page") {
            const known = c.key === "" || WindowManager.settingsIndex.some(p => p.key === c.key);
            if (known)
                WindowManager.openSettings(c.key);
        } else if (c.intent === "workspace") {
            const n = Math.round(Number(c.n));
            if (n >= 1 && n <= 10)
                Hyprland.dispatch("workspace " + n);
        } else if (c.intent === "workspace_step") {
            Hyprland.dispatch("workspace " + (c.by > 0 ? "e+1" : "e-1"));
        } else if (c.intent === "app") {
            Apps.open(String(c.id));
        }
    }

    function onEvent(line) {
        let e;
        try {
            e = JSON.parse(line);
        } catch (err) {
            return;
        }
        if (e.event === "wake") {
            assistant.listen();
        } else if (e.event === "heard") {
            const t = String(e.text || "");
            assistant.heard = t.charAt(0).toUpperCase() + t.slice(1);
        } else if (e.event === "command") {
            run(e);
            assistant.say(String(e.reply || "Done"));
        } else if (e.event === "unknown") {
            assistant.say("Sorry, I didn't catch that");
        } else if (e.event === "timeout") {
            assistant.hide();
        } else if (e.event === "transcript") {
            VoicePreview.add(String(e.text || ""), e.wake === true, "");
        } else if (e.event === "skipped") {
            VoicePreview.add("", false, String(e.text || ""));
        } else if (e.event === "level") {
            VoicePreview.level = Number(e.v) || 0;
        } else if (e.event === "error") {
            failed = true;
            assistant.say(String(e.text || "Voice stopped"));
        }
    }

    Process {
        id: daemon

        command: [root.home + "/venv/bin/python", "-I", Quickshell.shellDir + "/scripts/octo-voice/daemon.py", "--model", root.model]
        running: root.enabled && !root.pause && !root.failed
        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => root.onEvent(data)
        }
        onRunningChanged: {
            if (running) {
                Qt.callLater(root.send);
                Qt.callLater(root.sendPreview);
            } else if (root.enabled && !root.failed && root.restarts < 3) {
                root.restarts++;
                root.pause = true;
                retry.restart();
            }
        }
    }

    Timer {
        id: retry

        interval: 3000
        onTriggered: root.pause = false
    }

    // a run of a minute counts as healthy
    Timer {
        interval: 60000
        running: daemon.running
        repeat: true
        onTriggered: root.restarts = 0
    }

    Connections {
        function onSettingsIndexChanged() {
            root.send();
        }

        target: WindowManager
    }

    Connections {
        function onActiveChanged() {
            root.sendPreview();
        }

        target: VoicePreview
    }
}
