# ADR-028: Provenance Spine — Chain of Custody (Phase 07, slice P0)

> 🇨🇿 **Shrnutí**: Klíčový produktový claim platformy — „od otázky k obhajitelnému rozhodnutí
> s úplnou provenance" — dnes není krytý kódem: řetěz custody se láme na hranici reportu,
> nejlépe navržená vrstva (`ArtifactContract`/`AssertionContract`) nemá žádného producenta,
> OSINT raw persistence je ztrátová a fire-and-forget, a podpisová infrastruktura nepodepisuje
> žádnou evidenci. Toto ADR definuje **první implementační slice Phase 07 (P0)**: zapojit
> producenty artefaktů do živé cesty, nahradit free-text odkazy FK řetězem custody, udělat
> OSINT persistence bezeztrátovou a transakční, a adoptovat podepsané immutable manifesty
> z Catch subdomény. Dokud akceptační test custody neprojde, externí komunikace „full
> provenance" je blokována pilířem NCLB.

- **Status**: Proposed
- **Date**: 2026-07-20
- **Phase**: Phase 07 P0 (charter: `.claude/session-context/2026-07-20-phase-07-case-centric-consolidation-charter.md`)
- **Evidence**: 7-agent ARCHER SUPREME audit + 4 open-question forks, 2026-07-20
  (`.claude/session-context/2026-07-20-archer-supreme-case-intelligence-positioning-session.md`)
- **Depends on**: nothing in-flight — additive; explicitly does NOT touch Phase 06 files (ADR-027)
- **Supersedes/relates**: builds on `ArtifactContract`/`AssertionContract`
  (`apps/prismatic_storage_core/lib/prismatic_storage_core/contracts/`)
- **Amended**: 2026-07-21 (Amendment 1 — viz níže; mění Workstream 1)

## Amendment 1 (2026-07-21) — vztah k `artifact_storage`, domov RAW store v `osint_core`

> 🇨🇿 12-agentní PRODUCT REFOUNDATION audit (2026-07-21,
> `.claude/session-context/2026-07-21-archer-supreme-product-refoundation-session.md`) odhalil,
> že tabulka `artifact_storage` již existuje se SHA-256 unique checksumem a živým producentem —
> ADR ji původně nezmiňoval. Zvažovaná rezoluce „adoptovat `artifact_storage` jako jediný store"
> byla po prověrce ZAMÍTNUTA kvůli směru závislostí: producent `ToolExecutor` žije
> v `prismatic_osint_core`, které nemůže záviset na `apps/prismatic` (závislost vede opačně).
> Workstream 1 proto platí v původním znění (nová tabulka `provenance_artifacts`), s upřesněními
> níže.

Evidence: `artifact_storage` — migrace
`apps/prismatic/priv/repo/migrations/20251126015338_create_artifact_storage.exs` (`checksum`
SHA-256 unique, `job_id`/`session_id`/`case_id`/`run_id` linkage, `seq`, multi-backend); živý
producent `Prismatic.Investigations.Workflow.store_artifacts/4` (`workflow.ex:277-320`),
transitivně `Prismatic.Orchestrator.execute_investigation_job` (`orchestrator.ex:481-525`).
Sémantický rozdíl: `artifact_storage` drží **derivované** exekuční výstupy (checksum přes
`Jason.encode!` re-serializaci); `provenance_artifacts` drží **raw acquisition** evidenci
(content_hash přes kanonizovaný raw payload). Obě roviny jsou uzly téhož provenance DAG,
ale s odlišnou rolí i vlastníkem.

**Upřesnění Workstreamu 1:**

1. **Domov RAW store**: `provenance_artifacts` + kontext `PrismaticOsintCore.ProvenanceArtifacts`
   žijí v `prismatic_osint_core` (u producenta; repo resolvováno za běhu přes
   `Application.get_env(:prismatic_osint_core, :repo)` — stejná konvence jako `ToolRunStore`,
   žádný závislostní cyklus). Kontext je append-only: žádné update/delete funkce; selhání repa
   vrací `{:error, :repo_unavailable}`, nikdy tichý no-op (ZERO).
2. **`artifact_storage` = store derivovaných výstupů, ne konkurenční evidence store.**
   Deklarovaný cílový stav: v P1 (jednotná `transformation_runs`) se derivované výstupy stanou
   artefakty s `input_artifact_hashes` lineage; fold-in/konvergence `artifact_storage` do
   jednotného modelu je P2 rozhodnutí — pouze zápis záměru, žádný kód teď.
3. **Architektonický gate (rozšíření NCLB akceptace)**: v repu existuje právě JEDEN raw
   acquisition store (`provenance_artifacts`; `dd_fetch_records` jako grandfathered model
   citizen plní totéž read API přes projekci). CI selže při vzniku další tabulky/schématu
   s raw-evidence sémantikou. `artifact_storage` je evidováno jako derived store — nové
   derived stores mimo něj rovněž selžou.

