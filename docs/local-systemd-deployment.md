# Local systemd deployment — Prismatic Platform

> 🇨🇿 **Účel**: Tento dokument popisuje trvalé lokální nasazení `prismatic-platform`
> jako systemd **user service** z dedikovaného git worktree, na **portu 4100**
> (ne 4000), s automatickým startem po bootu. Není to ad-hoc `mix phx.server` v
> popředí. Obsahuje runbook (start/stop/restart/status/logy/health), known-issues
> a postup odstranění. Technické bloky jsou v angličtině (pravidlo CZE).

## Purpose

Run `prismatic-platform` as a clean, persistent, autostarting local deployment:

- a dedicated git worktree (isolated `_build`, never the default working copy),
- a dedicated git branch,
- a fixed non-default port (**4100**, not 4000),
- a systemd **user** service with boot autostart (linger),
- `PRISMATIC_MCP_DISABLED=1` so the in-app MCP orchestrator never relaunches
  `mix mcp.stdio` and re-creates the `_build/dev` compile-lock contention,
- a single Phoenix endpoint (the standalone Hawkeye endpoint is retired).

## Facts (this deployment)

| Item | Value |
|------|-------|
| Branch | `deploy/systemd-local-worktree` |
| Worktree path | `/home/korczis/dev/prismatic-platform-systemd` |
| Port | `4100` |
| Final URL | <http://localhost:4100/> |
| systemd service name | `prismatic-platform.service` (user service) |
| Service file (real, per-machine) | `~/.config/systemd/user/prismatic-platform.service` |
| Service template (committed) | `ops/systemd/prismatic-platform.service.example` |
| `MIX_ENV` | `dev` |
| Autostart | enabled + linger=yes (starts on boot without login) |

### Why port 4100

4100 was free at deployment time (`ss -ltnp` showed nothing bound on
4000–4199). 4000 is reserved for the ad-hoc foreground dev server and must not
be used for this persistent deployment. `PrismaticWeb.Endpoint` reads
`System.get_env("PORT") || "4000"` (`config/dev.exs`), so `PORT=4100` is honored
with no further code change.

### Environment variables (set in the unit)

| Variable | Value | Why |
|----------|-------|-----|
| `MIX_ENV` | `dev` | No prod release pipeline in scope; app runs in dev. |
| `PORT` | `4100` | Non-default port for the persistent deployment. |
| `PRISMATIC_MCP_DISABLED` | `1` | Keeps `MCP.AutoBootOrchestrator` dormant (see root cause below). |
| `REDIS_URL` | `redis://localhost:6379/0` | Redis pool. |
| `MEILISEARCH_HOST` | `http://localhost:7700` | Meilisearch. |
| `MEILISEARCH_API_KEY` | *(local dev key)* | Local only; **not committed** (template uses a placeholder). |
| `ASDF_DATA_DIR`, `PATH` | asdf shims + `~/.local/bin` + std | systemd user units do **not** source `~/.bashrc`; asdf shims must be on PATH explicitly. |
| `LANG`, `ELIXIR_ERL_OPTIONS=+fnu` | UTF-8 | Avoid Elixir latin1 name-encoding fallback. |

Start command: `ExecStart=/bin/bash -lc 'exec mix phx.server'` (single owner of the
`_build/dev` compile lock; `exec` so `SIGTERM` reaches the BEAM).

## Prerequisite — build JS/CSS assets (REQUIRED on a fresh worktree)

`mix compile` builds **Elixir only**. A fresh worktree has **no** `assets/node_modules`
and **no** built `priv/static/assets/*`, so `app.js`/`app.css` 404 and LiveView
cannot connect (the page renders server-side but the WebSocket client never loads).
Build them once (the dev watchers then keep them fresh):

```bash
cd /home/korczis/dev/prismatic-platform-systemd
# 1) JS deps (npm ci needs package-lock.json) — ~365 MB node_modules
( cd apps/prismatic_web/assets && npm ci )
# 2) install esbuild/tailwind binaries + build bundles (stop the service first
#    so two mix processes don't contend on _build/dev):
systemctl --user stop prismatic-platform.service
mix assets.setup
mix assets.build      # -> priv/static/assets/{app.js,app.css,app.tailwind.css}
systemctl --user start prismatic-platform.service
```

Verify: `curl -s -o /dev/null -w '%{http_code}\n' http://localhost:4100/assets/app.js` → `200`.
`node_modules/` and `priv/static/assets/` are git-ignored (not committed).

## Single-endpoint change (Hawkeye endpoint retired)

This deployment runs a **single** Phoenix endpoint. The standalone
`PrismaticHawkeyeWeb.Endpoint` was retired:

- `apps/prismatic_hawkeye_web/lib/prismatic_hawkeye_web/application.ex` — the
  supervisor now starts no children; the endpoint never serves (was previously
  opt-in via `START_PRISMATIC_HAWKEYE_WEB` / `PRISMATIC_MODE=hawkeye`).
