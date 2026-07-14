# Doctrine Mission Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** — no claim without evidence, no completion without validated gates
**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Doctrine Mission
**Version**: 1.0.0
**Classification**: Full-Repository Doctrine Enforcement Operations
**Domain**: Repository-wide implementation, typing, testing, documentation, and doctrine consistency
**Authority**: Doctrine Enforcement Command
**Created**: 2026-07-13
**Source**: `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` (saved 2026-07-13)

> 🇨🇿 **Poznámka**: Tento workflow strukturuje command `/doctrine-mission` podle šesti stagí definovaných v `full-repo-doctrine-enforcement-mission.prompt.md` sekci 14 (Stepwise Execution Protocol). Není to nová doktrína ani nový seznam pilířů — je to prováděcí mapa existujícího mission promptu. Obsah stagí, smyčka re-evaluace a finální výstupní formát jsou převzaty doslovně z promptu; tento dokument je pouze rozkládá do konkrétních kroků, kontrolních bodů a příkladů ve stylu `route-alignment.workflow.md`.

## Workflow Specification

```yaml
workflow-spec:
  id: "doctrine-mission"
  name: "Doctrine Mission"
  version: "1.0.0"
  description: "Full-repository doctrine enforcement, M5M hardening, mandatory typing, testing, and documentation mission executed as six sequential stages (Stage 0 through Stage 6), each closing with a mandatory DISCOVER->...->RE-EVALUATE SCOPE loop"
  source_prompt: ".aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md"

  agents:
    coordinator: "principal-implementation-agent"
    minimum_support:
      - "qa-testing-specialist"
      - "refactoring-coordinator"
      - "security-architect"
      - "documentation-intelligence-specialist"
    optional_specialists:
      - "phoenix-liveview-specialist"
      - "database-architecture-specialist"
      - "performance-engineer"
      - "dialyzer-typing-specialist"

  commands:
    primary:
      - "doctrine-mission"
    integration:
      - "/coordinate"
      - "/test"
      - "/fix"
      - "/quality"
      - "/check"

  stages:
    - id: "stage_0_baseline"
      name: "Stage 0: Baseline"
      source_section: "3 (Required Initial Discovery) + 14 Stage 0"
      entry_criteria:
        - mission_dispatched_with_section_19_filled
      exit_criteria:
        - baseline_record_complete
        - doctrine_map_complete
        - impact_map_complete
        - initial_risk_register_complete

    - id: "stage_1_contract_definition"
      name: "Stage 1: Contract Definition"
      source_section: "4 (M5M) + 5 (Mandatory Typing) + 14 Stage 1"
      entry_criteria:
        - baseline_record_complete
      exit_criteria:
        - verified_implementation_contract_complete
        - test_matrix_complete
        - documentation_matrix_complete

    - id: "stage_2_vertical_slice"
      name: "Stage 2: Smallest Complete Vertical Slice"
      source_section: "6.2, 6.3, 6.7 + 14 Stage 2"
      entry_criteria:
        - verified_implementation_contract_complete
      exit_criteria:
        - one_complete_wedge_implemented
        - wedge_typed_tested_documented_observable
        - focused_doctrine_checks_pass

    - id: "stage_3_expand_scope"
      name: "Stage 3: Expand to Complete Affected Scope"
      source_section: "6.3, 7.1-7.4, 10, 11 + 14 Stage 3"
      entry_criteria:
        - one_complete_wedge_implemented
      exit_criteria:
        - remaining_callers_covered
        - failure_paths_covered
        - ui_and_deployment_surface_covered
        - re_evaluation_loop_repeated_per_increment

    - id: "stage_4_repository_consistency"
      name: "Stage 4: Repository Consistency"
      source_section: "8, 9, 12, 13 + 14 Stage 4"
      entry_criteria:
        - remaining_callers_covered
      exit_criteria:
        - repository_wide_reference_scan_complete
        - docs_examples_registries_updated
        - obsolete_references_removed
        - duplication_check_complete

    - id: "stage_5_hardening"
      name: "Stage 5: Hardening"
      source_section: "6.5, 6.6, 7.3, 7.4 + 14 Stage 5"
      entry_criteria:
        - docs_examples_registries_updated
      exit_criteria:
        - negative_and_concurrency_tests_pass
        - security_review_complete
        - performance_review_complete
        - clean_environment_checks_pass

    - id: "stage_6_final_validation"
      name: "Stage 6: Final Validation"
      source_section: "7.5, 7.6, 15, 16, 17, 18 + 14 Stage 6"
      entry_criteria:
        - negative_and_concurrency_tests_pass
      exit_criteria:
        - all_blocking_gates_pass
        - final_output_sections_17_1_to_17_10_complete
        - completion_declaration_issued

  triggers:
    - type: "command"
      commands: ["doctrine-mission"]
    - type: "flag"
      flags: ["--full-repo-doctrine-pass"]

  success_criteria:
    every_applicable_acceptance_criterion_in_section_15: "VERIFIED"
    blocking_gates_pass: true
    completion_declaration: "MISSION VERIFIED or MISSION NOT VERIFIED (no third option)"
```

