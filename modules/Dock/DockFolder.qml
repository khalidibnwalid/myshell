import "../../components/"
import "../../config/"
import "../../services" as Services
import QtQuick
import QtQuick.Layouts

// An open folder of the dock, shown in the card above it: its name, which can be changed, and its apps.
ColumnLayout {
    id: root

    property string folderId
    readonly property var members: Services.DockApps.folders[folderId]?.apps ?? []

    signal opened(string id)
    signal menuRequested(string id)
    signal closed

    spacing: 8
    Keys.onEscapePressed: root.closed()

    FieldInput {
        Layout.fillWidth: true
        implicitWidth: 200
        value: Services.DockApps.folderName(root.folderId)
        onEdited: text => Services.DockApps.renameFolder(root.folderId, text)
        onAccepted: root.closed()
        Accessible.name: "Folder name"
    }

    Grid {
        Layout.alignment: Qt.AlignHCenter
        columns: Math.max(2, Math.min(4, Math.ceil(Math.sqrt(root.members.length))))

        Repeater {
            model: root.members

            AppTile {
                id: tile

                required property string modelData

                width: 92
                height: 98
                iconSize: 44
                appId: modelData
                current: activeFocus
                activeFocusOnTab: true
                Keys.onReturnPressed: root.opened(modelData)
                Keys.onSpacePressed: root.opened(modelData)
                onClicked: root.opened(modelData)
                onMenuRequested: root.menuRequested(modelData)

                // running, like the dot under a dock icon
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6
                    width: 4
                    height: 4
                    radius: 2
                    color: Appearance.accentColor
                    visible: (Services.DockApps.apps[tile.modelData]?.windows?.length ?? 0) > 0
                }
            }
        }
    }
}