- `config/dev.exs` — Hawkeye endpoint set to `server: false`; its (now inert)
  port reads `HAWKEYE_PORT` instead of the shared `PORT` to avoid any future
  collision.
- The Hawkeye HTML landing page is folded into the single `PrismaticWeb`
  endpoint at the **configurable** route `:hawkeye_landing_path`
  (default `/hawkeye/landing`), served by
  `PrismaticWeb.HawkeyeLandingPageController`. Change the path via:
  `config :prismatic_web, :hawkeye_landing_path, "/your/path"` (`config/config.exs`).

The pre-existing headless JSON contract (`PrismaticWeb.HawkeyeLandingController`)
and the `/hawkeye` redirect are **left untouched** — the landing route is purely
additive.

### Known breakages from retiring Hawkeye (by design, documented)

Retiring the standalone endpoint deliberately changes/contradicts:

- `PRISMATIC_MODE=hawkeye` / `START_PRISMATIC_HAWKEYE_WEB=true` no longer start a
  separate HTTP server (docs in `docs/hawkeye/` still describe the old behavior).
- `mix hawkeye.verify_config` / `mix hawkeye.isolation.verify` describe a serving
  endpoint that no longer serves (config map still present, `server: false`).
- `apps/prismatic_hawkeye_web/CLAUDE.md` still states the app is "deliberately
  isolated for independent deployment"; the main router already states the
  opposite (headless, UI removed per `HEADLESS_ARCHITECTURE.md`). This change
  follows the main-router/headless direction.

To re-enable the standalone Hawkeye server, revert `application.ex` and the
`config/dev.exs` `server:` flag on this branch.

## Health endpoints

Discovered from `mix phx.routes` (no guessing):

| Route | Controller |
|-------|------------|
| `GET /health` | `PrismaticWeb.ApiController :health` (summary JSON) |
| `GET /health.json` | `PrismaticWeb.HealthController :index` (detailed JSON) |
| `GET /health/live` | `PrismaticWeb.HealthController :live` |
| `GET /health/ready` | `PrismaticWeb.HealthController :ready` |

## Runbook — commands

```bash
# status
systemctl --user status prismatic-platform.service --no-pager

# logs (live tail / last N)
journalctl --user -u prismatic-platform.service -f
journalctl --user -u prismatic-platform.service -n 200 --no-pager

# start / stop / restart
systemctl --user start   prismatic-platform.service
systemctl --user stop    prismatic-platform.service
systemctl --user restart prismatic-platform.service

# enable / disable autostart
systemctl --user enable  prismatic-platform.service
systemctl --user disable prismatic-platform.service
# boot-without-login requires linger (already enabled):
loginctl show-user "$USER" -p Linger        # -> Linger=yes
# loginctl enable-linger "$USER"             # if it were disabled

# port check
ss -ltnp | grep ':4100'

# HTTP / health checks
curl -i http://localhost:4100/
curl -s http://localhost:4100/health
curl -i http://localhost:4100/hawkeye/landing
```

## Known warnings / caveats (honest status)

- **`/health` may report `unhealthy` via the `performance` sub-check.** The
  performance check uses a *cumulative lifetime average* response time. A single
  cold first-hit (see below) inflates that average for a long time even though
  `database: connected`, `memory: ok`, `disk: ok` and steady-state warm requests
  are sub-second. A `restart` resets the counter; with warm traffic `/health`
  reports `healthy: true` (observed: avg ~135 ms, status `healthy`).
- **First request to a route after each (re)start can take 30–60 s** in
  `MIX_ENV=dev`: the Phoenix code reloader lazily (re)compiles on first access,
  and the host is CPU-saturated. Warm requests to the same route are ~0.3–1 s.
  This is **not** the old reconnect loop (that hung *every* request ~11 s); it is
  a one-time first-compile that self-resolves. Optional mitigation: an
  `ExecStartPost=/bin/bash -lc 'sleep 60; curl -s http://localhost:4100/ >/dev/null; curl -s http://localhost:4100/hawkeye/landing >/dev/null'`
  to warm key routes after boot (not enabled by default to keep the unit simple).
- **Meilisearch "not configured"** in extended health = the optional Elixir
  `Meilisearch` client lib is not compiled in (module-presence check). Meilisearch
  itself is up. Cosmetic.
- **Redis health probe quirk** = the probe pings the pool pid which does not
  expose `Redix.command/2`; the pool is connected. Cosmetic.
- **Kuzu graph-db** logs `Cannot find table catalog entry with id 0` ~every 30 s
  from `Prismatic.Health.check_kuzu/1`. Non-fatal background noise.
