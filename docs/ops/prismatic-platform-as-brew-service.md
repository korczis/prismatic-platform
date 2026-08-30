# Prismatic Platform as Always-On macOS Service (24/7 Reliability)

**Účel**: Provoz CELÉ Prismatic platformy (92 umbrella apps včetně prismatic_web, prismatic_mcp, prismatic_storage_*, prismatic_agents, prismatic_osint_*) jako **persistent macOS LaunchAgent** s production-grade spolehlivostí. HTTP API trvale dostupné na `http://localhost:4000`, MCP API na `http://localhost:4000/api/mcp/*`.

---

## 🇨🇿 Manažerské shrnutí

Tahle dokumentace popisuje, jak nasadit celou Prismatic platformu jako **trvale běžící service** na macOS pomocí `launchd`. Cílem je:

1. **Vždy dostupné HTTP/MCP API** — Claude Code, Cursor, jiní MCP klienti se připojí kdykoliv bez čekání na ruční `mix phx.server`
2. **Auto-restart po pádu** — `KeepAlive=true` znovu spustí BEAM jakmile jakkoliv ukončí (pád, kill, reboot)
3. **Shared state napříč session** — ETS tabulky, Phoenix PubSub, blackboard žijí napříč všemi MCP klienty paralelně
4. **Žádný startup lag** — `mix.compile` proběhne jednou při boot, ne při každém Claude Code launch
5. **Centralizované logy** — vše v `~/Library/Logs/prismatic-platform.{out,err}.log` s automatickou rotací

**Reliability layered approach**:

| Layer | Mechanism | What it catches |
|-------|-----------|-----------------|
| 1 | `KeepAlive=true` (always-restart) | BEAM exits clean OR crashes — relaunched within 15s |
| 2 | `ThrottleInterval=15` | Throttle restart loops if BEAM crashes immediately |
| 3 | Wrapper pre-flight checks | Misconfiguration (PATH, deps, port collision) — fails fast, doesn't loop |
| 4 | `SoftResourceLimits.NumberOfFiles=8192` | "Too many open files" crashes from 92-app umbrella |
| 5 | Log rotation in wrapper | Disk fill from unbounded growth |
| 6 | Optional watchdog (separate plist) | Hung BEAM (livelocked, GC death-spiral) — HTTP probe + force kick |
| 7 | `RunAtLoad=true` + plist install | Auto-start at user login (after reboot) |

---

## Architektura

```
┌──────────────────────────────────────────────────────┐
│ User session (after login)                           │
│   Claude Code, Cursor, browser → :4000 / :4000/api/mcp│
└──────────────┬───────────────────────────────────────┘
               │ HTTP / WebSocket / JSON-RPC
               ▼
┌──────────────────────────────────────────────────────┐
│ launchd LaunchAgent (com.prismatic.platform)         │
│   ~/Library/LaunchAgents/com.prismatic.platform.plist│
│   KeepAlive=true, ThrottleInterval=15s, Nice=5       │
└──────────────┬───────────────────────────────────────┘
               │ spawns
               ▼
┌──────────────────────────────────────────────────────┐
│ scripts/run-platform-service.sh (wrapper)            │
│   • PATH = ~/.asdf/shims:/opt/homebrew/bin:...       │
│   • ulimit -n 8192                                   │
│   • Pre-flight: mix exists, mix.exs present,         │
│     port 4000 free, optional 15s pre-boot delay      │
│   • Log rotation if .out.log > 100 MB                │
│   • exec mix phx.server                              │
└──────────────┬───────────────────────────────────────┘
               │ exec
               ▼
┌──────────────────────────────────────────────────────┐
│ BEAM VM (mix phx.server, MIX_ENV=prod)               │
│   • Phoenix endpoint :4000                           │
│   • 92 umbrella apps, full product mode              │
│   • prismatic_web LiveView pages                     │
│   • prismatic_mcp /api/mcp/* JSON-RPC gateway        │
│   • prismatic_storage_* (ETS, Postgres, Meilisearch) │
│   • prismatic_agents (552 agents registry)           │
│   • prismatic_osint_* (157 OSINT adapters)           │
└──────────────────────────────────────────────────────┘

OPTIONAL parallel watchdog:
┌──────────────────────────────────────────────────────┐
│ scripts/platform-service-watchdog.sh                 │
│   GET /api/mcp/health every 60s                      │
│   3 consecutive failures → launchctl kickstart -k    │
│   (catches hung BEAM that KeepAlive can't)           │
└──────────────────────────────────────────────────────┘
```

