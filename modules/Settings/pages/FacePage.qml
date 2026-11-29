import "../../../components"
import "../../../components/octo"
import "../../../config"
import "../../../services"
import QtQuick
import QtQuick.Layouts
import Quickshell

SettingsPage {
    id: page

    // which of the mascot's colours the picker is editing: "octoFill", "octoBorder" or "octoFace"
    property string pickKey: ""
    property string previewMood: "scan"
    // "": the overview; or "mascot", "faces", "scanning", "advanced"
    property string inner: ""
    readonly property var innerNames: ({
            "mascot": ["Mascot", "How Octo looks while the scan runs"],
            "faces": ["Faces", "Who the lock screen knows"],
            "scanning": ["Scanning and camera", "How a scan runs and which camera it uses"],
            "advanced": ["Advanced", "Image processing and the numbers behind a match"]
        })

    function isHex(text) {
        return /^#[0-9a-f]{6}$/i.test(text);
    }

    function pickOcto(key, title) {
        pickKey = key;
        colorPicker.openWith(Config.idle[key], title);
    }

    // a number typed into a Howdy field, kept only when it is inside the option's range
    function setNumber(opt, text) {
        const n = Number(String(text).trim());
        if (String(text).trim() === "" || isNaN(n) || n < opt.min || n > opt.max)
            return;
        if (opt.type === "int" && Math.round(n) !== n)
            return;
        Howdy.edit(opt.key, n);
    }

    onInnerChanged: swap()
    title: inner === "" ? "Face unlock" : innerNames[inner][0]
    subtitle: inner === "" ? (Config.idle.faceUnlock ? "The lock screen looks for your face first" : "Face unlock is off") : innerNames[inner][1]
    Component.onCompleted: {
        Howdy.checkSetup();
        if (!Howdy.loaded && !Howdy.busy)
            Howdy.load();
    }

    // the setup steps are done in a terminal: notice them while the page is open
    Timer {
        interval: 3000
        running: page.visible
        repeat: true
        onTriggered: Howdy.checkSetup()
    }

    headerActions: [
        PillButton {
            visible: page.inner !== ""
            icon: "arrow_back"
            text: "Face unlock"
            onClicked: page.inner = ""
        },
        PillButton {
            visible: Howdy.pending > 0
            text: "Discard"
            onClicked: Howdy.discard()
        },
        PillButton {
            visible: Howdy.pending > 0
            toggled: true
            text: "Apply " + Howdy.pending + (Howdy.pending === 1 ? " change" : " changes")
            onClicked: Howdy.apply()
        }
    ]

    ColorPicker {
        id: colorPicker

        recents: Config.recentColors || []
        onPreviewed: c => Config.idle[page.pickKey] = Qt.rgba(c.r, c.g, c.b, 1).toString()
        onApplied: c => {
            Config.idle[page.pickKey] = Qt.rgba(c.r, c.g, c.b, 1).toString();
            Config.addRecentColor(Qt.rgba(c.r, c.g, c.b, 1).toString());
        }
        onCancelled: Config.idle[page.pickKey] = colorPicker.original.toString()
    }

    SettingGroup {
        visible: page.inner === ""
        title: "Unlock"

        SettingRow {
            icon: "face_unlock"
            title: "Unlock with your face"
            description: "The IR camera looks for you first; the password always works as well"

            ToggleSwitch {
                checked: Config.idle.faceUnlock
                onToggled: on => Config.idle.faceUnlock = on
            }
        }

        SettingRow {
            icon: "power_settings_new"
            title: "Howdy"
            description: Howdy.loaded ? (Howdy.flag("disabled") ? "Switched off: no scan runs, your faces are kept" : "On: face recognition is allowed to unlock") : "Needs your password once to read Howdy's settings"

            PillButton {
                visible: !Howdy.loaded
                text: Howdy.busy ? "Reading…" : "Read settings"
                onClicked: Howdy.load()
            }

            ToggleSwitch {
                visible: Howdy.loaded
                checked: !Howdy.flag("disabled")
                onToggled: on => {
                    Howdy.edit("disabled", on ? "false" : "true");
                    Howdy.apply();
                }
            }
        }

        SettingRow {
            icon: "admin_panel_settings"
            title: "Administrator prompts"
            description: Howdy.polkitReady ? "Octo looks for you in password prompts. After it knows you, you choose Allow or Decline; without a match the password works as usual" : "Needs a one-time setup that only root can do: copy the command, run it in a terminal, then come back"

            PillButton {
                visible: !Howdy.polkitReady
                icon: "content_copy"
                text: "Copy command"
                onClicked: Quickshell.clipboardText = "sudo " + Quickshell.shellDir + "/scripts/polkit-face/install.sh"
            }

            ToggleSwitch {
                visible: Howdy.polkitReady
                checked: Config.polkit.faceUnlock
                onToggled: on => Config.polkit.faceUnlock = on
            }
        }

        SettingRow {
            visible: !Howdy.pamReady
            icon: "build"
            title: "The lock screen is not set up for faces yet"
            description: "It needs its own PAM service, /etc/pam.d/quickshell-lock: face first, then your normal password. The system's login is not touched"

            PillButton {
                text: "Set up"
                onClicked: Howdy.setupPam()
            }
        }

        SettingRow {
            visible: Howdy.busy || Howdy.error !== ""
            icon: Howdy.error !== "" ? "error" : "hourglass_top"
            title: Howdy.error !== "" ? "Howdy said no" : Howdy.busyText
            description: Howdy.error !== "" ? Howdy.error : "Waiting for Howdy"
        }
    }

    SettingGroup {
        visible: Howdy.loaded && page.inner === ""
        title: "Recognition"

        SettingRow {
            visible: Howdy.value("sface_metric") === "cosine"
            icon: "tune"
            title: "How strict"
            description: "How closely a face must match. Strict is safer, Loose recognises you more often · the exact number is under Advanced"

            Segmented {
                model: Howdy.strictness
                value: {
                    const t = Number(Howdy.value("sface_threshold"));
                    let best = Howdy.strictness[1].value;
                    let gap = 1e9;
                    for (const o of Howdy.strictness) {
                        const g = Math.abs(Number(o.value) - t);
                        if (g < gap) {
                            gap = g;
                            best = o.value;
                        }
                    }
                    return best;
                }
                onSelected: v => Howdy.edit("sface_threshold", v)
            }
        }

        SettingRow {
            icon: "timer"
            title: "Scan time"
            description: "How long one scan may take before the password is asked. Shorter feels snappier, longer is kinder in dim light"

            StyledText {
                Layout.preferredWidth: 50
                horizontalAlignment: Text.AlignRight
                text: Howdy.value("timeout") + " s"
                font.weight: Font.Medium
            }

            PillSlider {
                implicitWidth: 260
                implicitHeight: 36
                icon: "timer"
                value: (Number(Howdy.value("timeout")) - 1) / 14
                onDragged: v => Howdy.edit("timeout", Math.round(1 + v * 14))
            }
        }

        SettingRow {
            icon: "laptop_chromebook"
            title: "Skip with the lid closed"
            description: "No scan while the laptop lid is shut, e.g. when it is docked"

            ToggleSwitch {
                checked: Howdy.flag("abort_if_lid_closed")
                onToggled: on => Howdy.edit("abort_if_lid_closed", on ? "true" : "false")
            }
        }
    }

    SettingGroup {
        visible: page.inner === ""
        title: "More"

        Repeater {
            model: [
                { "key": "mascot", "icon": "smart_toy", "title": "Mascot", "needsHowdy": false },
                { "key": "faces", "icon": "face", "title": "Faces", "needsHowdy": true },
                { "key": "scanning", "icon": "videocam", "title": "Scanning and camera", "needsHowdy": true },
                { "key": "advanced", "icon": "tune", "title": "Advanced", "needsHowdy": true }
            ]

            SettingRow {
                id: navRow

                required property var modelData

                visible: !modelData.needsHowdy || Howdy.loaded
                // a soft highlight under the pointer; the whole row opens the page
                color: navHover.hovered ? Qt.tint(Appearance.surfaceColor, Qt.alpha(Appearance.fgColor, 0.07)) : Appearance.surfaceColor
                icon: modelData.icon
                title: modelData.title
                description: modelData.key === "mascot" ? (Config.idle.octoEnabled ? "Octo is shown while the scan runs · colours, opacity, size" : "Switched off") : (modelData.key === "faces" ? (Howdy.models.length === 1 ? "1 face enrolled" : Howdy.models.length + " faces enrolled") + " · add, rename, scan again" : (modelData.key === "scanning" ? "Camera, orientation, messages and when a scan is skipped" : "Image processing, detection and the match numbers"))

                Behavior on color {
                    ColorAnimation {
                        duration: Appearance.animFast
                    }
                }

                HoverHandler {
                    id: navHover

                    parent: navRow
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    parent: navRow
                    onTapped: page.inner = navRow.modelData.key
                }

                IconButton {
                    size: 32
                    iconSize: 22
                    icon: "chevron_right"
                    onClicked: page.inner = navRow.modelData.key
                }
            }
        }
    }

    SettingGroup {
        visible: page.inner === "mascot"
        title: "Mascot"

        // a live preview of Octo, in the state you pick
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: stage.height + 40
            radius: 6
            color: Appearance.surfaceColor
            clip: true

            // the wallpaper the lock screen shows, dimmed as it is there
            Image {
                anchors.fill: parent
                source: Config.appearance.wallpaper ? "file://" + Config.appearance.wallpaper : ""
                sourceSize.width: 900
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.35
            }

            Item {
                id: stage

                anchors.centerIn: parent
                width: Math.min(Config.idle.octoSize, 260)
                height: Math.round(width * 2296 / 1760)
                opacity: Config.idle.octoEnabled ? 1 : 0.25

                Octo {
                    id: preview

                    anchors.fill: parent
                    mood: page.previewMood
                    opacity: Config.idle.octoOpacity
                    fillColor: Config.idle.octoFill
                    borderColor: Config.idle.octoBorder
                    inkColor: Config.idle.octoFace
                    cameraRef: stage.parent
                    running: page.visible
                }
            }

            StyledText {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                visible: !Config.idle.octoEnabled
                text: "Switched off"
                color: Appearance.mutedColor
                font.pixelSize: 12
            }
        }

        SettingRow {
            icon: "play_circle"
            title: "Preview"
            description: "How Octo reacts at each step of the scan · click the mascot on the lock screen after a miss to scan again"

            Segmented {
                model: [
                    { "label": "Asleep", "value": "idle" },
                    { "label": "Awake", "value": "awake" },
                    { "label": "Scanning", "value": "scan" },
                    { "label": "Recognised", "value": "success" },
                    { "label": "Not recognised", "value": "fail" }
                ]
                value: page.previewMood
                onSelected: v => page.previewMood = v
            }
        }

        SettingRow {
            icon: "visibility"
            title: "Eyes follow your face"
            description: "While a scan runs Octo looks where you are. It uses the colour camera only, keeps no picture, and stops when the scan ends"

            ToggleSwitch {
                checked: Config.idle.octoTrack
                onToggled: on => Config.idle.octoTrack = on
            }
        }

        SettingRow {
            icon: "smart_toy"
            title: "Show the mascot"
            description: "Off keeps the scan but shows only the text \"Looking for your face…\""

            ToggleSwitch {
                checked: Config.idle.octoEnabled
                onToggled: on => Config.idle.octoEnabled = on
            }
        }


        SettingRow {
            title: "Body"
            description: "The inside of the mascot · click the circle to pick"

            ColorWell {
                onClicked: page.pickOcto("octoFill", "Body")
                color: Config.idle.octoFill
            }

            FieldInput {
                implicitWidth: 110
                value: Config.idle.octoFill
                placeholder: "#rrggbb"
                onCommitted: text => {
                    if (page.isHex(text.trim()))
                        Config.idle.octoFill = text.trim();
                }
            }
        }

        SettingRow {
            title: "Outline"
            description: "The line around the body · click the circle to pick"

            ColorWell {
                onClicked: page.pickOcto("octoBorder", "Outline")
                color: Config.idle.octoBorder
            }

            FieldInput {
                implicitWidth: 110
                value: Config.idle.octoBorder
                placeholder: "#rrggbb"
                onCommitted: text => {
                    if (page.isHex(text.trim()))
                        Config.idle.octoBorder = text.trim();
                }
            }
        }

        SettingRow {
            title: "Eyes and mouth"
            description: "Also the hearts, sweat and other little extras · click the circle to pick"

            ColorWell {
                onClicked: page.pickOcto("octoFace", "Eyes and mouth")
                color: Config.idle.octoFace
            }

            FieldInput {
                implicitWidth: 110
                value: Config.idle.octoFace
                placeholder: "#rrggbb"
                onCommitted: text => {
                    if (page.isHex(text.trim()))
                        Config.idle.octoFace = text.trim();
                }
            }
        }

        SettingRow {
            icon: "opacity"
            title: "Opacity"
            description: "How see-through the mascot is"

            StyledText {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: Math.round(Config.idle.octoOpacity * 100) + "%"
                font.weight: Font.Medium
            }

            PillSlider {
                implicitWidth: 260
                implicitHeight: 36
                icon: "opacity"
                value: (Config.idle.octoOpacity - 0.1) / 0.9
                onDragged: v => Config.idle.octoOpacity = Math.round((0.1 + v * 0.9) * 100) / 100
            }
        }

        SettingRow {
            icon: "aspect_ratio"
            title: "Size"
            description: "How wide the mascot is on the lock screen"

            StyledText {
                Layout.preferredWidth: 50
                horizontalAlignment: Text.AlignRight
                text: Config.idle.octoSize + " px"
                font.weight: Font.Medium
            }

            PillSlider {
                implicitWidth: 260
                implicitHeight: 36
                icon: "aspect_ratio"
                value: (Config.idle.octoSize - 80) / 180
                onDragged: v => Config.idle.octoSize = Math.round(80 + v * 180)
            }
        }

        SettingRow {
            icon: "restart_alt"
            title: "Reset the mascot"
            description: "Back to the white octopus"

            PillButton {
                text: "Reset"
                onClicked: {
                    Config.idle.octoFill = "#ffffff";
                    Config.idle.octoBorder = "#c4c4c8";
                    Config.idle.octoFace = "#0d0d0d";
                    Config.idle.octoOpacity = 0.65;
                    Config.idle.octoSize = 130;
                }
            }
        }
    }

    SettingGroup {
        visible: Howdy.loaded && page.inner === "faces"
        title: "Faces"

        Repeater {
            model: Howdy.models

            SettingRow {
                required property var modelData

                icon: "face"
                title: modelData.label
                description: "Added " + modelData.date + " · rename it, or scan it again after a change like glasses or a haircut"

                FieldInput {
                    implicitWidth: 150
                    value: modelData.label
                    placeholder: "Label"
                    onCommitted: text => {
                        if (text.trim() !== "" && text.trim() !== modelData.label)
                            Howdy.renameFace(modelData.id, text.trim());
                    }
                }

                PillButton {
                    icon: "photo_camera"
                    text: "Re-scan"
                    onClicked: Howdy.rescanFace(modelData.id, modelData.label)
                }

                IconButton {
                    icon: "delete"
                    enabled: !Howdy.busy
                    onClicked: Howdy.removeFace(modelData.id)
                }
            }
        }

        SettingRow {
            visible: Howdy.models.length === 0
            icon: "face_retouching_off"
            title: "No face enrolled"
            description: "Add one to unlock with your face"
        }

        SettingRow {
            icon: "add_a_photo"
            title: "Add a face"
            description: "Look straight into the IR camera for a few seconds. Adding one with and one without glasses helps"

            FieldInput {
                id: faceLabel

                implicitWidth: 160
                placeholder: "Label (optional)"
            }

            PillButton {
                text: "Add"
                onClicked: {
                    Howdy.addFace(faceLabel.value.trim());
                    faceLabel.value = "";
                }
            }
        }

        SettingRow {
            visible: Howdy.models.length > 0
            icon: "delete_sweep"
            title: "Remove all faces"
            description: "Face unlock stops working until you add one again"

            PillButton {
                text: "Remove all"
                onClicked: Howdy.clearFaces()
            }
        }
    }

    SettingGroup {
        visible: Howdy.loaded && page.inner === "scanning"
        title: "Scanning"

        Repeater {
            model: Howdy.options.filter(o => o.group === "scan" && o.key !== "timeout")

            SettingRow {
                required property var modelData

                title: modelData.title
                description: modelData.desc

                ToggleSwitch {
                    visible: modelData.type === "bool"
                    checked: Howdy.flag(modelData.key)
                    onToggled: on => Howdy.edit(modelData.key, on ? "true" : "false")
                }

                FieldInput {
                    visible: modelData.type === "int" || modelData.type === "real" || modelData.type === "text"
                    implicitWidth: modelData.type === "text" ? 300 : 100
                    value: Howdy.value(modelData.key)
                    onCommitted: text => {
                        if (modelData.type === "text")
                            Howdy.edit(modelData.key, text.trim());
                        else
                            page.setNumber(modelData, text);
                    }
                }

                Dropdown {
                    visible: modelData.type === "choice"
                    model: modelData.choices || []
                    value: Howdy.value(modelData.key)
                    popupWidth: 180
                    onSelected: v => Howdy.edit(modelData.key, v)
                }
            }
        }
    }

    SettingGroup {
        visible: Howdy.loaded && page.inner === "scanning"
        title: "Camera"

        Repeater {
            model: Howdy.options.filter(o => o.group === "camera")

            SettingRow {
                required property var modelData

                title: modelData.title
                description: modelData.desc

                ToggleSwitch {
                    visible: modelData.type === "bool"
                    checked: Howdy.flag(modelData.key)
                    onToggled: on => Howdy.edit(modelData.key, on ? "true" : "false")
                }

                FieldInput {
                    visible: modelData.type === "int" || modelData.type === "real" || modelData.type === "text"
                    implicitWidth: modelData.type === "text" ? 300 : 100
                    value: Howdy.value(modelData.key)
                    onCommitted: text => {
                        if (modelData.type === "text")
                            Howdy.edit(modelData.key, text.trim());
                        else
                            page.setNumber(modelData, text);
                    }
                }

                Dropdown {
                    visible: modelData.type === "choice"
                    model: modelData.choices || []
                    value: Howdy.value(modelData.key)
                    popupWidth: 180
                    onSelected: v => Howdy.edit(modelData.key, v)
                }
            }
        }
    }

    SettingGroup {
        visible: Howdy.loaded && page.inner === "advanced"
        title: "Image"

        Repeater {
            model: Howdy.options.filter(o => o.group === "image")

            SettingRow {
                required property var modelData

                title: modelData.title
                description: modelData.desc

                ToggleSwitch {
                    visible: modelData.type === "bool"
                    checked: Howdy.flag(modelData.key)
                    onToggled: on => Howdy.edit(modelData.key, on ? "true" : "false")
                }

                FieldInput {
                    visible: modelData.type === "int" || modelData.type === "real" || modelData.type === "text"
                    implicitWidth: modelData.type === "text" ? 300 : 100
                    value: Howdy.value(modelData.key)
                    onCommitted: text => {
                        if (modelData.type === "text")
                            Howdy.edit(modelData.key, text.trim());
                        else
                            page.setNumber(modelData, text);
                    }
                }

                Dropdown {
                    visible: modelData.type === "choice"
                    model: modelData.choices || []
                    value: Howdy.value(modelData.key)
                    popupWidth: 180
                    onSelected: v => Howdy.edit(modelData.key, v)
                }
            }
        }
    }

    SettingGroup {
        visible: Howdy.loaded && page.inner === "advanced"
        title: "Matching"

        Repeater {
            model: Howdy.options.filter(o => o.group === "match")

            SettingRow {
                required property var modelData

                title: modelData.title
                description: modelData.desc

                ToggleSwitch {
                    visible: modelData.type === "bool"
                    checked: Howdy.flag(modelData.key)
                    onToggled: on => Howdy.edit(modelData.key, on ? "true" : "false")
                }

                FieldInput {
                    visible: modelData.type === "int" || modelData.type === "real" || modelData.type === "text"
                    implicitWidth: modelData.type === "text" ? 300 : 100
                    value: Howdy.value(modelData.key)
                    onCommitted: text => {
                        if (modelData.type === "text")
                            Howdy.edit(modelData.key, text.trim());
                        else
                            page.setNumber(modelData, text);
                    }
                }

                Dropdown {
                    visible: modelData.type === "choice"
                    model: modelData.choices || []
                    value: Howdy.value(modelData.key)
                    popupWidth: 180
                    onSelected: v => Howdy.edit(modelData.key, v)
                }
            }
        }
    }

    SettingGroup {
        visible: Howdy.loaded && page.inner === "advanced"
        title: "Debug"

        Repeater {
            model: Howdy.options.filter(o => o.group === "debug")

            SettingRow {
                required property var modelData

                title: modelData.title
                description: modelData.desc

                ToggleSwitch {
                    checked: Howdy.flag(modelData.key)
                    onToggled: on => Howdy.edit(modelData.key, on ? "true" : "false")
                }
            }
        }
    }
}
