import "../../../components"
import "../../../config"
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
