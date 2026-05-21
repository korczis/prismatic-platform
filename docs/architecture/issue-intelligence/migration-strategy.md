# Prismatic Issue Intelligence — Migration Strategy & Compatibility Guarantees

**Version**: 1.0.0 (initial design)
**Date**: 2026-05-10
**Status**: STEP 2.E design — DESIGN ONLY, no implementation
**Authors**: orchestrator (Claude Opus 4.7)
**Inputs**: `canonical-schema.md` §6 (versioning), §9 (doctrine pillar mapping); `validation-and-scoring.md` Part 3 (phased rollout); STEP 1 audit §9 (migration risk analysis)
**Constraint**: 22+1-pillar doctrine compliance · M5M sections · CZE bilingual headers · NMND honest uncertainty · TEAM no-bypass · NWB no-shim-after-grace

---

## 🇨🇿 Manažerské shrnutí (CZ)

Tento dokument popisuje **plán postupného nasazení** Issue Intelligence schématu napříč šesti fázemi (3.A–3.F), zachování zpětné kompatibility během 4-týdenního opt-in období + 1-týdenní BLOCKING-with-grace, a registraci nového **23. pilíře IINTEL** (Issue Intelligence Schema Compliance).

Klíčový princip NWB ("No Way Back"): po skončení grace period se schéma stává blokujícím — žádné permanentní shimy, žádné tiché výjimky. Bypass je možný **pouze** přes `[IINTEL:NARROW_CASE] reason: <documented>` body tag s povinným companion `[TEAM:NARROW_CASE]` per pillar #22 TEAM doktrína.

**Substrate guardrail**: migrace se dotýká OBOU substrátů. Source Cognition migrace = KuzuDB schema versioning + indexer reindex (`mix git_trees`). Execution Isolation handover = worktree-per-STEP (5 worktrees, sekvenční merge do main).

---

## Part 1 — Phased Rollout Timeline

Six implementation phases mapping to STEP 3 (3.A–3.F), plus two post-3.F escalation steps. Calendar anchor: **STEP 3 kickoff = T0** (post STEP 2 merge).

### 1.1 Phase 3.A — Core Schema + Renderer (T0 → T0+2 weeks)

**Scope**: `apps/prismatic_issue_intel/` umbrella scaffold; `Issue` struct + sub-schemas; `Renderer.Default`; bash thin-wrapper port.

**Behavior**:
- Renderer emits new sections in `# DRAFT` mode (header banner: `<!-- DRAFT: schema v1.0.0 in pilot -->`)
- Validator computes scores **ADVISORY** (`mix issue_intel.validate <id>`), never blocks
- Pre-commit hook `.githooks/pre-commit.d/55-iintel-schema-check` does NOT exist yet (registered Phase 3.F)
- Legacy issues pass through unchanged (no validator invocation on legacy)
- `scripts/gitl-create-issue.sh` continues working unchanged (identity passthrough)

**Exit criteria**: Issue struct compiles, Renderer emits canonical markdown for ≥1 manually-crafted exemplar, `mix issue_intel.validate <id>` runs against ≥3 historical issues without crashing.

### 1.2 Phase 3.B — Context/Link Intelligence (T0+2w → T0+4w)

**Scope**: KuzuDB persistence (`PrismaticIssueIntel.Graph`), `linked_artifacts` resolution + NLLB validation, ADR/doc lookup.

**Behavior**:
- KuzuDB persistence ACTIVE for **new issues** only (created via `mix issue_intel.create`)
- Existing issues opt-in via `mix issue_intel.persist <id>` (idempotent)
- Backfill tool **DEFERRED to Phase 4 / STEP 4** (read-only `--dry-run` available)
- `linked_artifacts` URL resolution runs ADVISORY (logs broken links, no rejection)
- Source Cognition cross-validation (`affected_modules` ↔ `SourceGraph`) runs ADVISORY

**Exit criteria**: 100% of new issues create KG nodes; `mix issue_intel.persist` succeeds for 10 hand-picked legacy issues without data corruption.

