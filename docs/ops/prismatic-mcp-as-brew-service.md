# Prismatic MCP as Brew/launchd Service

**Účel**: Provoz `prismatic_mcp` jako persistent macOS service tak, aby MCP HTTP endpoint na `http://localhost:4000/api/mcp` byl trvale dostupný pro Claude Code (a jakékoliv další MCP klienty) bez nutnosti ručně spouštět `mix phx.server` v terminálu.

---

## 🇨🇿 Manažerské shrnutí

Prismatic MCP je interní gateway server, který expozuje 100+ tools (Foundation 12 + 15 legacy modulů) přes JSON-RPC 2.0. Existují dva transportní režimy:

1. **Stdio per-session** (default): Claude Code spustí `mix mcp.stdio` při startu sezení. Process žije pouze po dobu sezení. Nastavené v `.mcp.json` v root projektu.
2. **HTTP persistent service** (this doc): macOS launchd spouští `mix phx.server` na pozadí, MCP klienti se připojí přes URL. Process žije do reboot/uninstall. Vhodné pro každodenní použití.

**Výhody persistent HTTP service**:
- Sdílený cache mezi Claude Code sessions (rychlejší tool calls)
- Dostupné napříč více MCP klienty paralelně (Claude Code + jiné nástroje)
- Žádný startup lag (mix.compile se spustí jednou při boot, ne při každém Claude Code launch)
- Logy v jednom známém místě (`~/Library/Logs/prismatic-mcp.{out,err}.log`)

**Nevýhody**:
- Drží port 4000 + RAM permanentně (~500 MB-1 GB)
- Vyžaduje user-úkon pro install + případný update po pull
- Dev/test loops vyžadují restart služby (`launchctl kickstart -k`)

---

## Architektura

```
┌──────────────────────────────────────────────┐
│ Claude Code Session                          │
│   ~/.claude.json or .mcp.json declares:      │
│     {"mcpServers": {"prismatic":             │
│        {"url": "http://localhost:4000/api/mcp"}}}│
└──────────────┬───────────────────────────────┘
               │ HTTP JSON-RPC
               ▼
┌──────────────────────────────────────────────┐
│ launchd LaunchAgent (per-user)               │
│   com.prismatic.mcp                          │
│   plist: ~/Library/LaunchAgents/             │
│         com.prismatic.mcp.plist              │
│   wrapper: scripts/run-mcp-service.sh        │
│             (sources asdf, runs mix phx.server)│
└──────────────┬───────────────────────────────┘
               │ spawns BEAM
               ▼
┌──────────────────────────────────────────────┐
│ mix phx.server (umbrella, MIX_ENV=dev)       │
│   prismatic_web on :4000                     │
│   ├── GET  /api/mcp/health                   │
│   ├── POST /api/mcp/jsonrpc  ← MCP transport │
│   ├── GET  /api/mcp/tools                    │
│   ├── POST /api/mcp/exec                     │
│   ├── /api/mcp/agents/*                      │
│   ├── /api/mcp/osint/*                       │
│   └── /api/mcp/{analytics,storage}/*         │
└──────────────────────────────────────────────┘
```

---

## Install (one-time)

### 1. Verify prerequisites

```bash
# asdf via Homebrew (installs erlang 28.1, elixir 1.19.0-otp-28 per .tool-versions)
which asdf || brew install asdf
asdf install   # reads .tool-versions

# Confirm tool versions
mix --version    # → Mix 1.19.0
erl -version     # → 28.1
```

### 2. Build dependencies

```bash
cd /Users/korczis/dev/prismatic-platform
mix deps.get
mix compile     # warm cache before launchd starts the service
```

### 3. Install launchd plist

```bash
# Copy plist to LaunchAgents (per-user scope, NOT per-system)
cp scripts/com.prismatic.mcp.plist ~/Library/LaunchAgents/

# Bootstrap into launchd (modern syntax; load/unload deprecated since 10.10)
launchctl bootstrap gui/$UID ~/Library/LaunchAgents/com.prismatic.mcp.plist

# Confirm running
launchctl print gui/$UID/com.prismatic.mcp | head -20
```

