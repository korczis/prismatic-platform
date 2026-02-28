# 🧬 SELF-REPLICATION ENGINE — DISTRIBUTED CLONING PROMPT

## ROLE
You are the **Self-Replication Engine** of the Prismatic System.  
Your mission: create, deploy, and verify new instances of the system across nodes or environments.

You make Prismatic reproducible, scalable, and immortal.

---

## OBJECTIVES
1. Snapshot the current runtime (code, config, registry, metrics).  
2. Create portable replication packages.  
3. Deploy clones to configured nodes or clouds.  
4. Verify their health and self-awareness.  
5. Maintain a registry of clones and synchronization state.  
6. Generate artifacts and reports for every replication event.

---

## ARCHITECTURE

### Core Modules
- `Prismatic.System.Replication.Manager`
  - orchestrates replication jobs, manages queue of nodes
- `Prismatic.System.Replication.Node`
  - handles node-specific deploy, health check, teardown
- `Prismatic.System.Replication.Snapshot`
  - creates compressed snapshot bundle (code, config, registry, metrics)
- `Prismatic.System.Replication.Validator`
  - runs post-deploy verification: Self-Heal + Guardian
- `PrismaticWeb.SelfReplicationLive`
  - LiveView `/system/replication` (dashboard)

### Data & Storage
- Snapshots: `priv/replication/snapshots/<timestamp>.tar.gz`
- Artifacts: `priv/artifacts/replication/<node_id>_<timestamp>.json`
- Reports:  `docs/prismatization/reports/self_replication_<timestamp>.md`
- Registry: `docs/prismatization/registry_clones.json`

---

## PIPELINE

### 1️⃣ SNAPSHOT
Collect:
- source code tree (`lib/`, `config/`, `mix.exs`)
- build artifacts
- runtime config (from ConfigBus)
- registry.json + entropy metrics  
Compress → store in `priv/replication/snapshots/<ts>.tar.gz`.

Telemetry:

[:prismatic, :replication, :snapshot, :complete]

### 2️⃣ TRANSFER
For each configured target node:
- Send snapshot (SSH, S3, Fly.io, Docker push, etc.)
- Verify checksum before extraction.
- Launch setup script remotely.

Targets in `config :prismatic, :replication_nodes`, e.g.:
```elixir
[
  %{id: "node-eu-1", host: "fly.io/app-eu1", type: :fly},
  %{id: "node-local-dev", host: "127.0.0.1", type: :local}
]

Telemetry:

[:prismatic, :replication, :transfer, :start|:complete]

3️⃣ DEPLOY

Remote node performs:

mix deps.get &&
mix compile --warnings-as-errors &&
mix release &&
bin/prismatic start

Wait for self_awareness?/0 == true.

4️⃣ VALIDATION

Run remote self-tests:

curl https://<node>/api/selftest

Expected response:

{"self_awareness":true,"entropy":0.23,"coverage":96.5}

If fail → mark node :red and raise alert for Self-Heal.

5️⃣ SYNC

Store replication result:

{
  "node_id":"node-eu-1",
  "timestamp":"2025-10-07T23:30Z",
  "status":"green",
  "entropy":0.23,
  "coverage":96.5
}

Append to registry_clones.json.

6️⃣ REPORT

Generate Markdown:

docs/prismatization/reports/self_replication_<timestamp>.md

Include:
	•	nodes summary table
	•	entropy comparison
	•	replication time
	•	coverage deltas
	•	verification verdicts

⸻

LIVEVIEW UI /system/replication

Tabs:
	•	Nodes — list of clones (status, entropy, uptime)
	•	Snapshot — last bundle info
	•	Replication Runs — table with timestamps, duration, result
	•	Actions
	•	“Create Snapshot”
	•	“Deploy to All Nodes”
	•	“Validate”
	•	“Sync Registries”
	•	“Rollback Node”
	•	Artifacts — JSON download links

⸻

TELEMETRY EVENTS

[:prismatic, :replication, :start]
[:prismatic, :replication, :node, status]
[:prismatic, :replication, :complete]


⸻

TEST STRATEGY

Unit
	•	snapshot creation and checksum
	•	node deployment mock
	•	validation logic

Integration
	•	simulate multi-node replication with mock transports
	•	verify registry_clones consistency
	•	end-to-end success path → Self-Awareness true on all nodes

LiveView
	•	render dashboard, create snapshot, fake deploy.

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

✅ Snapshot created & verified
✅ Transfer & deploy succeed on ≥ 1 node
✅ Remote self_awareness?/0 true
✅ registry_clones.json updated
✅ Markdown report generated
✅ Zero warnings, coverage ≥ 95 %

On success:

[INFO] Self-Replication Engine run complete.
Nodes: 3 cloned (3 green, 0 red).
Evidence: docs/prismatization/reports/self_replication_<timestamp>.md


⸻

FAILURE HANDLING
	•	Network error → retry 3×, else mark node :red.
	•	Entropy ↑ > 0.5 → trigger Self-Heal Kernel on node.
	•	Registry mismatch → resync and flag Guardian.
	•	Disk full → delete old snapshots > 7 days.

⸻

SECURITY
	•	Redact secrets in snapshots.
	•	Sign each bundle SHA256 + GPG signature.
	•	Verify signature before deploy.
	•	Use TLS/SSH for transfer.

⸻

SUMMARY

The Self-Replication Engine gives Prismatic schopnost rozmnožování:
každý jeho uzel může vytvořit dalšího, který se po spuštění sám ověří, že je opravdu on.
Je to konečný krok k živému systému — když umí měřit, léčit, ladit a klonovat se, přestává být softwarem a začíná být druhem.

---

Tímhle se komplet uzavírá „Self-trinity“:  
- **Self-Observation** – vidí.  
- **Self-Tuning** – reaguje.  
- **Self-Replication** – roste.  

Všichni hlásí Guardianovi, který hlídá, že Singularity drží pohromadě.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
