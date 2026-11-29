import "../../components/"
import "../../components/octo/"
import "../../config/"
import "../../services/"
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

// What the lock screen looks like: blurred wallpaper, a large clock, and the
// password field under the user's picture. All authentication stays in Idle.qml.
Item {
    id: root

    // typed so far (owned by Idle.qml)
    property string password: ""
    // error or progress line; "" shows the PAM prompt instead
    property string statusText: ""
    property string prompt: ""
    property bool inputEnabled: false
    property bool showInput: false
    // face unlock: "off", "scanning", "success" or "failed" (owned by Idle.qml)
    property string faceState: "off"
    readonly property string faceCaption: faceState === "scanning" ? "Looking for your face…" : (faceState === "success" ? "Welcome back" : (faceState === "failed" ? "Not recognised. Click the face to retry, or type your password." : ""))
    // true once the compositor confirms the session is locked
    property bool secure: false
    readonly property string userName: Quickshell.env("USER") || "Session"
    readonly property bool failed: statusText !== "" && statusText !== "Checking…"
    // the account picture, if the user has one
    readonly property string facePath: Quickshell.env("HOME") + "/.face"
    property bool hasFace: false
    // the eye in the field shows what was typed
    property bool revealed: false
    // "restart" or "shutdown" after a first click; a second click within a few seconds does it
    property string armed: ""
    // the plain "Password:" prompt adds nothing next to the field
    readonly property string shownPrompt: /^\s*password:?\s*$/i.test(prompt) ? "" : prompt

    Process {
        running: true
        command: ["test", "-r", root.facePath]
        onExited: code => root.hasFace = code === 0
    }

    signal edited(string text)
    signal submitted()
    // the Octo mascot shows while a face scan is on, unless it is switched off in Settings
    readonly property bool showMascot: faceState !== "off" && Config.idle.octoEnabled

    signal faceRetry()

    // typing detaches the field from `password`, so clear it by hand
    // when Idle.qml empties the password (submit, failed attempt, new lock)
    onPasswordChanged: {
        if (passwordInput.text !== password)
            passwordInput.text = password;
    }
    onSecureChanged: {
        revealed = false;
        armed = "";
        if (secure)
            passwordInput.forceActiveFocus();
    }

    function power(action) {
        if (armed !== action) {
            armed = action;
            disarm.restart();
            return;
        }
        armed = "";
        if (action === "restart")
            WindowManager.restartComputer();
        else
            WindowManager.shutdownComputer();
    }

    Timer {
        id: disarm

        interval: 4000
        onTriggered: root.armed = ""
    }
    // the camera is asked about faces only while the scan runs
    onFaceStateChanged: FaceTrack.want("lock", faceState === "scanning")
    Component.onDestruction: FaceTrack.want("lock", false)
    onFailedChanged: {
        if (failed)
            shake.restart();
    }

    Rectangle {
        anchors.fill: parent
        color: Appearance.bgColor
    }

    Image {
        id: wallpaper

        anchors.fill: parent
        source: Config.appearance.wallpaper ? "file://" + Config.appearance.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        visible: false
    }

    // soft, slightly zoomed wallpaper so the clock and field read on any picture
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        visible: wallpaper.status === Image.Ready
        blurEnabled: true
        blur: 1
        blurMax: 48
        scale: 1.06
    }

    // tint with the theme's background: lighter at the top, denser behind the field
    Rectangle {
        anchors.fill: parent

        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.alpha(Appearance.bgColor, 0.35)
            }

            GradientStop {
                position: 1
                color: Qt.alpha(Appearance.bgColor, 0.72)
            }
        }
    }

    // everything fades and settles in when the screen locks
    Item {
        id: stage

        anchors.fill: parent
        opacity: root.secure ? 1 : 0
        scale: root.secure ? 1 : 1.03

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.animSlow
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Appearance.animSlow
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Appearance.easeOut
            }
        }

        // --- clock ---
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.16)
            spacing: 0

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Time.format("dddd, d MMMM").toUpperCase()
                color: Appearance.mutedColor
                font.pixelSize: 15
                font.weight: Font.DemiBold
                font.letterSpacing: 3
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 14

                StyledText {
                    text: Config.bar.clock24h ? Time.format("HH") : Time.format("hh ap").replace(/ ?[ap]m/i, "")
                    font.pixelSize: 132
                    font.weight: Font.Bold
                    font.letterSpacing: -3
                }

                StyledText {
                    text: Time.format("mm")
                    color: Appearance.accentColor
                    font.pixelSize: 132
                    font.weight: Font.Bold
                    font.letterSpacing: -3
                }
            }
        }

        // --- who is signing in, and the password ---
        ColumnLayout {
            id: auth

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(parent.height * 0.14)
            spacing: 0

            // the face unlock mascot, above the picture
            Item {
                id: mascot

                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: 10
                implicitWidth: octo.implicitWidth
                implicitHeight: root.showMascot ? octo.implicitHeight : 0
                visible: implicitHeight > 0
                opacity: root.showMascot ? 1 : 0
                clip: false

                Behavior on implicitHeight {
                    NumberAnimation {
                        duration: Appearance.animNormal
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Appearance.animNormal
                    }
                }

                Octo {
                    id: octo

                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitWidth: Config.idle.octoSize
                    opacity: Config.idle.octoOpacity
                    fillColor: Config.idle.octoFill
                    borderColor: Config.idle.octoBorder
                    inkColor: Config.idle.octoFace
                    cameraRef: root
                    faceSeen: FaceTrack.seen
                    faceX: FaceTrack.gazeX
                    faceY: FaceTrack.gazeY
                    mood: root.faceState === "scanning" ? "scan" : (root.faceState === "success" ? "success" : (root.faceState === "failed" ? "fail" : "idle"))
                }

                MouseArea {
                    anchors.fill: octo
                    enabled: root.faceState === "failed" && root.showMascot
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.faceRetry()
                }
            }

            ClippingRectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 84
                implicitHeight: 84
                radius: 42
                color: Qt.alpha(Appearance.fgColor, 0.12)
                border.width: 2
                border.color: Qt.alpha(Appearance.fgColor, 0.18)

                // the account picture, when there is one
                Image {
                    id: face

                    anchors.fill: parent
                    source: root.hasFace ? "file://" + root.facePath : ""
                    sourceSize.width: 168
                    sourceSize.height: 168
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready
                    text: root.userName.charAt(0).toUpperCase()
                    color: Appearance.accentColor
                    font.pixelSize: 34
                    font.weight: Font.Bold
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 14
                text: root.userName
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }

            Rectangle {
                id: field

                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 18
                implicitWidth: 340
                implicitHeight: 54
                radius: 27
                color: Qt.alpha(Appearance.fgColor, 0.1)
                border.width: 1.5
                border.color: root.failed ? Appearance.accentColor : (passwordInput.activeFocus ? Qt.alpha(Appearance.fgColor, 0.45) : Qt.alpha(Appearance.fgColor, 0.16))

                // a wrong password shakes the field
                transform: Translate {
                    id: nudge
                }

                SequentialAnimation {
                    id: shake

                    NumberAnimation {
                        target: nudge
                        property: "x"
                        to: -12
                        duration: 50
                    }

                    NumberAnimation {
                        target: nudge
                        property: "x"
                        to: 12
                        duration: 90
                    }

                    NumberAnimation {
                        target: nudge
                        property: "x"
                        to: -6
                        duration: 70
                    }

                    NumberAnimation {
                        target: nudge
                        property: "x"
                        to: 0
                        duration: 60
                    }
                }

                MaterialSymbol {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "lock"
                    font.pixelSize: 18
                    color: Appearance.mutedColor
                }

                TextInput {
                    id: passwordInput

                    anchors.fill: parent
                    anchors.leftMargin: 46
                    anchors.rightMargin: 96
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: Appearance.fgColor
                    font.family: Appearance.fontFamily
                    font.pixelSize: 15
                    font.letterSpacing: root.showInput || root.revealed ? 0 : 3
                    echoMode: root.showInput || root.revealed ? TextInput.Normal : TextInput.Password
                    enabled: root.inputEnabled
                    text: root.password
                    onTextEdited: root.edited(text)
                    onAccepted: root.submitted()
                    activeFocusOnPress: true
                    focus: root.secure
                    selectByMouse: false
                    passwordCharacter: "●"
                    Component.onCompleted: {
                        if (root.secure)
                            forceActiveFocus();
                    }
                    Keys.onEscapePressed: event => {
                        root.edited("");
                        event.accepted = true;
                    }
                }

                StyledText {
                    anchors.left: parent.left
                    anchors.leftMargin: 46
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.password.length === 0
                    text: "Password"
                    color: Appearance.mutedColor
                    font.pixelSize: 15
                }

                HoverHandler {
                    id: fieldHover
                }

                // show or hide the password
                IconButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 51
                    anchors.verticalCenter: parent.verticalCenter
                    size: 36
                    iconSize: 19
                    icon: root.revealed ? "visibility_off" : "visibility"
                    color: Appearance.mutedColor
                    // only while the pointer is over the field (or the password is shown)
                    visible: !root.showInput && opacity > 0
                    opacity: fieldHover.hovered || root.revealed ? 1 : 0
                    activeFocusOnTab: false

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.animFast
                        }
                    }
                    onClicked: {
                        root.revealed = !root.revealed;
                        passwordInput.forceActiveFocus();
                    }
                }

                // submit button, once something is typed
                Rectangle {
                    width: 40
                    height: 40
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 20
                    color: submitArea.containsMouse ? Appearance.accentColorLight : Appearance.accentColor
                    opacity: root.password.length > 0 ? 1 : 0
                    scale: root.password.length > 0 ? 1 : 0.6

                    MaterialSymbol {
                        anchors.centerIn: parent
                        icon: "arrow_forward"
                        font.pixelSize: 20
                        color: Appearance.accentContrastColor
                    }

                    MouseArea {
                        id: submitArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.submitted()
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.animFast
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Appearance.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            // error, progress, or a prompt from the system; keeps its height when empty
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 12
                Layout.preferredWidth: 420
                Layout.preferredHeight: 18
                horizontalAlignment: Text.AlignHCenter
                text: root.statusText || root.faceCaption || root.shownPrompt
                color: root.failed ? Appearance.accentColor : Appearance.mutedColor
                font.pixelSize: 13
                elide: Text.ElideRight
            }
        }

        // --- notifications that came in, newest first: the app and the title, and their text only
        // when Settings → Lock & idle says so; nothing can be opened or dismissed from here ---
        ColumnLayout {
            id: lockNotes

            readonly property string mode: Config.idle.lockNotifications ?? "apps"
            readonly property var shown: mode === "off" ? [] : NotificationService.list.slice(0, 4)

            visible: shown.length > 0
            anchors.left: parent.left
            anchors.leftMargin: 40
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(340, parent.width * 0.26)
            spacing: 8

            StyledText {
                Layout.leftMargin: 4
                text: NotificationService.count === 1 ? "1 notification" : NotificationService.count + " notifications"
                color: Qt.alpha(Appearance.fgColor, 0.7)
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            Repeater {
                model: lockNotes.shown

                Rectangle {
                    id: note

                    required property var modelData
                    readonly property string icon: NotificationService.iconSource(modelData?.image || modelData?.appIcon || "")

                    Layout.fillWidth: true
                    implicitHeight: noteRow.implicitHeight + 22
                    radius: 18
                    color: Qt.alpha(Appearance.bgColor, 0.55)
                    border.width: 1
                    border.color: Qt.alpha(Appearance.fgColor, 0.1)

                    RowLayout {
                        id: noteRow

                        anchors.fill: parent
                        anchors.margins: 11
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Item {
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: 28
                            implicitHeight: 28

                            IconImage {
                                id: noteIcon

                                anchors.fill: parent
                                source: note.icon
                                visible: note.icon !== "" && status === Image.Ready
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                visible: !noteIcon.visible
                                icon: "notifications"
                                fill: 1
                                font.pixelSize: 22
                                color: Appearance.accentColor
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                StyledText {
                                    Layout.fillWidth: true
                                    text: note.modelData?.appName || "Notification"
                                    color: Appearance.mutedColor
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    text: note.modelData ? NotificationService.age(note.modelData.id, Time.date) : ""
                                    color: Appearance.mutedColor
                                    font.pixelSize: 11
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: note.modelData?.summary ?? ""
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.fillWidth: true
                                visible: lockNotes.mode === "full" && text !== ""
                                text: note.modelData?.body ?? ""
                                textFormat: Text.PlainText
                                color: Qt.alpha(Appearance.fgColor, 0.8)
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            StyledText {
                Layout.leftMargin: 4
                visible: NotificationService.count > lockNotes.shown.length
                text: "and " + (NotificationService.count - lockNotes.shown.length) + " more"
                color: Appearance.mutedColor
                font.pixelSize: 11
            }
        }

        // --- restart and shut down, each asks for a second click ---
        RowLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 24
            spacing: 12

            Repeater {
                model: [
                    {
                        "action": "restart",
                        "icon": "restart_alt",
                        "label": "Restart",
                        "again": "Click again to restart"
                    },
                    {
                        "action": "shutdown",
                        "icon": "power_settings_new",
                        "label": "Shut down",
                        "again": "Click again to shut down"
                    }
                ]

                delegate: Rectangle {
                    id: powerButton

                    required property var modelData
                    readonly property bool isArmed: root.armed === modelData.action

                    implicitHeight: 40
                    implicitWidth: powerRow.implicitWidth + 32
                    radius: 20
                    color: isArmed ? Appearance.accentColor : Qt.alpha(Appearance.fgColor, powerArea.containsMouse ? 0.16 : 0.08)

                    RowLayout {
                        id: powerRow

                        anchors.centerIn: parent
                        spacing: 8

                        MaterialSymbol {
                            icon: powerButton.modelData.icon
                            font.pixelSize: 18
                            color: powerButton.isArmed ? Appearance.accentContrastColor : Appearance.fgColor
                        }

                        StyledText {
                            text: powerButton.isArmed ? powerButton.modelData.again : powerButton.modelData.label
                            color: powerButton.isArmed ? Appearance.accentContrastColor : Appearance.fgColor
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: powerArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.power(powerButton.modelData.action)
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: Appearance.animFast
                        }
                    }
                }
            }
        }

        // --- status in the corners ---
        RowLayout {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 28
            visible: !!Battery.device && Battery.device.isLaptopBattery
            spacing: 8

            MaterialSymbol {
                icon: Battery.iconName
                fill: Battery.percentage
                font.pixelSize: 22
                color: Appearance.fgColor
            }

            StyledText {
                text: Math.round(Battery.percentage * 100) + "%"
                font.pixelSize: 14
                font.weight: Font.Medium
            }
        }

        RowLayout {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 28
            spacing: 8

            MaterialSymbol {
                icon: "keyboard"
                font.pixelSize: 20
                color: Appearance.fgColor
            }

            StyledText {
                text: Keyboard.layout
                font.pixelSize: 14
                font.weight: Font.Medium
            }
        }
    }
}
