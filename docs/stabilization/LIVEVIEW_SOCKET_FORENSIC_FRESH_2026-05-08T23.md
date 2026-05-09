# LiveView Socket Forensic — Fresh Capture (2026-05-08T23 local / T21 UTC)

**Mission**: re-verify whether the LiveView reconnect loop is still reproducible against the currently-running phoenix server (PID 74948) after the working-tree `PrismaticOsintCore.PubSub` fix.

**Verdict**: **(c) INCONCLUSIVE for the reconnect-loop hypothesis** — both captures **failed at HTTP load** before any LiveView socket could be established. The PubSub fix is therefore not exonerated; it is merely **untestable** until the server's request hot path is restored. A NEW, distinct, currently-active blocker (request hang + GenServer cascade timeouts + `unknown registry: PrismaticOsintCore.CircuitBreakerRegistry` still firing at 21:21:29) is masking the original question.

---

## 1. Capture metadata

| Item | Value |
|---|---|
| Server PID | 74948 (beam.smp under asdf erlang/28.1, elixir 1.19.0-otp-28) |
| Server uptime at capture | ~11 min 51 s (PID start ≈ 21:11:27 UTC) |
| Listen socket | TCP `127.0.0.1:4000` (IPv4) — confirmed via `lsof -nP -iTCP:4000 -sTCP:LISTEN` |
| Active dev log | `tmp/logs/2026-05-08T21-11-27.656787Z-prismatic-dev.log` (held by PID 74948 fd 78w, 512 KiB / 2941 lines at capture end) |
| Capture A (root) | `tmp/logs/2026-05-08T21-21-17.130Z-ws-troubleshoot{,-summary.json,.jsonl}` — 60 s budget, target `http://127.0.0.1:4000/` |
| Capture B (toolbox) | `tmp/logs/2026-05-08T21-23-30.428Z-ws-troubleshoot{,-summary.json,.jsonl}` — 30 s budget, target `http://127.0.0.1:4000/osint/toolbox` |
| Tool | `e2e-playwright/scripts/ws-troubleshoot.mjs` (Chromium + CDP via Playwright; flags `--url --paths --duration` honored) |
| Sanity probes | `curl -m 15 http://127.0.0.1:4000/` → http=000 t_total=15.006 (timeout, 0 bytes); same for `/osint/toolbox` |

---

## 2. Findings per route

### Route A — `http://127.0.0.1:4000/` (60 s, root)

```
ws.created=0 ws.framesSent=0 ws.framesReceived=0 ws.frameErrors=0 ws.closed=0
console.error=0 console.warn=0 pageErrors=0 requestFailures=1
[nav.fail] page.goto: Timeout 15000ms exceeded (waiting until "domcontentloaded")
[request.failed] GET http://127.0.0.1:4000/ :: net::ERR_ABORTED
anomalies=false
```

- **WS upgrade status / time-to-101**: N/A — TCP connection accepted (server listens) but no HTTP response within 15 s, so no upgrade ever occurred. ws.created=0.
- **WS opens / closes / frame errors**: 0 / 0 / 0 (page never loaded → no socket attempt).
- **phx_close / phx_error / phx_reply error**: 0 / 0 / 0 (no Phoenix.Channel frames observed).
- **pageerror count**: 0 (no JS executed because no document arrived).
- **console.error count / first message**: 0 / —.
- **Heartbeat ack RTT**: N/A (no socket, no heartbeat).
- **Reconnect cadence**: N/A (single nav attempt aborted; not a reconnect loop, a connect failure).

### Route B — `http://127.0.0.1:4000/osint/toolbox` (30 s)

```
ws.created=0 ws.framesSent=0 ws.framesReceived=0 ws.frameErrors=0 ws.closed=0
console.error=0 console.warn=0 pageErrors=0 requestFailures=1
[nav.fail] page.goto: Timeout 15000ms exceeded (waiting until "domcontentloaded")
[request.failed] GET http://127.0.0.1:4000/osint/toolbox :: net::ERR_ABORTED
anomalies=false
```

- Identical pattern: no HTML body, no LV mount, no socket. The PubSub-fix-affected route is **not exercisable** in current server state.

---

## 3. Server log excerpts (active dev log, ordered, last ~10 min)

### 3a. Root cause family #1 — `unknown registry: PrismaticOsintCore.CircuitBreakerRegistry` (STILL FIRING POST-FIX)

