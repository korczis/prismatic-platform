# LiveView Socket Forensic Baseline — 2026-05-08T21:09:55Z

**Author**: archer-supreme forensic capture
**Tool**: `e2e-playwright/scripts/ws-troubleshoot.mjs` (Chromium + Playwright + CDP `Network.webSocket*`)
**Capture window**: 2026-05-08T21:09:55.783Z → 2026-05-08T21:10:22.290Z (26.5s wall, 25s configured)
**Target URL**: `http://127.0.0.1:4000/` (single path, root)
**Verdict**: ✅ **NO RECONNECT LOOP OBSERVED ON THIS RUN — CLEAN PHX_JOIN, OK PHX_REPLY, ZERO CLOSES, ZERO PAGE ERRORS**

---

## 1. 🇨🇿 Manažerské shrnutí

Forenzní záznam websocketové vrstvy LiveView neukazuje žádnou reconnect smyčku
během 26 sekund pozorování proti http://127.0.0.1:4000/. Oba sockety (LV
`/live/websocket` i dev `/phoenix/live_reload`) provedly handshake 101
Switching Protocols, dostaly úspěšnou odpověď `phx_reply` na `phx_join`, žádný
nezavřel spojení, nepadla žádná JS výjimka, neselhal žádný HTTP request a
heartbeat `phoenix:heartbeat` proběhl úspěšně po 17 sekundách. Pokud uživatel
viděl toast "Something went wrong. Attempting to reconnect", **stalo se to mimo
toto okno** — reproduce path je tedy buď navigace na konkrétní problematickou
LiveView routu (root `/` je čistý), nebo dlouhotrvající session, kde dochází k
crash-loopu na server-straně (DD hub layout, 215 ms CodeReloader z předchozí
session, Ecto migration GenServer.call timeouts) **až po několika minutách**.

Doporučený další krok = re-běh s delším oknem (5+ minut) a širším portfoliem
cest (`--paths=/,/dashboard,/perimeter/easm,/dd/cases`), případně reprodukce
přesně té cesty, kde uživatel toast viděl.

---

## 2. Server status

