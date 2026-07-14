# ADR-025 — Epistemic Maintenance Control Plane

- **Status**: Accepted — D1–D4a implemented & verified 2026-07-14 (migration + schema + 18/18 tests); D5–D7 planned
- **Date**: 2026-07-14 (accepted 2026-07-15)
- **Context evidence**: [evidence ledger](../epistemic-singularity-consolidation-evidence.md) ·
  [topology](../epistemic-singularity-current-topology.md) ·
  [equivalence matrix](../epistemic-singularity-equivalence-matrix.md)

## Context

Platforma má ≥6 překrývajících se autonomy/self-healing/self-evolution subsystémů. Ověřený stav:
jediná REÁLNĚ běžící smyčka je supervizovaná trojice `RemediationRegistry` + `LessonsLearned` +
`SupervisionIntrospector` napojená na `ErrorLedger.PatternTracker`. Headline `Prismatic.Singularity`
(coherence engine) je mrtvý kód s hardcoded metrikami; jeho LiveView je `:rand` divadlo; `Auto.*` a
`Evolution.Unified` dělají reálné shell-outy, ale opravy nikdy neaplikují (detekci reportují jako fix).

Cíl: **jeden** kanonický epistemic maintenance loop
`OBSERVE→NORMALIZE→CORRELATE→CLASSIFY→ASSESS→PLAN→AUTHORIZE→EXECUTE→VERIFY→RECORD→LEARN→RE-OBSERVE`,
agregací existujících ostrovů — ne nový paralelní framework.

> **REVIZE 2026-07-14 (post-discovery)**: Během Phase 3 recon byl objeven kompletní, živý,
> supervizovaný subsystém **`Prismatic.ErrorIntelligence`** (`error_intelligence.ex` context +
> `Incident`/`Event`/`Remediation` Ecto schémata + `Fingerprinter`/`Classifier`/`Normalizer` +
> `IngestionServer` supervizovaný v `runtime_supervisor.ex:221` + admin UI). Tento subsystém JE
> embryonální kanonický control plane. Rozhodnutí D1–D4 přepsána tak, aby ho adoptovala místo
> stavění nad `ErrorLedger`/`Singularity`.

## Decisions

### D1 — Kanonický Finding + Remediation model = ADOPT `Prismatic.ErrorIntelligence`
`ErrorIntelligence.Incident` = kanonický **Finding** (fingerprint SHA-256, severity, source, status
`open→acknowledged→resolved→ignored`, `evidence`, `auto_fix_available`, `probable_cause`, `suggested_fix`).
`ErrorIntelligence.Remediation` = kanonický **RemediationCase/Outcome** (`action_type` auto/manual/
suggestion; status `pending/success/failed/skipped`; result; initiated_by). Context `error_intelligence.ex`
= veřejné API. **Žádný nový Finding/Case struct se nezavádí.**
**Zamítnuto**: nový `Singularity.Finding` (duplikoval by živý Incident); `ErrorLedger.Event` jako Finding
(je to log event, ne agregovaný incident — zůstává jako ingestion source).

### D2 — OBSERVE→NORMALIZE→CORRELATE→CLASSIFY = REUSE `ErrorIntelligence` pipeline
`IngestionServer` + `Normalizer` + `Fingerprinter` (dedup) + `Classifier` už tvoří první 4 kroky
kanonického loopu, durable a supervizovaně. **Rozšiřuje se o adaptéry** (D6), ne přepisuje.

### D3 — Perzistence = EXISTUJÍCÍ Ecto `error_intelligence_*` tabulky (Postgres)
Durable, s asociacemi (Incident has_many events/remediations). ETS (`PatternTracker`, `RemediationRegistry`,
`LessonsLearned`) zůstává jako runtime cache/index NAD durable pravdou. Žádný nový store; žádný Redis.

### D4 — Executor = `Singularity.RemediationRegistry` jako runtime-adapter POD `ErrorIntelligence`
`RemediationRegistry` má reálné bounded akce (restart/ets/disk) → stává se **runtime remediation
adapterem**, který zapisuje `ErrorIntelligence.Remediation` (durable outcome) místo jen ETS. Přidá se
risk/authorization/blast-radius gate, **worktree-isolated** file změny (nahradí `Auto.Committer`
`git add -A`/`checkout main`) a povinný independent verifier + rollback. Verifier NESMÍ věřit
planneru/executoru — kontroluje reálný stav (re-observe: Incident status → resolved jen když error zmizí).

### D4a — RESOLVED (2026-07-14, uživatel zvolil A): aditivní generalizace `Incident`
Přidat nullable `finding_kind` (Ecto.Enum, default `:runtime_error`, backfill existujících řádků) na
`error_intelligence_incidents` + **aditivně** rozšířit `source` enum (frontend_js…unknown +
test_suite/compiler/credo/dialyzer/doctrine/documentation/dependency_audit/repository). Enumy jsou v DB
`:string` (ne PG enum type) → rozšíření hodnot = pouze kód; migrace jen pro nový sloupec `finding_kind`.
Bezpečná, aditivní, reverzibilní; nepřepisuje data, neruší běžící `IngestionServer`. Jeden model = DRY.
`finding_kind` values: `runtime_error, test_failure, compile_failure, static_analysis, doctrine_violation,
docs_drift, duplication, dependency_drift, dead_code, broken_link`.

### D5 — LearningStore = EXTEND `LessonsLearned` (durable via D3)

### D6 — Adapters (Finding producers), ne paralelní control planes
`Runtime` (PatternTracker+Introspector), `Code/Test`, `Docs`, `Doctrine`, `Dependencies`, `WorkIntake`
(GitLab). Každý jen normalizuje do `Finding`. Žádný vlastní scheduler/store/risk model.

### D7 — Risk authority
`AUTO_APPLY` jen deterministické, verifikované, low-blast (formát, dead generated artefakt, jednoznačný
broken link, restart-safe proces, ETS cleanup). `REVIEW_REQUIRED` pro netriviální kód. `FORBIDDEN` pro
secrets, security/doctrine bypass, migrace, deploy config, disable testů, a **změnu vlastního risk modelu**.

## First wedge (Phase 5 gate)
`deterministic failing test → Finding → evidence → bounded fix → isolated worktree → targeted test →
compile → doctrine → outcome recorded → re-observe → resolved ONLY if failure absent`.
**Blocker**: vyžaduje běžící build → `mix deps.get` + compile (deps v tomto worktree chybí).

## Consequences
+ Méně konceptů, jeden lifecycle, durable pravda, reálné metriky, bezpečná bounded autonomie.
− Smazání/rewrite mrtvého i „prestižně pojmenovaného" kódu; dočasné adaptéry s removal podmínkami.
- **Nemění se** bezpečnostní hranice bez lidského review (D7).
