import "../../components/"
import "../../config/"
import "../../services" as Services
import QtQuick
import QtQuick.Layouts

// "Uninstall this app?" with what goes with it (services/AppRemoval.qml). Cancel has the keyboard, because
// it cannot be undone. Created once the look at the packages is done.
GlassDialog {
    id: root

    readonly property var removal: Services.AppRemoval
    readonly property bool blocked: removal.problem !== ""
    readonly property bool launcherOnly: removal.kind === "file"
    // the packages besides the app's own
    readonly property var extra: removal.packages.filter(p => p !== removal.ref)
    readonly property string appName: removal.entry?.name ?? ""

    // the panel is behind it
    minAlpha: 1
    icon: blocked ? "block" : "delete"
    title: blocked ? appName + " cannot be removed" : (launcherOnly ? "Remove " + appName + " from the apps?" : "Uninstall " + appName + "?")
    message: {
        if (blocked)
            return removal.problem;
        if (launcherOnly)
            return "It is only a launcher in your home folder, and goes to the trash. What it starts stays installed.";
        return (removal.kind === "flatpak" ? "The Flatpak app" : "The package " + removal.ref) + " is removed. Your files and its settings stay.";
    }
    buttons: blocked ? [
        {
            "text": "Close",
            "key": "cancel"
        }
    ] : [
        {
            "text": "Cancel",
            "key": "cancel"
        },
        {
            "text": launcherOnly ? "Remove" : "Uninstall",
            "key": "remove",
            "primary": true
        }
    ]
    Accessible.role: Accessible.Dialog
    Accessible.name: title
    Component.onCompleted: Qt.callLater(focusButton, "cancel")

    // clicks on the dialog do not reach what is behind it
    MouseArea {
        parent: root
        anchors.fill: parent
        z: -1
    }

    Rectangle {
        Layout.fillWidth: true
        visible: !root.blocked && (root.extra.length > 0 || root.removal.otherApps.length > 0)
        implicitHeight: details.implicitHeight + 24
        radius: 20
        color: Appearance.surfaceColor

        ColumnLayout {
            id: details

            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                visible: root.removal.otherApps.length > 0
                text: "Also removes these apps: " + root.removal.otherApps.join(", ")
                color: Appearance.accentColor
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.extra.length > 0
                text: "Also removes " + root.extra.length + (root.extra.length === 1 ? " package" : " packages") + " only it uses: " + root.extra.join(", ")
                color: Appearance.mutedColor
                font.pixelSize: 12
                wrapMode: Text.Wrap
                maximumLineCount: 6
                elide: Text.ElideRight
            }
        }
    }
}