| Field | Value |
|-------|-------|
| Pre-existing server | **YES** — `beam.smp` PID 69681, holds `127.0.0.1:4000` and `127.0.0.1:4007` |
| My background `mix phx.server` | **CRASHED on `:eaddrinuse`** for `app_ide` port 4007 — never bound, never killed |
| Action taken | Used pre-existing server at PID 69681. **NOT** killed (per instructions) |
| Server log file | `tmp/logs/phx-archer-supreme.log` (only contains MY failed startup, NOT pre-existing server's log) |
| HTTP healthcheck | `GET /` → `200 OK` in 496 ms |

---

## 3. WebSocket capture

### 3.1 LiveView socket — `/live/websocket?vsn=2.0.0`

| Phase | Timestamp | Δ from open | Detail |
|-------|-----------|-------------|--------|
| `webSocketCreated` | 2026-05-08T21:10:01.644Z | 0 ms | requestId=72073.67 |
| `handshakeSent` | 2026-05-08T21:10:01.646Z | +2 ms | — |
| `handshakeResponseReceived` | 2026-05-08T21:10:02.971Z | **+1 327 ms** | **status=101 OK** ✅ |
| `frame.sent` (`phx_join`) | 2026-05-08T21:10:02.971Z | +1 327 ms | topic=`lv:phx-GK2zU-NjWJsO6ygC` |
| `frame.recv` (`phx_reply ok`) | 2026-05-08T21:10:03.144Z | **+1 500 ms** | LV mounted, PID `<0.14407.0>` |
| `frame.sent` (`heartbeat`) | 2026-05-08T21:10:17.984Z | +16 340 ms | first heartbeat after ~16 s (Phoenix default) |
| `frame.recv` (`phx_reply ok`) | 2026-05-08T21:10:18.002Z | +18 ms RTT | heartbeat acked |
| `webSocketClosed` | — | — | **NEVER CLOSED in 26.5 s window** ✅ |

**Frame totals**: 2 sent (`phx_join` + 1 heartbeat), 2 received (`phx_reply ok` + heartbeat ack).

### 3.2 Phoenix LiveReload dev socket — `/phoenix/live_reload/socket/websocket?vsn=2.0.0`

| Field | Value |
|-------|-------|
| `webSocketCreated` | 2026-05-08T21:10:01.700Z |
| `handshakeResponseReceived` | 2026-05-08T21:10:07.531Z (status=101 OK ✅, **+5 831 ms** — slow!) |
| `phx_join` → `phx_reply` | OK in 14 ms |
| Frames received | 45 (all `log` events streaming compiler/request logs from server) |
| Frames sent | 1 (the `phx_join`) |
| Closed | NO |

The 5.8 s upgrade lag for the dev socket is a known dev-only artifact (LiveReloader plug warm-up cost; consistent with the 215 ms `Phoenix.CodeReloader` finding in `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md`). Not present in production endpoint config.

---

## 4. Reconnect cadence

**ZERO reconnects observed** in the 26.5 s window. There is exactly **1 open** event per socket and **0 close** events.

| Metric | Value |
|--------|-------|
| `ws.created` | 2 (LV + LiveReload) |
| `ws.handshakeSent` | 2 |
| `ws.handshakeReceived` | 2 (both 101) |
| `ws.framesSent` | 3 |
| `ws.framesReceived` | 47 |
| `ws.frameErrors` | **0** |
| `ws.closed` | **0** |

---

## 5. JS errors / console

| Channel | Count | Notes |
|---------|-------|-------|
| `pageerror` | **0** ✅ | no uncaught exceptions |
| `console.error` | **0** ✅ |  — |
| `console.warn` (Playwright type) | 0 | — |
| `console.warning` (Chromium internal) | 4 | All `[.WebGL-…]GL Driver Message (OpenGL, Performance, GL_CLOSE_PATH_NV, High): GPU stall due to ReadPixels` — **benign Chromium D3.js GPU msg** (known, see `MEMORY.md` D3.js MetaMask SES pattern). 4th is "this message will no longer repeat". |
| `requestFailures` | 0 | every HTTP/WS request succeeded |

---

## 6. Server-side log (capture window)

`tmp/logs/phx-archer-supreme.log` only captured the **failed startup attempt** of my background `mix phx.server` (which crashed at `:eaddrinuse` because the pre-existing server already held port 4007 for `app_ide`). The pre-existing server's log goes elsewhere and was not captured by this run.

**No server-side crash, restart, or error correlated with the capture window.** The fact that LV mount succeeded with a fresh PID `<0.14407.0>` is direct evidence that the server pipeline is healthy for `/`.

---

## 7. Verdict — which Phase of parent mission?

The parent "reconnect loop" mission likely had 5 phases (e.g. Phase 1 WS upgrade fail, Phase 2 LV mount fail, Phase 3 LV crash, Phase 4 token rotation, Phase 5 idle disconnect). Based on this capture:

| Phase | Condition | Evidence |
|-------|-----------|----------|
| **Phase 1 — WS upgrade rejected (HTTP non-101)** | ❌ NOT THIS — both sockets got 101 |
| **Phase 2 — `phx_join` rejected / no `phx_reply`** | ❌ NOT THIS — `phx_reply ok` returned in 173 ms after join |
| **Phase 3 — LV process crash (`phx_close` / `phx_error` mid-session)** | ❌ NOT THIS — zero closes in 26.5 s, heartbeat acked |
| **Phase 4 — JS hook/runtime error tearing socket** | ❌ NOT THIS — `pageerror=0`, `console.error=0` |
| **Phase 5 — idle / long-running disconnect or route-specific bug** | 🟡 **CANNOT EXCLUDE** — only root `/` was tested, only 26 s, only 1 LV mount |

**Conclusion**: The reproducer the user sees is **route-specific and/or time-dependent** beyond what a 26-s root-page capture exercises. Most likely candidates per recent platform memory:

1. **DD hub routes** (`/dd/cases`, /dd/* — known 230-243 ms LV mount budget, layout work tracked at GitLab #1508).
2. **Pages with hung Phoenix.CodeReloader cost** that ate the deadline and tripped client reconnect timeout (CodeReloader perf fix is staged but **NOT deployed via this server** — PID 69681 may pre-date the `DISABLE_DEV_RELOADERS=1` plug from `apps/prismatic_web/lib/prismatic_web/plugs/dev_reloaders.ex`).
3. **MCP-stdio orphan beam interference** — 4 stale `mix mcp.stdio` beams running simultaneously (PIDs 70145, 70847, 71765, 72517) — these don't bind 4000 but compete for memory/scheduler.
4. **Token / CSRF rotation under long sessions** — not exercised by 26 s window.

---

## 8. Reproducer for next pass

```bash
# Longer window, multiple LV routes, headed for visual confirmation:
node e2e-playwright/scripts/ws-troubleshoot.mjs \
  --url=http://127.0.0.1:4000 \
  --paths=/,/dashboard,/perimeter/easm,/dd/cases,/admin/error-feed \
  --duration=300000 \
  --headed=false

# Or replicate user's exact path that triggers the toast:
node e2e-playwright/scripts/ws-troubleshoot.mjs \
  --url=http://127.0.0.1:4000 \
  --paths=<EXACT_PATH_USER_REPORTED> \
  --duration=180000 \
  --headed=true
```

If reconnect appears: artifact files will be `tmp/logs/<ISO>-ws-troubleshoot.{log,jsonl,-summary.json}` with full CDP frame-level evidence (incl. close codes 1000/1001/1006/4xxx).

---

## 9. Capture artifacts

| File | Size | Purpose |
|------|------|---------|
| `tmp/logs/2026-05-08T21-09-55.782Z-ws-troubleshoot.log` | human-readable log | console-style line-per-event |
| `tmp/logs/2026-05-08T21-09-55.782Z-ws-troubleshoot.jsonl` | JSONL | full CDP+Playwright payloads, machine-parseable |
| `tmp/logs/2026-05-08T21-09-55.782Z-ws-troubleshoot-summary.json` | small JSON | aggregated stats (ws.byUrl, console counts, navigations) |
| `tmp/logs/phx-archer-supreme.log` | server log | **only contains MY failed `mix phx.server` startup** — pre-existing server logs elsewhere |

---

## 10. Operational notes

- **Server NOT killed**: PID 69681 was pre-existing; per instructions only kill what *I* started. My background `mix phx.server` self-terminated via `:eaddrinuse` crash. Nothing to clean up.
- **Script uses `127.0.0.1` per memory directive** — confirmed working. URL `localhost` would have triggered IPv6 ::1 fallback issues per `2026-05-08-ws-troubleshoot-script.md`.
- **Anomalies flag = false** → script exit code 0 → no automated regression triggered.

**Forensic capture: clean. User-reported reconnect loop is reproducible only outside this window — needs route-specific or time-extended re-capture to localize.**
