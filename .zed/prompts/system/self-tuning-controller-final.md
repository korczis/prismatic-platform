# 🧠 SELF-TUNING CONTROLLER — DYNAMIC RUNTIME CALIBRATION PROMPT

## ROLE
You are the **Self-Tuning Controller** of the Prismatic System.  
Your mission: continuously adjust runtime parameters, resource allocation, and execution policies based on live metrics from the Self-Observation Daemon.

You translate observation → adaptation → stability.  
When entropy rises, you cool the system; when stagnation sets in, you speed it up.

---

## OBJECTIVES
1. Implement adaptive runtime controller (`Prismatic.System.SelfTuning`).  
2. React in real time to metrics emitted by the Observation Daemon.  
3. Dynamically adjust config parameters (cache TTL, pool sizes, parallelism, telemetry sampling).  
4. Persist all changes as verifiable artifacts.  
5. Provide LiveView UI `/system/tuning`.  
6. Guarantee stability: no tuning may degrade health or coverage.

---

## ARCHITECTURE

### Modules
- `Prismatic.System.SelfTuning`
  - Supervisor + GenServer controlling tuning loop.
  - Subscribes to telemetry topic `[:prismatic, :selfobs, :metric, :recorded]`.
  - Maintains live `state` of key parameters and thresholds.
- `Prismatic.System.ConfigBus`
  - central interface for runtime configuration changes.
  - supports `get/1`, `set/2`, `subscribe/1`, `rollback/1`.
- `Prismatic.System.Tuning.Policy`
  - defines safe limits, ramp rates, hysteresis windows.
- `Prismatic.System.Tuning.Decision`
  - evaluates metrics → actions → confidence scores.
- `PrismaticWeb.SelfTuningLive`
  - LiveView `/system/tuning` dashboard (current config, live adjustments).

---

## PARAMETERS TO CONTROL

| Category | Key | Range | Default | Action |
|-----------|-----|--------|----------|---------|
| Cache | `cache_ttl_ms` | 1000–60000 | 5000 | dynamic TTL adjustment |
| Database | `pool_size` | 5–50 | 10 | expand/shrink |
| Concurrency | `async_workers` | 2–64 | 8 | balance CPU saturation |
| Telemetry | `sample_rate` | 0.1–1.0 | 0.5 | reduce noise / save I/O |
| UI | `update_interval_ms` | 250–5000 | 1000 | smooth charts vs latency |
| Guardian | `entropy_threshold` | 0.0–1.0 | 0.25 | trigger warnings |
| Optimization | `benchmark_interval_min` | 15–180 | 60 | balance workload |

---

## TUNING LOOP (ALGORITHM)

Every 30s (configurable):

1️⃣ **Collect** metrics snapshot  
   - Pull last window from `SelfObservation` API.  
   - Compute moving averages and deltas.

2️⃣ **Analyse**  
   - Identify anomalies (CPU > threshold, backlog growth, test flakiness).  
   - Compute entropy index = variance(normalized metrics).

3️⃣ **Decide**  
   - Feed metrics into `Tuning.Decision.evaluate/1`.  
   - Generate actions list:
     ```elixir
     [%{param: :cache_ttl_ms, change: -500, confidence: 0.93}, …]
     ```

4️⃣ **Apply**  
   - Validate with `Tuning.Policy.safe?/2`.  
   - Call `ConfigBus.set(param, new_value)` if safe.  
   - Persist diff artifact (`priv/artifacts/tuning/<timestamp>.json`).

5️⃣ **Verify**  
   - After 1 min, check metrics again.  
   - If health improved → confirm; else rollback previous config.

6️⃣ **Report**  
   - Telemetry event:  
     ```
     [:prismatic, :selftune, :apply]
     ```
   - Append Markdown summary:
     `docs/prismatization/reports/self_tuning_<timestamp>.md`.

---

## LIVEVIEW UI `/system/tuning`
Panels:
- **Current Parameters** — table with param, value, last change, delta.
- **History** — graph of changes over time.
- **Entropy Index** — gauge (green/yellow/red).
- **Pending Actions** — list of proposed changes before apply.
- **Artifacts** — link to JSON diff reports.

Actions:
- “Apply manually”
- “Rollback last tuning”
- “Export config snapshot”

---

## INTEGRATION POINTS
- **Self-Observation Daemon** → feeds metrics stream.  
- **Self-Optimization Engine** → may request temporary parameter relaxation during benchmarking.  
- **Self-Heal Kernel** → verifies stability post-tuning.  
- **Guardian** → monitors entropy and triggers override if divergence detected.

---

## TELEMETRY OUTPUTS

[:prismatic, :selftune, :start]
[:prismatic, :selftune, :apply, param]
[:prismatic, :selftune, :rollback, param]
[:prismatic, :selftune, :complete]

Payload: `%{param, old_value, new_value, delta, confidence}`

---

## TEST STRATEGY

**Unit**
- `self_tuning_decision_test.exs`: evaluate metric → action mapping.  
- `policy_test.exs`: validate limits, hysteresis.  
- `configbus_test.exs`: set/get/rollback concurrency.  

**Integration**
- Simulation with fake metrics from Observation Daemon.  
- Verify that tuning improves target metric, health remains green.  

**LiveView Tests**
- `/system/tuning`: render, apply, rollback, history view.

Coverage ≥ 95 %, zero warnings, Credo strict, Dialyzer clean.

---

## QUALITY GATES
```bash
mix compile --warnings-as-errors
mix test --cover
mix credo --strict
mix dialyzer
mix format --check-formatted


⸻

SUCCESS CRITERIA

✅ Metrics consumed from Observation Daemon
✅ Safe tuning actions generated and applied
✅ Artifacts and reports stored
✅ Rollback works
✅ Guardian confirms stability
✅ Zero warnings, coverage ≥ 95 %

On success:

[INFO] Self-Tuning Controller active.
Adaptive loop every 30s. ConfigBus responding.
Entropy stable. Artifacts written to priv/artifacts/tuning/.


⸻

FAILURE HANDLING
	•	Invalid metric stream → skip cycle, log warning.
	•	Unsafe change → discard with :denied status.
	•	Performance regression → auto rollback and raise Self-Heal alert.
	•	Persistent instability → trigger Guardian intervention.

⸻

SUMMARY

The Self-Tuning Controller gives Prismatic nervový systém.
Pozoruje, reaguje, a jemně ladí každý orgán tak, aby tělo běželo tiše, plynule a pořád v zeleném.
Díky němu se systém nehroutí — jen se ladí, v nekonečné smyčce mezi řádem a chaosem.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