```
1857: 21:16:28.238 ERROR pid=#PID<0.3435.0> -:968 http_get: unknown registry: PrismaticOsintCore.CircuitBreakerRegistry
1858: 21:16:28.240 WARN  pid=#PID<0.3435.0> -:552 health_check: unknown registry: PrismaticOsintCore.CircuitBreakerRegistry
2068: 21:21:29.337 ERROR pid=#PID<0.3435.0> -:968 http_get: unknown registry: PrismaticOsintCore.CircuitBreakerRegistry
2069: 21:21:29.344 WARN  pid=#PID<0.3435.0> -:552 health_check: unknown registry: PrismaticOsintCore.CircuitBreakerRegistry
```

**Interpretation**: the working-tree fix targeted `PrismaticOsintCore.PubSub` references but **`PrismaticOsintCore.CircuitBreakerRegistry` is a separate, distinct missing registry** with the same lookup-failure shape. PID 0.3435.0 is long-lived (same PID at 21:16 and 21:21 → 5-minute health-check interval, not crashing). This is an **unfixed sibling bug** to the PubSub one.

### 3b. Root cause family #2 — GenServer call-cascade timeout deadlock

```
2054: 21:21:04.960 ERROR PrismaticIntelligenceFusion.KnowledgeGraphUpdater terminate
        reason: timeout GenServer.call(PrismaticPowerGraph.VersionedStore.Coordinator, :get_statistics, 5000)
2056: 21:21:04.959 ERROR PrismaticPowerGraph.VersionedStore.Coordinator terminate
        reason: timeout GenServer.call(PrismaticPowerGraph.FileLayout, :get_statistics, 5000)
2070: 21:21:31.750 ERROR PrismaticIntelligenceFusion.ProductionHealthMonitor terminate
        reason: timeout GenServer.call(PrismaticIntelligenceFusion.KnowledgeGraphUpdater, :get_statistics, 3000)
2075: 21:21:33.750 ERROR PrismaticPowerGraph.VersionedStore.Coordinator terminate (RE-CRASHED, post-restart)
2076: 21:21:33.753 ERROR PrismaticIntelligenceFusion.KnowledgeGraphUpdater terminate (RE-CRASHED)
```

**Interpretation**: A→B→C synchronous `GenServer.call` chain with 3000–5000 ms timeouts. `PrismaticPowerGraph.FileLayout :get_statistics` is the deepest blocking node. When it doesn't respond within 5 s, every caller above terminates and is restarted by its supervisor, which then re-issues the same call into the same blocked node and re-crashes 27 s later (21:21:04 → 21:21:33). This is a **persistent cascade**, not a transient blip.

### 3c. Root cause family #3 — internal MCP health-check stampede saturating Plug pipeline

```
2896: 21:22:06.879 WARN GET /api/mcp/health → 429 in 785ms
2897: 21:22:06.890 WARN GET /api/mcp/agents/health → 429 in 819ms
2898: 21:22:06.892 WARN GET /api/mcp/osint/health → 429 in 782ms
2899: 21:22:06.892 WARN GET /api/mcp/health → 429 in 816ms
... (91 "Rate limit exceeded for client: ip:127.0.0.1" lines in last 500 log lines)
```

Combined with `MCP.AutoBootOrchestrator` recovery storm (every ~70 s the orchestrator iterates all 14 MCP servers, marks 11 as `:exhausted after 5 consecutive recovery failures`, restarts, repeats). The orchestrator + a separate health-poller flood the local `127.0.0.1` rate-limit bucket with self-requests, returning 429 in 785–820 ms each — that latency is in the per-request hot path. External client requests (curl, Playwright) compete with this storm and never get processed within 15 s.

### 3d. Other live errors (independent regressions, surfaced by stress)

- `21:14:21.378` ErrorTracker upsert crashed: `null value in column "id" of relation "error_tracker_errors" violates not-null constraint` — **error-tracker schema is broken** (missing PK/identity), so when ANY LV crashes (e.g. SimulationLab `:badge_id` KeyError), the report-the-error path itself crashes, detaching the telemetry handler. Compounds debugging cost.
- `21:14:21.382` `PrismaticWeb.Crisis.SimulationLabLive` `:badge_id` KeyError at `simulation_lab_live.ex:592` (separate from this mission).
- `21:15:51.399` `PrismaticWeb.KernelOverviewLive` `:cpu_cores` KeyError at `kernel_overview_live.ex:148` (separate).
- `21:12:52.491` and 7 sibling crashes: `PrismaticWeb.AgentRegistryLive` `:task_count` `:badkey` against `%PrismaticWeb.Contexts.AgentRegistry.Agent{}` struct at `agent_registry_live.ex:1901` (separate).
- These three LV crashes show that the LiveView socket layer **was** functioning earlier in the run (multiple `CONNECTED TO Phoenix.LiveView.Socket` lines from 21:11–21:16); the request-hang regime began later as the GenServer cascade and orchestrator storm intensified.

