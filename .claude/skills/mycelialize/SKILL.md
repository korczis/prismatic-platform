---
"name": "mycelialize"
"description": "Mycelial pattern propagation and network management for cross-domain coordination"
"argument-hint": "[ACTION] [SCOPE] [OPTIONS]"
"allowed-tools": "Agent, Task, Read, Write, Edit, Bash, Grep, Glob"
---

## Mycelial Orchestration Protocol

`/mycelialize` provides health-aware, multi-agent orchestration for complex cross-domain tasks. It combines the Mycelium.Commander infrastructure with OrchestrationHealth monitoring to ensure every step improves the system.

### Step 1: Health Baseline

Before any orchestration, capture system health:

```bash
mix run -e 'IO.puts Prismatic.OrchestrationHealth.summary_line()'
```

- `[CLEAN]` - Proceed with full orchestration
- `[NEW_ERRORS]` - Investigate errors before feature work
- `[HIGH_ERROR_RATE]` - Stabilize first

### Step 2: Decompose into Parallel Tracks

Break the mission "$1" into 2-4 independent tracks. Launch ALL tracks simultaneously using the Agent tool. Never work sequentially when tasks are independent.

### Step 3: Execute with Health Monitoring

During execution, the ErrorLedger PatternTracker monitors for new error patterns in real-time. Errors are visible at `/admin/error-feed`.

After each significant step, verify health:
```elixir
{:ok, snap} = Prismatic.OrchestrationHealth.quick_snapshot()
# Check: snap.new_patterns == 0 (no new errors introduced)
```

### Step 4: Validate

- Compile check: `mix compile`
- Run relevant tests
- Compare health before/after:
  ```elixir
  delta = Prismatic.OrchestrationHealth.compare(before, after_snap)
  # delta.regressed? should be false
  ```
- **DO NOT commit.** Per platform doctrine (`feedback_no_auto_commit.md`), Claude Code must never run `git commit` automatically. Report what changed; the user invokes `/commit` if they want to commit atomically.

### Step 5: Context Preservation

Save session context to memory. Mission not complete until context is preserved.

## Key Patterns from 168h of Sessions

### LiveView Mount Hardening (TEAM-doctrine compliant)
When encountering 500 errors on routes, **diagnose root cause first** (blocking I/O in mount, missing fallback) and use the connected-guard pattern. `rescue` is not a substitute — see TEAM doctrine (`.aiad/policies/team-no-bypass-doctrine.policy.md`):
```elixir
def mount(_params, _session, socket) do
  socket =
    if connected?(socket) do
      assign(socket, data: load_data())
    else
      assign_safe_defaults(socket)
    end

  {:ok, socket}
end
```
Precedent: `decision_landing_live.ex:55` (memory `2026-05-08-landing-mount-blocking-io.md`).

### Hub Route Prefix
Authenticated routes live under `/hub/`. Links from public pages to features must use `/hub/osint`, `/hub/dd`, `/hub/academy` etc.

### Pre-Commit Doctrine
All commits validated against 17-pillar doctrine. Use compliance markers (TACH:EXEMPT, DOCS:NO_DOC_OK, etc.) for justified exemptions, never skip hooks.
