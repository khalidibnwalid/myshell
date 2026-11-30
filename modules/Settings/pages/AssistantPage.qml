import "../../../components"
import "../../../config"
import "../../../services"
import QtQuick
import QtQuick.Layouts
import Quickshell

SettingsPage {
    id: page

    readonly property var looks: [
        {
            "label": "Chip",
            "value": "chip",
            "text": "A glass pill like Quick Settings, with Octo in a round tile"
        },
        {
            "label": "Island",
            "value": "island",
            "text": "A black pill that floats at the top, like a phone's island"
        },
        {
            "label": "Tab",
            "value": "tab",
            "text": "A glass tab that hangs from the top edge of the screen"
        },
        {
            "label": "Notch",
            "value": "notch",
            "text": "The same tab in pitch black, like a notch cut into the screen"
        }
    ]

    title: "Assistant"
    subtitle: "Octo asks and listens from the top of the screen"

    headerActions: [
        Rectangle {
            readonly property color tone: "#f0b429"

            Layout.alignment: Qt.AlignVCenter
            implicitWidth: badgeRow.implicitWidth + 20
            implicitHeight: 26
            radius: 13
            color: Qt.alpha(tone, 0.18)
            border.width: 1
            border.color: Qt.alpha(tone, 0.6)

            RowLayout {
                id: badgeRow

                anchors.centerIn: parent
                spacing: 5

                MaterialSymbol {
                    icon: "science"
                    font.pixelSize: 14
                    color: parent.parent.tone
                }

                StyledText {
                    text: "EXPERIMENTAL"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    color: parent.parent.tone
                }
            }
        },
        // the voice on or off, always in reach at the top of the page
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 8

            StyledText {
                text: Config.assistant.voice ? "Voice on" : "Voice off"
                color: Config.assistant.voice ? Appearance.accentColor : Appearance.mutedColor
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            ToggleSwitch {
                checked: Config.assistant.voice
                onToggled: on => Config.assistant.voice = on
            }
        }
    ]

    SettingGroup {
        title: "Look"

        SettingRow {
            icon: "web_asset"
            title: "Style"
            description: {
                for (const l of page.looks)
                    if (l.value === Config.assistant.style)
                        return l.text;
                return page.looks[0].text;
            }

            Segmented {
                model: page.looks
                value: Config.assistant.style
                onSelected: v => {
                    Config.assistant.style = v;
                    Quickshell.execDetached(["qs", "ipc", "call", "assistant", "ask", "Wave hello?"]);
                }
            }
        }
    }

    SettingGroup {
        title: "Voice"

        SettingRow {
            icon: "mic"
            title: "Say “Octo”"
            description: Config.assistant.voice ? "On: the microphone is open and listens for “Octo”, then a command like “open Sound settings”, “go to workspace 3” or “open the timer”. Everything is understood on this computer; speech that does not start with “Octo” is dropped at once, never saved or sent" : "Off. Needs a one-time setup first: run scripts/octo-voice/setup.sh in a terminal (about 330 MB in ~/.cache/quickshell/voice)"

            ToggleSwitch {
                checked: Config.assistant.voice
                onToggled: on => Config.assistant.voice = on
            }
        }
    }

    SettingGroup {
        title: "Hearing"
        visible: Config.assistant.voice

        SettingRow {
            icon: "hearing"
            title: "How well it hears"
            description: Config.assistant.voiceModel === "light" ? "Light: about 140 MB of memory and instant, but it misses words and often mishears “Octo”" : "Better: hears much more and is told which words to expect, but needs about 430 MB of memory and takes a moment after you speak"

            Segmented {
                model: [
                    {
                        "label": "Better",
                        "value": "better"
                    },
                    {
                        "label": "Light",
                        "value": "light"
                    }
                ]
                value: Config.assistant.voiceModel
                onSelected: v => Config.assistant.voiceModel = v
            }
        }
    }

    // the daemon sends the words it would drop only while this page is shown and voice is on
    Binding {
        target: VoicePreview
        property: "active"
        value: page.visible && Config.assistant.voice
    }

    SettingGroup {
        title: "What it hears"
        visible: Config.assistant.voice

        SettingCard {
            first: true
            last: true

            Meter {
                Layout.fillWidth: true
                value: VoicePreview.level
            }

            StyledText {
                visible: VoicePreview.lines.length === 0
                Layout.fillWidth: true
                text: "Say something. The words it hears appear here, newest first."
                color: Appearance.mutedColor
                font.pixelSize: 13
                wrapMode: Text.Wrap
            }

            Repeater {
                model: VoicePreview.lines

                delegate: RowLayout {
                    id: line

                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 10

                    MaterialSymbol {
                        icon: line.modelData.note !== "" ? "hourglass_disabled" : (line.modelData.wake ? "record_voice_over" : "do_not_disturb_on")
                        font.pixelSize: 18
                        color: line.modelData.wake ? Appearance.accentColor : Appearance.mutedColor
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: line.modelData.note !== "" ? line.modelData.note : line.modelData.text
                        color: line.modelData.wake ? Appearance.fgColor : Appearance.mutedColor
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }

                    StyledText {
                        visible: line.modelData.note === ""
                        text: line.modelData.wake ? "for Octo" : "dropped"
                        color: line.modelData.wake ? Appearance.accentColor : Appearance.mutedColor
                        font.pixelSize: 11
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: "Shown only while this page is open, and forgotten when you leave it. Speech that is not for Octo is dropped right after it is shown here: nothing is saved or sent."
                color: Appearance.mutedColor
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }

    SettingGroup {
        title: "Try it"

        SettingRow {
            icon: "waving_hand"
            title: "Ask"
            description: "Octo asks a question and waits for yes or no. It never takes your keyboard: answer with the mouse"

            PillButton {
                text: "Show"
                onClicked: Quickshell.execDetached(["qs", "ipc", "call", "assistant", "ask", "Wave hello?"])
            }
        }

        SettingRow {
            icon: "graphic_eq"
            title: "Listening"
            description: "A ring of sound-wave bars stands around the border while Octo listens. For now the wave is a demo and stops by itself after 20 seconds"

            PillButton {
                text: "Show"
                onClicked: Quickshell.execDetached(["qs", "ipc", "call", "assistant", "mic"])
            }
        }
    }
}