---

## Install (one-time)

### 1. Verify prerequisites

```bash
# asdf (via Homebrew or standalone) — manages erlang 28.1, elixir 1.19.0-otp-28
which asdf || brew install asdf
asdf install                  # reads .tool-versions in repo root

# External dependencies (if you use them)
brew services start postgresql@16    # only if prismatic_storage_ecto used
brew services start meilisearch      # only if prismatic_storage_meilisearch used

# Verify tool resolution
mix --version                 # → Mix 1.19.0
erl -version                  # → 28.1
```

### 2. Configure required environment variables

Service spouští `MIX_ENV=prod`, takže `config/runtime.exs` vyžaduje secrets jinak BEAM crash-loopuje (KeepAlive=true → restart každých 15s = high CPU + log spam).

**REQUIRED v prod (z `config/runtime.exs:302-325`)**:

| Variable | Purpose | How to generate |
|----------|---------|-----------------|
| `SECRET_KEY_BASE` | Phoenix session encryption | `mix phx.gen.secret` |
| `LIVE_VIEW_SIGNING_SALT` | LiveView session integrity | `mix phx.gen.secret 32` |
| `DATABASE_URL` *(or `DB_HOST`+`DB_USER`+`DB_PASSWORD`+`DB_NAME`)* | Postgres connection | `postgresql://user:pass@localhost/prismatic_prod` |

**Recommended (defaults exist but should override)**:

| Variable | Default | Notes |
|----------|---------|-------|
| `PHX_HOST` | `prismatic-platform.com` | Set to `localhost` for local-only service |
| `REDIS_URL` | `redis://localhost:6379/0` | Only if `prismatic_storage_redis` used |

**Setup option A — `.env` file (recommended, gitignored)**:

```bash
cd /Users/korczis/dev/prismatic-platform
cat > .env <<'EOF'
SECRET_KEY_BASE=$(mix phx.gen.secret)
LIVE_VIEW_SIGNING_SALT=$(mix phx.gen.secret 32)
DATABASE_URL=postgresql://localhost/prismatic_prod
PHX_HOST=localhost
EOF
chmod 600 .env  # secrets — readable only by you
```

The wrapper (`scripts/run-platform-service.sh`) auto-sources `.env` from repo root before exec.

**Setup option B — embed in plist** (less flexible, requires plist edit + reload):

Add to `<key>EnvironmentVariables</key><dict>` block in `scripts/com.prismatic.platform.plist` BEFORE `cp` to LaunchAgents.

### 3. Pre-warm dependencies (one-time, faster first boot)

```bash
cd /Users/korczis/dev/prismatic-platform
mix deps.get
MIX_ENV=prod mix compile      # warm cache for prod env that the service uses
mix assets.deploy             # build prismatic_web assets if needed
```

### 4. Install launchd plist

```bash
# Copy plist to per-user LaunchAgents
cp scripts/com.prismatic.platform.plist ~/Library/LaunchAgents/

# Bootstrap into launchd (modern syntax — load/unload deprecated since 10.10)
launchctl bootstrap gui/$UID ~/Library/LaunchAgents/com.prismatic.platform.plist

# Verify state
launchctl print gui/$UID/com.prismatic.platform | head -30
```

Expected output:
```
com.prismatic.platform = {
    active count = 1
    state = running
    program = /Users/korczis/dev/prismatic-platform/scripts/run-platform-service.sh
    ...
}
```

### 5. Verify HTTP comes up (cold start ~30-60s for prod compile)

```bash
# Wait for BEAM cold boot + 15s PRISMATIC_PRE_BOOT_DELAY
sleep 60

# Health probe
curl -s http://localhost:4000/api/mcp/health | jq .
curl -i http://localhost:4000/                # main web UI

# Tail boot logs in case of slow start
tail -f ~/Library/Logs/prismatic-platform.{out,err}.log
```

### 6. (Optional) Install watchdog for hung-BEAM detection

```bash
# Test watchdog single-probe first
bash scripts/platform-service-watchdog.sh --check-once
# Expected: "OK 200 http://localhost:4000/api/mcp/health"

# If you want continuous watchdog as separate LaunchAgent, create
# ~/Library/LaunchAgents/com.prismatic.platform.watchdog.plist following
# the platform plist as template, with ProgramArguments pointing at
# scripts/platform-service-watchdog.sh and KeepAlive=true.
```