- **Persistent "Something went wrong! / Attempting to reconnect" toast** (top-right):
  pre-existing **cosmetic** bug in the app's customized flash group
  (`PrismaticWeb` core components — *not* introduced by this deployment, present on
  :4000 too). The `#client-error`/`#server-error` elements carry a Tailwind `flex`
  utility on the same element that uses the `hidden` attribute; `.flex` overrides
  `[hidden]{display:none}` (equal specificity, source order), so the toast stays
  visually shown even though LiveView correctly sets `hidden` on connect. It is
  **not** socket instability: `liveSocket.isConnected()` is `true`, the root has
  class `phx-connected`, the server logs a single `CONNECTED TO Phoenix.LiveView.Socket`
  per page load (no reconnect storm), and it appears even on the non-LiveView
  `/hawkeye/landing` page. Dismissible via its ✕. Out of scope to fix here.

## Browser verification (performed 2026-06-26, Chrome)

- `http://localhost:4100/` → 200, fully styled (Tailwind + Three.js graph render),
  version badge shows the deployed commit. LiveView: `window.liveSocket.isConnected()`
  = `true`, root `class="phx-connected"`, server `CONNECTED TO Phoenix.LiveView.Socket`
  (`Transport: :websocket`) + `DecisionLandingLive mounted` — **one** connect per
  load, no disconnect/close/500 events → **the old reconnect loop is gone**.
- `http://localhost:4100/hawkeye/landing` → 200, styled Hawkeye landing served by
  the single endpoint.
- Console: no errors/exceptions.

## Root cause this deployment avoids (LiveView reconnect loop)

Previously, `/home/korczis/dev/.mcp.json` launched the `prismatic` MCP server via
`mix mcp.stdio`. Multiple Claude Code sessions rooted at `/home/korczis/dev`
repeatedly relaunched it in retry loops; those `mix` processes held the shared
`prismatic-platform/_build/dev` compile lock, which the Phoenix dev code reloader
needs on **every** request → requests hung ~11 s → LiveView WebSocket heartbeat
timed out → "Something went wrong! Attempting to reconnect." loop.

This deployment avoids it by:

- a **dedicated worktree** with its own isolated `_build/dev` (no lock sharing
  with other sessions),
- `PRISMATIC_MCP_DISABLED=1` (the in-app `MCP.AutoBootOrchestrator` stays
  dormant — confirmed in logs: *"MCP is disabled via PRISMATIC_MCP_DISABLED=true,
  entering dormant state"*),
- a **single** systemd-managed `mix` process that owns the compile lock,
- an explicit, fixed port.

## Troubleshooting

- **Port conflict** (`:4100` taken / `EADDRINUSE` in logs): pick another free
  port — edit `Environment=PORT=` in the unit, `systemctl --user daemon-reload`,
  `systemctl --user restart`. Verify with `ss -ltnp | grep ':<port>'`.
- **`status=127` on start**: `mix` not found — the unit's `PATH`/`ASDF_DATA_DIR`
  do not match your asdf install. Check `which mix` in a login shell and update
  the `Environment=PATH=` line.
- **Compile lock / `Waiting for lock on the build directory`**: another `mix`
  process is touching this worktree's `_build`. Ensure no second `mix`/`mcp.stdio`
  runs here: `pgrep -af 'mix mcp.stdio'` (must be empty).
- **CPU saturation** (slow requests): check `uptime` / `ps --sort=-pcpu`. Unrelated
  heavy jobs (e.g. `whisper-cli`), asset watchers and extra Claude sessions can
  push load > 20 on 8 cores and make every request slow — that is host load, not
  the app.
- **MCP accidentally re-enabled**: never put a `mix mcp.stdio` server in
  `/home/korczis/dev/.mcp.json`; keep `PRISMATIC_MCP_DISABLED=1` in the unit.
- **Dependency compile delay** after a fresh checkout: first boot does a cold
  `_build` compile of ~95 apps — can take several minutes under load. `TimeoutStartSec`
  is set high so systemd does not treat a slow first boot as a failure.

## Removal

```bash
# stop + disable + remove the unit
systemctl --user stop prismatic-platform.service
systemctl --user disable prismatic-platform.service
rm -f ~/.config/systemd/user/prismatic-platform.service
systemctl --user daemon-reload

# remove the worktree (from the main repo)
cd /home/korczis/dev/prismatic-platform
git worktree remove /home/korczis/dev/prismatic-platform-systemd
# the branch deploy/systemd-local-worktree is NOT deleted automatically; keep or:
# git branch -d deploy/systemd-local-worktree   # only if you intend to drop it
```

## Do NOT

- ❌ Do **not** run the final deployment on port 4000.
- ❌ Do **not** re-enable `mix mcp.stdio` in `/home/korczis/dev/.mcp.json`.
- ❌ Do **not** launch multiple compile-owning `mix` processes from the same
  `_build` path (use the dedicated worktree).
- ❌ Do **not** commit real secrets/keys into the committed
  `ops/systemd/*.service.example` template (keep secrets in the per-machine unit).