### 3e. LiveView socket health WAS observed earlier (before the cascade)

```
196:  21:11:55.718 INFO CONNECTED TO Phoenix.LiveView.Socket in 23µs
289:  21:12:04.653 INFO CONNECTED TO Phoenix.LiveView.Socket in 13µs
305:  21:12:12.317 INFO CONNECTED TO Phoenix.LiveView.Socket in 13µs
... (at least 10 successful CONNECTED events between 21:11:55 and 21:21:04, all <60µs handshake)
2049: 21:20:57.893 INFO CONNECTED TO Phoenix.LiveView.Socket in 60µs   ← LAST one before cascade
```

**The handshake itself is healthy when the server has spare capacity** (sub-100 µs every time). No `phx_close` / `phx_error` / `phx_reply` with status="error" frames ever appeared in the log search. The reconnect-loop signature would manifest as repeating CONNECTED events with the same channel topic at sub-second cadence + matching close events; the present data does not show that pattern. It shows scattered LV process crashes (in unrelated routes) plus a request-throttle cliff.

---

## 4. What we can and cannot conclude

### Can conclude
1. **Server TCP listen is healthy**; HTTP request-handling layer is currently throttled to the point of timeout for external clients.
2. **`PrismaticOsintCore.CircuitBreakerRegistry` is still missing** as of 21:21:29 — the working-tree edits did NOT cover this sibling registry. This is a separate bug from the PubSub fix.
3. **A GenServer call-cascade deadlock** (FileLayout → VersionedStore.Coordinator → KnowledgeGraphUpdater → ProductionHealthMonitor) is currently active, terminating and respawning every ~27–30 s, consuming scheduler time.
4. **No LiveView reconnect loop has been observed in either capture** — but only because no LiveView socket was ever opened. The original symptom is not refuted; it is unmeasured.
5. **The MCP AutoBootOrchestrator** is in a self-DoS loop: every ~70 s it tries to recover 14 servers, 11 of which are `:exhausted` (missing env vars, npm, or backing service), saturating the local rate-limit bucket on 127.0.0.1.

### Cannot conclude
- Whether the PubSub fix resolved the original /osint/toolbox reconnect loop — **untested**, because /osint/toolbox doesn't load HTML in current state.
- Whether the PubSub fix is correct in isolation — **likely partial**, since CircuitBreakerRegistry shows the same lookup-failure shape was repeated across multiple OsintCore registries and only one was fixed.

---

## 5. Verdict

**(c) INCONCLUSIVE** with these immediately-actionable next steps (no code edits performed, no commits, server NOT killed per mission):

1. **Don't restart the server until** the FileLayout `:get_statistics` blocker is identified — losing process state will lose forensic data. Use `:observer.start()` against a remote shell or `:sys.get_state(PrismaticPowerGraph.FileLayout)` via `iex --remsh` to inspect why the GenServer doesn't respond within 5 s.
2. **Audit OsintCore registries** with `rg -lnE 'PrismaticOsintCore\.(PubSub|CircuitBreakerRegistry|Registry|Supervisor)' apps/` to find all sibling references, then verify each registry is started in `application.ex` for `prismatic_osint_core`. The fix that landed in working tree was scope-narrow.
3. **Throttle / disable** the MCP AutoBootOrchestrator recovery loop temporarily (or mark all already-`:exhausted` servers as permanently disabled until envs/npm are provisioned) to free the request hot path.
4. **Repair `error_tracker_errors` table**: the schema is missing identity/PK on `id` (`null value in column "id"` on insert). Without this, every LV crash triggers a secondary crash + handler detach, which actively hides ongoing errors and inflates debug noise.
5. After (1)–(4) are unblocked, **re-run this exact two-route capture**. Only then can the PubSub-fix-on-/osint/toolbox question be answered.

---

## 6. Files referenced

- Active server log: `/Users/korczis/dev/prismatic-platform/tmp/logs/2026-05-08T21-11-27.656787Z-prismatic-dev.log`
- Capture A (root): `/Users/korczis/dev/prismatic-platform/tmp/logs/2026-05-08T21-21-17.130Z-ws-troubleshoot-summary.json` (+ `.log`, `.jsonl`)
- Capture B (osint/toolbox): `/Users/korczis/dev/prismatic-platform/tmp/logs/2026-05-08T21-23-30.428Z-ws-troubleshoot-summary.json` (+ `.log`, `.jsonl`)
- WS troubleshoot tool: `/Users/korczis/dev/prismatic-platform/e2e-playwright/scripts/ws-troubleshoot.mjs`

---

*Forensic capture executed without code edits, without commits, without disturbing PID 74948.*