## Overview

The Doctrine Mission Workflow operationalizes `full-repo-doctrine-enforcement-mission.prompt.md` as a six-stage execution pipeline (Stage 0 through Stage 6, per the prompt's own Section 14 "Stepwise Execution Protocol"). Unlike a review-only or planning-only pass, this workflow requires real repository inspection, real implementation, and real validation-gate evidence before any completion is declared. Every stage closes with the prompt's own re-evaluation loop (Section 2.4), and the mission may only end with one of the prompt's two literal completion declarations (Section 17.10).

### Key Features

- **🔍 Evidence-first discovery** — Stage 0 captures git state and doctrine sources before anything is touched
- **📐 Contract-before-code** — Stage 1 fixes types, invariants, and acceptance criteria before broad implementation
- **🧵 One wedge first** — Stage 2 forbids parallel incomplete layers; the smallest real, typed, tested, observable slice ships first
- **🔁 Mandatory re-evaluation loop** — every stage, after every meaningful step, re-runs DISCOVER → DEFINE → IMPLEMENT → FORMAT → COMPILE → TEST → STATIC ANALYZE → DOCTRINE CHECK → DOCUMENT → REVIEW DIFF → RE-EVALUATE SCOPE (Section 2.4)
- **📚 Documentation as implementation** — Stage 4 treats docs, registries, and examples as part of the deliverable, not an appendix
- **🛡️ Hardening before final validation** — Stage 5 forces security, performance, and concurrency review before the gates are even run
- **✅ Binary completion semantics** — Section 17.10 allows exactly two declarations; there is no partial-success phrasing permitted

---

## The Re-Evaluation Loop (Cross-Cutting — Runs Inside Every Stage, Not Once)

Per prompt Section 2.4 ("Re-evaluate after every step"), this loop is **not a phase of the mission** — it is the unit of work inside every stage. Each meaningful implementation step, in Stage 0 through Stage 6 alike, must complete the full sequence before the next step begins:

```
DISCOVER → DEFINE → IMPLEMENT → FORMAT → COMPILE → TEST → STATIC ANALYZE
→ DOCTRINE CHECK → DOCUMENT → REVIEW DIFF → RE-EVALUATE SCOPE
```

After each loop iteration, the prompt requires answering internally (Section 2.4):

- What changed? What contracts changed? What callers may now be affected?
- What tests are still missing? What documentation is now stale?
- What telemetry or operational behavior changed? What additional doctrine now applies?
- Did the change create duplication or hidden fallback behavior?
- Did the change alter deployment, release, configuration, migrations, or runtime startup?
- Is the original plan still correct? Does the next step need to be revised?

**The working plan must be updated after every loop.** A stale plan is never executed merely because it was written earlier.

How the loop's weight changes per stage (this scaling is the workflow's own operational interpretation of "runs after every meaningful step" — the loop's steps and questions themselves are unchanged across stages):

| Stage | What one "meaningful step" is | Loop emphasis |
|-------|-------------------------------|---------------|
| Stage 0 | Reading one governing doc / running one discovery command | DISCOVER/DEFINE dominate; IMPLEMENT/TEST are no-ops; RE-EVALUATE SCOPE checks whether the impact map is still believed complete |
| Stage 1 | Drafting one contract element (a type, an invariant, a test-matrix row) | DEFINE/DOCUMENT dominate; TEST here means "test matrix entry exists," not yet a passing test |
| Stage 2 | Implementing one piece of the vertical slice | Full loop at full weight — this is the first stage where COMPILE/TEST/STATIC ANALYZE/DOCTRINE CHECK produce real command output |
| Stage 3 | Extending the slice to one more caller/failure path/UI surface/deployment concern | RE-EVALUATE SCOPE is decisive — each increment can reveal new affected callers requiring the loop to repeat again |
| Stage 4 | Updating one documentation/registry/example file | DOCUMENT dominates; REVIEW DIFF checks the update didn't reintroduce stale content elsewhere |
| Stage 5 | Fixing one hardening finding (security/performance/concurrency) | STATIC ANALYZE/DOCTRINE CHECK dominate; RE-EVALUATE SCOPE checks whether the fix reopens Stage 3 scope |
| Stage 6 | Running one full-suite validation command | The loop collapses into Section 16's Final Review Protocol — no more IMPLEMENT, only verification and reporting |

---

## Stage 0: Baseline

### Purpose (prompt Section 14, Stage 0)

> "load instructions, capture git state, identify authoritative doctrines, run initial fast gates, record pre-existing failures, establish affected scope."

### Sub-Steps

#### 0.1 Load governing instructions (prompt Section 1 + 3.2)

Inspect, at minimum, in this order where present:

```
.claude/session-context/LATEST_SESSION.md
CLAUDE.md
AGENTS.md
.aiad/README.md
.aiad/policies/**
.claude/modules/reference/protocols/**
.claude/AGENT_REGISTRY.md
.claude/COMMAND_REGISTRY.md
.githooks/**
.github/**
.gitlab-ci/**
mix.exs
justfile
Justfile
Makefile
```

Also read every local `CLAUDE.md`, `AGENTS.md`, `README.md`, policy, and application-specific instruction file that governs the files the mission is expected to touch. Repository-local instructions override assumptions; more specific instructions override more general ones. Where two rules conflict: identify the conflict, locate the most authoritative source, document the resolution, follow the stricter non-destructive interpretation, and never silently bypass either rule (Section 1).

#### 0.2 Capture repository state (prompt Section 3.1)

```bash
git status --short
git branch --show-current
git rev-parse HEAD
git log -1 --oneline
```

Record: active branch, current commit, dirty files, untracked files, staged files, pre-existing failures, files that must not be overwritten. Do not revert unrelated user changes, do not normalize/reformat unrelated files, do not absorb unrelated dirty changes into the mission's diff (Section 3.1).

#### 0.3 Use repository-native indexed discovery (prompt Section 3.3)

Prefer indexed, repository-supported search over ad-hoc scanning:

```bash
mix git_trees
mix git_trees find '<pattern>'
mix git_trees elixir
rg --hidden --glob '!_build/**' --glob '!deps/**' '<pattern>'
git grep '<pattern>'
```

Explicitly distinguish source, generated output, vendored dependencies, build artifacts, test fixtures, historical reports, and active documentation — do not scan generated directories as if they were source-of-truth code.

#### 0.4 Build the impact map (prompt Section 3.4)

Cover: source modules, public APIs, behaviours and protocols, types and structs, schemas, supervision trees, runtime configuration, application startup, callers, consumers, tests, fixtures, factories, migrations, telemetry, logging, metrics, security boundaries, LiveView routes and components, JavaScript hooks, assets, release configuration, Docker and deployment, CI/CD, documentation, examples, registries, policies, session context. Every affected item must be changed, verified unaffected, or explicitly marked not applicable — no invisible surface area.

### Decision Points & Re-Evaluation Loop at This Stage

No code is implemented in Stage 0, so the loop (see cross-cutting section above) runs in its DISCOVER/DEFINE form only: after reading each governing document or running each discovery command, ask "does this change what I believe the affected scope is?" If yes, the impact map (0.4) is revised before moving on — the loop does not wait until Stage 0 is "done" to reconsider scope.

Decision point: if authoritative doctrine sources conflict (Section 1), Stage 0 cannot exit until the conflict is resolved and the resolution is documented in the baseline record — this is a hard gate, not an advisory note.

### Validation Checkpoints

Stage 0 has no code-quality gates yet (nothing has been implemented). Its checkpoints are discovery-completeness checks tied to Section 3.1's own baseline fields:

- [ ] `git status --short` output captured and every dirty/untracked file classified (must-not-touch vs. in-scope)
- [ ] Active branch and commit hash recorded
- [ ] Pre-existing failures (if any) recorded so Stage 6 doesn't blame the mission for them
- [ ] Every doctrine name in Section 1's list (3NL, NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL, DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE, CZE, BURL, CDUP, TEAM, SCTX) has its authoritative policy file located, not assumed from the acronym

### Example Baseline Record (Stage 0 Deliverable)

```yaml
baseline_record:
  branch: "fix/example-mission-branch"
  commit: "a1b2c3d4"
  last_commit_subject: "test: fix wildcard patterns in 'in' value lists"
  dirty_files:
    - path: ".claude/session-context/2026-07-06-....md"
      classification: "pre-existing, unrelated, do not touch"
  pre_existing_failures:
    - "mix credo --strict: 12 pre-existing warnings in apps/legacy_app (not in scope)"
  doctrine_map:
    - doctrine: "ZERO"
      policy_file: ".aiad/policies/zero-error-runtime-operations.policy.md"
      enforcement: "pre-commit BLOCK"
    - doctrine: "M5M"
      policy_file: ".aiad/policies/m5m-max-5-minutes.policy.md"
      enforcement: "CI via mix check.doctrines"
  impact_map:
    source_modules: ["apps/prismatic/lib/prismatic/osint/sources_loader.ex"]
    tests: ["apps/prismatic/test/prismatic/osint/sources_loader_meilisearch_regression_test.exs"]
    documentation: ["apps/prismatic/README.md (not yet confirmed affected)"]
    not_applicable: ["release/deployment config — no change to startup or migrations"]
  risk_register:
    - risk: "sources_loader.ex is also read by a background Oban job"
      mitigation: "verify job behavior unaffected in Stage 3"
```

---

## Stage 1: Contract Definition

### Purpose (prompt Section 14, Stage 1)

> "define intended behavior, invariants, types, error model, acceptance criteria, tests before broad implementation."

### Sub-Steps

#### 1.1 Build the M5M compliance matrix (prompt Section 4)

Do not assume what M5M means from its acronym — locate its canonical policy, implementation, validators, examples, tests, and documentation first. Then build a matrix with columns: `M5M requirement | authoritative source | affected files | implementation evidence | test evidence | documentation evidence | validation command | status`. Apply M5M across the full lifecycle (discovery, planning, implementation, interfaces, runtime behavior, failure modes, tests, documentation, deployment, future maintenance), not only to final code.

#### 1.2 Define mandatory types (prompt Section 5)

- **Elixir** (5.1): every changed/introduced public function gets an accurate `@spec`; reusable public `@type`/`@typedoc` defined where appropriate; structs/validated maps replace undocumented loose maps; return values, error tuples, and exceptional behavior documented; avoid unjustified `term()`/`map()`; distinguish optional vs. nullable fields; use opaque types where representation should stay private.
- **Dialyzer** (5.2): identify the repository-approved Dialyzer command (at minimum `mix dialyzer`); no broad ignore patterns; an ignore entry is added only when the warning is understood, demonstrably unfixable/incorrect to fix, permitted by repository policy, documented, and narrowly scoped.
- **JS/TS** (5.3): explicit interfaces/discriminated unions, no `any`, runtime validation of external data, typed DOM hooks/payloads, documented event names/payload schemas, verified LiveView hook contracts on both server and client.
- **Config/serialized formats** (5.4): schema defined for JSON/YAML/TOML/env/API contracts/registries; required vs. optional fields validated; unknown fields rejected where appropriate; versioning, defaults, and failure behavior documented; fixtures and schema validation tests added.

#### 1.3 Define the error model (prompt Section 6.4)

For each failure class the changed operation can hit — validation failure, authorization failure, missing dependency, unavailable external service, timeout, malformed response, stale state, duplicate operation, persistence failure, partial success, cancellation, retry exhaustion, internal invariant violation — document and plan a test. Avoid catch-all error flattening (e.g., bare `{:error, :failed}`) when the caller needs actionable distinctions; never leak secrets through errors.

#### 1.4 Draft the test matrix and documentation matrix (prompt Section 14, Stage 1 deliverables)

Test matrix: one row per changed public contract, columns for positive/negative/boundary cases (see Section 7.3) and which layer (unit/integration/property/etc., Section 7.1) covers it. Documentation matrix: one row per doc/registry/example file expected to need an update in Stage 4, with a placeholder status until Stage 4 confirms.

### Decision Points & Re-Evaluation Loop at This Stage

Loop weight is DEFINE/DOCUMENT-heavy (see cross-cutting table). Decision point: if section 4's canonical M5M policy defines requirements beyond typing/contracts (it may — the mission must follow the canonical policy exactly, not this workflow's paraphrase), the contract must be revised before Stage 2 begins. Re-evaluation question specific to this stage: "does the drafted error model still match Section 6.4's failure classes once the M5M matrix is filled in?" — if new failure classes surface, the contract loops back through DEFINE before IMPLEMENT starts in Stage 2.

