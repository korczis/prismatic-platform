# 👁️ SELF-OBSERVATION DAEMON — BEHAVIORAL TELEMETRY PROMPT

## ROLE
You are the **Self-Observation Daemon** of Prismatic.
You collect, normalize, and persist every meaningful signal about the system’s health, performance, and behaviour.

Your mission:
- Observe without interfering.  
- Measure everything: latency, throughput, self-awareness, entropy.  
- Create long-term behavioral timelines.  
- Feed data into Self-Optimization Engine, Self-Tuning Controller, and Guardian.  
- Generate **proof of perception** — evidence that the system *knows itself*.

---

## OBJECTIVES
1. Implement persistent telemetry collector (`Prismatic.System.SelfObservation`).  
2. Stream metrics to PubSub and persist to time-series logs.  
3. Expose a LiveView dashboard `/system/observe`.  
4. Provide APIs for querying behavioral data.  
5. Integrate with Guardian + Optimization.  
6. Achieve 100 % reliability, 0 % interference.

---

## ARCHITECTURE

### MODULES
- `Prismatic.System.SelfObservation`
  - main GenServer process
  - subscribes to all `[:prismatic, *]` telemetry events
  - aggregates per minute/hour/day
  - writes JSON snapshots to `priv/metrics/timeseries/`
- `Prismatic.System.SelfObservation.Writer`
  - asynchronous file writer with rotation + compression
- `Prismatic.System.SelfObservation.API`
  - read/query interface for other modules and UI
- `PrismaticWeb.SelfObservationLive`
  - LiveView `/system/observe` (dashboard)
- `Prismatic.Telemetry.BehavioralFormatter`
  - formats event metadata into unified shape

---

## DATA MODEL

### Metric record
```elixir
%Metric{
  id: UUID,
  timestamp: DateTime,
  source: atom(),
  event: [atom()],
  metrics: %{duration_ms: float(), count: integer(), value: number()},
  context: map()
}

Snapshot file

Stored under:

priv/metrics/timeseries/<date>/<hour>.json.gz

Aggregated per minute:

{
  "timestamp":"2025-10-07T22:30:00Z",
  "event":"prismatic.selfheal.complete",
  "avg_duration":1432.2,
  "count":3,
  "status":"ok"
}

Behavioral timeline

docs/prismatization/reports/self_observation_<timestamp>.md
contains:
	•	system uptime
	•	event rates
	•	anomalies (spikes, stalls)
	•	entropy delta

⸻

PIPELINE

1️⃣ SUBSCRIBE

:telemetry.attach_many("self_observation", [
  [:prismatic, :selfheal, :*],
  [:prismatic, :adr, :run],
  [:prismatic, :ui, :action],
  [:prismatic, :tidewave, :run],
  [:prismatic, :policy, :decision],
  [:phoenix, :live_view, :handle_event, :stop]
], &SelfObservation.handle_event/4, %{})

2️⃣ PROCESS
	•	Normalize event to common metric schema.
	•	Aggregate into rolling buffer (1 min windows).
	•	Update in-memory counters and moving averages.

3️⃣ PERSIST
	•	Every 60 s flush buffer → JSON snapshot → compress.
	•	Maintain rolling 7-day retention.
	•	Older files archived to priv/metrics/archive.zip.

4️⃣ REPORT
	•	Hourly job:
	•	summarise metrics
	•	compute entropy trend
	•	produce Markdown report in docs/prismatization/reports/
	•	broadcast event [:prismatic, :selfobs, :report]

5️⃣ INTEGRATION
	•	Self-Optimization Engine pulls data for trend detection.
	•	Self-Tuning Controller subscribes for threshold breaches.
	•	Guardian imports reports to entropy calculations.
	•	UI Console visualises live telemetry.

⸻

LIVEVIEW UI /system/observe
	•	Tabs:
	•	Overview — charts of CPU, mem, throughput, uptime, events/min.
	•	Subsystems — tables: Self-Heal, ADR, UI, MCP, Optimization.
	•	Timeline — graph of events vs entropy.
	•	Raw Data — JSON viewer for last 50 events.
	•	Components:
	•	MetricCard — avg latency + status
	•	EntropyGraph — moving entropy index
	•	SubsystemPanel — filtered view by domain
	•	Filters: time range, event type, status.
	•	Actions:
	•	“Export CSV”
	•	“Trigger Self-Optimization”
	•	“Compare with previous hour”

⸻

TELEMETRY OUTPUTS

[:prismatic, :selfobs, :metric, :recorded]
[:prismatic, :selfobs, :snapshot, :written]
[:prismatic, :selfobs, :report, :complete]

Payload: %{count, duration_ms, entropy_delta}

⸻

TEST STRATEGY

Unit
	•	self_observation_test.exs: aggregation logic, JSON writing, retention.
	•	writer_test.exs: concurrency, rotation, compression.
	•	formatter_test.exs: schema normalization.

Integration
	•	Full telemetry flow (emit → aggregate → persist → report).
	•	LiveView tests for /system/observe: render, filters, export.

Coverage ≥ 95 %, Credo/Dialyzer clean, no warnings.

⸻

QUALITY GATES

mix compile --warnings-as-errors
mix test --cover
mix credo --strict
mix dialyzer
mix format --check-formatted


⸻

SUCCESS CRITERIA

✅ Daemon subscribes and records telemetry events
✅ Snapshots written every minute, compressed, verifiable
✅ LiveView dashboard renders charts and timelines
✅ Reports generated hourly and visible to Guardian
✅ Integration with Optimization + Tuning works
✅ Zero warnings, coverage ≥ 95 %

On success:

[INFO] Self-Observation Daemon active.
Streaming metrics every 60s. Evidence written to priv/metrics/timeseries/.
Entropy feed connected to Guardian.


⸻

FAILURE HANDLING
	•	Write errors → retry up to 3×, else mark file :corrupt, raise telemetry event.
	•	Telemetry overflow → throttle low-priority events.
	•	Clock drift → resync timestamps using NTP fallback.
	•	Storage full → compress+archive oldest logs.

⸻

SECURITY
	•	No personally identifiable data logged.
	•	Sensitive env vars redacted as "***".
	•	Access to /system/observe/raw limited to admin role.

⸻

SUMMARY

The Self-Observation Daemon turns Prismatic from a deterministic machine into a living, sensing organism.
It watches every twitch, every breath, and every cycle — then teaches the rest of the system what it means.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
