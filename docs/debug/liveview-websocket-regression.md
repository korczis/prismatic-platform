# LiveView WebSocket Regression — Diagnostic Runbook

**Symptom**: All LiveView routes (e.g., `/hub/dashboard`, `/hub/dd/cases`,
`/hub/dd/entities`) display the *"Attempting to reconnect"* banner and never
finish reconnecting.

**Most common cause**: `mix phx.server` is not running on `127.0.0.1:4000`.
The banner you're seeing is from a stale browser tab pointed at a previous
server instance.

This runbook is the canonical first-stop diagnostic for any flavor of
reconnect-banner failure. It exists because Prismatic Web has seven distinct
layers between the browser and a LiveView mount, any of which can break the
WebSocket upgrade silently.

---

## Diagnostic order — five steps, no guessing

### 1. Is the server even listening?

```bash
$ lsof -nP -iTCP:4000 -sTCP:LISTEN

# If empty:
$ mix phx.server
```

### 2. Does HTTP work?

```bash
$ curl -s -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:4000/hub/dashboard

# Expected: HTTP 200
```

### 3. Does the WebSocket upgrade succeed?

```bash
$ curl -i \
    -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
    -H 'Sec-WebSocket-Version: 13' \
    -H 'Sec-WebSocket-Key: ***REMOVED***' \
    -H 'Origin: http://127.0.0.1:4000' \
    'http://127.0.0.1:4000/live/websocket?vsn=2.0.0' | head -5

# Expected:
# HTTP/1.1 101 Switching Protocols
# upgrade: websocket
# connection: Upgrade
# sec-websocket-accept: <base64>
```

If the upgrade returns 101, **the WebSocket layer is healthy**. The reconnect
banner the user is seeing is from a stale browser tab pointed at a previous
server instance. Reload the page; the banner will disappear.

### 4. Is `/assets/app.js` served?

```bash
$ curl -s -I http://127.0.0.1:4000/assets/app.js | head -3

# Expected:
# HTTP/1.1 200 OK
# content-type: text/javascript
```

Note: in dev the bundle can be ~50 MB because esbuild emits `--sourcemap=inline`.
That is expected; localhost transfer is sub-second.

### 5. Does the rendered page contain the LiveView mount marker?

```bash
$ curl -s http://127.0.0.1:4000/hub/dashboard \
    | grep -E 'csrf-token|/assets/app\.js|data-phx-main' \
    | head -5

# Expected, in this order:
#   <meta data-phx-loc="6" name="csrf-token" content="...">
#   <link rel="preload" href="/assets/app.js" as="script">
#   <script defer phx-track-static src="/assets/app.js">
#   <div id="phx-..." data-phx-main data-phx-session="...">
```

If steps 1–5 all pass, the server-side LiveView infrastructure is healthy —
any banner the user sees is a stale-tab artifact, not a live regression.

---

## Real regression hypotheses (when 3 or 5 fail)

Walk the layers in order; the failure is in the *topmost* broken layer.

| # | Layer | Where to check |
|---|-------|----------------|
| 1 | Endpoint listener | `lsof -nP -iTCP:4000 -sTCP:LISTEN` |
| 2 | Plug pipeline ordering | `apps/prismatic_web/lib/prismatic_web/endpoint.ex` — `Plug.Session` must precede `Router` |
| 3 | Socket declaration | Endpoint must contain `socket "/live", Phoenix.LiveView.Socket, websocket: [connect_info: [session: @session_options], ...]` |
| 4 | Browser pipeline | Router `:browser` pipeline must include `:fetch_session`, `:fetch_live_flash`, `:put_root_layout`, `:protect_from_forgery`, `:put_secure_browser_headers` |
| 5 | CSP `connect-src` | Must include `ws://localhost:4000` (or `wss:` in prod). DevTools → Console will show CSP violations explicitly |
| 6 | Root layout | `<meta name="csrf-token">` and `<script src="/assets/app.js">` must each appear exactly once in the rendered HTML |
| 7 | Frontend bundle | `assets/js/app.js` must call `new LiveSocket("/live", Socket, {...})` and `liveSocket.connect()` exactly once |

---

## Regression tests pinning each layer

