import "../../../components"
import "../../../config"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Right-click menu for a text field (Cut, Copy, Paste…), plus the edit keys by scan code so they work in any
// keyboard layout (Qt matches Ctrl+C by key symbol, which fails on the Arabic layout).
// target: the TextArea / TextEdit. Put it inside the target; call handleKey(event) from its Keys.onPressed.
Popup {
    id: root

    required property var target
    readonly property bool editable: !target.readOnly
    readonly property bool hasSelection: target.selectedText !== ""
    readonly property var items: {
        const list = [];
        if (editable) {
            list.push({ label: "Undo", key: "undo", shortcut: "Ctrl+Z", icon: "undo", enabled: target.canUndo });
            list.push({ label: "Redo", key: "redo", shortcut: "Ctrl+Shift+Z", icon: "redo", enabled: target.canRedo });
            list.push({ separator: true });
            list.push({ label: "Cut", key: "cut", shortcut: "Ctrl+X", icon: "content_cut", enabled: hasSelection });
        }
        list.push({ label: "Copy", key: "copy", shortcut: "Ctrl+C", icon: "content_copy", enabled: hasSelection });
        if (editable)
            list.push({ label: "Paste", key: "paste", shortcut: "Ctrl+V", icon: "content_paste", enabled: target.canPaste });
        list.push({ separator: true });
        list.push({ label: "Select all", key: "selectAll", shortcut: "Ctrl+A", icon: "select_all", enabled: target.length > 0 });
        return list;
    }

    function run(key) {
        if (key === "undo")
            target.undo();
        else if (key === "redo")
            target.redo();
        else if (key === "cut")
            target.cut();
        else if (key === "copy")
            target.copy();
        else if (key === "paste")
            target.paste();
        else if (key === "selectAll")
            target.selectAll();
        target.forceActiveFocus();
    }

    function openAt(x, y) {
        root.x = Math.min(x, target.width - width - 8);
        root.y = y;
        open();
    }

    // Ctrl+C/X/V/A/Z/Y by physical key (X11 keycode = evdev + 8)
    function handleKey(event) {
        if (!(event.modifiers & Qt.ControlModifier))
            return;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const code = event.nativeScanCode;
        let key = "";
        if (code === 54)
            key = "copy";
        else if (code === 38)
            key = "selectAll";
        else if (editable && code === 53)
            key = "cut";
        else if (editable && code === 55)
            key = "paste";
        else if (editable && code === 52)
            key = shift ? "redo" : "undo";
        else if (editable && code === 29)
            key = "redo";
        if (key === "")
            return;
        run(key);
        event.accepted = true;
    }

    width: 230
    padding: 6
    margins: 8
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    background: Rectangle {
        radius: 18
        color: Qt.tint(Appearance.bgColor, Qt.alpha(Appearance.fgColor, 0.1))
        border.width: 1
        border.color: Appearance.outlineColor
    }

    contentItem: Column {
        Repeater {
            model: root.items

            delegate: Item {
                id: row

                required property var modelData
                readonly property bool sep: modelData.separator === true
                readonly property bool on: modelData.enabled !== false

                width: root.availableWidth
                height: sep ? 9 : 34

                Rectangle {
                    visible: row.sep
                    anchors.centerIn: parent
                    width: parent.width - 16
                    height: 1
                    color: Appearance.hairlineColor
                }

                Rectangle {
                    visible: !row.sep
                    anchors.fill: parent
                    radius: 12
                    color: itemArea.containsMouse && row.on ? Appearance.surfaceHighColor : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 12
                        spacing: 8
                        opacity: row.on ? 1 : 0.4

                        MaterialSymbol {
                            Layout.preferredWidth: 20
                            icon: row.modelData.icon ?? ""
                            font.pixelSize: 18
                            color: Appearance.fgColor
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: row.modelData.label ?? ""
                            font.pixelSize: 13
                        }

                        StyledText {
                            text: row.modelData.shortcut ?? ""
                            font.pixelSize: 12
                            color: Appearance.mutedColor
                        }
                    }

                    MouseArea {
                        id: itemArea

                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: row.on
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.close();
                            root.run(row.modelData.key);
                        }
                    }
                }
            }
        }
    }
}
