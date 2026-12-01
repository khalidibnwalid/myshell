import "../../../components"
import "../../../config"
import ".."
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The note itself: written in a text area, or shown as Markdown; a hint when no note is open.
Rectangle {
    id: root

    // the note that is open (or null), its text, and "edit" or "view"
    property var current: null
    property string noteText: ""
    property string mode: "edit"

    // links: the accent (darkened on a light theme)
    readonly property color linkColor: Appearance.isLight ? Qt.darker(Appearance.accentColor, 1.4) : Appearance.accentColor

    // Qt paints Markdown links dark blue whatever linkColor or the palette say, and a <font> inside
    // a [text](url) link drops the link. A raw <a> with a <font> inside keeps both: link texts and
    // bare addresses are written that way (code is left alone)
    function colorLinks(md) {
        const c = String(linkColor);
        const wrap = (t, u) => "<a href=\"" + u.trim().replace(/"/g, "%22") + "\"><font color=\"" + c + "\">" + t + "</font></a>";
        let fenced = false;
        return md.split("\n").map(line => {
            if (/^\s*(```|~~~)/.test(line)) {
                fenced = !fenced;
                return line;
            }
            if (fenced || /^( {4}|\t)/.test(line))
                return line;
            return line.split(/(`[^`]*`)/).map((part, i) => {
                if (i % 2 === 1)
                    return part;
                const kept = [];
                const keep = s => "\u0001" + (kept.push(s) - 1) + "\u0001";
                return part.replace(/\[([^\]]+)\]\(([^)]*)\)/g, (m, t, u) => keep(wrap(t, u))).replace(/<(https?:\/\/[^>\s]+)>/g, (m, u) => keep(wrap(u, u))).replace(/https?:\/\/[^\s<>\])"]+/g, m => {
                    const u = m.replace(/[.,;:!?]+$/, "");
                    return keep(wrap(u, u)) + m.slice(u.length);
                }).replace(/\u0001(\d+)\u0001/g, (m, n) => kept[Number(n)]);
            }).join("");
        }).join("\n");
    }

    function focusEditor() {
        editor.forceActiveFocus();
    }

    Layout.fillWidth: true
    Layout.fillHeight: true
    radius: 20
    color: Appearance.surfaceColor

    ScrollView {
        anchors.fill: parent
        anchors.margins: 6
        visible: root.current !== null && root.mode === "edit"

        TextArea {
            id: editor

            // the note changes when another is picked; typing is sent back as it comes
            property string noteId: root.current ? root.current.id : ""

            function load() {
                const text = root.current ? root.current.text : "";
                if (editor.text !== text)
                    editor.text = text;
            }

            onNoteIdChanged: load()
            Component.onCompleted: load()

            // text that changed without typing (a file opened into the note)
            Connections {
                function onNotesChanged() {
                    if (!editor.activeFocus)
                        editor.load();
                }

                target: Notes
            }
            onTextChanged: {
                if (activeFocus && noteId !== "")
                    Notes.setText(noteId, text);
            }
            wrapMode: TextEdit.Wrap
            placeholderText: "Write something…"
            placeholderTextColor: Appearance.mutedColor
            color: Appearance.fgColor
            selectionColor: Appearance.accentColor
            selectedTextColor: Appearance.accentContrastColor
            font.family: Appearance.fontFamily
            font.pixelSize: 15
            leftPadding: 16
            rightPadding: 16
            topPadding: 14
            bottomPadding: 14
            background: null
            Keys.onPressed: event => editMenu.handleKey(event)

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: point => editMenu.openAt(point.position.x, point.position.y)
            }

            EditMenu {
                id: editMenu

                target: editor
            }
        }
    }

    // the note as Markdown
    ScrollView {
        id: viewer

        anchors.fill: parent
        anchors.margins: 6
        visible: root.current !== null && root.mode === "view"
        contentWidth: availableWidth

        // read-only text area: the text can be selected and copied, and links can be clicked
        TextEdit {
            id: viewText

            width: viewer.availableWidth
            padding: 16
            readOnly: true
            selectByMouse: true
            text: root.noteText.trim() === "" ? "Nothing to show yet" : root.colorLinks(root.noteText)
            textFormat: root.noteText.trim() === "" ? TextEdit.PlainText : TextEdit.MarkdownText
            wrapMode: TextEdit.Wrap
            color: root.noteText.trim() === "" ? Appearance.mutedColor : Appearance.fgColor
            selectionColor: Appearance.accentColor
            selectedTextColor: Appearance.accentContrastColor
            font.family: Appearance.fontFamily
            font.pixelSize: 15
            onLinkActivated: link => Qt.openUrlExternally(link)
            onLinkHovered: link => viewText.overLink = link !== ""
            Keys.onPressed: event => viewMenu.handleKey(event)

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: point => viewMenu.openAt(point.position.x, point.position.y)
            }

            EditMenu {
                id: viewMenu

                target: viewText
            }

            // a hand over a link
            property bool overLink: false

            HoverHandler {
                cursorShape: viewText.overLink ? Qt.PointingHandCursor : Qt.IBeamCursor
            }
        }
    }

    StyledText {
        anchors.centerIn: parent
        visible: root.current === null
        text: "Press + to write a note"
        color: Appearance.mutedColor
    }
}
