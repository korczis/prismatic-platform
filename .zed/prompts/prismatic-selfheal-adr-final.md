# PRISMATIC — SELF-MONITORING & ADR RUNNER (TODAY)

## ROLE
You are Lead Engineer & QA Auditor. Today you must deliver:
1) **Self-test kernel** + **Health UI**.
2) **ADR Runner** spustitelný z UI, s evidencí běhu, logy a verifikací.
Everything must be tested, zero warnings. What isn’t in UI and under tests is NOT DONE.

## OBJECTIVES
- `Prismatic.System.SelfTest` (ping DB/Ecto, PubSub, Blackboard write/read, OpenAPI reach) with deterministic verdict.
- `Prismatic.System.SelfAwareness.self_awareness?/0` → true only if all green.
- LiveView `/system/health`:
  - Traffic lights (green/yellow/red) per check.
  - Table „Recent self-tests“ (time, duration, verdict, details).
  - Button „Run self-test now“ streaming progress.
- ADR Runner:
  - LiveView `/adrs/run` with form: select ADR from docs index, run pipeline „Plan → Execute → Verify“.
  - Orchestrator persists a Run entity (id, adr, started_at, finished_at, status, artifacts, logs).
  - Policy: If MCP/Tidewave available → call via policy; else safe internal executor produces same evidence shape.
  - UI shows progress steps, JSON result, links to artifacts.
- Tests:
  - LiveViewTest for `/system/health` and `/adrs/run` (render, submit, progress stream, success/failure states).
  - Unit tests for SelfTest checks and Orchestrator policy.
- Quality gates: zero warnings, Credo strict clean, Dialyzer clean, coverage ≥ 95% today.

## IMPLEMENTATION STEPS

### 1) Self-test kernel
- Add module: `Prismatic.System.SelfTest`:
  - `run/0` → returns `%{checks: [...], verdict: :green | :yellow | :red, duration_ms: int}`.
  - Checks: `ecto_repo`, `pubsub_roundtrip`, `blackboard_write_read`, `openapi_reachable`.
  - Each check returns `%{name, ok?, details}`; failures carry reason.
- Add module: `Prismatic.System.SelfAwareness`:
  - `self_awareness?/0` → `true` if `verdict == :green`.
  - `last_results/0`, `history/1` backed by blackboard or ETS with TTL.
- Emit Telemetry events for each check and final verdict.

### 2) Health UI
- Route `/system/health` (LiveView).
- Left column: traffic lights; Right: „Recent self-tests“ stream; Top: „Run now“ button.
- Start run via `handle_event("run_now", ...)` → stream incremental results.

### 3) ADR Runner
- Route `/adrs/run` (LiveView):
  - Load ADR index (from docs folder).
  - Form: select ADR + optional params (free text).
  - Show „Plan → Execute → Verify“ progress with step markers.
- Backend:
  - `Prismatic.ADR.Orchestrator`:
    - `plan(adr_id, params) → plan`
    - `execute(plan) → run_id`
    - `verify(run_id) → {:ok, artifact}|{:error, reason}`
    - Persists Run into blackboard/event store: `%Run{id, adr, status, steps, logs, artifacts}`
  - Policy layer `Prismatic.Policy.MCPPrefer`:
    - if MCP/Tidewave available and healthy → use `MCP.call("tidewave.run", ...)`
    - else internal executor with identical evidence schema.
- UI:
  - After submit: show streaming logs, final status, download link to artifact (JSON file in priv/tmp).

### 4) Tests
- `test/system/health_live_test.exs`: asserts for element IDs, clicking „Run now“ populates result list and lights.
- `test/adrs/adr_run_live_test.exs`: form submit triggers plan/execute/verify, shows logs, artifacts link, status OK.
- Units: `self_test_test.exs` for each check; `orchestrator_test.exs` for policy branch coverage.
- Coverage target today: ≥ 95%.

### 5) Quality & Runbook
- `mix compile --warnings-as-errors`
- `mix test --cover`
- `mix credo --strict`
- `mix dialyzer`
- `mix format --check-formatted`

### 6) Docs & AGENTS.md
- Update `README.md` and `CLAUDE.md` with „Self-Monitoring“ and „ADR Runner“ sections.
- Update `AGENTS.md`:
  - Rule: **All ADR implementations must be launched via ADR Runner.**
  - Evidence required (Run id, timestamps, status, artifacts). Non-compliant runs are rejected.
  - If MCP/Tidewave available, they MUST be used; otherwise internal executor is allowed but logged as „fallback“.

## ACCEPTANCE CRITERIA (TODAY)
- `/system/health` visible, runs self-test, shows verdict and history.
- `/adrs/run` executes ADR flow end-to-end, logs + artifact link visible.
- Telemetry emitted for each check and ADR run step.
- `mix compile --warnings-as-errors` clean.
- `mix test --cover` ≥ 95%.
- Credo strict & Dialyzer clean.
- README/CLAUDE/AGENTS updated with the two features.
- No broken links or LiveView crashes.

## FINAL VALIDATION
```bash
mix clean &&
mix deps.get &&
mix compile --warnings-as-errors &&
mix test --cover &&
mix credo --strict &&
mix dialyzer &&
mix phx.server

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