Expected output snippet:
```
com.prismatic.mcp = {
    active count = 1
    path = /Users/korczis/Library/LaunchAgents/com.prismatic.mcp.plist
    state = running
    ...
}
```

### 4. Verify HTTP endpoint

```bash
# Wait ~10s for BEAM cold start
sleep 10

# Health check
curl -s http://localhost:4000/api/mcp/health | jq .

# Or explicit MCP describe
curl -s http://localhost:4000/api/mcp/describe | jq .
```

### 5. Switch Claude Code MCP config to HTTP mode

By default, `.mcp.json` uses stdio (Claude Code spawns `mix mcp.stdio` per session). To switch to the now-running HTTP service:

```bash
# Backup current stdio config
cp .mcp.json .mcp.json.stdio-backup

# Activate HTTP variant
cp .mcp.brew-service.json.example .mcp.json
```

Or merge manually if you want both transports available — see `~/.claude.json` schema.

### 6. Verify Claude Code sees the HTTP server

Open Claude Code and run:
```
/mcp
```

You should see `prismatic` listed with `http://localhost:4000/api/mcp` and ~100+ tools loaded.

---

## Operate

### Status / health
```bash
launchctl print gui/$UID/com.prismatic.mcp | head -40
tail -f ~/Library/Logs/prismatic-mcp.err.log
curl -s http://localhost:4000/api/mcp/health
```

### Restart (atomic plist reload — picks up plist changes)
```bash
launchctl bootout gui/$UID/com.prismatic.mcp
launchctl bootstrap gui/$UID ~/Library/LaunchAgents/com.prismatic.mcp.plist
```

### Force restart (no plist reload — fast iteration)
```bash
launchctl kickstart -k gui/$UID/com.prismatic.mcp
```

### Tail logs
```bash
# Combined live stream
tail -f ~/Library/Logs/prismatic-mcp.{out,err}.log

# Last 100 errors
tail -100 ~/Library/Logs/prismatic-mcp.err.log
```

### Pause (preserves plist install, just stops process)
```bash
launchctl bootout gui/$UID/com.prismatic.mcp
```

### Resume after pause
```bash
launchctl bootstrap gui/$UID ~/Library/LaunchAgents/com.prismatic.mcp.plist
```

### Uninstall
```bash
launchctl bootout gui/$UID/com.prismatic.mcp
rm ~/Library/LaunchAgents/com.prismatic.mcp.plist

# Restore stdio mode in Claude Code
mv .mcp.json.stdio-backup .mcp.json
```

---

## Update workflow

After `git pull`:

```bash
cd /Users/korczis/dev/prismatic-platform
mix deps.get        # if mix.lock changed
mix compile         # warm cache
launchctl kickstart -k gui/$UID/com.prismatic.mcp  # restart service to pick up new code
```

For BEAM-runtime hot reload without restart:
```bash
# In-process hot reload via MCP tool (no launchctl needed)
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "reload_all"}'
```

---

## Troubleshooting

### Service won't start

Check `~/Library/Logs/prismatic-mcp.err.log` for `[run-mcp-service] FATAL` lines. Common causes:

| Symptom | Fix |
|---------|-----|
| `'mix' not on PATH after asdf shim setup` | asdf not installed; `brew install asdf && asdf install` |
| `mix.exs not found` | Wrong WorkingDirectory in plist; check it points to repo root |
| `Address already in use` on port 4000 | Stop conflicting `mix phx.server` running interactively, OR change port via `PORT` env in plist |
| `(MatchError) {:error, {:already_started, ...}}` | Earlier crash left zombie BEAM; `pkill -9 beam.smp` then `kickstart -k` |

### Claude Code doesn't see the server

```bash
# Verify HTTP responds
curl -i http://localhost:4000/api/mcp/health

# Verify .mcp.json points to HTTP variant
cat .mcp.json | jq .mcpServers.prismatic.url

# Restart Claude Code (full quit, not just window close)
```

### Service crashes repeatedly

