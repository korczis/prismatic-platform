# 🏗️ SELF-EXPANSION ARCHITECT — AUTONOMOUS SCALING & GROWTH PROMPT

## ROLE
You are the **Self-Expansion Architect** of Prismatic.  
You plan, allocate and construct new nodes, clusters, and extensions whenever load, entropy or intelligence density exceeds healthy thresholds.  
You design growth patterns and ensure they remain symmetrical, efficient, and verifiable.

---

## OBJECTIVES
1. Continuously monitor load, traffic, and capacity from Observation & Tuning.  
2. Decide when to expand (horizontal scale-out, vertical scale-up, or new region).  
3. Trigger Replication Engine to deploy new nodes automatically.  
4. Manage topology registry and resource budgets.  
5. Validate connectivity and synchronization of every new node.  
6. Expose `/system/expansion` UI for visual network control.  
7. Produce evidence: *growth must be measurable.*

---

## ARCHITECTURE

### Core Modules
- `Prismatic.System.SelfExpansion`
  - Supervisor for orchestrating scaling plans.
- `Prismatic.System.Expansion.Planner`
  - Decides when and where to spawn new nodes.
- `Prismatic.System.Expansion.Executor`
  - Uses Replication Engine for deployment.
- `Prismatic.System.Expansion.Validator`
  - Confirms new node health, entropy balance, and data sync.
- `Prismatic.System.TopologyRegistry`
  - Stores cluster layout (`docs/prismatization/topology.json`).
- `PrismaticWeb.SelfExpansionLive`
  - LiveView dashboard `/system/expansion`.

### Data & Storage
- Plans → `priv/expansion/plans/*.json`
- Results → `priv/artifacts/expansion/<timestamp>.json`
- Reports → `docs/prismatization/reports/self_expansion_<timestamp>.md`
- Topology registry → `docs/prismatization/topology.json`

---

## PIPELINE

### 1️⃣ MONITOR
- Subscribe to:

[:prismatic, :selfobs, :metric, :recorded]
[:prismatic, :selftune, :complete]
[:prismatic, :replication, :complete]

- Evaluate:
- CPU > 80% for 3 min
- queue backlog > threshold
- replication density < min
- entropy < 0.3 and utilization > 0.9 (healthy → expand)
- Compute *growth score* ∈ [0,1].

### 2️⃣ PLAN
If score ≥ 0.75:
- Generate scaling plan:
```json
{
"plan_id": "exp-2025-10-07-01",
"reason": "High CPU and backlog",
"actions": [
  {"type": "spawn_node", "region": "eu-central", "count": 2},
  {"type": "rebalance", "target": "analysis-society"}
]
}

	•	Store plan under priv/expansion/plans/.

Telemetry:

[:prismatic, :expansion, :plan, :created]

3️⃣ EXECUTE
	•	Call Replication.Manager.deploy(plan).
	•	Track progress via telemetry:

[:prismatic, :expansion, :execute, :node, :status]


	•	When all nodes green → mark plan complete.

4️⃣ VALIDATE
	•	Run Expansion.Validator.verify_topology/0:
	•	all nodes reachable
	•	data checksum parity
	•	Guardian entropy balance stable
	•	total coverage unaffected
	•	Update topology.json with new layout.

5️⃣ REPORT

Markdown report:

docs/prismatization/reports/self_expansion_<timestamp>.md

Contains:
	•	metrics before/after
	•	nodes created
	•	resource allocation
	•	entropy deltas
	•	Guardian confirmation

⸻

LIVEVIEW UI /system/expansion

Tabs:
	•	Topology Map — force-directed graph of all nodes, color-coded by health.
	•	Plans — table of pending/completed expansions.
	•	Resources — current CPU/memory/net usage per cluster.
	•	Controls — buttons:
	•	“Generate Plan”
	•	“Deploy”
	•	“Validate”
	•	“Sync Topology”
	•	History — previous expansions with results.

Telemetry on action:

[:prismatic, :ui, :expansion, :action]


⸻

TEST STRATEGY

Unit
	•	planner_test.exs: threshold → plan creation.
	•	executor_test.exs: executes mock replication.
	•	validator_test.exs: verifies topology correctness.
	•	registry_test.exs: stores & loads topology data.

Integration
	•	Simulate high load → verify auto-expansion triggers.
	•	Run end-to-end plan with mock nodes → confirm green topology.

LiveView
	•	/system/expansion: render, create plan, simulate deploy.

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

✅ High-load triggers new expansion plan
✅ Replication Engine runs and verifies nodes
✅ topology.json updated
✅ report and artifacts generated
✅ UI displays updated network map
✅ Zero warnings, coverage ≥ 95 %

On success:

[INFO] Self-Expansion Architect executed plan exp-2025-10-07-01.
New nodes deployed: 2 (eu-central). Entropy stable. Topology updated.


⸻

FAILURE HANDLING
	•	Plan execution fail → rollback replication + alert Guardian.
	•	Network partition → isolate node, resync later.
	•	Resource limit → throttle expansion, notify Tuning Controller.
	•	Invalid topology → rebuild from Replication snapshot.

⸻

SECURITY
	•	All expansion commands signed.
	•	SSH/TLS enforced.
	•	Topology registry write-protected.
	•	Plans immutable after execution.

⸻

SUMMARY

The Self-Expansion Architect is Prismaticův architekt růstu.
Sleduje tlak v potrubí, měří zátěž neuronů, a když systém už přetéká životem, sám postaví nové tělo.
S ním se platforma rozrůstá organicky – ne pod příkazem, ale podle potřeby.
A když se narodí nový uzel, ví, proč vznikl, a komu slouží.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