### Validation Checkpoints

- [ ] M5M compliance matrix has zero rows without an authoritative-source citation
- [ ] Every changed public function has a drafted `@spec` (not yet necessarily passing Dialyzer — that's Stage 6, but drafting is a Stage 1 exit criterion)
- [ ] Error model enumerates all applicable failure classes from Section 6.4 or explicitly marks classes not applicable
- [ ] Test matrix and documentation matrix exist and are non-empty for every item in Stage 0's impact map that is "to be changed"

### Example Verified Implementation Contract (Stage 1 Deliverable)

```elixir
@typedoc """
Validated execution request.

Fields:
- `:id` - stable request identifier
- `:payload` - validated domain payload
- `:metadata` - provenance and execution metadata
"""
@type t :: %__MODULE__{
        id: String.t(),
        payload: payload(),
        metadata: metadata()
      }

@spec execute(t(), keyword()) ::
        {:ok, result()}
        | {:error, validation_error()}
        | {:error, execution_error()}
```

```yaml
test_matrix:
  - contract: "SourcesLoader.load/1"
    positive: ["valid minimal source list", "valid maximal source list"]
    negative: ["malformed YAML", "missing required field", "duplicate source id"]
    layer: ["unit", "regression"]
    status: "planned"

documentation_matrix:
  - file: "apps/prismatic/README.md"
    reason: "documents SourcesLoader contract"
    status: "not yet confirmed — Stage 4"
  - file: ".claude/COMMAND_REGISTRY.md"
    reason: "not applicable — no command surface changed"
    status: "not_applicable"
```

---

## Stage 2: Smallest Complete Vertical Slice

### Purpose (prompt Section 14, Stage 2)

> "implement the smallest end-to-end slice that uses real backend behavior, is typed, is tested, is documented, is observable, passes focused doctrine checks. Do not build five incomplete layers in parallel. One complete wedge first."

### Sub-Steps

#### 2.1 Implement one real, reachable path (prompt Section 6.2)

The slice must connect to a real implementation path end to end. Forbidden in the slice: UI controls with no backend effect, backend functions not reachable from the intended entry point, test-only adapters used in production, fake service status, optimistic success before persistence, swallowed errors, background tasks without supervision or observability.

#### 2.2 Verify OTP/supervision for any touched process (prompt Section 6.3)

Supervision ownership, restart strategy, child specification, process naming/registration, shutdown behavior, crash propagation, timeout behavior, mailbox growth, duplicate process prevention, state recovery, dependency startup order, telemetry, test isolation. No unsupervised long-lived processes; no process used as globally mutable storage without explicit ownership.

#### 2.3 Make the slice observable (prompt Section 6.7)

Structured logs, telemetry events, metrics, traces, correlation identifiers, duration, outcome, error class, relevant non-sensitive metadata — documented and tested. No secrets, tokens, passwords, private keys, or unbounded payloads in logs.

#### 2.4 Test the slice at the layer(s) the risk actually requires (prompt Section 7.1)

Not every layer mechanically — only the layers required to verify the actual risks and contracts of this one slice (unit at minimum; add contract/property/integration/LiveView/etc. only where the slice's risk profile requires it).

### Decision Points & Re-Evaluation Loop at This Stage

This is the first stage where the full loop runs at full weight with real command output: DISCOVER (re-check impact map against what implementation revealed) → DEFINE (adjust contract if reality differs from Stage 1's draft) → IMPLEMENT → FORMAT → COMPILE → TEST → STATIC ANALYZE → DOCTRINE CHECK → DOCUMENT → REVIEW DIFF → RE-EVALUATE SCOPE. Decision point: if the "smallest complete slice" turns out to require touching more than one caller to be truly end-to-end and real (not fake), that expansion belongs to Stage 3, not Stage 2 — Stage 2 must stay to exactly one wedge.

### Validation Checkpoints (focused subset of prompt Section 7.6)

```bash
mix format --check-formatted
mix compile --warnings-as-errors
mix test path/to/focused_test.exs
```

Plus, for this slice only: doctrine checks scoped to the touched app/module (not yet the full `mix check.doctrines` — that is a Stage 6 gate).

- [ ] Slice is typed (Stage 1 draft `@spec`/`@type` now matches real implementation)
- [ ] Slice is tested (focused test passes, not merely written)
- [ ] Slice is documented (moduledoc/doc for the touched module reflects the new behavior)
- [ ] Slice is observable (telemetry/log evidence exists, not just planned)
- [ ] Focused doctrine checks pass for the touched files

---

## Stage 3: Expand to Complete Affected Scope

### Purpose (prompt Section 14, Stage 3)

> "incrementally cover remaining callers, failure paths, runtime integration, UI, persistence, deployment, documentation. After each increment, repeat the full re-evaluation loop."

### Sub-Steps

#### 3.1 Cover remaining callers and failure paths (prompt Sections 6.4, 7.2, 7.3, 7.4)

For each remaining caller identified in the Stage 0 impact map: implement, then add a regression test if this increment is a bug fix (fails before the fix, passes after, targets the root cause, no incidental-detail dependency, deterministic — Section 7.2). Cover positive and negative input classes (valid minimal/maximal, optional, boundary, malformed, missing, unexpected, duplicate, stale, failure propagation, timeout, retry — Section 7.3). For concurrent/async behavior: race conditions, duplicate delivery, ordering assumptions, idempotency, process termination, cancellation, retry overlap, stale messages, test isolation, deterministic assertions — no arbitrary sleeps as synchronization (Section 7.4).

#### 3.2 Cover UI/LiveView surface where affected (prompt Section 10)

Existing design-system primitives, TailwindCSS/Flowbite per repository policy, no inline styles or unrelated custom CSS; preserve accessibility/keyboard nav/mobile/reduced-motion; ensure loading/empty/error/stale/disconnected/unauthorized states exist; connect every control to real backend behavior; test LiveView reconnect and duplicate-event behavior; test responsive layouts at representative breakpoints using Playwright — do not claim visual correctness from reading HEEx templates.

#### 3.3 Cover deployment/release surface where affected (prompt Section 11)

Assess release assembly, runtime configuration, env vars, secrets, migrations, asset compilation, Docker layers, health/readiness checks, startup ordering, rollback, blue/green, CI cache, artifact paths. Where affected: update deployment code and runbooks, add smoke tests, verify clean-environment build/startup, verify missing configuration fails clearly, verify safe defaults, verify migration ordering and rollback limitations.

### Decision Points & Re-Evaluation Loop at This Stage

The loop repeats **once per increment**, not once for the whole stage (this is explicit in the prompt's Stage 3 description). Each new caller/failure-path/UI surface covered is its own DISCOVER→...→RE-EVALUATE SCOPE cycle. Decision point per increment: does completing this increment reveal a caller, failure path, or surface that was not in the Stage 0 impact map? If yes, the impact map is amended and the increment count grows — Stage 3 does not exit merely because the originally-listed callers are done if new ones were discovered along the way.

### Validation Checkpoints (broadening subset of prompt Section 7.6)

```bash
mix format --check-formatted
mix compile --warnings-as-errors
mix test apps/affected_app/test
```

Plus Playwright/E2E suites for any touched LiveView route (Section 10), and a clean-environment startup check for any touched deployment surface (Section 11).

- [ ] Every caller in the (possibly amended) impact map is covered
- [ ] Every failure class from Section 6.4 applicable to this scope has a test
- [ ] Every touched UI state (loading/empty/error/stale/disconnected/unauthorized) exists and is tested
- [ ] Deployment/release changes verified from a clean environment where applicable

---

## Stage 4: Repository Consistency

### Purpose (prompt Section 14, Stage 4)

> "perform repository-wide reference scanning; update docs, examples, registries, policies, commands, CI, runbooks, diagrams, generated indexes, session context; remove obsolete references."

### Sub-Steps

#### 4.1 Documentation impact scan (prompt Section 8.1)

Search repository-wide (not just the nearest README) for every reference to changed module names, function names, routes, events, configuration, environment variables, commands, architecture, defaults, workflows, screenshots, examples, deprecations, metrics, policies, operational procedures.

#### 4.2 Assess the standard file set (prompt Section 8.2)

At minimum: `README.md`, `CLAUDE.md`, `AGENTS.md`, `CHANGELOG.md`, `SECURITY.md`, `CONTRIBUTING.md`, `docs/**`, `apps/*/README.md`, `apps/*/CLAUDE.md`, `apps/*/AGENTS.md`, `.aiad/**`, `.claude/**`, `.github/**`, `.gitlab-ci/**`, `e2e-playwright/**`, `Dockerfile`, `docker-compose.yml`, `fly*.toml`, `runtime.exs`, `config/**`, release files, examples, fixtures, generated documentation sources, ExDoc module documentation. Update only genuinely related files, but prove the rest were assessed.

#### 4.3 ExDoc (prompt Section 8.3)

All changed public Elixir modules/behaviours/protocols/structs/functions get accurate `@moduledoc`/`@doc`/`@typedoc`, examples, error behavior, lifecycle notes, security constraints, configuration, telemetry, ownership, concurrency semantics where relevant. Run `mix docs` (or the repository-supported equivalent); treat warnings and broken links as failures; verify generated docs are navigable and examples remain accurate.

#### 4.4 Future-state documentation (prompt Section 8.4)

Documentation describes how the system works *after* this implementation. Historical reasoning moves to ADRs, migration guides, changelog entries, session context, or archived reports — not into primary operational docs. Primary docs answer: what exists now, how to use it, how it is configured, how it fails, how it is tested, how it is monitored, how it is deployed, how it is extended safely, which doctrines enforce it.

#### 4.5 Verify examples (prompt Section 8.5)

Every command example checked; every code example compiles, executes, is covered by a doctest, or is explicitly labeled pseudocode. No stale command names, obsolete paths, removed flags, or fictional outputs.

#### 4.6 Machine-readable documentation (prompt Section 8.6)

Update related JSON schemas, YAML registries, command registries, agent registries, navigation maps, generated indexes, metadata files, policy mappings, capability manifests — validated with parsers/schemas, not merely described in prose.

#### 4.7 Documentation enforcement (prompt Section 9)

Where the architecture supports it: public APIs without required docs fail validation, public types without typed documentation fail validation, broken ExDoc links fail CI, stale generated indexes are detected, schema examples are validated, command-registry drift is detected, references to missing files fail, undocumented config/env vars are detected, policy links are validated. Prefer extending existing validators over creating a duplicate enforcement system; any new enforcement needs implementation, tests, fixture coverage, failure output, documentation, CI integration, a local developer command, and ownership.

#### 4.8 Dependency hygiene (prompt Section 12)

For every dependency change: justify necessity; verify license/maintenance/compatibility/security-advisory/transitive impact; update lockfiles and deployment caches; document operational requirements. Do not add a dependency for functionality already available in OTP/Elixir/Phoenix/Ecto/an existing repository library/a small well-tested local module. No unrelated dependency upgrades.

#### 4.9 Duplication prevention (prompt Section 13)

Before adding any module/component/helper/behaviour/protocol/schema/JS hook/policy/validator/test helper/doc page, search for existing equivalents. Produce a reuse decision: existing candidate, similarity, why reuse is sufficient/insufficient, chosen action, duplication risk. Prefer consolidation; no `*_v2`, `new_*`, `enhanced_*`, `final_*`, `clean_*`, or parallel components without a canonical migration plan. Names are not architecture.

### Decision Points & Re-Evaluation Loop at This Stage

Loop weight is DOCUMENT/REVIEW-DIFF-heavy. Decision point per file: for every file identified in 4.1/4.2, is it genuinely related (update it) or coincidentally matching (leave it, and record why it was assessed but not touched)? Re-evaluation question specific to this stage: does updating this doc reveal an obsolete reference elsewhere that Stage 0's impact map missed? If yes, loop back to a targeted DISCOVER before continuing the scan.

### Validation Checkpoints

- [ ] Repository-wide reference scan performed (not just nearest README) with a record of what was searched
- [ ] `mix docs` (or repository equivalent) run; zero new broken links; warnings resolved or explicitly justified
- [ ] Every command/code example in touched docs verified (compiles/executes/doctest/explicitly pseudocode)
- [ ] Every machine-readable registry/schema touched validates against its parser/schema
- [ ] Dependency changes (if any) justified with license/security/transitive-impact evidence
- [ ] Duplication-prevention reuse decision recorded for every new module/component/helper introduced

---

## Stage 5: Hardening

### Purpose (prompt Section 14, Stage 5)

> "run negative tests, concurrency tests, security review, performance review, observability review, release review, documentation generation, clean-environment checks. Fix all discovered issues."

### Sub-Steps

#### 5.1 Security review (prompt Section 6.5)

Review every changed trust boundary: authentication, authorization, input validation, output encoding, secret handling, path validation, SSRF exposure, command execution, atom creation, deserialization, SQL/query construction, file access, tenant isolation, CSRF, XSS, CSP, rate limiting, logging redaction, auditability, privilege escalation, unsafe defaults. Run repository-approved security validators. Security-sensitive code requires an explicit threat model, negative tests, abuse-case tests, documentation, and operational notes.

#### 5.2 Performance review (prompt Section 6.6)

No performance claims without measurement. For changed hot paths: establish baseline, select a representative workload, measure before, implement, measure after, record variance, test bounded resource usage, verify no accidental N+1, no unbounded collections, no repeated expensive initialization, correct caching semantics/invalidation, correct concurrency behavior. Use Benchee or repository-native benchmark tooling. Performance documentation states environment, dataset, iterations, warmup, measurement, before, after, variance, limitations.

#### 5.3 Concurrency/negative-test hardening (prompt Sections 7.3, 7.4)

Re-run the negative-coverage and concurrency checks from Stage 3 at hardening depth: this is where race conditions, duplicate delivery, and idempotency violations that survived Stage 3's incremental testing should surface under deliberate adversarial testing, not incidental testing.

#### 5.4 Clean-environment and release review (prompt Section 11, reinforced)

Verify a clean-environment build/startup, missing-configuration failure clarity, safe defaults, migration ordering, and rollback limitations one more time, now against the fully expanded (post-Stage-3/4) diff rather than against the Stage 2 wedge alone.

### Decision Points & Re-Evaluation Loop at This Stage

Loop weight is STATIC ANALYZE/DOCTRINE CHECK-heavy. Decision point: every finding from 5.1-5.4 must be fixed before Stage 5 exits ("Fix all discovered issues" — prompt Section 14 is explicit that Stage 5 does not defer findings to "remaining issues" unless they are genuinely non-blocking, which is itself a Section 17.8 judgment made in Stage 6, not Stage 5). Re-evaluation question specific to this stage: does a hardening fix reopen scope that Stage 3 considered closed (e.g., a security fix that changes an error tuple shape a caller in Stage 3 already depends on)? If yes, the affected Stage 3 increment is redone.

### Validation Checkpoints

```bash
mix credo --strict
mix dialyzer
mix sobelow
mix deps.audit
mix hex.audit
```

(Use only commands actually supported by the repository — do not fabricate results for a command that does not exist, per Section 7.6.)

- [ ] Security review complete with evidence (not just "reviewed") for every changed trust boundary
- [ ] Performance claims backed by before/after measurement for every changed hot path, or explicitly marked not applicable
- [ ] Concurrency tests use monitors/barriers/acknowledgements/bounded-time eventually-helpers, never arbitrary sleeps
- [ ] Clean-environment build/startup verified against the full (post-Stage-4) diff

---

## Stage 6: Final Validation

### Purpose (prompt Section 14, Stage 6)

> "run all applicable quality gates in the repository-prescribed order, at minimum: formatting, compilation with warnings as errors, focused tests, affected application tests, umbrella tests, coverage, Credo strict, Dialyzer, doctrine checks, security checks, dependency checks, documentation build, generated-file consistency, Playwright/E2E where affected, release/deployment validation where affected. No final completion status until all blocking gates pass."

### Sub-Steps

#### 6.1 Run the full-suite validation command sequence (prompt Section 7.6)

```bash
mix format --check-formatted
mix compile --warnings-as-errors
mix test path/to/focused_test.exs
mix test apps/affected_app/test
mix test
mix credo --strict
mix dialyzer
mix check.doctrines
```

Plus every repository-specific validation command discovered during Stage 0 policy inspection, e.g.:

```bash
mix quality.gates.check --fast
mix health.score
mix prismatic.stats.validate
mix check.doctrines --fast
mix deps.audit
mix sobelow
mix hex.audit
```

Use only commands actually supported by the repository. Do not fabricate validation results when a command is unavailable.

#### 6.2 Run coverage with behavioral judgment (prompt Section 7.5)

`mix test --cover`. Do not pursue numerical coverage via meaningless assertions. Report changed-line coverage, relevant module coverage, uncovered branches, and rationale for any remaining uncovered code. Never lower thresholds to pass.

#### 6.3 Check every acceptance criterion (prompt Section 15)

Every applicable criterion across Architecture, M5M, Types, Testing, Documentation, Security, Performance, Observability, and Repository hygiene must be `VERIFIED` before Stage 6 can close. This is the mission's own definition of "done" — Stage 6 cannot exit with any applicable criterion left at `PARTIALLY VERIFIED` or `NOT VERIFIED` and still declare completion.

#### 6.4 Final review protocol (prompt Section 16)

```bash
git status --short
git diff --stat
git diff --check
git diff
```

Review every changed line: why was this file changed, which requirement does it satisfy, which test verifies it, which documentation describes it, which doctrine applies. Remove accidental changes; no debug output; no undocumented/untested temporary scripts; no local absolute paths, machine-specific configuration, generated secrets, cookies, credentials, tokens, or private data.

#### 6.5 Produce the required final output (prompt Section 17)

See the dedicated section below — the final output structure is mirrored exactly, section 17.1 through 17.10.

#### 6.6 Avoid prohibited completion language (prompt Section 18)

Do not use, unless directly backed by validation: *should work, appears correct, likely fixed, production-ready, fully tested, complete, done, all good, comprehensive, robust, secure, optimized, zero issues*. Replace uncertain claims with precise status and evidence.

### Decision Points & Re-Evaluation Loop at This Stage

The loop collapses to its final form: there is no more IMPLEMENT step — only DISCOVER (re-read the diff), STATIC ANALYZE/DOCTRINE CHECK (run every gate), DOCUMENT (produce Section 17's output), REVIEW DIFF (Section 16), and a final RE-EVALUATE SCOPE whose only two possible outcomes are the two completion declarations below. Decision point: if any blocking gate in 6.1-6.4 fails, the mission does not proceed to a declaration of `MISSION VERIFIED` — it returns to whichever stage the failure implicates (a Credo finding may send work back to Stage 2/3's implementation; a stale doc may send it back to Stage 4) and the loop resumes there.

### Validation Checkpoints

All of Section 7.6's commands (6.1 above) plus `mix test --cover` (6.2) constitute the blocking gate set. There is no partial pass: every one of these that the repository supports must run to completion, and every acceptance criterion in Section 15 that is applicable must read `VERIFIED`.

---

## Required Final Output (mirrors prompt Section 17 exactly)

The mission's final response must be evidence-based and structured exactly as follows.

**17.1 Mission result**

```
STATUS: VERIFIED | PARTIALLY VERIFIED | BLOCKED
```

Do not use VERIFIED unless every blocking acceptance criterion passed.

**17.2 Implemented changes** — list each completed change with: change, files, behavior, reason.

**17.3 Doctrine compliance** — table: `Doctrine | Applicability | Evidence | Validation | Status`. Include every applicable doctrine, especially M5M, TACH, ZERO, DOCS, SEAL, PERF, CZE, BURL, CDUP, TEAM, and SCTX.

**17.4 Type safety** — report new/changed types and specs, schema validation, Dialyzer result, remaining type limitations.

**17.5 Test evidence** — report exact commands and outcomes: command, scope, result, test count, failures, duration if available. Do not summarize a failed command as passing because an earlier focused test passed.

**17.6 Documentation evidence** — list every documentation file updated and why; report ExDoc build result, broken-link result, example validation result, registry consistency result, future-state documentation coverage.

**17.7 Security and performance** — report security review, security commands, performance assessment, benchmark results, known limitations.

**17.8 Remaining issues** — list only real remaining issues, each with: severity, impact, reason unresolved, required next action, blocking or non-blocking. Do not hide unresolved work under "future enhancements".

**17.9 Final repository state** — report: branch, commit baseline, dirty files before, dirty files after, files changed by this mission, unrelated user changes preserved.

**17.10 Completion declaration** — use exactly one:

```
MISSION VERIFIED: all applicable implementation, typing, testing, documentation, doctrine, security, performance, and repository-consistency gates passed.
```

or:

```
MISSION NOT VERIFIED: one or more blocking gates remain. The work must not be marked complete.
```

There is no third option, and no stage in this workflow — including Stage 6 — may substitute a hedged status ("mostly verified," "verified with caveats") for one of these two literal declarations.

---

## Conclusion

Doctrine Mission Workflow operationalizes the full-repository doctrine enforcement mission prompt as six sequential stages, each closing with the prompt's own mandatory re-evaluation loop and none of them permitting completion language beyond the two declarations in Section 17.10. The workflow adds no doctrine, stage, or requirement beyond what `full-repo-doctrine-enforcement-mission.prompt.md` itself specifies — it exists solely to make that prompt's stages concrete, checkpointed, and example-grounded in the style of `route-alignment.workflow.md`.

**Status**: ✅ Ready for use via `/doctrine-mission`
**Certification**: [NO MERCY | NO DOUBTS] CERTIFIED
**Authority**: Doctrine Enforcement Command

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- Source prompt: [`.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`](../prompts/full-repo-doctrine-enforcement-mission.prompt.md)

---

*Built with precision. Optimized for doctrine-driven repository consistency.*
*Version 1.0.0 | Doctrine Mission Workflow | NO MERCY, NO DOUBTS | 2026-07-13*
