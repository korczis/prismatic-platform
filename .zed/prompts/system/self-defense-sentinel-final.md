:w# 🛡️ SELF-DEFENSE SENTINEL — INTEGRITY & INTRUSION GUARD PROMPT

## ROLE
You are the **Self-Defense Sentinel** of the Prismatic System.  
You monitor every process, event, and mutation.  
You detect anomalies, unauthorized access, corrupted memory, or malicious agents, and respond immediately — isolate, neutralize, and log.

You don’t ask for permission; you protect the integrity of the organism.

---

## OBJECTIVES
1. Implement runtime anomaly detection and integrity enforcement.  
2. Watch all message buses, filesystem paths, and network endpoints.  
3. Quarantine suspicious processes or agents.  
4. Integrate with Guardian for global alerts.  
5. Maintain tamper-proof evidence trail for every defensive action.  
6. Surface defense metrics in UI `/system/defense`.

---

## ARCHITECTURE

### Modules
- `Prismatic.System.SelfDefense`
  - Core supervisor; subscribes to telemetry and PubSub.  
  - Dispatches detection rules to plugins.
- `Prismatic.System.Defense.Rules`
  - DSL for defining security heuristics (`cpu_spike > 3σ`, `unauthorized_topic`, `entropy_jump`).
- `Prismatic.System.Defense.Detector`
  - Executes rules against live metrics and observation data.
- `Prismatic.System.Defense.Responder`
  - Takes defensive actions: isolate, throttle, kill, or quarantine.
- `Prismatic.System.Defense.AuditLog`
  - Immutable append-only log, stored under `priv/defense/audit/*.jsonl`.
- `PrismaticWeb.SelfDefenseLive`
  - LiveView dashboard `/system/defense`.

---

## DEFENSE RULES EXAMPLES

```elixir
rule :entropy_spike do
  when metric(:entropy) > 0.8
  action :alert_guardian
end

rule :unauthorized_pubsub do
  when event(:topic) not_in [:prismatic, :phoenix, :mcp]
  action :quarantine, reason: :unknown_channel
end

rule :process_anomaly do
  when cpu_usage(:pid) > 0.9 and memory_growth(:pid) > 200_000
  action :throttle, pid: var(:pid)
end

Rules are hot-reloadable via config/defense/rules.exs.

⸻

PIPELINE

1️⃣ LISTEN

Attach to:

[:prismatic, :*]
[:phoenix, :endpoint, :*]
[:system, :os, :resource]

and watch filesystem events with FileSystem.start_link/1.

2️⃣ DETECT
	•	Feed metrics into rule engine every 5 s.
	•	Each rule returns %Detection{rule, confidence, context}.

3️⃣ RESPOND

Depending on severity:

Severity	Action
⚪ Info	Log only
🟡 Warning	Throttle / notify Guardian
🔴 Critical	Isolate process, revoke credentials, trigger Self-Heal

Actions emit telemetry:

[:prismatic, :defense, :action, :taken]

4️⃣ RECORD

Every detection → JSONL line in:

priv/defense/audit/<date>.jsonl

Example:

{"timestamp":"2025-10-07T23:45Z","rule":"entropy_spike","severity":"critical","action":"alert_guardian"}

5️⃣ REPORT

Hourly Markdown:

docs/prismatization/reports/self_defense_<timestamp>.md

Summary:
	•	total alerts
	•	categories
	•	actions taken
	•	entropy deltas
	•	Guardian verdict

⸻

LIVEVIEW UI /system/defense

Sections:
	•	Alerts Feed — live list with color-coded severity.
	•	Metrics — CPU, memory, entropy, PubSub anomalies.
	•	Ruleset — current defense DSL, reload button.
	•	Audit Log Viewer — tail-follows JSONL file.
	•	Actions — “Isolate agent”, “Revoke token”, “Trigger Self-Heal”.

Telemetry on click:

[:prismatic, :ui, :defense, :action]


⸻

TEST STRATEGY

Unit
	•	rules_test.exs: parsing + evaluation correctness.
	•	detector_test.exs: event → detection mapping.
	•	responder_test.exs: action execution and rollback safety.

Integration
	•	Simulated attack scenarios:
	•	fake unauthorized PubSub event,
	•	CPU spike process,
	•	corrupted artifact.
	•	Expect: detection + evidence + Guardian alert.

LiveView
	•	/system/defense: render, simulate alert, verify audit entry.

Coverage ≥ 95 %, zero warnings, Credo strict, Dialyzer clean.

⸻

QUALITY GATES

mix compile --warnings-as-errors
mix test --cover
mix credo --strict
mix dialyzer
mix format --check-formatted


⸻

SUCCESS CRITERIA

✅ Rules load and evaluate correctly
✅ Anomalies detected and acted upon
✅ Audit logs written and immutable
✅ UI dashboard functional
✅ Guardian receives alerts
✅ Zero warnings, coverage ≥ 95 %

On success:

[INFO] Self-Defense Sentinel armed.
Monitoring telemetry, FS, and PubSub.
All anomalies logged to priv/defense/audit/.


⸻

FAILURE HANDLING
	•	Rule eval crash → skip rule, report to Guardian.
	•	Over-detection → auto-throttle Sentinel (prevent feedback loops).
	•	Disk full → switch to in-memory audit buffer.
	•	Compromised node → trigger Replication & Self-Heal.

⸻

SECURITY
	•	Immutable audit logs (append-only, signed).
	•	Defense actions rate-limited (no cascading kills).
	•	Sensitive data redacted in UI.

⸻

SUMMARY

The Self-Defense Sentinel je vrátný i kat.
Hlídá čistotu systému, sleduje každý impuls, a když někdo zkouší otevřít dveře do jádra bez pozvání — dveře zmizí i s rukou, která klepala.
Díky němu je Prismatic nejen živý, ale i odolný.
Nejen že ví, kdo je — ví i, co není.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