### 1.3 Phase 3.C — Operational/Runtime (T0+4w → T0+6w)

**Scope**: `RuntimeState` + `Recovery` enforcement for severity ≥P2; ZERO pillar tie-in.

**Behavior**:
- `runtime_state` + `recovery_playbook` MANDATORY (BLOCKING in validator) for ≥P2 issues
- P3 issues: ADVISORY only
- Validator BLOCKING rules from `validation-and-scoring.md` §1.3 §7+§11 activate **but only when validator is invoked**; pre-commit still does NOT invoke validator
- `quality_score` becomes addressable in MR descriptions (humans can paste `mix issue_intel.validate --explain-score`)

**Exit criteria**: All new P0–P2 issues created via `mix issue_intel.create` populate runtime_state + recovery_playbook fully.

### 1.4 Phase 3.D — Validation/Scoring (T0+6w → T0+8w) — **OPT-IN STRICT**

**Scope**: `--strict` flag, threshold rejection, `mix check.ci` integration.

**Behavior**:
- `mix issue_intel.validate <id> --strict` rejects scores <75 (per `validation-and-scoring.md` §3.1)
- `mix issue_intel.validate.recent --since 7d --fail-under N` available for CI
- Integration into `mix check.ci`: ADVISORY at first (logs `score: NN/100`, never fails)
- `--fail-under` overridable per-team via `config/issue_intel.exs`
- Teams adopt `--strict` voluntarily; no global enforcement

**Exit criteria**: ≥3 teams adopt `--strict` for their primary issue stream; documented adoption playbook in `docs/development/issue-generation.md`.

### 1.5 Phase 3.E — AI/Worktree Intelligence (T0+8w → T0+10w)

**Scope**: `Coordination` metadata, `wt_risk` heuristic, `high_conflict_files` detection.

**Behavior**:
- `coordination` MANDATORY when `wt_risk_score > 0` (BLOCKING in validator)
- `high_conflict_files` heuristic auto-populates from `git diff --name-only` against current active worktrees
- `coordination.recommended_isolation == :strict` enforced (Advisory) when `wt_risk_score > 60`
- `mix issue_intel.coordinate <id>` Mix task surfaces conflict report

**Exit criteria**: All issues created during a multi-worktree session correctly populate `coordination`, ≥1 conflict prediction validated against actual merge conflict.

### 1.6 Phase 3.F — Tests/Docs + IINTEL Pillar Activation (T0+10w → T0+12w) — **BLOCKING**

**Scope**: Schema becomes BLOCKING via new IINTEL pillar; pre-commit hook activates BLOCKING mode; CI gate via `mix check.doctrines --pillar iintel`.

**Behavior**:
- New 23rd pillar **IINTEL** registered in `mix.exs:481` BLOCKING_PILLARS list
- Policy file `.aiad/policies/iintel-issue-intelligence-schema.policy.md` published
- Pre-commit hook `.githooks/pre-commit.d/55-iintel-schema-check` escalates to BLOCKING (was advisory in 3.D–E)
- CLAUDE.md doctrine quick-reference table gets IINTEL row
- MEMORY.md index references updated
- `mix check.doctrines --pillar iintel` runs in CI BLOCKING mode

**Exit criteria**: 100% of new issues schema-compliant; CI green for 7 consecutive days; doctrine bypass abuse rate <2% (audited).

### 1.7 Post-3.F Escalation Steps

| Anchor | Behavior |
|---|---|
| **+1 month after 3.F** (T0+16w) | PR comment hook posts `quality_score` on every issue creation. Visible to humans, advisory action. |
| **+2 months after 3.F** (T0+20w) | Default-blocking <60 in CI; pre-commit BLOCKING <60 (was BLOCKING <40 in 3.F). All issues must clear quality floor. |

### 1.8 Grace Period Semantics (NWB Compliance)

Per pillar #20 NWB ("No Way Back"), **no permanent shims**:

- **4-week opt-in** (Phase 3.D): `--strict` available, teams adopt voluntarily
- **1-week BLOCKING-with-grace** (last week of 3.F): hook BLOCKS new issues but emits friendly remediation hint with `mix issue_intel.fix <id>` suggestion + 7-day countdown banner
- **BLOCKING permanent** (T0+12w onward): no grace, no `--no-verify`, only `[IINTEL:NARROW_CASE]` audited bypass

After T0+12w, **no shim code remains** (LegacyAdapter remains for legacy issues only — that is not a shim, it is a versioned dispatcher per fork-point #1).

---

## Part 2 — Backwards Compatibility Strategy

For each compat risk identified in audit §9.1:

### 2.1 Existing GitLab Issues Without Canonical Schema

**Risk**: 200+ pre-existing issues lack canonical sections; mass-failure if validator runs.

**Mitigation**:
- All pre-existing issues tagged `schema_version: "legacy"` at first read
- LegacyAdapter detects pre-v1.0.0 issues (heuristic: missing `<!-- iintel-schema-version: -->` HTML comment)
- Validator dispatches legacy → advisory-only path (no score, no rejection)
- Validator output for legacy: `{:ok, %Issue{schema_version: "legacy", quality_score: nil}}`
- BLOCKING rules NEVER apply to legacy issues, even after Phase 3.F

### 2.2 `scripts/gitl-create-issue.sh` Consumers (CI/Scripts/Humans)

**Risk**: Bash wrapper feeds many CI scripts + human invocation patterns. Replacement breaks consumers.

**Mitigation** (per fork-point #4 — bash thin-wrapper preserved forever):
- Wrapper retained as ~50-line shell; internally delegates to `mix issue_intel.create`
- All existing flags (`--title`, `--severity`, `--labels`, ...) supported via `mix` task argument forwarding
- Output format (issue ID, GitLab URL) IDENTICAL to legacy bash behavior
- Wrapper version-pinned: `scripts/gitl-create-issue.sh --version` returns `1.0.0+iintel-v1`
- Identity passthrough mode preserved: `IINTEL_DISABLE=1 scripts/gitl-create-issue.sh ...` falls back to pre-IINTEL behavior (escape hatch for emergency CI; logged)

### 2.3 Pre-Commit Hooks Failing When New Sections Required

**Risk**: Hook activation in Phase 3.F mass-fails on stale work-in-progress branches.

**Mitigation**:
- Hook activates BLOCKING **only on staged files matching** `apps/prismatic_issue_intel/issues/*.md` OR explicit issue body files (heuristic: HTML comment `<!-- iintel-schema-version: 1.0.0 -->`)
- Hook does NOT scan all markdown; targeted enforcement
- Pre-3.F: hook ADVISORY (warns, never blocks)
- 7-day countdown banner emitted in advisory mode, then BLOCKING after window
- `[IINTEL:NARROW_CASE] reason: <text>` bypass tag honored

### 2.4 `mix check.doctrines` Mass-Fail Risk

**Risk**: Adding IINTEL to doctrine check may mass-fail CI on existing issues.

**Mitigation**:
- `mix check.doctrines --pillar iintel` runs against issue files **created since T0**, not historical
- Cutoff filter: `git log --since='<T0 ISO date>' --name-only` ∩ issue paths
- Legacy issues (created before T0) excluded from pillar check
- Pre-existing in-progress branches grandfathered until merged or closed

---

## Part 3 — Legacy Issue Handling

### 3.1 Legacy Detection

Heuristic (in priority order):
1. Issue body contains HTML comment `<!-- iintel-schema-version: 1.0.0 -->` → v1.0.0
2. Issue body contains `## Confidence Analysis` + `## Blast Radius Assessment` → v1.0.0 candidate
3. Otherwise → `schema_version: "legacy"`

### 3.2 Legacy Treatment (Always Advisory)

- Validator: `{:ok, %Issue{schema_version: "legacy", quality_score: nil}}` always
- No BLOCKING rules apply
- No score computed
- Linked_artifacts NOT validated for resolution (NLLB exempt)
- KG persistence allowed but optional (`mix issue_intel.persist <legacy_id> --as-legacy`)

### 3.3 Migration Tool (DEFERRED to Phase 4 / STEP 4)

```bash
mix issue_intel.migrate --from legacy --to 1.0.0 --backfill --dry-run    # DEFAULT: read-only
mix issue_intel.migrate --from legacy --to 1.0.0 --backfill --force      # opt-in destructive
mix issue_intel.migrate --from legacy --to 1.0.0 --batch-size 10         # rate-limited
mix issue_intel.migrate --rollback <migration_id>                         # undo last batch
```

**Default READ-ONLY** (`--dry-run`). Migration writes happen only with explicit `--force`. Each migration emits structured audit log to `tmp/iintel-migration-audit.jsonl`.

Legacy issues post-migration get `lifecycle: :legacy_unmapped` (per `canonical-schema.md` typed enum) until human classifier triages them into `:newly_introduced | :recurring | :partially_fixed | :systemic | :architectural`.

### 3.4 Per-Issue Versioning (per Fork-Point #1)

Each issue carries its own `schema_version`. Multi-version coexistence is permanent: v1.0.0 issues, v1.1.0 issues, v2.0.0 issues, and `legacy` issues all live in the same KG simultaneously. Validator dispatches per-version.

---

## Part 4 — IINTEL Pillar Registration (NEW 23rd Pillar)

**Pillar name**: IINTEL — Issue Intelligence Schema Compliance.

### 4.1 Artifacts to Create (Phase 3.F)

| Artifact | Path | Phase |
|---|---|---|
| Policy file | `.aiad/policies/iintel-issue-intelligence-schema.policy.md` | 3.F |
| Pre-commit hook | `.githooks/pre-commit.d/55-iintel-schema-check` | 3.D advisory, 3.F BLOCKING |
| CI gate | integrated into `mix check.doctrines --pillar iintel` | 3.F |
| BLOCKING_PILLARS update | `mix.exs:481` — append `:iintel` | 3.F |
| Doctrine table row | `CLAUDE.md` quick-reference table | 3.F |
| Memory index | `MEMORY.md` references updated | 3.F |
| Bypass audit log | `tmp/iintel-bypass-audit.log` (rotated) | 3.D onward |

### 4.2 Bypass Marker (TEAM-Compliant, Machine-Verifiable)

Per pillar #22 TEAM doctrine, bypass is permitted **only** via:

```
[skip-iintel] [TEAM:NARROW_CASE] reason: <documented one-liner>
```

Both tags MUST appear in commit message. Validator parses tags, logs to audit, allows commit. Quarterly review by orchestrator team flags abuse.

**FORBIDDEN**: `--no-verify`, `IINTEL_BYPASS=1` env var, undocumented bypass, single-tag bypass (`[skip-iintel]` alone without TEAM companion).

### 4.3 Quick-Reference Table Row (CLAUDE.md addition)

| Pillar | Full Name | Pre-commit | CI |
|--------|-----------|------------|-----|
| IINTEL | Issue Intelligence Schema | ✅ BLOCK (3.F+) | ✅ |

---

## Part 5 — Doctrine Pillar Alignment (22+1)

| Pillar | Enforcement Role in Migration | Mode |
|---|---|---|
| **3NL** | Architectural — N/A in migration | architectural |
| **NMND** | Confidence.unknowns specificity, no shim "TBD" tolerance | BLOCKING (validator) |
| **NWB** | No permanent shim after grace; LegacyAdapter is versioned dispatcher, not shim | BLOCKING (CI) |
| **FLLM** | N/A — issue layer, not UI | — |
| **M5M** | Each migration phase ≤2-week window; section render ≤5min | advisory |
| **NCLB** | linked_artifacts back claims; mass-fail check on validator activation | BLOCKING (CI) |
| **TACH** | test_plan.regression_guarantee for bug fixes; migration tool itself has regression tests | BLOCKING (validator, CI) |
| **ZERO** | runtime_state mandatory P0–P2 (Phase 3.C+) | BLOCKING (validator) |
| **PERF** | blast_radius.transitive_module_count Source-Cognition cross-check | advisory |
| **SEAL** | data_at_risk PII gating; bypass audit log integrity | BLOCKING (validator) |
| **DEPS** | linked_artifacts dep edges; bash-wrapper version pin | advisory (CI) |
| **DOCS** | linked_artifacts ≥1 doc/ADR for ≥P1 | BLOCKING (validator) at P0/P1 |
| **OTEL** | expected_telemetry conditional emission | advisory |
| **GITL** | GitLab issue ID format; commit-msg hook validates `[skip-iintel]` shape | BLOCKING (commit-msg) |
| **KNOW** | linked_artifacts cited (KG-backed) | advisory |
| **RDME** | New `apps/prismatic_issue_intel/` README required at app-create | BLOCKING (pre-commit) |
| **NLLB** | All linked_artifacts resolve | BLOCKING (validator, advisory in 3.B) |
| **HYGIENE** | tmp/ NOT in linked_artifacts; bypass log respects rotation | BLOCKING (validator, pre-commit) |
| **CZE** | §2 Shrnutí CZ for ≥P1 | bash hook (Level 3 STRICT) |
| **BURL** | base_url consistency in linked_artifacts URLs | advisory (planned BLOCKING) |
| **CDUP** | N/A — issue layer, not component | — |
| **TEAM** | Bypass markers narrow-case only; no `--no-verify`; quarterly audit | BLOCKING (commit-msg, audit) |
| **IINTEL** *(NEW)* | Schema compliance itself; bypass via `[skip-iintel]` + `[TEAM:NARROW_CASE]` | BLOCKING (3.F+, pre-commit + CI) |

---

## Part 6 — Risk Register & Rollback Plans

### 6.1 Risk: KuzuDB Schema Mismatch on First Persist

**Scenario**: Phase 3.B activates KG persistence; `Issue` struct version mismatches KG schema.

**Probability**: Medium. **Impact**: HIGH (data corruption risk).

**Rollback**: `mix issue_intel.kg.drop && mix issue_intel.kg.recreate` — drops graph, recreates from JSON Schema. New issues re-persist on next `mix issue_intel.persist`. Legacy issues unaffected (advisory-only).

### 6.2 Risk: Validator Threshold (<75) Mass-Blocks at Phase 3.D Activation

**Scenario**: Strict mode activated, real-world issues score <75 broadly, all teams blocked.

**Probability**: Medium-High. **Impact**: MEDIUM (CI churn, team friction).

**Rollback**: Temporarily lower threshold via `config :issue_intel, fail_under: 40, mode: :advisory`. Revisit weekly. NEVER add `--no-verify` workaround. If threshold needs persistent lowering, root-cause analysis in MR description per TEAM doctrine.

### 6.3 Risk: Bash Wrapper Drift Breaks Existing CI

**Scenario**: `scripts/gitl-create-issue.sh` thin-port loses fidelity vs original; CI fails.

**Probability**: Low (port is mechanical). **Impact**: HIGH (blocks all GitLab issue creation in CI).

**Rollback**: `git revert <thin-port-commit>` restores legacy bash. `IINTEL_DISABLE=1` env var as immediate escape (CI sets per-job). Wrapper has comprehensive contract tests in `apps/prismatic_issue_intel/test/wrapper_compat_test.exs` to detect drift before merge.

### 6.4 Risk: IINTEL Pillar Mass-Fails on Existing Legacy Issues

**Scenario**: Phase 3.F activates pre-commit BLOCKING; CI scans legacy issues; mass-fail.

**Probability**: Low (mitigation designed in §2.4). **Impact**: HIGH (CI red across the board).

**Rollback**: Legacy tag exemption already designed (§3.2). If mass-fail occurs anyway, emergency: temporarily remove `:iintel` from `mix.exs:481` BLOCKING_PILLARS, log incident, re-enable after fixing detection heuristic. **NEVER** disable hook itself; only escalate to advisory.

### 6.5 Risk: ADR Namespace Fragmentation Collides with `linked_artifacts`

**Scenario**: Audit §11 backlog notes `docs/adr/` (PascalCase, legacy) coexists with `docs/adrs/` (kebab, modern). `linked_artifacts.id` ambiguity.

**Probability**: High (already present). **Impact**: MEDIUM (broken NLLB validation).

**Mitigation (PRE-3.B)**: Deprecate `docs/adr/` before Phase 3.B activates KG persistence. Move/symlink contents to `docs/adrs/`. Update `linked_artifacts` resolver to prefer kebab namespace, log fallback to PascalCase as deprecation warning.

**Rollback**: If deprecation incomplete, validator NLLB rules go ADVISORY for ADR-typed artifacts until namespace unified. Track via dedicated GitLab issue.

---

## Part 7 — Worktree Strategy (per option B)

Per MISSION_DECISIONS option B — one worktree per STEP, sequential merge:

| STEP | Worktree | Status | Merge Order |
|---|---|---|---|
| 1 | `claude-issue-intel-audit-20260509-223811` | audit complete, awaiting commit + merge | 1st (prereq for STEP 2) |
| 2 | `claude-issue-intel-arch-20260510-005549` | THIS worktree (canonical-schema + validation + migration) | 2nd |
| 3 | `claude-issue-intel-impl-<timestamp>` | one worktree for ALL 6 phases (3.A–3.F sequential within) | 3rd |
| 4 | `claude-issue-intel-data-<timestamp>` | data layer (KG persistence, migration tool, backfill) | 4th |
| 5 | `claude-issue-intel-evol-<timestamp>` | evolution (Phase 4+ post-3.F: PR hook, semantic search, lifecycle) | 5th |

### 7.1 Recommendation: Single Worktree for STEP 3 (All 6 Phases)

Rationale:
- Phases 3.A–3.F are sequential (each depends on prior); no parallelism gain from sub-worktrees
- Single worktree avoids merge-order coordination overhead across 6 sub-merges
- WOS doctrine: scope claim covers `apps/prismatic_issue_intel/**` for entirety of STEP 3
- Each phase ends with internal commit + tag (`iintel-phase-3a`, `iintel-phase-3b`, ...); final phase merges to main

### 7.2 Inter-STEP Handover Protocol

Each STEP merges to main BEFORE next STEP's worktree spins up:
1. STEP N completes → final commit in worktree
2. `just wt-merge $(just wt-current) main` from worktree
3. Main verified green (CI + manual smoke)
4. STEP N+1 worktree created from fresh main: `just wt-new claude issue-intel-<step-name>`
5. STEP N worktree retired: `just wt-archive` (preserves history, removes active claim)

### 7.3 Terminology Discipline

**Source Cognition migration** = KG schema versioning, indexer reindex (`mix git_trees`, `SourceGraph` rebuild). Touches `apps/prismatic_issue_intel/lib/.../source_graph.ex`, `priv/schemas/`.

**Execution Isolation handover** = worktree-per-STEP, scope claims, conflict avoidance. Touches `just wt-*`, `.claimed_paths/`.

These are **separate substrates**. Migration plan addresses both, but they evolve independently. `git_trees` (Source Cognition) ≠ `git worktree` (Execution Isolation) — see [memory:feedback_git_trees_vs_worktree.md].

---

## 8. Open Items (deferred to STEP 2.F / STEP 3 / STEP 4)

- **2.F**: Worked migration example (legacy → v1.0.0) with full diff
- **STEP 3**: Concrete phase-by-phase implementation (`apps/prismatic_issue_intel/`)
- **STEP 4**: Migration tool implementation (`mix issue_intel.migrate`); KG backfill batching strategy
- **STEP 5**: Post-3.F evolution (PR comment hook, semantic similarity search for `historical_context`, `lifecycle` auto-classification)

---

*Migration strategy + compatibility guarantees design complete. STEP 2.F (examples) and STEP 3 (implementation) may now consume this as input.*