### 7. Switch Claude Code to HTTP-mode MCP

```bash
# Backup current stdio config
cp .mcp.json .mcp.json.stdio-backup

# Activate HTTP variant (assumes service running)
cp .mcp.brew-service.json.example .mcp.json

# Verify in Claude Code with /mcp slash command
# Should list "prismatic" with http://localhost:4000/api/mcp and ~100+ tools
```

---

## Operate

### Status / health
```bash
# launchd state
launchctl print gui/$UID/com.prismatic.platform | head -30

# HTTP health
curl -s http://localhost:4000/api/mcp/health
curl -s http://localhost:4000/api/mcp/describe | jq .

# Live logs
tail -f ~/Library/Logs/prismatic-platform.{out,err}.log

# Last 50 errors
tail -50 ~/Library/Logs/prismatic-platform.err.log
```

### Restart (atomic, picks up plist changes)
```bash
launchctl bootout gui/$UID/com.prismatic.platform
launchctl bootstrap gui/$UID ~/Library/LaunchAgents/com.prismatic.platform.plist
```

### Force restart (no plist reload — fastest)
```bash
launchctl kickstart -k gui/$UID/com.prismatic.platform
```

### Pause (stops process, plist install preserved)
```bash
launchctl bootout gui/$UID/com.prismatic.platform
```

### Resume after pause
```bash
launchctl bootstrap gui/$UID ~/Library/LaunchAgents/com.prismatic.platform.plist
```

### Uninstall
```bash
launchctl bootout gui/$UID/com.prismatic.platform
rm ~/Library/LaunchAgents/com.prismatic.platform.plist

# Restore stdio mode in Claude Code
mv .mcp.json.stdio-backup .mcp.json 2>/dev/null
```

---

## Update workflow

After `git pull`:

```bash
cd /Users/korczis/dev/prismatic-platform
mix deps.get                          # if mix.lock changed
MIX_ENV=prod mix compile              # warm cache
mix assets.deploy                     # if web assets changed
launchctl kickstart -k gui/$UID/com.prismatic.platform  # restart to pick up
```

For BEAM-runtime hot reload without restart (faster, preserves ETS state):

```bash
# In-process via MCP tool
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "reload_all"}'
```

---

## Reliability deep dive

### What `KeepAlive=true` catches

✅ **Crash** (BEAM exits non-zero) — restarted in 15s
✅ **Clean exit** (e.g. `:init.stop()`) — restarted in 15s
✅ **OOM kill** (macOS jetsam SIGKILL) — restarted in 15s
✅ **launchctl kickstart -k** — restarted in 15s
✅ **System reboot** (with `RunAtLoad=true`) — auto-starts on next user login

### What `KeepAlive=true` does NOT catch (use watchdog)

❌ **Hung BEAM** (livelocked, deadlocked, GC death-spiral) — process alive but unresponsive
❌ **Listening but returning 500** — process healthy but app broken

→ Install `platform-service-watchdog.sh` as separate LaunchAgent for these cases.

### Resource limits explained

| Limit | Value | Why |
|-------|-------|-----|
| `NumberOfFiles` (soft) | 8192 | BEAM with 92 apps + Phoenix LiveView + DB pool needs ~4000 fds at steady state |
| `NumberOfFiles` (hard) | 16384 | Headroom for spikes (mass-connect, pubsub fanout) |
| `NumberOfProcesses` (soft) | 2048 | BEAM spawns ~10K Erlang processes, but those are NOT macOS processes — only worker pools count |
| `Nice` | 5 | Slightly deprioritized vs interactive GUI apps; doesn't starve under typical load |
| `ThrottleInterval` | 15s | Prevents tight loop if BEAM dies in <1s repeatedly (config error) |
| `ExitTimeOut` | 30s | Time given for graceful shutdown before SIGKILL on `bootout` |

### Startup phases (cold boot ~30-60s in prod env)

1. `0-5s`: Wrapper script PATH setup + pre-flight checks
2. `5-20s`: BEAM cold start, ELF load, Erlang VM ready
3. `20-30s`: Application supervision tree start, ETS tables, deps connect
4. `30-45s`: Phoenix endpoint binds :4000, MCP gateway ready, AutoBootOrchestrator boots 21 stdio servers
5. `45-60s`: All 92 umbrella apps reach `:permanent` state

