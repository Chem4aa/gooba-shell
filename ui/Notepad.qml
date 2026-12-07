import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: root
    Connections { target: Store; function onFlushDrafts() { root.persist(); } }
    property alias editorObject: editor
    property var tabs: []
    property int current: 0
    property bool loading: false
    property bool ready: false
    property string pendingClose: ""
    property var saveSnapshots: ({})
    property bool pathBarOpen: false
    readonly property var active: tabs[current] || ({id: "", text: "", path: "", revision: "", savedText: ""})
    readonly property bool dirty: editor.text !== active.savedText
    readonly property int wordCount: {
        let plain = editor.getText(0, editor.length).trim();
        return plain ? plain.split(/\s+/).length : 0;
    }

    function blank() { return {id: Date.now().toString() + Math.random(), text: "", path: "", revision: "", savedText: ""}; }
    function htmlEscape(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;"); }
    function flush() { if (loading || !tabs.length) return; tabs[current].text = editor.text; tabs[current].path = path.text; tabs = tabs.slice(); }
    function persist() { if (!ready) return; flush(); Store.send({op: "notes-session-save", tabs: tabs, active: current}); }
    function show(index, skipFlush) {
        if (!skipFlush) flush();
        loading = true; current = index; let n = tabs[index]; path.text = n.path;
        let clean = n.text === n.savedText;
        editor.text = /^\s*(<!DOCTYPE|<html|<p[ >])/i.test(n.text) ? n.text : htmlEscape(n.text).replace(/\n/g, "<br>");
        n.text = editor.text; if (clean) n.savedText = editor.text;
        tabs = tabs.slice(); loading = false; editor.forceActiveFocus(); images.update();
    }
    function newTab() { if (tabs.length >= 24) { Store.message = "Close a tab before opening another."; return; } flush(); tabs = tabs.concat([blank()]); show(tabs.length - 1); persist(); }
    function closeTab(index, force) {
        flush(); let n = tabs[index];
        if (!force && n.text !== n.savedText) { pendingClose = n.id; return; }
        let keep = active.id; loading = true; let list = tabs.slice(); list.splice(index, 1);
        if (!list.length) list = [blank()];
        tabs = list; let found = tabs.findIndex(t => t.id === keep);
        current = found >= 0 ? found : Math.min(index, tabs.length - 1);
        loading = false; show(current, true); pendingClose = ""; persist();
    }
    function save() {
        flush(); let n = active;
        if (!path.text.trim()) {
            if (Store.slimeTheme) root.pathBarOpen = true;
            Store.message = "Choose a .html file to preserve formatting and images, or .txt for plain text.";
            return;
        }
        saveSnapshots[n.id] = editor.text;
        Store.send({op: "note-save", tabId: n.id, path: path.text, revision: n.revision, text: /\.html?$/i.test(path.text) ? editor.text : editor.getText(0, editor.length)});
    }
    function insertList(ordered) {
        let selected = editor.selectedText || "List item";
        let start = editor.selectionStart; editor.remove(start, editor.selectionEnd);
        let tag = ordered ? "ol" : "ul";
        editor.insert(start, "<" + tag + "><li>" + selected.split("\n").map(htmlEscape).join("</li><li>") + "</li></" + tag + ">");
        editor.forceActiveFocus();
    }
    function paste() { Store.send({op: "note-paste", tabId: active.id, position: editor.cursorPosition}); }
    function format(name) { let font = editor.cursorSelection.font; font[name] = !font[name]; editor.cursorSelection.font = font; editor.forceActiveFocus(); }

    Component.onCompleted: { tabs = [blank()]; show(0); Store.send({op: "notes-session"}); }
    Connections {
        target: Store
        function onNoteSessionChanged() { if (root.ready) return; let s = Store.noteSession; if (!s) return; root.loading = true; root.tabs = s.tabs; root.current = s.active; root.loading = false; root.show(s.active, true); root.ready = true; }
        function onNoteChanged() { let n = Store.note; root.flush(); let index = root.tabs.findIndex(t => t.path === n.path && n.path !== ""); if (index < 0) { if (root.tabs.length >= 24) { Store.message = "Close a tab before opening another."; return; } root.tabs = root.tabs.concat([Object.assign({}, n, {id: root.blank().id})]); index = root.tabs.length - 1; } root.show(index); root.persist(); }
        function onNoteSavedChanged() { let n = Store.noteSaved; let index = root.tabs.findIndex(t => t.id === n.tabId); if (index < 0) return; let t = root.tabs[index]; t.revision = n.revision; t.path = n.path; t.savedText = root.saveSnapshots[t.id]; delete root.saveSnapshots[t.id]; if (index === root.current) path.text = n.path; root.tabs = root.tabs.slice(); root.persist(); }
        function onNotePasteChanged() {
            let result = Store.notePaste; if (!result || result.tabId !== root.active.id) return;
            if (result.image) { let im = result.image; let w = Math.min(480, im.width); editor.insert(Math.min(result.position, editor.length), '<img src="' + im.url + '" width="' + w + '" height="' + Math.round(w * im.height / im.width) + '" />'); images.update(); }
            else editor.paste();
            editor.forceActiveFocus();
        }
        function onNoteOpenChanged() { if (!Store.noteOpen) root.persist(); }
    }

    Timer { id: draft; interval: 500; onTriggered: root.persist() }
    Shortcut { sequence: "Ctrl+S"; enabled: Store.noteOpen; onActivated: root.save() }
    Shortcut { sequence: "Ctrl+N"; enabled: Store.noteOpen; onActivated: root.newTab() }
    Shortcut { sequence: "Ctrl+B"; enabled: Store.noteOpen; onActivated: root.format("bold") }
    Shortcut { sequence: "Ctrl+I"; enabled: Store.noteOpen; onActivated: root.format("italic") }

    ColumnLayout {
        anchors.fill: parent
        spacing: Store.slimeTheme ? 10 : 10

        // ---- Header Row ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Rectangle {
                visible: Store.slimeTheme
                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 12
                color: Qt.alpha(Store.accent, 0.18)
                border.width: 1; border.color: Qt.alpha(Store.accent, 0.5)
                IsleIcon { anchors.centerIn: parent; name: "edit"; color: Store.accent; width: 18; height: 18 }
            }
            IsleIcon { visible: !Store.slimeTheme; name: "edit"; color: Store.accent }
            IsleText { text: "Notepad"; font.pixelSize: Store.slimeTheme ? 19 : 22; font.bold: Store.slimeTheme; Layout.fillWidth: !Store.slimeTheme }

            // In Slime mode, sleek scrollable tab pills live inline in the top header
            ScrollView {
                visible: Store.slimeTheme
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                clip: true
                contentHeight: 36
                Row {
                    spacing: 6
                    y: 2
                    Repeater {
                        model: root.tabs
                        delegate: Rectangle {
                            id: slimeTab
                            required property var modelData
                            required property int index
                            readonly property bool isCur: index === root.current
                            readonly property bool isMod: modelData.text !== modelData.savedText
                            height: 32
                            width: tabRow.implicitWidth + 18
                            radius: 16
                            color: isCur ? Qt.alpha(Store.accent, 0.24) : (tabHit.containsMouse ? Qt.alpha(Store.accent, 0.12) : Qt.alpha(Store.colors.card, 0.65))
                            border.width: 1
                            border.color: isCur ? Store.accent : Qt.alpha(Store.accent, 0.22)
                            MouseArea { id: tabHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.show(index) }
                            RowLayout {
                                id: tabRow
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle { visible: slimeTab.isMod; width: 6; height: 6; radius: 3; color: Store.accent }
                                IsleText { text: modelData.path.split('/').pop() || "Untitled"; font.pixelSize: 12; font.bold: slimeTab.isCur; color: slimeTab.isCur ? Store.accent : Store.ink; Layout.maximumWidth: 140; elide: Text.ElideRight }
                                IsleButton { iconName: "close"; iconSize: 12; implicitWidth: 20; implicitHeight: 20; padding: 2; subtle: true; hint: "Close tab"; onClicked: root.closeTab(index, false) }
                            }
                        }
                    }
                    IsleButton { iconName: "plus"; iconSize: 15; implicitWidth: 32; implicitHeight: 32; subtle: true; hint: "New tab (Ctrl+N)"; onClicked: root.newTab() }
                }
            }

            IsleButton { visible: !Store.slimeTheme; text: "New tab"; onClicked: root.newTab() }
            IsleButton {
                visible: Store.slimeTheme
                iconName: "folder"; iconSize: 16; implicitWidth: 34; implicitHeight: 34
                selected: root.pathBarOpen; subtle: !root.pathBarOpen
                hint: "Open / set file path"
                onClicked: root.pathBarOpen = !root.pathBarOpen
            }
            IsleButton {
                iconName: Store.slimeTheme ? "save" : ""
                text: "Save"
                showText: true
                selected: root.dirty
                subtle: Store.slimeTheme && !root.dirty
                hint: "Save (Ctrl+S)"
                onClicked: root.save()
            }
            IsleButton {
                visible: Store.slimeTheme
                iconName: "close"; iconSize: 15; implicitWidth: 34; implicitHeight: 34
                subtle: true; hint: "Close Notepad"
                onClicked: Store.noteOpen = false
            }
        }

        // Legacy Tab Bar
        ScrollView {
            visible: !Store.slimeTheme
            Layout.fillWidth: true; Layout.preferredHeight: 44; clip: true
            Row {
                spacing: 6
                Repeater {
                    model: root.tabs
                    delegate: Row {
                        required property var modelData; required property int index; spacing: 2
                        IsleButton { text: (modelData.path.split('/').pop() || "Untitled") + (modelData.text !== modelData.savedText ? " •" : ""); selected: index === root.current; onClicked: root.show(index) }
                        IsleButton { iconName: "close"; implicitWidth: 30; hint: "Close tab"; onClicked: root.closeTab(index, false) }
                    }
                }
            }
        }

        // File Path Row (always visible in Legacy; toggleable or visible when a file path is set in Slime)
        RowLayout {
            visible: !Store.slimeTheme || root.pathBarOpen || path.text.trim() !== ""
            Layout.fillWidth: true
            spacing: 8
            Field { id: path; Layout.fillWidth: true; placeholderText: "~/Documents/note.html" }
            IsleButton {
                iconName: Store.slimeTheme ? "folder" : ""
                text: Store.slimeTheme ? "Open" : "Open in tab"
                showText: true
                subtle: Store.slimeTheme
                onClicked: Store.send({op: "note-open", value: path.text})
            }
        }

        // Formatting Toolbar (glowing pill bar in Slime, classic row in Legacy)
        Tile {
            Layout.fillWidth: true
            implicitHeight: Store.slimeTheme ? 44 : 38
            radius: Store.slimeTheme ? 16 : 10
            color: Store.slimeTheme ? Qt.alpha(Store.colors.card, 0.70) : "transparent"
            border.width: Store.slimeTheme && Store.config.appearance.border ? 1 : 0
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Store.slimeTheme ? 10 : 0
                anchors.rightMargin: Store.slimeTheme ? 10 : 0
                spacing: Store.slimeTheme ? 4 : 6
                IsleButton { text: Store.slimeTheme ? "B" : "Bold"; font.bold: true; implicitWidth: Store.slimeTheme ? 34 : 58; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Bold (Ctrl+B)"; onClicked: root.format("bold") }
                IsleButton { text: Store.slimeTheme ? "I" : "Italic"; font.italic: true; implicitWidth: Store.slimeTheme ? 34 : 58; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Italic (Ctrl+I)"; onClicked: root.format("italic") }
                IsleButton { text: Store.slimeTheme ? "U" : "Underline"; font.underline: true; implicitWidth: Store.slimeTheme ? 34 : 78; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Underline"; onClicked: root.format("underline") }
                Rectangle { visible: Store.slimeTheme; width: 1; height: 18; color: Qt.alpha(Store.accent, 0.25) }
                IsleButton { text: Store.slimeTheme ? "•" : "• List"; implicitWidth: Store.slimeTheme ? 34 : 64; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Bullet list"; onClicked: root.insertList(false) }
                IsleButton { text: Store.slimeTheme ? "1." : "1. List"; implicitWidth: Store.slimeTheme ? 36 : 64; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Numbered list"; onClicked: root.insertList(true) }
                Rectangle { visible: Store.slimeTheme; width: 1; height: 18; color: Qt.alpha(Store.accent, 0.25) }
                IsleButton { iconName: Store.slimeTheme ? "paste" : ""; iconSize: 16; text: Store.slimeTheme ? "" : "Paste"; showText: !Store.slimeTheme; implicitWidth: Store.slimeTheme ? 34 : 64; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Paste text or image (Ctrl+V)"; onClicked: root.paste() }
                IsleButton { iconName: Store.slimeTheme ? "back" : ""; iconSize: 15; text: Store.slimeTheme ? "" : "Undo"; showText: !Store.slimeTheme; implicitWidth: Store.slimeTheme ? 34 : 64; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Undo"; enabled: editor.canUndo; onClicked: editor.undo() }
                IsleButton { iconName: Store.slimeTheme ? "forward" : ""; iconSize: 15; text: Store.slimeTheme ? "" : "Redo"; showText: !Store.slimeTheme; implicitWidth: Store.slimeTheme ? 34 : 64; implicitHeight: 32; subtle: Store.slimeTheme; hint: "Redo"; enabled: editor.canRedo; onClicked: editor.redo() }
                Item { Layout.fillWidth: true }
                IsleText { visible: Store.slimeTheme; text: root.wordCount + (root.wordCount === 1 ? " word" : " words"); font.pixelSize: 11; color: Store.muted }
            }
        }

        // Unsaved close confirmation banner
        Tile {
            visible: root.pendingClose !== ""
            glowing: true
            Layout.fillWidth: true
            implicitHeight: 48
            radius: 14
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 8
                IsleText { text: "Close this tab and discard unsaved changes?"; color: Store.accent; Layout.fillWidth: true }
                IsleButton { text: "Cancel"; subtle: Store.slimeTheme; onClicked: root.pendingClose = "" }
                IsleButton { text: "Discard"; selected: true; onClicked: root.closeTab(root.tabs.findIndex(t => t.id === root.pendingClose), true) }
            }
        }

        // Inline image resize controls (shown when images exist in the note)
        Tile {
            id: images
            property var entries: []
            function update() { let found = []; let pattern = /<img\b[^>]*>/gi; let match; while ((match = pattern.exec(editor.text)) !== null) found.push(match[0]); entries = found; }
            visible: entries.length > 0
            Layout.fillWidth: true
            implicitHeight: 46
            radius: 14
            color: Store.slimeTheme ? Qt.alpha(Store.colors.card, 0.70) : "transparent"
            border.width: Store.slimeTheme && Store.config.appearance.border ? 1 : 0
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 8
                IsleText { text: "Resize image"; color: Store.muted; font.pixelSize: 12 }
                IsleCombo { id: imageChoice; model: images.entries.map((_, i) => "Image " + (i + 1)); Layout.preferredWidth: 140 }
                SpinBox { id: imageWidth; from: 40; to: 1600; value: 480; editable: true; palette.text: Store.ink; palette.base: Store.colors.card; palette.button: Store.colors.card }
                IsleText { text: "px"; color: Store.muted; font.pixelSize: 12 }
                IsleButton {
                    text: "Apply"
                    selected: Store.slimeTheme
                    onClicked: {
                        let old = images.entries[imageChoice.currentIndex]; if (!old) return;
                        let w = /width="([0-9.]+)"/.exec(old); let h = /height="([0-9.]+)"/.exec(old);
                        let ratio = w && h ? Number(h[1]) / Number(w[1]) : 1;
                        let next = old.replace(/\s(?:width|height)="[^"]*"/g, "").replace(/\s*\/?\s*>$/, ' width="' + imageWidth.value + '" height="' + Math.round(imageWidth.value * ratio) + '" />');
                        editor.text = editor.text.replace(old, next); images.update();
                    }
                }
            }
        }

        // Rich Text Editor Surface
        Tile {
            Layout.fillWidth: true
            Layout.fillHeight: true
            glowing: editor.activeFocus
            radius: Store.slimeTheme ? 20 : 12
            color: Qt.alpha(Store.colors.card, Store.slimeTheme ? 0.68 : 1)
            ScrollView {
                anchors.fill: parent
                anchors.margins: Store.slimeTheme ? 6 : 0
                clip: true
                TextArea {
                    id: editor
                    objectName: "noteEditor"
                    textFormat: TextEdit.RichText
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    persistentSelection: true
                    padding: Store.slimeTheme ? 14 : 10
                    color: Store.ink
                    selectionColor: Store.accent
                    selectedTextColor: Store.colors.background
                    font.family: Store.config.appearance.font
                    font.pixelSize: 16
                    placeholderText: "Write something…"
                    placeholderTextColor: Store.muted
                    background: Item {}
                    onTextChanged: if (!root.loading) { draft.restart(); images.update(); }
                    Keys.onPressed: event => { if (event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) { event.accepted = true; root.paste(); } }
                }
            }
        }

        IsleText {
            text: Store.message || (Store.slimeTheme ? "Drafts auto-save · .html preserves formatting & images · .txt exports plain text" : "HTML preserves formatting and pictures · .txt exports plain text · Tabs recover automatically")
            color: Store.message ? Store.accent : Store.muted
            font.pixelSize: 11
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }
    }
}
