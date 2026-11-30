import "../../components/"
import "../../components/octo/"
import "../../config/"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The assistant: a small pill at the top middle with Octo big in it (`style`: a glass chip with the ghost in a
// round tile, or a black island). Asking: No and Yes. Listening: the panel shows "Listening" and a stop
// button, and a ring of sound-wave bars stands around its border.
PanelWindow {
    id: win

    required property var assistant
    // mapped from the moment it shows until it has left
    property bool held: false
    readonly property bool shown: assistant.shown
    readonly property bool island: assistant.style === "island"
    // the tab hangs from the top edge of the screen: flat top, no bars above it
    readonly property bool notch: assistant.style === "notch"
    readonly property bool tab: assistant.style === "tab" || notch
    // the black looks: white text, dark buttons, no border
    readonly property bool dark: island || notch
    readonly property bool listening: assistant.listening
    // room around the panel for the bars and the entrance overshoot
    readonly property int room: 26
    readonly property int panelW: island ? 266 : (tab ? 250 : 244)
    readonly property int panelH: island ? 78 : (tab ? 76 : 68)
    readonly property int panelY: tab ? 0 : room

    anchors.top: true
    margins.top: 0
    exclusiveZone: 0
    implicitWidth: panelW + room * 2
    implicitHeight: panelY + panelH + room
    color: "transparent"
    visible: shown || held
    WlrLayershell.namespace: "quickshell-assistant"
    WlrLayershell.layer: WlrLayer.Overlay
    // it never takes the keyboard: what you are typing keeps going to your window; answer with the mouse
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    onShownChanged: {
        if (shown) {
            leave.stop();
            held = true;
        } else {
            leave.restart();
        }
    }
    Component.onCompleted: {
        if (shown)
            held = true;
    }
    onListeningChanged: octo.mood = listening ? "awake" : "success"

    // how loud the microphone is (0..1). The microphone is only opened while Octo listens; the helper keeps
    // no audio and only prints the level
    property real micLevel: 0

    Process {
        command: ["python3", "-I", Quickshell.shellDir + "/scripts/mic-level.py"]
        running: win.listening && win.shown
        stdout: SplitParser {
            onRead: data => win.micLevel = Math.max(0, Math.min(1, parseFloat(data) || 0))
        }
        onRunningChanged: {
            if (!running)
                win.micLevel = 0;
        }
    }
    Timer {
        id: leave

        interval: Appearance.animNormal + 60
        onTriggered: win.held = false
    }

    // lets Octo finish its reaction (the shake) before it goes
    Timer {
        id: reaction

        interval: 1400
        onTriggered: win.assistant.hide()
    }

    function reply(allow) {
        if (!assistant.question) {
            assistant.hide();
            return;
        }
        if (reaction.running)
            return;
        assistant.answer(allow);
        if (!allow) {
            octo.mood = "fail";
            reaction.restart();
        }
    }

    Item {
        id: stage

        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.9
        transformOrigin: Item.Top

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.animNormal
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: win.shown ? Appearance.animNormal : Appearance.animFast
                easing.type: win.shown ? Easing.OutBack : Easing.InQuad
                easing.overshoot: 0.8
            }
        }

        Rectangle {
            id: panel

            x: win.room
            y: win.panelY
            width: win.panelW
            height: win.panelH
            radius: height / 2
            topLeftRadius: win.tab ? 0 : height / 2
            topRightRadius: win.tab ? 0 : height / 2
            bottomLeftRadius: win.tab ? 30 : height / 2
            bottomRightRadius: win.tab ? 30 : height / 2
            color: win.dark ? "#000000" : Qt.alpha(Appearance.bgColor, Math.max(0.35, Appearance.panelAlpha))
            border.width: win.dark ? 0 : 1
            border.color: Appearance.hairlineColor

            Behavior on height {
                NumberAnimation {
                    duration: Appearance.animNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Appearance.easeStandard
                }
            }

            // the wave around the border, only while it listens
            BorderWave {
                anchors.fill: parent
                openTop: win.tab
                active: win.listening
                // quiet: short bars; speech: tall ones that move with the voice
                level: Math.max(0.15, win.micLevel)
                opacity: win.listening ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: Appearance.animNormal
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: win.island ? 12 : (win.tab ? 14 : 4)
                anchors.rightMargin: win.island ? 12 : 10
                spacing: 8

                // Octo: in a round tile (chip) or on its own (island)
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: win.island || win.tab ? 52 : 60
                    implicitHeight: win.island ? 68 : (win.tab ? 62 : 60)
                    radius: width / 2
                    color: win.island || win.tab ? "transparent" : Appearance.surfaceColor

                    Octo {
                        id: octo

                        anchors.centerIn: parent
                        implicitWidth: win.island ? 68 : (win.tab ? 66 : 72)
                        width: implicitWidth
                        height: implicitHeight
                        mood: "success"
                        running: win.visible
                        fillColor: Config.idle.octoFill
                        borderColor: Config.idle.octoBorder
                        inkColor: Config.idle.octoFace
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: win.listening ? (win.assistant.heard !== "" ? win.assistant.heard : "Listening") : win.assistant.message
                    color: win.dark ? "#ffffff" : Appearance.fgColor
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                // asking: No / Yes
                Repeater {
                    model: win.listening || !win.assistant.question ? [] : [false, true]

                    delegate: Rectangle {
                        id: choice

                        required property bool modelData

                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: 32
                        implicitHeight: 32
                        radius: 16
                        color: modelData ? (choiceArea.containsMouse ? Appearance.accentColorLight : Appearance.accentColor) : (choiceArea.containsMouse ? Appearance.surfaceHighColor : (win.dark ? "#2a2a2d" : Appearance.surfaceColor))
                        scale: choiceArea.pressed ? 0.94 : 1

                        MaterialSymbol {
                            anchors.centerIn: parent
                            icon: choice.modelData ? "check" : "close"
                            font.pixelSize: 20
                            color: choice.modelData ? Appearance.accentContrastColor : (win.dark ? "#ffffff" : Appearance.fgColor)
                        }

                        MouseArea {
                            id: choiceArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.reply(choice.modelData)
                        }

                        Accessible.role: Accessible.Button
                        Accessible.name: choice.modelData ? "Yes" : "No"
                    }
                }

                // listening: stop
                Rectangle {
                    visible: win.listening
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: 16
                    color: stopArea.containsMouse ? Appearance.surfaceHighColor : (win.dark ? "#2a2a2d" : Appearance.surfaceColor)

                    MaterialSymbol {
                        anchors.centerIn: parent
                        icon: "stop"
                        fill: 1
                        font.pixelSize: 18
                        color: win.dark ? "#ffffff" : Appearance.fgColor
                    }

                    MouseArea {
                        id: stopArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.assistant.hide()
                    }

                    Accessible.role: Accessible.Button
                    Accessible.name: "Stop listening"
                }
            }
        }
    }
}