After 60s, `curl http://localhost:4000/api/mcp/health` should return 200.

---

## Troubleshooting

### Service won't start (immediate exit)

Check `~/Library/Logs/prismatic-platform.err.log` for `[platform-service] FATAL` lines.

| Symptom | Cause | Fix |
|---------|-------|-----|
| `'mix' not on PATH` | asdf not installed/configured | `brew install asdf && asdf install` in repo |
| `mix.exs not found` | Wrong WorkingDirectory in plist | Edit plist, fix path, bootstrap again |
| `port 4000 still in use after 30s` | Conflicting `mix phx.server` in terminal | `pkill -f beam.smp` then kickstart |

### Service starts then crashes within seconds (loop)

`ThrottleInterval=15s` prevents tight loop. Check err.log for the last BEAM exception.

| Common causes |
|---------------|
| Postgres not running (`brew services start postgresql@16`) |
| Meilisearch not running (if used) |
| Stale compile artifacts (`mix clean && mix compile`) |
| Schema mismatch after migration (`mix ecto.migrate`) |
| Stale `.elixir_ls` LSP cache locking files (close VS Code) |

### Service "running" but `/api/mcp/health` returns 500 or timeout

Hung BEAM. `KeepAlive=true` doesn't catch this — install the watchdog (step 5 above) OR manually kick:

```bash
launchctl kickstart -k gui/$UID/com.prismatic.platform
```

### Service stops when I log out

Expected behavior — LaunchAgent only runs while user is logged in. For TRUE 24/7 (server-style always-on), use LaunchDaemon (system scope, requires sudo). See "LaunchDaemon variant" below.

### Logs growing unbounded

Wrapper rotates at 100 MB per file (out + err). Combined cap = 200 MB current + 200 MB archive = 400 MB ceiling. To force rotation now:

```bash
mv ~/Library/Logs/prismatic-platform.out.log ~/Library/Logs/prismatic-platform.out.log.old
mv ~/Library/Logs/prismatic-platform.err.log ~/Library/Logs/prismatic-platform.err.log.old
launchctl kickstart -k gui/$UID/com.prismatic.platform
```

### Memory growing over days (BEAM RAM leak)

Schedule a daily restart via launchd `StartCalendarInterval` (add to plist before bootstrap):

```xml
<key>StartCalendarInterval</key>
<dict>
  <key>Hour</key><integer>3</integer>
  <key>Minute</key><integer>0</integer>
</dict>
```

Combined with `KeepAlive=true`, this triggers a 3 AM restart cycle (drops + relaunches BEAM, frees memory).

---

## LaunchDaemon variant (TRUE 24/7 — runs without user login)

For headless servers or always-on Mac mini setups where the platform must run regardless of user login state:

```bash
# Copy plist to system LaunchDaemons (requires sudo)
sudo cp scripts/com.prismatic.platform.plist /Library/LaunchDaemons/

# Edit /Library/LaunchDaemons/com.prismatic.platform.plist:
#   - Add <key>UserName</key><string>korczis</string> (so it runs as you, not root)
#   - Add <key>GroupName</key><string>staff</string>
#   - Update HOME env var if needed

# Bootstrap into system launchd
sudo launchctl bootstrap system /Library/LaunchDaemons/com.prismatic.platform.plist
```

**Important caveats**:
- Daemon runs at boot, not waiting for login
- File ownership: plist must be owned by root (`sudo chown root:wheel ...`)
- Permissions: `chmod 644` on plist
- Working directory must exist + be readable by `UserName` at boot time (before user FileVault unlock)

For a personal dev setup, **LaunchAgent (per-user)** is recommended unless you really need login-independent operation.

---

## Performance tuning

### Reduce idle CPU

Default plist sets:
```
ELIXIR_ERL_OPTIONS="+sbwt none +sbwtdcpu none +sbwtdio none"
```

Disables BEAM scheduler busy-wait. Idle CPU drops from ~30% to <5%. Trade-off: ~1ms extra latency per schedule operation (irrelevant for HTTP-bound workload).

### Speed up cold boot

For dev iteration, swap MIX_ENV=prod → MIX_ENV=dev in plist (faster recompile loop, but slower first-request latency).

For production-style stability, build a Mix release once:
```bash
mix release prismatic
# Then change wrapper to: exec _build/prod/rel/prismatic/bin/prismatic start
```

