pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Uninstalls an app from the all-apps panel. inspect() only looks: where the app comes from (a package, a
// Flatpak, or just a launcher in the home folder) and what would go with it. remove() does it, and asks for
// the administrator password when it is a package.
Singleton {
    id: root

    // the desktop entry asked about; null = nobody asks
    property var entry: null
    property bool checking: false
    // "package", "flatpak", "file" (only a launcher) or "" (unknown)
    property string kind: ""
    // the package name, the Flatpak id or the path of the launcher
    property string ref: ""
    property string scope: ""
    // packages that go too, and the names of other apps among them
    property var packages: []
    property var otherApps: []
    // why it cannot be removed
    property string problem: ""

    // the system or this shell would stop working without these
    readonly property var essential: ["noctalia-qs", "quickshell", "quickshell-git", "hyprland", "base", "pacman", "glibc", "systemd", "polkit", "greetd", "qt6-base", "qt6-declarative", "networkmanager", "pipewire"]

    // the shell's own apps are switched off in Settings instead
    function offered(entry) {
        return !!entry && !entry.id.startsWith("quickshell-");
    }

    function inspect(which) {
        entry = which;
        kind = ref = scope = problem = "";
        packages = [];
        otherApps = [];
        checking = true;
        look.running = false;
        look.command = ["sh", "-c", look.script, "sh", which.id];
        look.running = true;
    }

    function cancel() {
        look.running = false;
        checking = false;
        entry = null;
    }

    function read(text) {
        const others = [];
        const why = [];
        for (const line of text.split("\n")) {
            const [key, value, more] = line.split("\t");
            if (key === "kind")
                kind = value;
            else if (key === "ref")
                ref = value;
            else if (key === "scope")
                scope = value;
            else if (key === "package")
                packages = packages.concat([value]);
            else if (key === "app")
                others.push(value);
            else if (key === "problem")
                why.push(value);
        }
        otherApps = others.map(id => DesktopEntries.byId(id)).filter(e => e && !e.noDisplay && e.id !== entry?.id).map(e => e.name);
        const needed = packages.filter(p => essential.indexOf(p) >= 0 || /^linux(-|$)/.test(p));
        if (needed.length > 0)
            problem = "This would also remove " + needed.join(", ") + ", which the system or this desktop needs.";
        else if (why.length > 0) {
            const users = why.map(l => l.match(/required by (\S+)/)?.[1]).filter(x => x);
            problem = users.length > 0 ? "Other packages need it: " + users.slice(0, 6).join(", ") + (users.length > 6 ? " and " + (users.length - 6) + " more" : "") + "." : why[0];
        } else if (kind === "")
            problem = "No package manager here knows where it came from.";
        checking = false;
    }

    function remove() {
        if (!entry || checking || problem !== "" || work.running)
            return;
        work.app = entry.id;
        work.name = entry.name;
        work.command = kind === "package" ? ["pkexec", "pacman", "-Rs", "--noconfirm", ref] : kind === "flatpak" ? ["flatpak", "uninstall", "--" + scope, "-y", "--noninteractive", ref] : ["gio", "trash", ref];
        work.running = true;
        entry = null;
    }

    Process {
        id: look

        // the first match in the data folders is the entry in use, as for the desktop
        readonly property string script: `
            id=$1; file=
            data=\${XDG_DATA_HOME:-$HOME/.local/share}
            IFS=:
            for d in $data \${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
                [ -f "$d/applications/$id.desktop" ] && { file=$d/applications/$id.desktop; break; }
            done
            unset IFS
            [ -n "$file" ] || exit 0
            case $file in
            */flatpak/exports/*)
                ref=$(sed -n 's/^X-Flatpak=//p' "$file" | head -n 1)
                printf 'kind\\tflatpak\\nref\\t%s\\n' "\${ref:-$id}"
                case $file in "$HOME"/*) printf 'scope\\tuser\\n';; *) printf 'scope\\tsystem\\n';; esac
                exit 0;;
            "$data"/*)
                printf 'kind\\tfile\\nref\\t%s\\n' "$file"
                exit 0;;
            esac
            pkg=$(pacman -Qqo "$file" 2>/dev/null | head -n 1)
            [ -n "$pkg" ] || exit 0
            printf 'kind\\tpackage\\nref\\t%s\\n' "$pkg"
            if out=$(LC_ALL=C pacman -Rs --print --print-format %n "$pkg" 2>&1); then
                printf '%s\\n' "$out" | sed 's/^/package\\t/'
                pacman -Qql $out 2>/dev/null | sed -n 's|^/usr/share/applications/\\(.*\\)\\.desktop$|app\\t\\1|p'
            else
                printf '%s\\n' "$out" | grep '^::' | sed 's/^/problem\\t/'
                printf 'problem\\tThe package manager refuses to remove it.\\n'
            fi`

        stdout: StdioCollector {
            onStreamFinished: {
                if (root.checking)
                    root.read(this.text);
            }
        }
    }

    Process {
        id: work

        property string app
        property string name

        onExited: code => {
            // 126 and 127: the password prompt was closed
            if (code === 126 || code === 127)
                return;
            if (code === 0)
                DockApps.forgetApp(app);
            const said = errors.text.trim().split("\n").pop();
            Quickshell.execDetached(["notify-send", "-a", "Apps", code === 0 ? name + " was removed" : name + " could not be removed", code === 0 ? "" : said]);
        }

        stderr: StdioCollector {
            id: errors
        }
    }
}
