# Prismatic Issue Intelligence — Supporting Models (2.D)

**Version**: 1.0.0
**Date**: 2026-05-10
**Status**: STEP 2 design — DESIGN ONLY
**Inputs**: `canonical-schema.md` (this directory) + audit upgrades #1-#20 + 22-pillar doctrine
**Scope**: 4 supporting models — KuzuDB graph, Runtime Intelligence, Architecture Drift, Pattern Classification

---

## 🇨🇿 Manažerské shrnutí (CZ)

Tento dokument definuje **čtyři podpůrné modely** pro `PrismaticIssueIntel.Issue` schema:

1. **KuzuDB Relationship Graph** — Source-Cognition substrate pro persistenci issues jako uzlů v jednotném grafu (single tenant per fork-point #2). Definuje 10 typů uzlů, 10 typů hran, kompletní Cypher DDL.
2. **Runtime Intelligence Model** — operační stavová klasifikace mapující OTP supervision restarty, distribuované chování a recovery playbooky na pole `Issue.runtime_state` a `Issue.recovery_playbook`.
3. **Architecture Drift Detection** — vektorová detekce odchylek od 22 pilířů, agregace skóre 0-5 per vector, integrace s `mix check.doctrines`.
4. **Pattern Classification Taxonomy** — 16 kanonických primárních patternů + 8 kategorií + sekundární kombinace + mechanismus podobnostního skóre.

**Substrate guardrail**: KuzuDB graf = `git_trees` Source-Cognition (file/module discovery). Worktree uzly v grafu jsou *reference* na Execution-Isolation prostor, NIKOLI komponenty toho prostoru. Tyto dvě domény zůstávají oddělené.

---

## 1. Model 1 — KuzuDB Relationship Graph (Source Cognition)

### 1.1 Architectural Position

Per fork-point #2 (single graph, no multi-tenant): one `PrismaticIssueIntel.Graph` namespace per umbrella, persisted in KuzuDB at `priv/issue_intel/graph.kz`. The graph IS the engineering memory substrate — issues, ADRs, commits, modules, tests, telemetry events, patterns are all first-class nodes; relationships between them are first-class edges with confidence and audit trails.

**Substrate clarification**: This graph belongs to **Source Cognition**. `Worktree` nodes are persisted ONLY as references for cross-cutting traceability (e.g., "which worktree first claimed this module" for blame audit). Worktree *coordination* itself stays in the `WOS` execution-isolation layer — the graph never *drives* worktree behavior, only *records* it.

### 1.2 Node Types (10)

| Node | Primary Key | Indexed Fields | Notes |
|------|-------------|----------------|-------|
| `Issue` | `id: STRING` (e.g., `gitlab-1234`) | `severity`, `status`, `created_at`, `kg_node_id` | 1:1 with `PrismaticIssueIntel.Issue.t()` |
| `ADR` | `id: STRING` (e.g., `adr-0042`) | `status`, `accepted_at` | Architecture Decision Record |
| `Doc` | `path: STRING` (e.g., `docs/...`) | `last_modified`, `category` | Markdown documents |
| `Commit` | `sha: STRING` (40-char) | `authored_at`, `author_email` | Git commits |
| `Module` | `name: STRING` (e.g., `Prismatic.Foo.Bar`) | `app`, `file_path` | Elixir module / OTP unit |
| `Test` | `id: STRING` (path + test name) | `app`, `file_path`, `test_type` | `test_type ∈ {unit, integration, property, contract}` |
| `Incident` | `id: STRING` (e.g., `inc-2026-001`) | `severity`, `occurred_at`, `resolved_at` | Production incident record |
| `TelemetryEvent` | `name: STRING` (e.g., `[:prismatic, :http, :request, :stop]`) | `category`, `unit` | Defined `:telemetry` event |
| `Pattern` | `id: STRING` (canonical key, e.g., `pattern-unsafe_fallback-001`) | `primary`, `category` | Engineering pattern (anti-pattern OR positive) |
| `Worktree` | `id: STRING` (e.g., `claude-issue-intel-arch-20260510-005549`) | `agent`, `created_at`, `merged_at` | Execution-Isolation reference (read-only mirror of WOS state) |

### 1.3 Edge Types (10)

| Edge | From → To | Cardinality | Properties |
|------|-----------|-------------|------------|
| `REFERENCES` | `Issue` → `Doc \| ADR \| Issue` | M:N | `confidence: float`, `created_at: timestamp`, `audit_trail: STRING (JSON)` |
| `FIXES` | `Commit` → `Issue` | N:1 (commit fixes ≥0 issues) | `confidence: float`, `created_at`, `audit_trail` |
| `DERIVED_FROM` | `Doc \| ADR` → `ADR \| Doc` | N:1 | `confidence`, `created_at`, `audit_trail` |
| `AFFECTS` | `Issue` → `Module \| Test \| TelemetryEvent` | M:N | `confidence`, `created_at`, `audit_trail`, `via: STRING` (`"static_analysis" \| "human" \| "ai_inference"`) |
| `REGRESSES` | `Commit` → `Test \| Module` | M:N | `confidence`, `created_at`, `audit_trail` |
| `BLOCKS` | `Issue` → `Issue` | M:N | `confidence`, `created_at` |
| `DUPLICATES` | `Issue` → `Issue` | M:1 (canonical chain) | `confidence`, `created_at`, `dedup_method: STRING` |
| `IMPLEMENTS_PATTERN` | `Module \| Commit \| Issue` → `Pattern` | M:N | `confidence`, `created_at`, `audit_trail` |
| `EXEMPLIFIES` | `Issue \| Commit` → `Pattern` | M:N | `confidence`, `quality: STRING` (`"gold" \| "anti"`) |
| `CLAIMED_BY` | `Worktree` → `Module` | M:N | `created_at`, `released_at: timestamp \| NULL`, `audit_trail` |

**Edge property invariants**: `confidence ∈ [0.0, 1.0]`. `audit_trail` is JSON-encoded array of `{actor, action, timestamp, evidence_url}` records. `created_at` is UTC ISO8601.

### 1.4 KuzuDB Cypher DDL

```cypher
-- ─────────────────────────────── NODES ───────────────────────────────
CREATE NODE TABLE Issue (
  id STRING,
  schema_version STRING,
  title STRING,
  severity STRING,                  -- 'p0'|'p1'|'p2'|'p3'
  issue_type STRING,
  status STRING,
  created_at TIMESTAMP,
  updated_at TIMESTAMP,
  quality_score INT32,
  kg_node_id STRING,
  payload_json STRING,              -- full Issue.t() JSON-encoded
  PRIMARY KEY (id)
);

CREATE NODE TABLE ADR (
  id STRING, title STRING, status STRING, accepted_at TIMESTAMP, path STRING,
  PRIMARY KEY (id)
);

CREATE NODE TABLE Doc (
  path STRING, title STRING, category STRING, last_modified TIMESTAMP,
  PRIMARY KEY (path)
);

CREATE NODE TABLE Commit (
  sha STRING, message STRING, author_email STRING, authored_at TIMESTAMP, branch STRING,
  PRIMARY KEY (sha)
);

CREATE NODE TABLE Module (
  name STRING, app STRING, file_path STRING, last_modified TIMESTAMP,
  PRIMARY KEY (name)
);

CREATE NODE TABLE Test (
  id STRING, app STRING, file_path STRING, test_type STRING, last_status STRING,
  PRIMARY KEY (id)
);

CREATE NODE TABLE Incident (
  id STRING, severity STRING, occurred_at TIMESTAMP, resolved_at TIMESTAMP, postmortem_url STRING,
  PRIMARY KEY (id)
);

CREATE NODE TABLE TelemetryEvent (
  name STRING, category STRING, unit STRING, defined_in STRING,
  PRIMARY KEY (name)
);

CREATE NODE TABLE Pattern (
  id STRING, primary_key STRING, category STRING, description STRING, polarity STRING,  -- 'anti'|'positive'
  PRIMARY KEY (id)
);

CREATE NODE TABLE Worktree (
  id STRING, agent STRING, branch STRING, created_at TIMESTAMP, merged_at TIMESTAMP, status STRING,
  PRIMARY KEY (id)
);

-- ─────────────────────────────── EDGES ───────────────────────────────
CREATE REL TABLE REFERENCES        (FROM Issue TO Doc, FROM Issue TO ADR, FROM Issue TO Issue,
                                    confidence DOUBLE, created_at TIMESTAMP, audit_trail STRING);

CREATE REL TABLE FIXES             (FROM Commit TO Issue,
                                    confidence DOUBLE, created_at TIMESTAMP, audit_trail STRING);

CREATE REL TABLE DERIVED_FROM      (FROM Doc TO ADR, FROM ADR TO ADR, FROM Doc TO Doc,
                                    confidence DOUBLE, created_at TIMESTAMP, audit_trail STRING);

CREATE REL TABLE AFFECTS           (FROM Issue TO Module, FROM Issue TO Test, FROM Issue TO TelemetryEvent,
                                    confidence DOUBLE, created_at TIMESTAMP, audit_trail STRING, via STRING);

CREATE REL TABLE REGRESSES         (FROM Commit TO Test, FROM Commit TO Module,
                                    confidence DOUBLE, created_at TIMESTAMP, audit_trail STRING);

CREATE REL TABLE BLOCKS            (FROM Issue TO Issue,
                                    confidence DOUBLE, created_at TIMESTAMP);

CREATE REL TABLE DUPLICATES        (FROM Issue TO Issue,
                                    confidence DOUBLE, created_at TIMESTAMP, dedup_method STRING);

CREATE REL TABLE IMPLEMENTS_PATTERN(FROM Module TO Pattern, FROM Commit TO Pattern, FROM Issue TO Pattern,
                                    confidence DOUBLE, created_at TIMESTAMP, audit_trail STRING);

CREATE REL TABLE EXEMPLIFIES       (FROM Issue TO Pattern, FROM Commit TO Pattern,
                                    confidence DOUBLE, created_at TIMESTAMP, quality STRING);

CREATE REL TABLE CLAIMED_BY        (FROM Worktree TO Module,
                                    created_at TIMESTAMP, released_at TIMESTAMP, audit_trail STRING);
```

### 1.5 Cardinality Constraints

- `Issue.id` UNIQUE (PRIMARY KEY)
- `DUPLICATES` forms a chain converging on canonical issue; cycle detection at insert (validator)
- `FIXES` typically 1 commit → 1 issue but M:N legal (squash merges); `confidence < 1.0` when inferred from commit-msg `Fixes #NNN` regex
- `CLAIMED_BY` MUST have `released_at IS NULL` for at most one worktree per module at any time (active-claim invariant)
- `EXEMPLIFIES` with `quality='gold'` requires Issue/Commit `quality_score >= 90`

### 1.6 Common Queries (Cypher)

```cypher
-- Q1: Find similar issues (Phase 4 semantic; Phase 1-3 keyword + pattern co-occurrence)
MATCH (i1:Issue {id: $issue_id})-[:IMPLEMENTS_PATTERN|EXEMPLIFIES]->(p:Pattern)
      <-[:IMPLEMENTS_PATTERN|EXEMPLIFIES]-(i2:Issue)
WHERE i1 <> i2 AND i2.status IN ['closed', 'review']
RETURN i2.id, i2.title, count(p) AS shared_patterns
ORDER BY shared_patterns DESC LIMIT 10;

-- Q2: Trace bug origin (Issue → AFFECTS Module ← REGRESSES Commit)
MATCH (i:Issue {id: $issue_id})-[:AFFECTS]->(m:Module)
      <-[r:REGRESSES]-(c:Commit)
RETURN c.sha, c.message, c.authored_at, m.name, r.confidence
ORDER BY c.authored_at DESC;

-- Q3: Blast-radius traversal (issue → affected modules → downstream callers, depth 3)
MATCH path = (i:Issue {id: $issue_id})-[:AFFECTS]->(m:Module)
             -[:IMPLEMENTS_PATTERN*1..3]->(p:Pattern)
RETURN DISTINCT m.name, length(path) AS hops, p.id
ORDER BY hops, m.name;

-- Q4: ADR coverage (find issues lacking ADR linkage at P0/P1)
MATCH (i:Issue) WHERE i.severity IN ['p0', 'p1']
      AND NOT EXISTS { MATCH (i)-[:REFERENCES]->(:ADR) }
RETURN i.id, i.title, i.severity ORDER BY i.severity, i.created_at DESC;

-- Q5: Stale issue detection (open >90d, no recent activity)
MATCH (i:Issue) WHERE i.status = 'open'
      AND i.updated_at < timestamp() - duration({days: 90})
RETURN i.id, i.title, i.severity, i.updated_at ORDER BY i.updated_at;

-- Q6: Worktree blame (which worktree last claimed module M before a regression)
MATCH (w:Worktree)-[c:CLAIMED_BY]->(m:Module {name: $module_name}),
      (commit:Commit)-[:REGRESSES]->(m)
WHERE c.created_at < commit.authored_at
RETURN w.id, w.agent, c.created_at, c.released_at, commit.sha
ORDER BY c.created_at DESC LIMIT 5;

-- Q7: Pattern recurrence frequency (which anti-patterns recur most)
MATCH (i:Issue)-[:EXEMPLIFIES {quality: 'anti'}]->(p:Pattern)
RETURN p.id, p.primary_key, count(i) AS occurrences
ORDER BY occurrences DESC LIMIT 20;
```

---

## 2. Model 2 — Runtime Intelligence Model

### 2.1 Operational State Classification

Maps to `PrismaticIssueIntel.Issue.RuntimeState.t()` per canonical-schema §3.3. Seven runtime states form the operational matrix:

| State | Description | Default Risk |
|-------|-------------|:------------:|
| `cold_startup` | Application boot, supervision tree initial start, deps loading | medium |
| `hot_reload` | Code reload in dev/staging (Phoenix CodeReloader, IEx `r/1`) | medium |
| `missing_config` | Required runtime env / `config/runtime.exs` value absent | high |
| `partial_dependency_outage` | One of: DB / Redis / KuzuDB / external API down | high |
| `normal` | Steady-state nominal operation | low |
| `degraded` | Elevated latency / partial feature loss but available | medium |
| `distributed_split_brain` | Distributed cluster partition (libcluster/Horde/Mnesia) | critical |

### 2.2 State → Expected Behavior Matrix (issue body §7)

| State | Expected Behavior (Issue body) | Risk Factor Triggers |
|-------|-------------------------------|---------------------|
| `cold_startup` | "All supervisors start in declared order; failures bubble; `:permanent` children cause crash" | If issue affects `Application.start/2`, `Supervisor.init/1`, or `:phoenix.endpoint` boot |
| `hot_reload` | "Module recompile preserves GenServer state via `code_change/3`; ETS tables not reset" | If issue affects ETS init, GenServer state shape, or `:code.purge/1` callsites |
| `missing_config` | "`Application.fetch_env!/2` raises with module name + key; no silent default" | If issue mentions `Application.get_env/3` with default, OR `System.get_env/1` w/o `:fail` clause |
| `partial_dependency_outage` | "Circuit breaker opens within 5s; degraded mode serves cached/fallback; alert fires" | If issue affects external calls, DB queries, or HTTP clients |
| `normal` | "Latency p99 < SLO; throughput stable; no anomalous telemetry" | Always (baseline) |
| `degraded` | "Specific endpoints respond slowly; user can complete primary journeys" | If `blast_radius.external_consumer_impact = :degraded` |
| `distributed_split_brain` | "CRDT merge resolves on heal; no data divergence; alerts fire on partition detection" | If `runtime_state.distributed_node_behavior` non-nil |

### 2.3 Risk Level Taxonomy

| Level | Concrete Criteria |
|-------|-------------------|
| `low` | No data integrity risk, no cascading failures, single-module scope, recovery <5min |
| `medium` | Recoverable degradation, no data loss, multi-module scope, recovery 5-30min |
| `high` | Potential data loss, cascading failures possible, app-level scope, recovery 30-120min |
| `critical` | Confirmed data loss path, distributed inconsistency, platform-level blast radius, recovery >2h |

### 2.4 Supervision Tree Integration

Field `runtime_state.supervision_tree_impact: [String.t()]` enumerates supervisors that could restart due to the issue. Mapping rules:

- Issue affects `GenServer.handle_call/3` with raise → list ancestor supervisor + restart strategy (`:one_for_one` / `:rest_for_one` / `:one_for_all`)
- Issue affects `Application.start/2` → list `Prismatic.Supervisor` (top) + cascading children
- Issue affects long-running Task/Worker → list nearest `Task.Supervisor` or `DynamicSupervisor`
- Issue affects ETS table accessed by multiple processes → list ALL processes in supervision subtree owning the table

Each entry format: `"<SupervisorModule> (<strategy>) — restart impact: <description>"`.

### 2.5 Distributed-Node Behavior

Optional field `distributed_node_behavior: String.t() | nil` populated when:

- Issue touches `libcluster` topology, `Horde.Registry/DynamicSupervisor`, distributed `:pg`, `Mnesia`
- Affected modules include `Phoenix.Tracker` or `Phoenix.PubSub` (multi-node)
- Issue mentions cluster-wide state (e.g., "all nodes must agree")

Free-form String describing: partition behavior, CRDT semantics, leader election impact, healing strategy.

### 2.6 Recovery Model

Maps to `Issue.Recovery.t()` per canonical-schema §3.4. Each issue carries `failure_mode → revert_steps + verification_commands + estimated_recovery_minutes`:

```elixir
%Recovery{
  failure_mode: "If <X> happens after deploy: <symptom description>",
  revert_steps: [
    "1. fly releases list -a prismatic-app",
    "2. fly releases rollback v<N-1> -a prismatic-app",
    "3. just verify-rollback production"
  ],
  verification_commands: [
    "curl -fsS https://api.example.com/health | jq -e '.status==\"ok\"'",
    "mix prismatic.platform.smoke_test --env=production"
  ],
  estimated_recovery_minutes: 8,
  requires_manual_intervention: false
}
```

**Validator rules**:
- `revert_steps` must have ≥1 entry; ordered (numbered or sequential bullets)
- `verification_commands` must include ≥1 machine-runnable command (curl / mix / kubectl / fly)
- `estimated_recovery_minutes` must be `> 0` and `< 240` (4h max — beyond that, escalate to `requires_manual_intervention: true`)
- For severity `p0` / `p1`, `requires_manual_intervention: false` requires explicit justification in `revert_steps`

---

## 3. Model 3 — Architecture Drift Detection

### 3.1 Drift Vectors (canonical 10)

| Vector | Definition | Detection Source |
|--------|-----------|------------------|
| `unsafe_fallback` | Code uses `||`, `try/rescue _`, or implicit nil in business logic | AST lint + `mix check.doctrines` (NMND) |
| `deterministic_authorization_breach` | Authorization decision depends on time/random/external state | AST lint + manual review |
| `startup_safety_regression` | Application boots with missing critical config, no fail-fast | `Application.get_env/3` with default in `:permanent` workers |
| `pillar_3nl_violation` | Architecture violates Three-Nested-Loops compositional layering | Manual + ADR review |
| `pillar_zero_violation` | Runtime error path bypassed (rescue without re-raise + log) | grep-based, `bin/audit/zero-scan.sh` |
| `pillar_seal_violation` | Security boundary crossed without explicit auth check | grep + manual + SAST |
| `pillar_perf_violation` | Page-load >250ms / render >100ms / event >50ms (PERF doctrine) | Telemetry + benchmark gate |
| `pillar_team_violation` | Bypass marker used outside narrow case (e.g., `--no-verify` for normal violations) | Pre-commit hook 53/54 |
| `pillar_cze_violation` | P0 path missing CZ headline / English-only governance doc | `.githooks/pre-commit.d/44-cze-language-check` |
| `pillar_cdup_violation` | Duplicate component/module definition without justification | AST + `mix check.doctrines` |

### 3.2 Per-Vector Scoring

Each vector emits an integer in `[0, 5]`:

| Score | Meaning |
|:-----:|---------|
| 0 | Compliant — no detected drift |
| 1 | Stylistic divergence (advisory; no functional impact) |
| 2 | Minor deviation (single occurrence, contained scope) |
| 3 | Moderate drift (multi-occurrence OR medium scope) |
| 4 | Significant drift (widespread OR core-path) |
| 5 | Critical drift (platform-level, doctrine-blocking) |

### 3.3 Aggregation

Overall drift score for an issue is **NOT** a sum — it is the **weighted max** across vectors, plus a multi-vector penalty:

```text
overall_drift = max(vector_scores) + 0.5 * (count(vectors >= 3) - 1)
              clamped to [0, 5]
```

Rationale: a single critical drift dominates; multiple medium drifts compound (correlated risk).

### 3.4 Detection Mechanism

| Mechanism | Vectors Detected | Integration Point |
|-----------|-----------------|-------------------|
| Lint rules (`credo`, `mix format`) | `unsafe_fallback` (advisory), stylistic | pre-commit |
| AST analysis (custom `Credo.Check.*`) | `unsafe_fallback`, `cdup`, `startup_safety_regression` | `mix credo --strict` |
| Commit-msg pattern | `team_violation` (bypass markers w/o narrow-case tag) | commit-msg hook |
| `mix check.doctrines` integration | All pillar-mapped vectors | pre-commit + CI |
| Telemetry/benchmark gate | `pillar_perf_violation` | CI + nightly perf job |
| Manual ADR review | `3nl_violation`, complex architectural | review checklist |

### 3.5 Per-Pillar Drift Hooks (22 → drift contribution)

| Pillar | Drift Vector(s) Contributed | Severity Cap |
|--------|----------------------------|:------------:|
| 3NL | `pillar_3nl_violation` | 4 |
| NMND | `unsafe_fallback`, `deterministic_authorization_breach` | 5 |
| NWB | `startup_safety_regression` (legacy reintroduction) | 4 |
| FLLM | `pillar_fllm_violation` (Flowbite UI hygiene) | 3 |
| M5M | `pillar_m5m_violation` (functions/sections >5min) | 3 |
| NCLB | `pillar_nclb_violation` (claim without backing artifact) | 4 |
| TACH | `pillar_tach_violation` (test coverage absent) | 4 |
| ZERO | `pillar_zero_violation` | 5 |
| PERF | `pillar_perf_violation` | 5 |
| SEAL | `pillar_seal_violation` | 5 |
| DEPS | `pillar_deps_violation` | 4 |
| DOCS | `pillar_docs_violation` | 3 |
| OTEL | `pillar_otel_violation` (telemetry gap) | 3 |
| GITL | `pillar_gitl_violation` (untraceable commit) | 4 |
| KNOW | `pillar_know_violation` (knowledge debt) | 2 |
| RDME | `pillar_rdme_violation` (missing README) | 3 |
| NLLB | `pillar_nllb_violation` (broken link) | 3 |
| HYGIENE | `pillar_hygiene_violation` | 4 |
| CZE | `pillar_cze_violation` | 4 |
| BURL | `pillar_burl_violation` (base URL drift) | 3 |
| CDUP | `pillar_cdup_violation` | 4 |
| TEAM | `pillar_team_violation` | 5 |

### 3.6 Output Format

`Issue.architecture_drift: [String.t()]` — list of free-form sentences citing specific divergence. Each entry SHOULD follow the template:

```text
"<Pillar | Vector>: <specific divergence>. Evidence: <file:line | commit-sha | telemetry-query>. Score: <0-5>."
```

Example:
```elixir
architecture_drift: [
  "NMND/unsafe_fallback: rescue clause at apps/foo/lib/bar.ex:142 silently returns nil on ArgumentError. Evidence: apps/foo/lib/bar.ex:142. Score: 4.",
  "PERF/pillar_perf_violation: /api/v1/health p99 = 380ms (SLO 250ms). Evidence: telemetry [:prismatic, :http, :request, :stop] over 24h. Score: 3.",
  "TEAM/pillar_team_violation: commit abc123 used --no-verify without [TEAM:NARROW_CASE] tag. Evidence: git show abc123. Score: 5."
]
```

---

## 4. Model 4 — Pattern Classification Taxonomy

### 4.1 Primary Pattern Taxonomy (16 canonical, per canonical-schema §3.5)

| Primary | One-Sentence Description |
|---------|-------------------------|
| `unsafe_fallback` | Code recovers from error/nil with silent default, suppressing failure signal |
| `implicit_nil_acceptance` | Function accepts `nil` without explicit type guard, propagating uncertainty downstream |
| `hidden_runtime_branching` | Behavior diverges based on runtime state (env, time, feature flag) without explicit control surface |
| `doctrine_drift` | Implementation diverges from documented architectural doctrine (one of 22 pillars) |
| `race_condition` | Concurrent access without synchronization produces nondeterministic outcomes |
| `resource_leak` | Resource (file/socket/process/ETS) acquired but not released on all code paths |
| `security_boundary_crossing` | Trust boundary crossed (auth, input validation, secret access) without explicit check |
| `determinism_violation` | Authorization, business logic, or test relies on time/random/external state |
| `supervisor_restart_loop` | Worker repeatedly crashes faster than supervisor cool-down, exhausting `max_restarts` |
| `unbounded_growth` | Collection/queue/ETS table grows without bound, eventual OOM |
| `startup_ordering` | Boot-time dependency on undeclared init order, fragile under reload/upgrade |
| `hot_reload_state_loss` | GenServer state shape changes incompatibly across `code_change/3` |
| `distributed_inconsistency` | Multi-node state diverges without CRDT/consensus, no convergence guarantee |
| `api_contract_violation` | Public API behavior changes without versioning or deprecation cycle |
| `silent_failure` | Error swallowed without log/telemetry/raise, observability gap |
| `performance_regression` | Latency / throughput / memory degrades beyond SLO without operator awareness |

### 4.2 Secondary Pattern Combinations (co-emission rules)

When primary `P` is detected, the classifier also considers secondaries `S`:

| Primary | Likely Secondaries | Rationale |
|---------|-------------------|-----------|
| `unsafe_fallback` | `silent_failure`, `implicit_nil_acceptance`, `doctrine_drift` | Fallbacks usually swallow errors AND violate NMND |
| `race_condition` | `determinism_violation`, `silent_failure`, `distributed_inconsistency` | Concurrency bugs surface as flaky tests / inconsistent state |
| `resource_leak` | `unbounded_growth`, `performance_regression`, `supervisor_restart_loop` | Leaks compound, eventually trip supervisors |
| `security_boundary_crossing` | `silent_failure`, `doctrine_drift`, `api_contract_violation` | SEAL violations often pair with observability gaps |
| `startup_ordering` | `hot_reload_state_loss`, `supervisor_restart_loop` | Boot-order fragility manifests on restarts |
| `distributed_inconsistency` | `race_condition`, `determinism_violation`, `silent_failure` | Distributed bugs are harder-to-observe race conditions |
| `performance_regression` | `unbounded_growth`, `resource_leak`, `hidden_runtime_branching` | Perf hits often hide unbounded data structures |

Classifier emits `[primary | secondaries]` deduped, with `secondaries` ordered by co-occurrence frequency in historical pattern corpus.

### 4.3 Category Taxonomy (8 high-level)

| Category | Member Patterns |
|----------|----------------|
| `determinism_violation` | `unsafe_fallback`, `implicit_nil_acceptance`, `hidden_runtime_branching`, `determinism_violation` |
| `resource_leak` | `resource_leak`, `unbounded_growth`, `performance_regression` |
| `security_boundary` | `security_boundary_crossing`, `silent_failure` (when boundary-crossing) |
| `performance_regression` | `performance_regression`, `unbounded_growth` |
| `distributed_inconsistency` | `distributed_inconsistency`, `race_condition` (when multi-node) |
| `supervision_pathology` | `supervisor_restart_loop`, `startup_ordering`, `hot_reload_state_loss` |
| `contract_violation` | `api_contract_violation`, `doctrine_drift` |
| `observability_gap` | `silent_failure`, `performance_regression` (when undetected) |

A pattern MAY belong to multiple categories; classifier emits *primary category* (highest-weight) plus optional secondary categories.

### 4.4 Similarity Scoring (`similarity_to_prior` field)

Per canonical-schema §3.5, `Pattern.similarity_to_prior: [%{issue_id, similarity}]`.

**STEP 3 (Phase 1-3) — keyword + co-occurrence**:

```text
similarity(I_new, I_old) =
    0.40 * jaccard(keywords(I_new), keywords(I_old))
  + 0.35 * jaccard(patterns(I_new), patterns(I_old))
  + 0.15 * jaccard(affected_modules(I_new), affected_modules(I_old))
  + 0.10 * (1 if same category else 0)
```

Threshold: `similarity >= 0.6` triggers `Issue.historical_context` emission per audit upgrade #6.

**Phase 4 — semantic embeddings** (deferred):

Replace keyword Jaccard with cosine similarity of sentence-transformer embeddings of `description.what + description.why`. Composition weights re-tuned at Phase 4 evaluation.

### 4.5 Recurrence Detection (PatternTracker → issue creation)

`PrismaticIssueIntel.PatternTracker` correlates pattern fingerprints to historical patterns:

```elixir
defmodule PrismaticIssueIntel.PatternTracker do
  @doc "Returns recurrence record if fingerprint matches historical pattern."
  @spec correlate(Pattern.t(), opts :: keyword()) ::
          {:novel} | {:recurrence, %{pattern_id: String.t(), prior_issues: [String.t()], recurrence_count: pos_integer()}}
end
```

Fingerprint = `{primary, sorted(secondaries), category}` tuple. Recurrence count > 3 within 90 days triggers automatic `lifecycle: :recurring` classification + ADR review recommendation.

### 4.6 Anti-Patterns to AVOID (meta — patterns the classifier MUST NOT emit)

The classifier rejects emission of:

- `:general_bug` — too vague; violates NMND (specificity)
- `:user_error` — externalizes responsibility; never useful for engineering
- `:misconfiguration` — should be `:startup_ordering` OR `:missing_config` runtime state
- `:flaky_test` — should be `:race_condition` OR `:determinism_violation`
- `:edge_case` — non-actionable; demand specific scenario in description.what
- `:works_on_my_machine` — environmental drift; should be `:hidden_runtime_branching`
- `:tech_debt` — too vague; demand specific pattern (`:doctrine_drift`, `:performance_regression`, etc.)
- `:refactor_needed` — not a pattern; that is the action, not the diagnosis

Validator BLOCKs issues whose `Pattern.primary` matches any of the above. NMND enforcement is hard.

---

## 5. Cross-Model Integration Summary

| Schema Field | Backed By Model | Persistence |
|--------------|----------------|-------------|
| `Issue.affected_modules` | Model 1 (Source-Cognition `AFFECTS` edges) | KuzuDB |
| `Issue.runtime_state` | Model 2 (state matrix + supervision integration) | JSON-in-Issue payload + KuzuDB property |
| `Issue.recovery_playbook` | Model 2 (Recovery struct) | JSON-in-Issue payload |
| `Issue.architecture_drift` | Model 3 (drift vectors + per-pillar hooks) | JSON-in-Issue payload + drift score in KuzuDB |
| `Issue.patterns` | Model 4 (taxonomy + similarity) | KuzuDB `IMPLEMENTS_PATTERN` / `EXEMPLIFIES` edges |
| `Issue.kg_node_id` | Model 1 (KuzuDB UUID after persist) | KuzuDB |
| `Issue.linked_artifacts` | Model 1 (REFERENCES / DERIVED_FROM edges) | KuzuDB |

All four models are **read by `PrismaticIssueIntel.Renderer.Default`** at issue rendering time and **written by `PrismaticIssueIntel.Graph.persist_node/1`** at persistence time.

---

## 6. Open Items (for STEP 3 implementation)

- **6.1** KuzuDB initial seeding strategy (bulk import existing GitLab issues + git history) — separate migration plan
- **6.2** Pattern fingerprint stability across schema versions (semantic vs structural fingerprint)
- **6.3** Drift score historical baseline (trend analysis: rising drift = architecture decay signal)
- **6.4** Phase 4 semantic embedding model selection (sentence-transformers vs domain-tuned)
- **6.5** Worktree node lifecycle (when to GC merged worktrees vs retain for blame audit)

---

*Models design complete. STEP 3 may now implement `apps/prismatic_issue_intel/` consuming this + `canonical-schema.md`.*