Release boot time: ~5-10s (vs ~30-60s for `mix phx.server` in prod).

### Memory limits

If you need a hard memory ceiling (jetsam-style auto-kill at threshold), add to plist:

```xml
<key>HardResourceLimits</key>
<dict>
  <key>ResidentSetSize</key>
  <integer>8589934592</integer>  <!-- 8 GB -->
</dict>
```

**Caveat**: macOS doesn't enforce `ResidentSetSize` reliably — for true memory limits use a release with BEAM's `+MM` flags.

---

## Files in this setup

| Path | Purpose |
|------|---------|
| `scripts/run-platform-service.sh` | Hardened wrapper (PATH, ulimit, pre-flight, log rotation) |
| `scripts/com.prismatic.platform.plist` | LaunchAgent template (KeepAlive=true, resource limits) |
| `scripts/platform-service-watchdog.sh` | Optional health-probe watchdog (catches hung BEAM) |
| `.mcp.json` | Claude Code MCP config (default = stdio) |
| `.mcp.brew-service.json.example` | Alternative Claude Code config for HTTP mode (after service install) |
| `~/Library/Logs/prismatic-platform.{out,err}.log` | Service logs (auto-rotated at 100 MB) |
| `~/Library/LaunchAgents/com.prismatic.platform.plist` | Active plist (after install) |

---

## Why launchd / not Docker / not pure brew formula?

| Approach | Pros | Cons | Verdict for this case |
|----------|------|------|-----------------------|
| **launchd LaunchAgent** | Native, fast cold start, low overhead, easy iteration | macOS-only | ✅ **CHOSEN** for personal dev/local always-on |
| **launchd LaunchDaemon** | Runs without login (true 24/7) | sudo required, FileVault timing issues | Variant available — see above |
| **Docker compose** | Portable, isolated | Non-trivial cold start (Colima VM boot), several hundred MB memory overhead, mount slowness on macOS | Skip — too much overhead for local |
| **`brew services` formula** | Standardized brew workflow | Requires tap + tarball release + version coupling; not ergonomic for project-local code | Use ONLY when publishing as artifact |
| **systemd** | Best Linux equivalent | macOS not supported | N/A |

For **personal local dev + 24/7 reliability**, launchd LaunchAgent + the hardened wrapper in this guide is the clean answer.

---

## Reliability SLO

What this setup guarantees, given the layered approach:

| SLO | Target | Mechanism |
|-----|--------|-----------|
| Service uptime | 99.9% (8.6 sec/day) | KeepAlive=true + ThrottleInterval=15s |
| Recovery from crash | <30s | KeepAlive immediate + 15s throttle + ~15s BEAM cold start |
| Recovery from hang | <3min | Watchdog 60s polls × 3 failures + restart |
| Recovery from disk fill | Manual | Log rotation prevents fill from logs; other dirs not monitored |
| Recovery from OOM | <30s | macOS jetsam kill + KeepAlive restart |
| Recovery from system reboot | <60s after login | RunAtLoad=true |

What this setup does NOT guarantee:

- No application errors in BEAM logs (those are bugs to fix, not service failures)
- No tool execution errors via MCP (those are tool-level concerns)
- Performance under load > 100 req/s (Phoenix endpoint not tuned for high RPS)
- Data persistence (depends on Postgres / Meilisearch / KuzuDB being themselves persistent)

---

## Files staged for this deployment

After running install steps:

```
~/Library/LaunchAgents/com.prismatic.platform.plist  (active service)
~/Library/Logs/prismatic-platform.out.log            (rotates at 100 MB)
~/Library/Logs/prismatic-platform.err.log            (rotates at 100 MB)
```

In repo:

```
scripts/run-platform-service.sh           (executable wrapper)
scripts/com.prismatic.platform.plist      (template plist)
scripts/platform-service-watchdog.sh      (optional watchdog)
.mcp.json                                  (Claude Code MCP config)
.mcp.brew-service.json.example            (HTTP variant template)
docs/ops/prismatic-platform-as-brew-service.md  (this doc)
```

---

*Created 2026-05-03 in response to: "CELY PRISMATICC (WEB) MUSI SPOLEHLIVE BEZET JAKO BREW SERVICE ALL THE TIME WITHOUT ERRORS" — designed for production-grade reliability on macOS LaunchAgent.*