### Deprecation deklarace (architektonické, bez kódu — refoundation ledger)

Aby CDUP/CI gate měl proti čemu měřit, deklaruje se cílový status existujících paralelních
úložišť (žádný kód se teď nemění; slovník záměrně NENÍ „deprecated" kvůli NWB grep pravidlu):

| Objekt | Cílový status |
|---|---|
| `osint_tool_runs.result` | normalizovaná **projekce**, ne evidence store (cílově projekce `transformation_runs`, charter P1) |
| `dd_cases` + `PrismaticDd.Case` plain struct | write-through projekce / **migration source** pro kanonický `Investigations.Case` (P1.3) |
| `Prismatic.Orchestrator.Artifact` (in-memory struct) | **pohled** nad `artifact_storage`, ne paralelní úložiště |
| `EvidenceLedger` (ETS-only) + `PrismaticAudit` (dead code) | **superseded** provenance spinem; retirement v samostatném rozhodnutí (povýšení stávajícího non-goal na explicitní zápis) |
| Filesystem case bundles (`.claude/dd-cases/`, `cases/`) | **import korpus** (přes `CanonicalCase.from_manifest_path/1`), ne runtime store |

## Context (evidence-backed)

The 2026-07-20 provenance audit established:

1. **Chain of custody breaks at the report boundary.** `epistemic_reports` claims carry
   self-described `sources` JSONB with no FK/hash link to the `ir_results` that produced them;
   `dd_evidence_items.source_ref` is free text (`evidence_item.ex:46`), not a reference to
   `osint_tool_runs` or `dd_fetch_records`.
2. **The contract layer has no producer.** `ArtifactContract` (content-addressable raw evidence,
   SHA-256, `request_fingerprint`, chain `Source → Request → Artifact → Extraction → Assertion`)
   and `AssertionContract` (claims carrying `artifact_hash`, corroboration math) are only ever
   *validated* (`VerdictArtifactEnforcer`, `mix epistemic.enforce_contracts`), never *constructed*
   by the collection pipeline.
3. **OSINT raw persistence is lossy and best-effort.** `osint_tool_runs.result` stores the
   *normalized* output — no raw HTTP body/headers/status, no source URL, no `content_hash`, no
   request fingerprint. Persistence is fire-and-forget (`persist_run_async`,
   `tool_run_store.ex:263-307`, `on_conflict: :nothing`, failures only logged) — an audit row can
   silently drop.
4. **Existing strong assets to reuse, not reinvent**:
   - `dd_fetch_records` — the model citizen: `raw_data` as received, `content_hash` (SHA-256),
     `fetched_at`, adapter identity, fetch/normalize separation (`PrismaticDd.Source`).
   - Catch subdomain patterns (per OQ5 resolution): consent record + changeset enforcement
     (`catch/case.ex:25-27,59-67`), **signed immutable export manifest** (`catch/manifest.ex:18-29`,
     ED25519 pipeline `catch.ex:353-389`), evidence `sha256` + soft-delete audit
     (`catch/evidence.ex:27-34`).
   - `Prismatic.Crypto.Signer` (ED25519/RSA) — exists, currently signs no evidence.
5. **What is deliberately NOT fixed here** (deferred, see Non-goals): dead `PrismaticAudit`,
   ETS-only `EvidenceLedger`, blob storage for non-JSON payloads, the unified
   `transformation_runs` table (P1 of the charter).

## Decision

Introduce a **provenance spine**: every raw acquisition becomes a content-addressed, persisted
Artifact; every derived claim carries its `artifact_hash`; every evidence/report link is a real FK;
every exported report ships with a signed, immutable manifest.

### Workstream 1 — Artifact producers in the live path

> ℹ️ Platí v původním znění; upřesnění domova a vztahu k `artifact_storage` viz Amendment 1.

- New table `provenance_artifacts` conforming to `ArtifactContract`:
  `id`, `content_hash` (SHA-256 hex, unique), `raw_data` (JSONB or text), `raw_headers`,
  `http_status`, `source_url`, `request_fingerprint`, `source_id`, `entity_ref`, `fetched_at`,
  `inserted_at`. Append-only (no update/delete path in the context module).
- Producers wired in:
  - `PrismaticOsintCore.ToolExecutor` — on every tool run, persist the raw response as an
    Artifact BEFORE normalization; store `artifact_id` + `content_hash` on the `osint_tool_runs`
    row (new columns).
  - `PrismaticDd` Client/Loader path — `dd_fetch_records` already IS an artifact store; add a
    thin projection (view or backfill-free adapter) so both stores satisfy one read API
    (`ProvenanceArtifacts.get_by_hash/1`). No rewrite of `dd_fetch_records`.

### Workstream 2 — Assertion rows

- New table `provenance_assertions` conforming to `AssertionContract`:
  `id`, `artifact_hash` (FK-by-hash to artifacts), `subject_entity_ref`, `predicate`, `object`,
  `confidence`, `extractor` (module/version), `extracted_at`. Append-only.
- First producers: the OSINT normalization step (tool result → findings) and DD `normalize/2`
  emit assertions alongside their existing outputs. Emission is additive — existing outputs
  unchanged.

### Workstream 3 — FK chain of custody

- `dd_evidence_items`: add nullable `tool_run_id` (FK → `osint_tool_runs`), `fetch_record_id`
  (FK → `dd_fetch_records`), `artifact_hash`. Keep `source_ref` for display; it stops being the
  only link.
- `ir_results`: add `artifact_hashes` (array) linking analysis inputs to raw artifacts.
- `epistemic_reports`: report claims reference `ir_result_id` + `artifact_hash` (structured
  `claims` JSONB with required keys, validated by changeset) instead of free-form `sources`.
- Changesets enforce: a new evidence item/report claim without at least one custody link fails
  validation (grandfathering: existing rows untouched; ratchet applies to new writes only —
  same pattern as the ZERO bare-rescue baseline).

### Workstream 4 — Lossless, transactional OSINT persistence

- `ToolRunStore.persist_run_async` → transactional write with bounded retry
  (`Ecto.Multi`: tool_run + artifact in one transaction). Failure surfaces as
  `{:error, :provenance_write_failed}` to the executor — a run that cannot record provenance
  is a failed run, not a silent success (ZERO pillar: explicit error tuples, no bare rescue).
- Capture raw body/headers/status/URL on the artifact (Workstream 1), keeping
  `osint_tool_runs.result` as the normalized projection.

### Workstream 5 — Signed export manifests

- Generalize Catch's manifest pattern: new `report_manifests` table
  (immutable, `timestamps(updated_at: false)`), rows carry the ordered list of
  `{claim, ir_result_id, artifact_hash}` triples + report content hash, signed via
  `Prismatic.Crypto.Signer` (ED25519). Export of an `EpistemicReport` (PDF/MD) creates and
  embeds the manifest reference.
- Verification API: `ProvenanceManifests.verify/1` — recomputes hashes down the chain
  (claim → assertion → artifact → `content_hash` over `raw_data`) and checks the signature.

## Acceptance criterion (the NCLB gate)

A single end-to-end test (TACH: unit + property + integration) must pass before any external
"full provenance" claim is made:

> Given a fresh case, run one OSINT tool and one DD fetch, derive a finding, emit a report,
> export it with a manifest. Then, using ONLY persisted data: for every claim in the report,
> walk claim → `ir_result` → `artifact_hash` → artifact row, recompute SHA-256 over `raw_data`,
> match `content_hash`, and verify the manifest signature. Any broken link or hash mismatch
> fails the test.

## Non-goals

- **No `transformation_runs` / `Transformation` behaviour** — that is charter P1 (hosted in
  `prismatic_core` per OQ3 resolution); this slice must not pre-empt its design.
- **No Case schema merge** — charter P1; the FK columns added here point at *existing* tables.
- **No blob store (S3/MinIO)** — JSONB/text suffices for current JSON/HTML payloads; a follow-up
  ADR is required before ingesting large binary evidence (scans, screenshots).
- **No revival of `PrismaticAudit`, no `EvidenceLedger` durable backend** — the artifact +
  assertion + manifest spine supersedes the ledger's role for evidence; a separate decision will
  retire or repurpose it.
- **No UI work** (charter non-goal until domain consolidation lands).
- **No touching Phase 06 in-flight files/worktree** (ADR-027 boundary).

## Consequences

- Positive: the core positioning claim becomes code-backed; DD and OSINT converge on one
  provenance read API; report exports become tamper-evident; the Catch patterns get adopted
  without merging `Catch.Case` (OQ5).
- Negative/cost: +3 tables, +5-6 columns, one transactional hot-path change in `ToolRunStore`
  (latency: one extra insert per tool run — measure against PERF budgets), ratchet-style
  changeset validation adds friction to new evidence writes (intended).
- Risk: low — additive schema, no production data exists (OQ2: pre-launch, schema-merge regime),
  all changes behind existing funnel-shaped entry points (`ToolExecutor`, DD `Client`).

## Rollout

1. Own worktree per WOS: `just wt-new claude provenance-spine`; scope claim on
   `apps/prismatic_storage_core`, `apps/prismatic_osint_core`, `apps/prismatic_dd`,
   `apps/prismatic` (migrations + investigations/report modules).
2. Order: W1 artifacts → W4 transactional persistence (same files) → W2 assertions →
   W3 FK chain → W5 manifests → acceptance test.
3. Every workstream lands with regression tests (NMND/TACH); `mix format`, `--warnings-as-errors`,
   ZERO/SEAL grep gates per pre-commit.
4. GITL: implementation commits link a GitLab issue for the P0 slice (create at kickoff).
