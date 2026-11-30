import "../../config/"
import QtQuick
import Quickshell
import Quickshell.Io

// Octo as a small assistant at the top middle of the screen. It drops in and waits for an answer; Yes starts
// "listening", where a ring of sound-wave bars stands around the panel's border; No sends it away.
//   qs ipc call assistant ask "Wave hello?"     -> asks (Yes = listening, No = leaves)
//   qs ipc call assistant mic                   -> straight to the listening state
//   qs ipc call assistant say "Done!"           -> just speaks, goes away by itself
//   qs ipc call assistant style chip|island|tab|notch -> the look (also in Settings > Assistant)
//   qs ipc call assistant dismiss
// Other code in the shell uses `Assistant.ask(...)` through the signals `allowed` / `declined`.
// It never takes the keyboard: it is answered with the mouse.
Scope {
    id: root

    property bool shown: false
    // the window stays loaded for a moment after it hides, while it fades out
    property bool linger: false
    onShownChanged: {
        if (shown) {
            lingerTimer.stop();
            linger = true;
        } else {
            lingerTimer.restart();
        }
    }
    property string title: "Octo"
    property string message
    property string allowText: "Allow"
    property string declineText: "Not now"
    // false = only speaks (one button, goes away by itself)
    property bool question: true
    // after Yes: Octo listens and the wave runs around the border
    property bool listening: false
    // the look, from Settings: "chip", "island" or "tab"
    readonly property string style: ["chip", "island", "tab", "notch"].indexOf(Config.assistant.style) >= 0 ? Config.assistant.style : "chip"
    // the last answer, for `qs ipc call assistant answer`
    property string lastAnswer: ""
    // what Octo heard you say after its name (shown in place of "Listening")
    property string heard: ""

    signal allowed
    signal declined

    function ask(message, allowText, declineText, title) {
        root.question = true;
        root.listening = false;
        root.message = message;
        root.allowText = allowText || "Allow";
        root.declineText = declineText || "Not now";
        root.title = title || "Octo";
        sayTimer.stop();
        listenTimer.stop();
        root.shown = true;
    }

    function say(message, title) {
        root.question = false;
        root.listening = false;
        root.message = message;
        root.title = title || "Octo";
        listenTimer.stop();
        root.shown = true;
        sayTimer.restart();
    }

    function listen() {
        root.question = true;
        root.listening = true;
        root.heard = "";
        sayTimer.stop();
        root.shown = true;
        listenTimer.restart();
    }

    function answer(allow) {
        if (!root.shown)
            return;
        root.lastAnswer = allow ? "allow" : "decline";
        if (!root.question)
            return;
        if (allow) {
            root.allowed();
            root.listen();
        } else {
            root.declined();
        }
    }

    function hide() {
        sayTimer.stop();
        listenTimer.stop();
        root.shown = false;
        root.listening = false;
        root.heard = "";
    }

    // "Octo, open Sound settings": the voice (scripts/octo-voice) listens when Settings > Assistant turns it on
    Voice {
        assistant: root
    }

    Timer {
        id: sayTimer

        interval: 5000
        onTriggered: root.shown = false
    }

    Timer {
        id: lingerTimer

        interval: 600
        onTriggered: root.linger = false
    }

    // nothing listens to a microphone yet: the demo stops by itself
    Timer {
        id: listenTimer

        interval: 20000
        onTriggered: root.hide()
    }

    IpcHandler {
        function ask(message: string): void {
            root.ask(message);
        }

        function say(message: string): void {
            root.say(message);
        }

        function mic(): void {
            root.listen();
        }

        function style(name: string): void {
            if (name === "chip" || name === "island" || name === "tab" || name === "notch")
                Config.assistant.style = name;
        }

        // qs ipc call assistant voice on|off|status: the same switch as in Settings > Assistant
        function voice(mode: string): string {
            if (mode === "on" || mode === "off")
                Config.assistant.voice = mode === "on";
            return Config.assistant.voice ? "on" : "off";
        }

        function dismiss(): void {
            root.hide();
        }

        function answer(): string {
            return root.lastAnswer;
        }

        target: "assistant"
    }

    // the window only exists while Octo is on screen
    LazyLoader {
        id: loader

        active: Config.idle.octoEnabled && (root.shown || root.linger)

        AssistantWindow {
            assistant: root
        }
    }
}
