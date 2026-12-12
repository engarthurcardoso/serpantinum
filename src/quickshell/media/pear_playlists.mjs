#!/usr/bin/env node
// Lê e edita as playlists do YouTube Music pela sessão já logada no Pear.
// O Pear precisa abrir com --remote-debugging-port=9333 (~/.config/youtube-music-flags.conf).
// Uso:
//   pear_playlists.mjs list <videoId>                -> playlists e se a música já está em cada uma
//   pear_playlists.mjs add <playlistId> <videoId>
//   pear_playlists.mjs remove <playlistId> <videoId>
// Sempre imprime uma linha JSON: {"ok":true,...} ou {"ok":false,"error":"..."}.

const PORT = 9333;

function out(obj) {
    process.stdout.write(JSON.stringify(obj) + "\n");
}

// Roda dentro da página do YouTube Music, com os cookies e a configuração dela.
const PAGE_FN = async (op, playlistId, videoId) => {
    const cfg = window.ytcfg;
    if (!cfg || !cfg.get) throw new Error("youtube music ainda carregando");
    const key = cfg.get("INNERTUBE_API_KEY");
    const context = cfg.get("INNERTUBE_CONTEXT");
    const cookies = Object.fromEntries(document.cookie.split("; ").map(c => {
        const i = c.indexOf("=");
        return [c.slice(0, i), c.slice(i + 1)];
    }));
    const sapisid = cookies["SAPISID"] || cookies["__Secure-3PAPISID"];
    if (!sapisid) throw new Error("sem login no Pear");
    const origin = "https://music.youtube.com";
    const ts = Math.floor(Date.now() / 1000);
    const digest = await crypto.subtle.digest("SHA-1", new TextEncoder().encode(`${ts} ${sapisid} ${origin}`));
    const hash = [...new Uint8Array(digest)].map(b => b.toString(16).padStart(2, "0")).join("");

    const call = async (endpoint, body) => {
        const res = await fetch(`/youtubei/v1/${endpoint}?key=${key}&prettyPrint=false`, {
            method: "POST",
            credentials: "include",
            headers: {
                "Content-Type": "application/json",
                "Authorization": `SAPISIDHASH ${ts}_${hash}`,
                "X-Origin": origin,
                "X-Goog-AuthUser": String(cfg.get("SESSION_INDEX") || 0),
                "X-Goog-Visitor-Id": context.client.visitorData || ""
            },
            body: JSON.stringify({ context, ...body })
        });
        if (!res.ok) throw new Error(`youtube respondeu ${res.status}`);
        return res.json();
    };
    const text = t => (t && t.runs ? t.runs.map(r => r.text).join("") : (t && t.simpleText) || "");

    if (op === "list") {
        const data = await call("playlist/get_add_to_playlist", { videoIds: [videoId] });
        const renderer = (data.contents || []).map(c => c.addToPlaylistRenderer).find(Boolean);
        if (!renderer) throw new Error("lista de playlists vazia");
        return {
            playlists: (renderer.playlists || [])
                .map(p => p.playlistAddToOptionRenderer)
                .filter(Boolean)
                .map(p => ({
                    id: p.playlistId,
                    title: text(p.title),
                    privacy: p.privacy || "",
                    contains: p.containsSelectedVideos === "ALL"
                }))
        };
    }
    if (op === "add" || op === "remove") {
        const action = op === "add"
            ? { action: "ACTION_ADD_VIDEO", addedVideoId: videoId, dedupeOption: "DEDUPE_OPTION_SKIP" }
            : { action: "ACTION_REMOVE_VIDEO_BY_VIDEO_ID", removedVideoId: videoId };
        const data = await call("browse/edit_playlist", { playlistId, actions: [action] });
        if (data.status && data.status !== "STATUS_SUCCEEDED") throw new Error(String(data.status));
        return {};
    }
    throw new Error("operação desconhecida");
};

async function main() {
    const [op, a, b] = process.argv.slice(2);
    const args = op === "list" ? [op, "", a] : [op, a, b];
    if (!op || !args[2]) throw new Error("argumentos faltando");

    let targets;
    try {
        targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json();
    } catch {
        throw new Error("sem porta de depuração: reabra o Pear");
    }
    const page = targets.find(t => t.type === "page" && /music\.youtube\.com/.test(t.url));
    if (!page) throw new Error("página do YouTube Music não encontrada");

    const ws = new WebSocket(page.webSocketDebuggerUrl);
    await new Promise((resolve, reject) => {
        ws.onopen = resolve;
        ws.onerror = () => reject(new Error("falha ao conectar no Pear"));
    });
    const expression = `(${PAGE_FN.toString()})(${args.map(x => JSON.stringify(x)).join(",")})`;
    const result = await new Promise((resolve, reject) => {
        ws.onmessage = ev => {
            const msg = JSON.parse(ev.data);
            if (msg.id !== 1) return;
            if (msg.result && msg.result.exceptionDetails) {
                const ex = msg.result.exceptionDetails.exception;
                reject(new Error((ex && ex.description ? ex.description.split("\n")[0] : "erro na página").replace(/^Error: /, "")));
            } else {
                resolve(msg.result.result.value);
            }
        };
        ws.send(JSON.stringify({
            id: 1,
            method: "Runtime.evaluate",
            params: { expression, awaitPromise: true, returnByValue: true }
        }));
    });
    ws.close();
    out({ ok: true, ...result });
}

const timer = setTimeout(() => { out({ ok: false, error: "o Pear demorou a responder" }); process.exit(1); }, 15000);
main().then(() => { clearTimeout(timer); process.exit(0); })
      .catch(e => { clearTimeout(timer); out({ ok: false, error: e.message }); process.exit(1); });
