pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Howdy (face recognition, `howdy-next`) as the lock screen uses it. Its config and models belong to
// root, so every read and write goes through pkexec (the shell's own prompt asks for the password).
// Values are read once with load(); edits wait in `draft` until apply() writes them in one go.
Singleton {
    id: root

    readonly property string user: Quickshell.env("USER")
    // the options (see howdy.ini(5)): type is bool, int, real, choice or text
    readonly property var options: [
        { "key": "disabled", "type": "bool", "group": "core", "title": "Howdy switched off", "desc": "Keeps the enrolled faces but never looks for them" },
        { "key": "timeout", "type": "int", "min": 1, "max": 300, "group": "scan", "title": "Scan time", "desc": "Seconds one scan may take before the password is asked" },
        { "key": "abort_if_ssh", "type": "bool", "group": "scan", "title": "Skip over SSH", "desc": "No face scan in an SSH session" },
        { "key": "abort_if_lid_closed", "type": "bool", "group": "scan", "title": "Skip with the lid closed", "desc": "No face scan while the laptop lid is shut" },
        { "key": "detection_notice", "type": "bool", "group": "scan", "title": "Show scan progress", "desc": "A message for each scan attempt" },
        { "key": "no_confirmation", "type": "bool", "group": "scan", "title": "Hide the success message", "desc": "No \"face matched\" message after a match" },
        { "key": "device_path", "type": "text", "group": "camera", "title": "Camera", "desc": "A /dev/v4l/by-path or by-id entry, or /dev/videoN (the IR camera)" },
        { "key": "warn_no_device", "type": "bool", "group": "camera", "title": "Warn when the camera is missing", "desc": "" },
        { "key": "max_height", "type": "int", "min": 32, "max": 4096, "group": "camera", "title": "Frame height limit", "desc": "Smaller frames scan faster, with less detail" },
        { "key": "frame_width", "type": "int", "min": -1, "max": 8192, "group": "camera", "title": "Frame width", "desc": "-1 picks the camera's default" },
        { "key": "frame_height", "type": "int", "min": -1, "max": 8192, "group": "camera", "title": "Frame height", "desc": "-1 picks the camera's default" },
        { "key": "device_fps", "type": "int", "min": 0, "max": 480, "group": "camera", "title": "Frame rate", "desc": "0 leaves it to the camera" },
        { "key": "exposure", "type": "int", "min": -1, "max": 10000, "group": "camera", "title": "Exposure", "desc": "-1 keeps automatic exposure" },
        { "key": "rotate", "type": "choice", "group": "camera", "title": "Orientation", "desc": "How the camera is mounted", "choices": [
                { "label": "Landscape", "value": "0" }, { "label": "Both", "value": "1" }, { "label": "Portrait", "value": "2" }, { "label": "Upside down", "value": "3" }] },
        { "key": "force_mjpeg", "type": "bool", "group": "camera", "title": "Force MJPEG", "desc": "For cameras that need it to deliver frames" },
        { "key": "clahe_enabled", "type": "bool", "group": "image", "title": "Boost contrast", "desc": "CLAHE for dim or flat camera frames" },
        { "key": "clahe_clip_limit", "type": "real", "min": 0.01, "max": 100, "group": "image", "title": "Contrast limit", "desc": "How strongly the contrast is boosted" },
        { "key": "clahe_tile_grid_size", "type": "int", "min": 1, "max": 64, "group": "image", "title": "Contrast grid", "desc": "Size of the grid the contrast is worked out on" },
        { "key": "dark_threshold", "type": "real", "min": 0, "max": 99.9, "group": "image", "title": "Dark frame limit", "desc": "Frames darker than this percentage are skipped" },
        { "key": "yunet_score_threshold", "type": "real", "min": 0, "max": 1, "group": "match", "title": "Face detection score", "desc": "How sure the detector must be that it sees a face" },
        { "key": "yunet_nms_threshold", "type": "real", "min": 0, "max": 1, "group": "match", "title": "Detection overlap", "desc": "Non-maximum suppression of the face detector" },
        { "key": "yunet_top_k", "type": "int", "min": 1, "max": 10000, "group": "match", "title": "Faces kept", "desc": "Most detections kept for matching" },
        { "key": "sface_metric", "type": "choice", "group": "match", "title": "Match measure", "desc": "How two faces are compared", "choices": [
                { "label": "Cosine", "value": "cosine" }, { "label": "L2", "value": "l2" }, { "label": "L2 normalised", "value": "l2norm" }] },
        { "key": "sface_threshold", "type": "real", "min": 0, "max": 4, "group": "match", "title": "Match threshold", "desc": "Cosine (0 to 1): higher is stricter. L2 (0 to 4): lower is stricter" },
        { "key": "end_report", "type": "bool", "group": "debug", "title": "Timing report", "desc": "Print timing details after each scan" }
    ]

    // the values read from /etc/howdy/config.ini, by key
    property var values: ({})
    // edits not written yet
    property var draft: ({})
    // enrolled faces: [{ id, date, label }]
    property var models: []
    property bool loaded: false
    // the howdy program is installed, and the lock screen's PAM service exists
    property bool installed: false
    property bool pamReady: false
    // scripts/polkit-face/install.sh has put Howdy into the polkit PAM service
    property bool polkitReady: false
    property bool busy: false
    property string busyText: ""
    property string error: ""
    readonly property int pending: Object.keys(draft).length

    function checkSetup() {
        installedProc.running = true;
        pamProc.running = true;
        polkitProc.running = true;
    }

    // writes the PAM service the lock screen uses: face first, then the normal login stack
    function setupPam() {
        run("Setting up the lock screen", pamSetupProc, ["pkexec", "sh", "-c", 'printf "%s\\n" "#%PAM-1.0" "# Quickshell lock screen: face first, then the normal login stack (password)" "auth       sufficient   pam_howdy.so" "auth       include      login" "account    include      login" > /etc/pam.d/quickshell-lock', "sh"]);
    }

    Component.onCompleted: checkSetup()

    function option(key) {
        return options.find(o => o.key === key);
    }

    // the value to show: the edit if there is one
    function value(key) {
        return key in draft ? draft[key] : (values[key] ?? "");
    }

    function flag(key) {
        return /^(true|1|yes|on)$/i.test(String(value(key)));
    }

    function edit(key, v) {
        const d = Object.assign({}, draft);
        if (String(v) === String(values[key]))
            delete d[key];
        else
            d[key] = String(v);
        draft = d;
    }

    function discard() {
        draft = {};
    }

    function run(text, proc, args) {
        if (busy)
            return;
        error = "";
        busy = true;
        busyText = text;
        proc.command = args;
        proc.running = true;
    }

    // reads the config and the faces; asks for the password
    function load() {
        run("Reading Howdy's settings", loadProc, ["pkexec", "sh", "-c", 'cat /etc/howdy/config.ini; echo "@@MODELS"; howdy -U "$1" --plain list', "sh", user]);
    }

    function apply() {
        const args = ["pkexec", "sh", "-c", 'while [ $# -gt 1 ]; do howdy set "$1" "$2" || exit 1; shift 2; done', "sh"];
        for (const k in draft)
            args.push(k, draft[k]);
        run("Saving", writeProc, args);
    }

    function addFace(label) {
        const args = ["pkexec", "howdy", "-U", user, "--plain", "-y", "add"];
        if (label)
            args.push(label);
        run("Look at the camera…", modelProc, args);
    }

    function removeFace(id) {
        run("Removing the face", modelProc, ["pkexec", "howdy", "-U", user, "-y", "remove", String(id)]);
    }

    // the model file is JSON; Howdy has no command to relabel a face, so the label is edited in place
    function renameFace(id, label) {
        const code = "import json,os,sys\nu,i,l=sys.argv[1:4]\np='/etc/howdy/models/'+u+'.dat'\nd=json.load(open(p))\nfor m in d:\n    if str(m['id'])==i: m['label']=l\nt=p+'.tmp'\nf=os.open(t,os.O_WRONLY|os.O_CREAT|os.O_TRUNC,0o600)\nos.write(f,json.dumps(d,separators=(',',':')).encode())\nos.close(f)\nos.replace(t,p)\n";
        run("Renaming the face", modelProc, ["pkexec", "python3", "-c", code, user, String(id), label]);
    }

    // a fresh scan under the same label replaces the old one; when it fails the old one is put back
    function rescanFace(id, label) {
        run("Look at the camera…", modelProc, ["pkexec", "sh", "-c", 'f=/etc/howdy/models/$1.dat; b=$f.quickshell-backup; cp -p "$f" "$b" || exit 1; if howdy -U "$1" -y remove "$2" && howdy -U "$1" --plain -y add "$3"; then rm -f "$b"; else mv -f "$b" "$f"; exit 1; fi', "sh", user, String(id), label]);
    }

    // how closely a face must match, as steps of the cosine threshold (higher is stricter)
    readonly property var strictness: [
        { "label": "Loose", "value": "0.60" },
        { "label": "Normal", "value": "0.6942" },
        { "label": "Strict", "value": "0.78" }
    ]

    function clearFaces() {
        run("Removing all faces", modelProc, ["pkexec", "howdy", "-U", user, "-y", "clear"]);
    }

    function parse(text) {
        const out = {};
        const parts = text.split("@@MODELS");
        for (const line of parts[0].split(/\r?\n/)) {
            const m = /^\s*([a-z_0-9]+)\s*=\s*(.*?)\s*$/.exec(line);
            if (m)
                out[m[1]] = m[2];
        }
        values = out;
        const list = [];
        for (const line of (parts[1] || "").split(/\r?\n/)) {
            const f = line.split(",");
            if (f.length >= 3 && /^\d+$/.test(f[0]))
                list.push({ "id": f[0], "date": f[1], "label": f.slice(2).join(",") });
        }
        models = list;
        loaded = true;
    }

    function finish(code, err) {
        busy = false;
        // 126 and 127: the password prompt was dismissed
        if (code !== 0 && code !== 126 && code !== 127)
            error = (err || "").trim().split("\n").pop() || "Howdy reported an error";
    }

    Process {
        id: loadProc

        stdout: StdioCollector {
            onStreamFinished: if (text.indexOf("[core]") >= 0)
                root.parse(text)
        }

        stderr: StdioCollector {
            id: loadErr
        }

        onExited: code => root.finish(code, loadErr.text)
    }

    Process {
        id: writeProc

        stderr: StdioCollector {
            id: writeErr
        }

        onExited: code => {
            root.finish(code, writeErr.text);
            if (code === 0) {
                root.draft = {};
                root.load();
            }
        }
    }

    Process {
        id: modelProc

        stderr: StdioCollector {
            id: modelErr
        }

        onExited: code => {
            root.finish(code, modelErr.text);
            root.load();
        }
    }

    Process {
        id: installedProc

        command: ["sh", "-c", "command -v howdy"]
        onExited: code => root.installed = code === 0
    }

    Process {
        id: pamProc

        command: ["test", "-r", "/etc/pam.d/quickshell-lock"]
        onExited: code => root.pamReady = code === 0
    }

    Process {
        id: pamSetupProc

        stderr: StdioCollector {
            id: pamErr
        }

        onExited: code => {
            root.finish(code, pamErr.text);
            root.checkSetup();
        }
    }

    Process {
        id: polkitProc

        command: ["sh", "-c", "grep -q quickshell-polkit /etc/pam.d/polkit-1"]
        onExited: code => root.polkitReady = code === 0
    }
}
