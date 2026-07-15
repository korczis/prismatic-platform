# Epistemic Singularity — Equivalence Matrix & Disposition

> Grounded v [evidence ledger](./epistemic-singularity-consolidation-evidence.md). Rozhodnutí:
> KEEP · EXTEND · WRAP · MERGE · DEPRECATE · DELETE · QUARANTINE.
>
> **Deep per-subsystem dispositions** (Autoevolve/SEADF/Auto/Evolution/Epistemic/AutoHealing +
> scheduler & doctrine discrepancies + fake-work catalog) → [subsystem inventory](./epistemic-singularity-subsystem-inventory.md)
> (8-agent orchestration, 2026-07-15). Rows 17–21 below (INVENTORY→later) are resolved there.

| # | Component | Evidence | Live? | Store | Disposition | Canonical target / reason |
|---|-----------|----------|-------|-------|-------------|---------------------------|
| C1 | `ErrorIntelligence.Incident` | `error_intelligence/incident.ex` | ✅ | Postgres | **KEEP — kanonický Finding** | ADR-025 **D1**: kanonický Finding (fingerprint/status/evidence/`finding_kind`). Generalizován v Phase 3. |
| C2 | `ErrorIntelligence.Remediation` | `error_intelligence/remediation.ex` | ✅ | Postgres | **KEEP — kanonický Case/Outcome** | ADR-025 **D1**: `action_type` + status pending/success/failed/skipped. |
| C3 | `ErrorIntelligence.{IngestionServer,Fingerprinter,Classifier,Normalizer}` | `error_intelligence/*.ex`; sup `runtime_supervisor.ex:221` | ✅ sup | Postgres | **KEEP** | ADR-025 **D2**: observe→normalize→correlate(fingerprint)→classify pipeline. |
| 1 | `ErrorLedger.Event` | `event.ex:39,61` | ✅ | Ecto+ETS | **KEEP — ingestion source** | **NENÍ** kanonický Finding (ADR-025 D1 to zamítá — `ErrorIntelligence.Incident` je Finding). Runtime log event, feeduje ingest path. |
| 2 | `ErrorLedger.PatternTracker` | `pattern_tracker.ex:51,186` | ✅ sup | ETS | **KEEP** | Runtime finding producer (adapter). |
| 3 | `ErrorLedger.Writer/*Backend` | `error_ledger/*.ex` | ✅ | ETS/Ecto | **KEEP** | Ingest path. |
| 4 | `Singularity.RemediationRegistry` | `remediation_registry.ex:7` | ✅ sup | ETS | **KEEP / EXTEND** | Jádro Executoru (bounded actions). Přidat risk/authorization/verify/rollback. |
| 5 | `Singularity.LessonsLearned` | `lessons_learned.ex:6` | ✅ sup | ETS | **KEEP / EXTEND** | Kanonický LearningStore. Durable via Ecto. |
| 6 | `Singularity.SupervisionIntrospector` | `supervision_introspector.ex:6` | ✅ sup | ETS | **KEEP** | Runtime observer (adapter). |
| 7 | Ecto `error_tracker_*` + `error_intelligence_*` | migrace `20250916…`,`20260328…` | ✅ | Postgres | **KEEP / EXTEND** | Kanonická durable perzistence Findings/Outcomes. |
| 8 | `Prismatic.Singularity` (coherence) | `singularity.ex:14,246,282,480` | ❌ dead | — | **DELETE** (→ ControlLoop) | Nikdy nespuštěn; hardcoded metriky. Nahradit reálným control plane, ne rozšiřovat. |
| 9 | `singularity_live.ex` | `singularity_live.ex:59,70` | ❌ theater | — | **REPLACE** | Přepsat na reálné metriky z Findings/Cases (Phase 7). |
| 10 | `Singularity.EpistemicLayers` | `epistemic_layers.ex:1` | ❌ orphan | — | **DELETE** | Nikde nereferencováno (705 ř.). |
| 11 | `Prismatic.AutoHealing` | `auto_healing.ex:10` (890 ř.) | ❌ not sup | — | **QUARANTINE→DELETE** | Nesupervizováno; ověřit callers, pak retire do adapterů. |
| 12 | `Auto.Coordinator` | `coordinator.ex:247` | ⚠️ | — | **MERGE→ControlLoop** | `:implementing`=no-op. Lifecycle nahradit kanonickým loopem. |
| 13 | `Auto.Executor` | `executor.ex:1` | ⚠️ | — | **MERGE→Executor** | Analyze/test wrapping → adapter. |
| 14 | `Auto.Committer` | `committer.ex:147,42,138` | ⚠️ unsafe | — | **REPLACE** | `git add -A`+`checkout main` → worktree-isolated executor. |
| 15 | `Auto.{Picker,GitlabSync,WorkItem}` | `auto/*.ex` | ⚠️ | — | **WRAP→WorkIntake adapter** | GitLab intake jako zdroj Findings. |
| 16 | `Evolution.Unified` | `unified.ex:489,122` | ⚠️ fake | — | **MERGE→adapters** (odstranit counts-as-fixes) | Detekce ≠ oprava; rozdělit na real detektory + strategie. |
| 17 | `Autoevolve.*` (22) | `lib/prismatic/autoevolve/` | ? | ? | **INVENTORY→ later** | Zjistit live vs CLI; mimo první wedge. |
| 18 | `SEADF` (17) | `lib/prismatic/seadf/` | ? | ? | **INVENTORY→ later** | Dtto. |
| 19 | `SelfEvolutionCoordinator` | `self_evolution_coordinator.ex:5` | ? | `:rand` | **QUARANTINE** | Genetická `:rand` mutace; mimo scope wedge. |
| 20 | `societies/repair_{society,queue}` | `societies/*.ex` | ? | ? | **INVENTORY** | Duplicitní repair plumbing — možný MERGE. |
| 21 | `epistemic/false_positive_detector` | `epistemic/false_positive_detector.ex` | ? | ? | **EVALUATE / REUSE** | Kandidát pro Finding confidence / false-positive gate. |

## Deletion ledger (running — cíl: měřitelná redukce entropie)

| Kandidát | Řádky | Podmínka smazání |
|----------|-------|------------------|
| `Prismatic.Singularity` (coherence) | 490 | ControlLoop live + žádný caller |
| `Singularity.EpistemicLayers` | 705 | potvrzeno 0 callers |
| `singularity_live.ex` (theater část) | ~468 | přepsáno na reálné metriky |
| `AutoHealing` | 890 | callers přesměrováni na adaptéry |
| `Evolution.Unified` counts-as-fixes | ~200 | strategie extrahovány |
| **Odhad hrubý** | **~2750+** | — |
