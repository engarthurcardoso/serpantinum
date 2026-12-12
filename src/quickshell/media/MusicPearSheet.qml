import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../"
import "../reusables"

// Janelinhas do Pear: escolher playlist e compartilhar. Cobrem a área das abas,
// qualquer que seja a aba aberta. Os botões que as abrem ficam nos controles.
Item {
    id: sheet
    required property var root
    anchors.fill: parent
    z: 20
    opacity: mode !== "" ? 1.0 : 0.0
    visible: opacity > 0.0
    scale: 0.97 + 0.03 * opacity
    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // "playlists" ou "share"; vazio = fechada.
    property string mode: ""
    property var playlists: []
    property string playlistsState: ""   // loading, ready, error
    property string playlistsError: ""
    property string busyId: ""
    property var pendingToggle: null
    property bool shareCopied: false

    readonly property string helper: Caching.qsDir + "/media/pear_playlists.mjs"

    Connections {
        target: sheet.root
        function onPearReadyChanged() { if (!sheet.root.pearReady) sheet.mode = ""; }
    }

    function close() { mode = ""; }

    function toggleMode(m) {
        if (mode === m) { mode = ""; return; }
        if (m === "playlists") openPlaylists();
        else mode = m;
    }

    function openPlaylists() {
        if (!PearApi.videoId) return;
        mode = "playlists";
        playlistsState = "loading";
        playlists = [];
        playlistListProc.command = ["node", helper, "list", PearApi.videoId];
        playlistListProc.running = true;
    }

    function setContains(id, value) {
        playlists = playlists.map(p => p.id === id ? Object.assign({}, p, { contains: value }) : p);
    }

    function togglePlaylist(pl) {
        if (busyId !== "" || !PearApi.videoId) return;
        busyId = pl.id;
        pendingToggle = { id: pl.id, wasIn: pl.contains };
        setContains(pl.id, !pl.contains);
        playlistEditProc.command = ["node", helper, pl.contains ? "remove" : "add", pl.id, PearApi.videoId];
        playlistEditProc.running = true;
    }

    function parseHelperOutput(txt) {
        try { return JSON.parse(txt.trim().split("\n").pop()); } catch (e) { return { ok: false, error: "resposta inválida" }; }
    }

    Timer {
        id: shareCopiedTimer
        interval: 1600
        onTriggered: sheet.shareCopied = false
    }

    Process {
        id: playlistListProc
        stdout: StdioCollector {
            onStreamFinished: {
                const r = sheet.parseHelperOutput(this.text);
                if (r.ok) {
                    sheet.playlists = r.playlists || [];
                    sheet.playlistsState = "ready";
                } else {
                    sheet.playlistsError = r.error || "erro desconhecido";
                    sheet.playlistsState = "error";
                }
            }
        }
    }

    Process {
        id: playlistEditProc
        stdout: StdioCollector {
            onStreamFinished: {
                const r = sheet.parseHelperOutput(this.text);
                const t = sheet.pendingToggle;
                if (!r.ok && t) {
                    sheet.setContains(t.id, t.wasIn);
                    sheet.playlistsError = r.error || "erro desconhecido";
                }
                sheet.pendingToggle = null;
                sheet.busyId = "";
            }
        }
    }

    MouseArea { anchors.fill: parent; hoverEnabled: true }

    Rectangle {
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        color: ThemeBackend.mantle || "#181825"
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.mauve || "#cba6f7", 0.35)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.s(12)
        spacing: root.s(8)

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: sheet.mode === "share" ? "Compartilhar" : "Salvar na playlist"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(13)
                font.bold: true
                color: ThemeBackend.text || "#cdd6f4"
            }
            Item { Layout.fillWidth: true }
            IconButton {
                Layout.preferredWidth: root.s(24)
                Layout.preferredHeight: root.s(24)
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰅖"
                iconFontSize: root.s(12)
                accentColor: "transparent"
                textColor: isHoveredOrHighlighted ? (ThemeBackend.text || "#cdd6f4") : (ThemeBackend.subtext0 || "#a6adc8")
                onClicked: sheet.close()
            }
        }

        // --- playlists ---
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: sheet.mode === "playlists"

            Text {
                anchors.centerIn: parent
                width: parent.width - root.s(20)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: sheet.playlistsState !== "ready"
                text: sheet.playlistsState === "error"
                    ? "Não deu para ler as playlists: " + sheet.playlistsError
                    : "Carregando playlists…"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                color: ThemeBackend.subtext0 || "#a6adc8"
            }

            ListView {
                anchors.fill: parent
                visible: sheet.playlistsState === "ready"
                clip: true
                spacing: sheet.root.s(2)
                boundsBehavior: Flickable.StopAtBounds
                model: sheet.playlists

                delegate: Rectangle {
                    id: plRow
                    required property var modelData
                    readonly property bool busy: sheet.busyId === modelData.id
                    width: ListView.view.width
                    height: sheet.root.s(34)
                    radius: ThemeBackend.borderRadius * 0.6
                    color: plMouse.containsMouse ? Qt.alpha(ThemeBackend.surface0 || "#313244", 0.9) : "transparent"
                    opacity: sheet.busyId !== "" && !busy ? 0.5 : 1.0

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: sheet.root.s(8)
                        anchors.rightMargin: sheet.root.s(10)
                        spacing: sheet.root.s(10)
                        Text {
                            text: plRow.busy ? "󰔟" : (plRow.modelData.contains ? "󰄵" : "󰄱")
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: sheet.root.s(16)
                            color: plRow.modelData.contains ? (ThemeBackend.mauve || "#cba6f7") : (ThemeBackend.subtext0 || "#a6adc8")
                        }
                        Text {
                            Layout.fillWidth: true
                            text: plRow.modelData.title
                            elide: Text.ElideRight
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: sheet.root.s(12.5)
                            font.bold: plRow.modelData.contains
                            color: ThemeBackend.text || "#cdd6f4"
                        }
                        Text {
                            text: plRow.modelData.privacy === "PRIVATE" ? "󰌾" : (plRow.modelData.privacy === "UNLISTED" ? "󰌷" : "")
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: sheet.root.s(12)
                            color: ThemeBackend.subtext0 || "#a6adc8"
                        }
                    }

                    MouseArea {
                        id: plMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: sheet.busyId === ""
                        onClicked: sheet.togglePlaylist(plRow.modelData)
                    }
                }
            }
        }

        // --- compartilhar ---
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: sheet.mode === "share"
            spacing: root.s(10)

            Item { Layout.fillHeight: true }
            Text {
                Layout.fillWidth: true
                text: (root.targetPlayer ? root.targetPlayer.trackTitle : "") + (root.targetPlayer && root.targetPlayer.trackArtist ? " — " + root.targetPlayer.trackArtist : "")
                elide: Text.ElideRight
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12.5)
                font.bold: true
                color: ThemeBackend.text || "#cdd6f4"
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(32)
                radius: ThemeBackend.borderRadius * 0.6
                color: ThemeBackend.surface0 || "#313244"
                Text {
                    anchors.fill: parent
                    anchors.leftMargin: sheet.root.s(10)
                    anchors.rightMargin: sheet.root.s(10)
                    verticalAlignment: Text.AlignVCenter
                    text: PearApi.shareUrl()
                    elide: Text.ElideRight
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: sheet.root.s(12)
                    color: ThemeBackend.subtext0 || "#a6adc8"
                }
            }
            ClickButton {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: root.s(30)
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: root.s(16)
                buttonIcon: sheet.shareCopied ? "󰄬" : "󰆏"
                buttonText: sheet.shareCopied ? "Link copiado" : "Copiar link"
                textFontSize: root.s(12)
                iconFontSize: root.s(13)
                accentColor: ThemeBackend.mauve || "#cba6f7"
                textColor: ThemeBackend.base || "#1e1e2e"
                onClicked: {
                    if (PearApi.share()) {
                        sheet.shareCopied = true;
                        shareCopiedTimer.restart();
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
