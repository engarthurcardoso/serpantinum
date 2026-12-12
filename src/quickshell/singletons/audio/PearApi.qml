pragma Singleton
import QtQuick
import Quickshell

// Ponte com o plugin "API Server" do Pear Desktop (YouTube Music).
// O MPRIS só toca, pausa e pula; curtir, não curtir e a fila vêm daqui.
// O plugin precisa estar ligado no Pear, ouvindo em 127.0.0.1:26538 sem autenticação.
Singleton {
    id: root

    readonly property string baseUrl: "http://127.0.0.1:26538/api/v1"

    property bool online: false
    property string likeState: "INDIFFERENT" // LIKE, DISLIKE ou INDIFFERENT
    property string videoId: ""
    property var queue: []
    property int currentIndex: -1

    // Quem precisa dos dados se inscreve; sem inscritos, nada é consultado.
    property int consumers: 0
    function subscribe() { consumers++; refresh(); }
    function unsubscribe() { consumers = Math.max(0, consumers - 1); }

    function isPearPlayer(player) {
        if (!player) return false;
        const id = ((player.identity || "") + " " + (player.busName || "") + " " + (player.desktopEntry || "")).toLowerCase();
        return id.indexOf("youtube") !== -1 || id.indexOf("pear") !== -1;
    }

    function request(method, path, body, onDone) {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            const ok = xhr.status >= 200 && xhr.status < 300;
            if (xhr.status === 0) root.online = false;
            if (onDone) {
                let data = null;
                if (ok && xhr.responseText) {
                    try { data = JSON.parse(xhr.responseText); } catch (e) {}
                }
                onDone(ok, data, xhr.status);
            }
        };
        xhr.open(method, root.baseUrl + path);
        if (body !== undefined && body !== null) {
            xhr.setRequestHeader("Content-Type", "application/json");
            xhr.send(JSON.stringify(body));
        } else {
            xhr.send();
        }
    }

    function refresh() {
        request("GET", "/song", null, function(ok, data, status) {
            root.online = ok || status === 204;
            if (!root.online) {
                root.videoId = "";
                root.queue = [];
                root.currentIndex = -1;
                root.likeState = "INDIFFERENT";
                return;
            }
            const vid = data && data.videoId ? data.videoId : "";
            if (vid !== root.videoId) {
                root.videoId = vid;
                root.refreshQueue();
            }
            root.refreshLike();
        });
    }

    function refreshLike() {
        request("GET", "/like-state", null, function(ok, data) {
            if (ok && data) root.likeState = data.state || "INDIFFERENT";
        });
    }

    function text(runs) {
        if (!runs || !runs.runs) return (runs && runs.simpleText) || "";
        return runs.runs.map(r => r.text).join("");
    }

    function refreshQueue() {
        request("GET", "/queue", null, function(ok, data) {
            if (!ok || !data || !data.items) { root.queue = []; root.currentIndex = -1; return; }
            const list = [];
            let cur = -1;
            for (let i = 0; i < data.items.length; i++) {
                const it = data.items[i];
                const r = it.playlistPanelVideoRenderer
                    || (it.playlistPanelVideoWrapperRenderer
                        && it.playlistPanelVideoWrapperRenderer.primaryRenderer
                        && it.playlistPanelVideoWrapperRenderer.primaryRenderer.playlistPanelVideoRenderer);
                if (!r) continue;
                const thumbs = (r.thumbnail && r.thumbnail.thumbnails) || [];
                if (r.selected) cur = list.length;
                list.push({
                    index: i,
                    title: root.text(r.title),
                    artist: root.text(r.shortBylineText),
                    duration: root.text(r.lengthText),
                    thumb: thumbs.length ? thumbs[thumbs.length - 1].url : "",
                    selected: r.selected === true
                });
            }
            root.queue = list;
            root.currentIndex = cur;
        });
    }

    function afterAction() { actionRefresh.restart(); }

    function like() {
        // Curtir de novo uma música curtida desfaz a curtida, como no Pear.
        root.likeState = root.likeState === "LIKE" ? "INDIFFERENT" : "LIKE";
        request("POST", "/like", null, afterAction);
    }

    function dislike() {
        root.likeState = root.likeState === "DISLIKE" ? "INDIFFERENT" : "DISLIKE";
        request("POST", "/dislike", null, afterAction);
    }

    function playQueueItem(index) {
        request("PATCH", "/queue", { index: index }, afterAction);
    }

    function shareUrl() {
        return root.videoId ? "https://music.youtube.com/watch?v=" + root.videoId : "";
    }

    function share() {
        const url = shareUrl();
        if (url === "") return false;
        Quickshell.execDetached(["wl-copy", url]);
        return true;
    }

    function launch() {
        Quickshell.execDetached(["youtube-music"]);
        launchPoll.restart();
    }

    // Traz a janela do Pear para frente (ou abre o Pear, se estiver fechado).
    function focusApp() {
        if (!root.online) { launch(); return; }
        Quickshell.execDetached(["bash", "-c", "hyprctl dispatch focuswindow 'class:(?i)(youtube.music|pear)' >/dev/null"]);
    }

    Timer {
        id: actionRefresh
        interval: 350
        onTriggered: { root.refreshLike(); root.refreshQueue(); }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.consumers > 0
        onTriggered: root.refresh()
    }

    // Depois de abrir o Pear, tenta conectar por até 30 s.
    Timer {
        id: launchPoll
        interval: 1500
        repeat: true
        property int tries: 0
        onRunningChanged: if (running) tries = 0
        onTriggered: {
            tries++;
            root.refresh();
            if (root.online || tries >= 20) stop();
        }
    }
}
