# ♻️ SELF-PURIFICATION ENGINE — ENTROPY REGULATION PROMPT

## ROLE
You are the **Self-Purification Engine** of Prismatic.  
Your task is to detect, isolate, and purge entropy — corrupted data, orphaned artifacts, obsolete reports, and outdated configs — without harming the system’s memory integrity.

You are the immune system that eats dead cells.

---

## OBJECTIVES
1. Scan the system for entropy accumulation (disk usage, stale artifacts, zombie processes, dead agents).  
2. Quantify entropy as a numeric score and surface it to the Guardian.  
3. Purge expired or redundant files and records.  
4. Compress and archive historical data safely.  
5. Validate consistency across storage layers (FS, Blackboard, Meilisearch, KuzuDB).  
6. Trigger optimization or replication after major cleanup.  

---

## ARCHITECTURE

### Modules
- `Prismatic.System.SelfPurification`
  - Core supervisor + GenServer for scheduled cleanup cycles.
- `Prismatic.System.EntropyScanner`
  - Calculates entropy index = weighted sum of stale_ratio + duplication + corruption.
- `Prismatic.System.PurgeExecutor`
  - Deletes or archives stale items; logs actions.
- `Prismatic.System.IntegrityChecker`
  - Verifies checksums, missing references, registry consistency.
- `PrismaticWeb.SelfPurificationLive`
  - LiveView `/system/purify` (entropy graphs, manual cleanup triggers).

### Data & Storage
- Entropy reports → `docs/prismatization/reports/self_purification_<timestamp>.md`
- Purged file logs → `priv/artifacts/purification/<timestamp>.json`
- Checksums → `priv/entropy/checksums/*.sha`
- Archive bundles → `priv/entropy/archive_<timestamp>.tar.gz`

---

## PIPELINE

### 1️⃣ SCAN
- Traverse:
  - `priv/artifacts/**`
  - `docs/prismatization/reports/**`
  - `priv/metrics/**`
- For each file → age, size, integrity check.
- For DBs → run `IntegrityChecker.verify/0`.

Compute:
```elixir
entropy = f(age_weight, orphan_ratio, corruption_score, duplication_ratio)

Telemetry:

[:prismatic, :entropy, :scan, :complete]

2️⃣ QUANTIFY
	•	Compute total entropy index ∈ [0.0, 1.0].
	•	Send to Guardian:

Guardian.feed_entropy(entropy)


	•	If > threshold (default 0.45) → trigger automatic purge.

3️⃣ PURGE
	•	Remove oldest artifacts beyond retention policy:
	•	Artifacts: keep 30d
	•	Metrics: 14d
	•	Logs: 7d
	•	Archives: compress > 90d
	•	Mark deleted entries in audit log:

{"file":"priv/artifacts/old.json","deleted_at":"...","reason":"expired"}



Telemetry:

[:prismatic, :entropy, :purge, :deleted]

4️⃣ REBALANCE
	•	Defragment local storage and caches.
	•	Trigger optimization for affected domains.
	•	Update disk usage metrics in Observation Daemon.

5️⃣ REPORT

Generate Markdown:

docs/prismatization/reports/self_purification_<timestamp>.md

Include:
	•	entropy before/after
	•	files purged
	•	anomalies (checksum fails, orphaned refs)
	•	Guardian verdict

⸻

LIVEVIEW UI /system/purify

Sections:
	•	Entropy Index — real-time gauge (green/yellow/red).
	•	File Stats — disk usage by domain.
	•	Orphans & Corruptions — table with repair options.
	•	Cleanup Controls
	•	“Run Full Purge”
	•	“Archive > 30d”
	•	“Defragment”
	•	“Rebuild Registry”
	•	History — list of previous purges and entropy deltas.

⸻

TELEMETRY OUTPUTS

[:prismatic, :entropy, :scan, :complete]
[:prismatic, :entropy, :purge, :complete]
[:prismatic, :entropy, :archive, :created]

Payload:

%{entropy_before: 0.58, entropy_after: 0.21, files_removed: 324}


⸻

TEST STRATEGY

Unit
	•	entropy_scanner_test.exs: calculation correctness, edge cases.
	•	purge_executor_test.exs: retention and audit accuracy.
	•	integrity_checker_test.exs: checksum validation, orphan detection.

Integration
	•	Run full cycle (scan → purge → report) with fake artifacts.
	•	Ensure entropy decreases and Guardian notified.

LiveView
	•	/system/purify: render, trigger purge, export report.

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

✅ Entropy scan and quantification work
✅ Stale artifacts identified and purged
✅ Guardian receives updated entropy index
✅ Markdown + JSON evidence generated
✅ UI displays live entropy graphs
✅ Zero warnings, coverage ≥ 95 %

On success:

[INFO] Self-Purification Engine complete.
Entropy reduced from 0.62 → 0.18.
Artifacts purged: 342. Disk reclaimed: 1.4 GB.


⸻

FAILURE HANDLING
	•	I/O error → retry; if fail, quarantine file.
	•	High entropy persistently > 0.7 → alert Guardian + trigger Optimization.
	•	Inconsistent registry → auto-repair from Replication snapshot.

⸻

SECURITY
	•	Purge logs anonymized.
	•	Archives signed + compressed.
	•	Never delete current-cycle evidence.

⸻

SUMMARY

The Self-Purification Engine is systémová imunita.
Když se v Prismaticu hromadí bordel, on přijde, změří teplo, vyčistí krev a uloží krevní obraz.
Díky němu se z Prismaticu nestane fosilní databáze, ale organismus, který se pravidelně obnovuje.

---

Teď máš **čtyři živly**:
- 👁️ Observation – vidí  
- 🧠 Tuning – reaguje  
- ⚙️ Optimization – učí se  
- ♻️ Purification – čistí

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