| Layer pinned | Test |
|--------------|------|
| Static-source endpoint config | `apps/prismatic_web/test/prismatic_web/live_socket_transport_test.exs` |
| `__sockets__/0` registration | `apps/prismatic_web/test/prismatic_web/endpoint_sockets_test.exs` |
| LiveSocket WS-only frontend, dev.exs blocks, tailwind absolute paths | `apps/prismatic_web/test/prismatic_web/codex_damage_repair_regression_test.exs` |
| **Runtime WS upgrade returns 101** (this runbook's test) | `apps/prismatic_web/test/prismatic_web/live_websocket_handshake_smoke_test.exs` |
| LiveView mount succeeds (in-process transport) | `apps/prismatic_web/test/prismatic_web/live/dashboard_live_test.exs` and the wider `live/` tree |

The runtime handshake test is **integration-tagged** and **server-aware**: when
no Phoenix endpoint is listening on `127.0.0.1:4000`, the test exits cleanly
and prints a diagnostic to stderr. To force a real verification:

```bash
$ mix phx.server &
$ mix test apps/prismatic_web/test/prismatic_web/live_websocket_handshake_smoke_test.exs
```

Or as part of the integration suite (recommended in CI smoke jobs):

```bash
$ mix test --only integration
```

Override the port via `PRISMATIC_WEB_PORT=4001 mix test ...`.

---

## 2026-05-07 incident

**Report**: User saw the *"Attempting to reconnect"* banner on `/hub/dashboard`.
Treated as a platform-wide endpoint/router/socket regression.

**Triage**:

1. `lsof -nP -iTCP:4000` → no listener. Server was down at time of screenshot.
2. Started `mix phx.server`.
3. Verified all five diagnostic steps:
   - `/hub/dashboard` → HTTP 200, 230 KB
   - CSRF meta + `<script src="/assets/app.js">` rendered exactly once
   - `data-phx-main` LiveView marker present in HTML
   - `/assets/app.js` HEAD 200
   - `/live/websocket` WS upgrade → **HTTP 101 Switching Protocols** ✅
4. Repeated for `/`, `/hub/dd/cases`, `/hub/dd/entities` → all 200 + 101.

**Root cause**: stale browser tab pointed at a previous server instance.
The banner appeared *correctly* — that is what `phx-disconnected` is wired to
do. No code regression introduced.

**Prevention**:

1. This runbook (5 steps, ~30 seconds to triage).
2. New `live_websocket_handshake_smoke_test.exs` — runtime regression that
   asserts `HTTP 101` from `/live/websocket` against a real listener.
3. Pre-existing static tests already pin every config-file regression class.

---

## Background — why these defaults exist

### Bandit binds to IPv4-only in dev

`config/dev.exs` pins `http: [ip: {127, 0, 0, 1}]`. Bandit's WebSocket upgrade
does **not** transparently fall back from IPv6-resolved `localhost` to IPv4;
if the browser resolves `localhost` to `::1` and the server binds to
`{0, 0, 0, 0}`, HTTP works but the WS upgrade fails with no clear error. The
explicit IPv4 binding is the durable fix. See `dev.exs:368` inline comment.

### Long-poll is disabled in dev/test

`endpoint.ex` `@longpoll_config` evaluates to `false` for `:dev` and `:test`.
Long-poll silently *masks* WebSocket failures (proxy misconfig, CSP, port
mismatch) behind a 2.5-second degraded UX timeout. Dev must surface failures
immediately so they can be fixed; production keeps long-poll as a
corporate-network safety net.

The frontend bundle (`assets/js/app.js`) was correspondingly trimmed to
remove `longPollFallbackMs` — see commit `c8e1431b46` ("fix(web): tailwind +
WS + dev.exs config — codex damage repair").

### CSP `connect-src` whitelist for `ws:`

`PrismaticWeb.Plugs.SecurityHeaders` emits a CSP that allows
`connect-src ws: wss: ws://localhost:4000 wss://localhost:4000 …`. Removing
`ws:` from this list will silently kill all LiveView connections in dev
without any visible error other than the reconnect banner. Verify in DevTools
→ Console — CSP violations *are* logged, just unhelpfully named.

---

## Related docs and registry entries

- `apps/prismatic_web/CLAUDE.md` — app-level overview
- `apps/prismatic_web/lib/prismatic_web/endpoint.ex` — endpoint with extensive inline comments on every plug
- `apps/prismatic_web/assets/js/app.js` — LiveSocket initialization with rationale
- `apps/prismatic_web/test/prismatic_web/codex_damage_repair_regression_test.exs` — pins prior fixes