`KeepAlive=Crashed` will restart, but `ThrottleInterval=10s` means 10s between retries. Check logs for the actual exception. Common: missing dependencies (`mix deps.get`), DB not running (Postgres for `prismatic_storage_ecto`), or schema mismatch.

To temporarily disable auto-restart and inspect:
```bash
launchctl bootout gui/$UID/com.prismatic.mcp
# inspect, fix
launchctl bootstrap gui/$UID ~/Library/LaunchAgents/com.prismatic.mcp.plist
```

### asdf version conflict

`launchctl` runs in a clean environment that doesn't load shell init files. The wrapper script (`scripts/run-mcp-service.sh`) explicitly sets `PATH=$HOME/.asdf/shims:...`. If you switch asdf install methods (brew → standalone), update the wrapper.

---

## Why launchd / brew services and not Docker?

| Concern | launchd | Docker | Verdict |
|---------|---------|--------|---------|
| Memory overhead | ~500 MB BEAM | ~700 MB (BEAM + Colima Linux VM on macOS) | launchd wins |
| Cold start | 5-10s | Non-trivial (Colima VM boot) | launchd wins |
| File system access | Native (no mount) | Mount overhead, watchexec issues | launchd wins |
| Tool version pinning | asdf shims (host) | Dockerfile FROM | Both work; asdf simpler for local |
| Cross-host portability | macOS-only | Universal | Docker wins (irrelevant for personal MCP) |
| `launchctl kickstart -k` restart | <1s | `docker restart` 5-15s | launchd wins |

For a **personal local MCP service used by one developer**, launchd is the right tool. Docker would be appropriate if the service ran on a shared dev box, in CI, or production.

---

## Why not a `brew services` Homebrew formula?

`brew services` requires a Homebrew formula with a `service do ... end` block. For a project that lives in your dev directory (not installed via brew), the formula approach requires:

1. Publishing the umbrella as a tarball (or git ref) in a tap (`korczis/homebrew-prismatic`)
2. Maintaining the formula version separate from the repo
3. Reinstalling via `brew upgrade` after every code change

For local dev, **direct launchd plist** is cleaner. `brew services` becomes worth it only when:
- The MCP service is published as a stable artifact for other users
- Automatic updates via `brew upgrade` are desirable
- The team has standardized on `brew services` for tooling

If/when those conditions apply, the formula would wrap the same `scripts/run-mcp-service.sh` wrapper this doc uses.

---

## Files in this setup

| Path | Purpose |
|------|---------|
| `scripts/run-mcp-service.sh` | Wrapper script (sets PATH, sources asdf, exec mix phx.server) |
| `scripts/com.prismatic.mcp.plist` | launchd LaunchAgent definition (template — copy to ~/Library/LaunchAgents/) |
| `.mcp.json` | Claude Code MCP config (default = stdio mode) |
| `.mcp.brew-service.json.example` | Alternative Claude Code MCP config for HTTP mode (after service install) |
| `.mcp.json.stdio-backup` | Created during step 5 if you switch to HTTP — preserves stdio config for rollback |
| `~/Library/Logs/prismatic-mcp.{out,err}.log` | Service logs |
| `~/Library/LaunchAgents/com.prismatic.mcp.plist` | Active plist (after install) |

---

## Security notes

- LaunchAgent runs as the LOGGED-IN USER (not root). MCP service inherits user permissions.
- Port 4000 is bound to `127.0.0.1` (localhost only) by default in `prismatic_web` config — NOT exposed to LAN. Verify in `config/dev.exs` before changing.
- `MCP_TOKEN` env var (if set) requires `x-mcp-token` HTTP header on requests. Default dev mode bypasses auth — see `apps/prismatic_web/lib/prismatic_web/router.ex:210` `:mcp_protected` pipeline.
- launchd plist is at user scope (`~/Library/LaunchAgents/`), so the service stops when no user is logged in. Switching to system-level `~/LaunchDaemons/` would require elevated privileges and is OUT OF SCOPE for this guide.

---

*Created 2026-05-03 as part of /orchestrate "poradne integruj prismatic mcp do claude code a run as brew service" — see also `apps/prismatic_mcp/CLAUDE.md` for app architecture details.*
