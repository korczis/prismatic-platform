<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 6
  max_agents: 12
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION**:

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` are launched when `Task`/`Agent` is available.

**Selection algorithm** (per `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between `min_agents` and `max_agents` top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

<!-- ORCHESTRATION_FANOUT:END -->

# AIAD Command Specification: scripts-mission

```yaml
command-spec:
  id: "scripts-mission"
  name: "Scripts Subsystem Consolidation & Enforcement Mission"
  version: "1.0.0"
  created: "2026-07-13"
  category: "developer_experience"
  classification: "SCRIPTS_SUBSYSTEM_MODERNIZATION_EXHAUSTIVE"
  authority_level: "COORDINATOR"
  status: "ACTIVE"

  aliases:
    - "scripts-consolidate"
    - "scripts-modernize"
    - "scripts-refactor"

  agent: "scripts-mission-orchestrator"
  domain: "developer_experience"
  scope: "repository_wide"   # ./scripts/**/*.* exhaustively, plus adjacent Mix/just/Make/CI/hook integration points

  priority: "P1"
  complexity: "EXPERT"
  estimated_duration: "8h-5d (multi-session; scales with scripts/ file count, duplicate-cluster count, and destructive-path count — a single sitting is unrealistic for repositories with hundreds of scripts)"

  output_types:
    - "mission_result"
    - "inventory_summary"
    - "architecture_delivered"
    - "files_changed"
    - "validation_evidence"
    - "migration_map"
    - "final_doctrine_verdict"

  dependencies:
    mix_tasks:
      - "compile"
      - "format"
      - "credo"
      - "test"
      - "check.doctrines"
      - "quality.gates.check"
    tools:
      - "shellcheck"
      - "shfmt"
      - "rg"
      - "find"
      - "git"
      - "bash"
    policies:
      - "3NL"
      - "NMND"
      - "NWB"
      - "FLLM"
      - "M5M"
      - "NCLB"
      - "TACH"
      - "ZERO"
      - "PERF"
      - "SEAL"
      - "DEPS"
      - "DOCS"
      - "OTEL"
      - "GITL"
      - "KNOW"
      - "RDME"
      - "NLLB"
      - "HYGIENE"
      - "CZE"
      - "BURL"
      - "CDUP"
      - "TEAM"
      - "SCTX"
      - "FAST"
```

## Synopsis

Loads and executes `.aiad/prompts/scripts-consolidation-mission.prompt.md` in full — a 39-section, task-specific mission specification for a complete inventory, consolidation, DRY-refactor, enforcement, and DX overhaul of `./scripts/**/*.*`. Unlike generic placeholder templates (e.g. a hypothetical `full-repo-doctrine-enforcement-mission.prompt.md`), this prompt requires **no placeholder substitution** — it is already fully scoped to the scripts subsystem and can be dispatched as-is.

## Description

The `/scripts-mission` command drives an autonomous, evidence-driven transformation of `./scripts/**/*.*` from an organically accumulated collection of executables into a coherent, governed "Prismatic Automation Platform." It treats `scripts/` as a production-grade internal platform subsystem requiring explicit architecture, machine-readable metadata, stable public interfaces, tested reusable libraries, deterministic execution, Mix/`just`/Make/CI/git-hook integration, generated documentation, regression enforcement, observability, security controls, dependency validation, compatibility/deprecation policy, migration governance, and measurable completion criteria.

**Core Capabilities** (per the underlying prompt):
- Full canonical inventory of every tracked file under `scripts/` with a machine-readable registry (prompt §5)
- Duplicate-responsibility clustering, caller-graph construction, portability/reliability/security/documentation/test discovery analyses (prompt §6)
- Target architecture design with an explicit dependency direction (human/CI → `just`/Mix → domain implementation → shared libraries) (prompt §7-§8)
- Script metadata contract, shell/Elixir/Python runtime standards, standard CLI and exit-code contract (prompt §9-§13)
- Dynamic configuration, dependency management (`doctor`), destructive-operation policy, concurrency/locking/idempotency rules, observability wiring (prompt §14-§18)
- Layered test architecture: static validation, unit, contract, integration, golden, mutation/failure-path, portability tests (prompt §19)
- Performance budgeting, generated documentation architecture, DX tooling (`list`/`search`/`info`/`doctor`/`docs`/`validate`), Mix task surface, CI/CD and git-hook delegation (prompt §20-§25)
- Doctrine enforcement via `SCRIPT001`-`SCRIPT025` diagnostic classes with staged, ratcheted, expiring waivers (prompt §26)
- Bounded migration in Phases A-J, duplicate-consolidation rules, hardcoded-path remediation, generated-artifact policy, archiving of one-time scripts, security validation, and a fully evidence-backed final report (prompt §27-§38)

This command does **not** invent its own workflow independent of the prompt — every phase, gate, and deliverable below is traced to a specific section of `.aiad/prompts/scripts-consolidation-mission.prompt.md`, which remains the authoritative source when this specification and the prompt appear to diverge.

## Syntax

```bash
/scripts-mission [OPTIONS]

# Examples:
/scripts-mission
/scripts-mission --dry-run
/scripts-mission --phase C
/scripts-mission --scope scripts/commands/deploy/**
/scripts-mission --serial "single high-risk deployment script, sequential review required"
```

## Arguments

### Required
None. The underlying prompt is already fully scoped to `./scripts/**/*.*` — there is no positional target argument, unlike `/route-align`'s required `<route>`.

### Optional Flags
- `--dry-run` — Execute Phase A only (discovery, full inventory, duplicate-cluster analysis, target architecture proposal, staged migration plan per prompt §27 Phase A). No foundation, migration, or enforcement work is performed; nothing is committed beyond the inventory/architecture artifacts.
- `--phase <A|B|C|D|E|F|G|H|I|J>` — Resume execution starting at the named migration phase (prompt §27). Requires that evidence for all prior phases (registry, dependency graph, target architecture, mission ledger per §38) already exists in the working tree or a referenced prior session artifact; otherwise the command aborts and falls back to `--phase A`.
- `--scope <glob>` — Restrict inventory and migration to a subtree under `scripts/` (e.g. `scripts/commands/deploy/**`) for incremental runs. Cross-cutting analyses (duplicate clusters, caller graph, registry validation) still run repository-wide, since scope reduction must not hide cross-tree duplication (prompt §2.1, §6.2-§6.3).
- `--format <markdown|json>` — Output format for the final mission report (default: `markdown`, per prompt §37). `json` emits the same fields as machine-readable structured data.
- `--serial "<reason>"` — Bypass the mandatory parallel `Task`/`Agent` fanout for a stated, explicit reason (per `COMMAND_ORCHESTRATION_RUNTIME.md` §3, §6.4). Does not bypass any mission rule in the prompt itself (§2.5 "No bypasses" still applies in full).

There is intentionally **no** `--skip-tests` or `--force-green` style flag: the prompt's non-negotiable rules (§2.5 "No bypasses", §2.7 "Every claim must be reproducible") forbid shortcuts that would fabricate completion.

## Workflow Phases

### Phase 0: Context Load & Baseline Capture (prompt §3, §4, §39 steps 1-3)
1. Read, in priority order, `.claude/session-context/LATEST_SESSION.md`, `CLAUDE.md`, `AGENTS.md`, `.aiad/README.md`, `.claude/AGENT_REGISTRY.md`, `.claude/COMMAND_REGISTRY.md`, core enforcement protocols, `.aiad/policies/**/*.md`, `scripts/**/CLAUDE.md`/`AGENTS.md`/`README*`, `justfile`, `Makefile`, `mix.exs`, CI and git-hook definitions — only files that exist.
2. Capture git baseline: toplevel, current branch, HEAD, `git status --short`, `git diff --stat`, `git diff --name-only`.
3. Discover and run the repository's currently supported fast validation commands; record which exist, which pass, which fail, and whether failures predate this mission.
4. Create an SCTX-compliant session-context artifact recording the baseline.

### Phase A: Discovery & Architecture (prompt §27 Phase A, §5, §6, §39 steps 4-10)
1. Build the full canonical inventory of every tracked file under `scripts/` against the §5 field schema (path, language, visibility, lifecycle, owner, dependencies, destructive/idempotent flags, ci/hook/just/mix usage, confidence, etc.), stored in one canonical registry.
2. Perform the eight discovery analyses: file taxonomy (§6.1), duplicate-responsibility clustering (§6.2), caller graph (§6.3), environment/portability (§6.4), reliability (§6.5), security/secrets (§6.6), documentation (§6.7), test coverage (§6.8).
3. Design the target architecture (§7) and script metadata contract/registry schema (§9).
4. Produce the staged migration order. No broad rewrites yet — this phase delivers inventory and design only.

### Phase B: Foundation (prompt §27 Phase B, §10-§13, §19.1-§19.2)
1. Implement the canonical shell bootstrap (`scripts/lib/shell/bootstrap.sh` and sourceable libraries: paths, log, output, errors, dependencies, platform, process, filesystem, git, network, retry, locking, confirmation, telemetry, cleanup).
2. Establish the Elixir (`.exs` classification and Mix-task migration) and Python script standards.
3. Implement the registry validator, command discovery, `doctor`, and the standard CLI/exit-code contract (§13).
4. Stand up static validation and unit-test scaffolding for shared libraries.

### Phase C: High-Value Entry Points (prompt §27 Phase C)
Migrate first, to establish the pattern: quality gates, script validation, documentation generation, and the most common developer workflows.

### Phase D: CI and Hooks (prompt §27 Phase D, §24-§25)
Remove duplicated CI/hook implementation; CI and git hooks delegate to canonical commands instead of reimplementing command sequences.

### Phase E: Deployment and Recovery (prompt §27 Phase E, §16-§17)
Consolidate deployment, verification, rollback, and disaster-recovery scripts with maximum caution: preflight validation, dry-run support, audit logging, and tests are mandatory before any of these paths are considered migrated.

### Phase F: Domain Tools (prompt §27 Phase F)
Migrate domain-specific scripts without forcing false uniformity onto genuinely distinct responsibilities.

### Phase G: Generators and Remediation Scripts (prompt §27 Phase G, §31)
Classify each generator/remediation/one-time script as maintained, one-time, archived, or removed; prevent accidental re-execution of one-time scripts.

### Phase H: Deprecation Shims (prompt §27 Phase H, §2.4)
Add compatibility shims only where old script paths are still materially used by real callers — each shim carries a deprecation warning, a target removal milestone, and a test proving delegation to the canonical implementation.

### Phase I: Documentation and Enforcement (prompt §27 Phase I, §21, §26)
1. Generate the documentation set: `scripts/README.md`, `docs/automation/ARCHITECTURE.md`, `COMMAND_REFERENCE.md`, `CONTRIBUTING.md`, `TESTING.md`, `SECURITY.md`, `MIGRATION.md`, `TROUBLESHOOTING.md`, `DEPRECATIONS.md`, `OWNERSHIP.md`.
2. Enable the `SCRIPT001`-`SCRIPT025` doctrine diagnostic classes with staged enforcement (inventory → classify → remediate critical → explicit temporary waivers with owner/rationale/reference/expiry → ratchet down → block new regressions).

### Phase J: Final Cleanup (prompt §27 Phase J, §34)
Remove dead duplicates, stale generated files, obsolete aliases, hardcoded paths, parallel libraries, and temporary migration artifacts; run the full validation matrix (§34); produce the Required Final Response (§37).

**Execution discipline across all phases** (prompt §38): maintain a live mission ledger per batch (scope, findings, decisions, files changed, tests run, results, regressions, remaining work, next batch); re-read the diff after every batch; do not let scope drift into unrelated application features, though modifying adjacent Mix/`just`/Makefile/CI/hook/doctrine/documentation files to integrate scripts correctly is explicitly in scope (§38).

## Quality Gates

Traced directly to the prompt's own §36 Completion Criteria — this command does not invent gates beyond what the prompt already requires.

### Inventory & Evidence
- ✅ Every tracked `scripts/**/*.*` file is inventoried; every public entry point is classified
- ✅ Every stable command has an owner, metadata, documentation, and tests appropriate to its risk level
- ✅ No script is classified as dead on absence-of-caller evidence alone (§2.1) — stronger evidence and a recorded confidence level are required

### Architecture & DRY
- ✅ A canonical command interface exists; dependency direction is documented and enforced
- ✅ Shared runtime libraries are consolidated; no unexplained parallel "common"/"helper"/"framework_final"-style frameworks remain
- ✅ No circular orchestration (e.g. `just -> shell -> mix -> shell -> just`)
- ✅ Duplicate-responsibility clusters were resolved or explicitly justified; CI/hooks/docs do not duplicate script implementation or generated data

### Portability & Reliability
- ✅ No maintained script contains hardcoded personal repository paths (§29); working-directory assumptions are eliminated or made explicit; supported platforms are declared
- ✅ Failures propagate correctly; public scripts have standardized exit behavior; network operations have timeouts; retry loops have budgets; temp files are safe; cleanup/signals are handled; destructive commands have safeguards; production is never an implicit default target

### Testing & Enforcement
- ✅ Shared shell libraries are unit-tested; public stable commands have contract tests (help, invalid-arg, dependency, JSON, dry-run, exit-code); critical workflows have integration tests; failure paths and generated-doc/registry drift are tested
- ✅ New unmanaged scripts, hardcoded personal paths, undocumented stable commands, duplicate command IDs, and dangerous destructive scripts all fail validation; shared-library changes trigger affected tests; waivers are scoped, owned, and expire

### Documentation & Validation
- ✅ `scripts/README.md`, architecture docs, generated command reference, contributor instructions, root navigation docs, and deprecated-path documentation are current
- ✅ Formatting passes for changed files; compilation passes for affected Elixir code; static script validation passes; script test suites pass; relevant doctrine gates pass; generated artifacts are clean; final `git diff --check` passes; the final report is evidence-backed (no fabricated coverage numbers, per §2.7 and §34)

### AIAD Doctrine Compliance
Report each of the 24 pillars (3NL, NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL, DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE, CZE, BURL, CDUP, TEAM, SCTX, FAST) as `PASS`, `PASS WITH EXPLICIT WAIVER`, `NOT APPLICABLE`, or `FAIL` with evidence — this is the prompt's own §37 "Final doctrine verdict" requirement, not an additional gate.

## Output Structure

Mirrors the prompt's §37 Required Final Response Format verbatim.

### Mission Result
```yaml
mission_result: "COMPLETE"   # | "COMPLETE WITH EXPLICIT WAIVERS" | "PARTIALLY COMPLETE DUE TO PROVEN EXTERNAL BLOCKER"
```
`COMPLETE` must not be reported while mandatory gates remain unresolved.

### Baseline
```yaml
baseline:
  branch: "fix/osint-meili-gittrees-discovery"
  commit: "4788e82151..."
  initial_dirty_state: "8 files modified, 2 untracked (see git status --short)"
  pre_existing_failures:
    - "mix check.doctrines: 5349 ZERO bare-rescue baseline violations (grandfathered, tracked in .aiad/baselines/zero-bare-rescue.count)"
```

### Inventory Summary
```yaml
inventory_summary:
  total_files_by_language: { bash: 0, elixir: 0, python: 0, other: 0 }   # generated, not hand-counted
  public_entry_points: 0
  internal_libraries: 0
  deprecated: 0
  archived: 0
  removed: 0
  duplicate_clusters_resolved: 0
```

### Architecture Delivered
Describes the canonical interface, registry, shared libraries, dependency direction, and enforcement mechanism actually implemented.

### Files Changed
Grouped by: runtime, tests, CI/hooks, docs, governance, migrations.

### Validation Evidence
For every command executed: command, result, duration, relevant summary (§34 matrix: `mix format --check-formatted`, `mix compile --warnings-as-errors`, `mix credo --strict`, `mix test`, `mix check.doctrines`, `mix quality.gates.check`, `shellcheck`, `shfmt -d`, `bash -n`, script unit/contract tests, generated-docs drift, registry schema validation, broken-reference validation).

### Remaining Risks
Concrete risks only — no generic "future improvements" language.

### Waivers
For each: exact rule, exact path, owner, rationale, expiry, tracking reference. No blanket waivers.

### Migration Map
Old command paths mapped to their canonical replacements.

### Final Doctrine Verdict
Per-pillar `PASS` / `PASS WITH EXPLICIT WAIVER` / `NOT APPLICABLE` / `FAIL` with evidence.

## Error Handling

### Common Error Scenarios
- **Dirty or conflicting baseline** — Uncommitted, unrelated user changes exist in `scripts/**` or adjacent integration files; the mission must preserve them and make surgical edits rather than reverting (prompt §2.6)
- **Ambiguous duplicate cluster** — Two or more scripts appear to duplicate responsibility but callers, behavior, or evidence are insufficient to select a canonical implementation confidently (§2.1, §28)
- **Missing repository-native validation tooling** — `shellcheck`, `shfmt`, or expected `mix`/`just` tasks are not installed or discoverable; the mission records this as a gap rather than silently skipping the check (§4, §19.1)
- **Pre-existing failing baseline** — `mix check.doctrines`, `mix credo --strict`, or `mix test` already fail before this mission touches anything (e.g. the platform's known 5,349 ZERO bare-rescue baseline violations); these must be separated from mission-introduced regressions, never hidden inside a "fixed" baseline count (§2.7, §34)
- **`ORCHESTRATION_MIN_NOT_MET`** — Fewer than `min_agents` (6) score above threshold for parallel fanout; abort and surface registry/health diagnostics per `COMMAND_ORCHESTRATION_RUNTIME.md` §7
- **Destructive-path ambiguity** — A script's risk classification (`read_only` .. `irreversible`) cannot be determined with confidence; treat as the higher-risk classification until proven otherwise (§16)

### Recovery Procedures
- Record every discrepancy (missing tool, ambiguous cluster, pre-existing failure) explicitly in the mission ledger (§38) rather than silently proceeding
- For a genuine external blocker, report `PARTIALLY COMPLETE DUE TO PROVEN EXTERNAL BLOCKER` with the specific blocking evidence — never `COMPLETE`
- Where a doctrine is missing, inconsistently documented, or incompletely enforced, do not silently weaken the mission — record the discrepancy and repair the governance path where it falls within scope (§0)

## Integration Points

### Mix Tasks
- `mix compile --warnings-as-errors`, `mix format --check-formatted`, `mix credo --strict`, `mix test` — baseline and final validation (§4, §34)
- `mix check.doctrines`, `mix quality.gates.check` — doctrine and quality-gate validation (§4, §26, §34)
- `mix scripts.list`, `mix scripts.validate`, `mix scripts.docs`, `mix scripts.graph`, `mix scripts.doctor`, `mix scripts.test` — potential canonical Mix task surface for Elixir-aware script governance, justified only where they inspect umbrella configuration, use application modules, or generate structured data (§23)

### `just` / Make / CI / Hooks
- `just scripts-list`, `scripts-doctor`, `scripts-check`, `scripts-test`, `scripts-docs` — human-friendly recipes that delegate to canonical commands, never reimplementing logic (§22)
- `Make` retained only as a compatibility/external-tooling bridge where still justified (§8, §23)
- CI (GitHub Actions / GitLab CI) invokes canonical gates rather than duplicating command sequences across the two systems (§24)
- Git hooks (`.githooks/pre-commit.d/`, pre-push) call canonical validators; pre-commit stays fast/deterministic, heavier tests move to pre-push (§25)

### AIAD Ecosystem
- **Doctrine engine** — new `SCRIPT001`-`SCRIPT025` diagnostic classes feed `mix check.doctrines` (§26)
- **Session context** — mission baseline and ledger stored per SCTX conventions in `.claude/session-context/`
- **Agent registry** — `.aiad/agents/registry.jsonl` supplies the candidate pool for the mandatory parallel fanout

## Security Considerations

Traced to the prompt's §32 Security Validation and §6.6 Security and Secrets Analysis:
- **Curl/wget-pipe-shell** — detect and remediate `curl | sh`, `wget | sh`, and other unverified-download-then-execute patterns
- **Missing integrity checks** — unverified binary downloads without checksum/signature verification
- **Weakened transport security** — disabled or insecure TLS verification flags
- **Secret exposure** — secrets printed to logs, passed as CLI arguments, or persisted in insecure temp files; preflight summaries must never print secret values (§16)
- **Unsafe execution primitives** — unsafe `eval`, unsafe `xargs`, unsafe `find -exec sh`, command injection through untrusted input
- **Destructive-path safety** — bare `rm -rf`, path traversal, world-writable files, dangerous recursive deletion, direct destructive database commands, Docker socket access, root execution
- **Production-default risk** — production must never be the implicit target of any command; risky operations require explicit environment/target, dry-run, preflight validation, and target-aware confirmation phrases (not a bare `y/N` prompt) for high-risk operations (§16)
- Each finding must have reachability proven, severity assessed, remediation applied, and a regression test added (§32) — no alarmist unreviewed false positives

## Performance Impact

- **This is one of the largest, most expensive missions defined in the platform.** Realistic wall-clock time is **hours to multiple days**, not a fast command invocation — it is comparable in scope to `/archer-supreme`-class impossible missions, which is why it shares that class's 6-12 agent fanout range.
- **Analysis time (Phase A alone)** — 30min-several hours depending on `scripts/` file count and duplicate-cluster complexity
- **Full mission (Phases A-J)** — 8h to 5 days across multiple sessions for a repository of this platform's scale; `--dry-run` and `--phase` exist specifically to make partial, resumable runs tractable
- **Runtime impact on the platform itself** — none during discovery/analysis; deployment/rollback consolidation work (Phase E) must be validated in non-production contexts before any production script is touched
- **Fast-path budgets are still mandatory even though the mission is slow** — pre-commit hooks and `doctor`/fast-validation commands delivered by this mission must themselves stay fast (§20); the mission's own duration must never be used to justify slow fast-paths

## Related Commands

- `/route-align` — Sibling command-spec template this specification structurally mirrors; route topology alignment rather than scripts governance
- `/quality-enforce` — Systematic technical-debt (QDP) elimination; overlaps with this mission's Phase I doctrine-enforcement goals but is not scripts-specific
- `/scripts-discover` — Lighter-weight AI-powered script discovery/execution command (existing, 3-6 agent fanout); useful before or independently of a full `/scripts-mission` run
- `/fix` — Targeted bug resolution with regression tests; appropriate for isolated script defects that don't warrant a full mission
- `/architect` — Strategic architecture decisions; consulted during Phase A target-architecture design for cross-cutting decisions beyond scripts
- `/test` — Test generation; used within Phases B-J for shared-library, contract, and integration test creation
- **Note**: `.aiad/commands/doctrine-mission.md` does not exist in this repository as of this writing; no reference could be verified against it.

## Examples

### Full Autonomous Mission
```bash
/scripts-mission
# Runs Phase 0 through Phase J end-to-end across as many sessions as required.
# Reports COMPLETE / COMPLETE WITH EXPLICIT WAIVERS / PARTIALLY COMPLETE per §37.
```

### Discovery-Only Pass
```bash
/scripts-mission --dry-run
# Produces the full inventory, duplicate-cluster report, caller graph, and target
# architecture proposal (Phase A) without touching any implementation files.
```

### Resuming a Later Phase
```bash
/scripts-mission --phase E
# Resumes at deployment/rollback/disaster-recovery consolidation, assuming Phases
# A-D already have committed registry, foundation, and CI/hook-delegation evidence.
```

### Scoped Incremental Run
```bash
/scripts-mission --scope scripts/commands/quality/**
# Restricts migration to the quality-gate command family while still running
# repository-wide duplicate-cluster and caller-graph analysis for correctness.
```

## Best Practices

1. **Never skip Phase A.** Establishing the registry, taxonomy, and target architecture before any migration is a non-negotiable rule of the underlying prompt (§2.2), not an optional convenience.
2. **Treat "no caller found" as weak evidence, not proof of dead code** — an operator-only entry point can have zero repository callers (§2.1).
3. **Prefer `--dry-run` first on unfamiliar or large `scripts/` trees** to obtain the inventory and architecture proposal before committing to a multi-day migration.
4. **Never consolidate duplicates by picking the newest or longest file** — select the canonical implementation by actual behavior and caller evidence (§28).
5. **Keep destructive-path work (Phase E) maximally conservative** — preflight, dry-run, audit, and tests are mandatory, not aspirational, before any deployment/rollback script is considered migrated.
6. **Record every waiver with an owner, rationale, and expiry** — a blanket or permanent waiver is a mission failure, not a completion shortcut (§26, §36).
7. **Re-run the full §34 validation matrix before reporting `COMPLETE`** — file creation, plausible documentation, or grep output are explicitly insufficient evidence of completion (§0).
8. **Respect the mandatory parallel fanout** — this mission's 6-12 agent range exists because sequential single-agent execution cannot realistically cover inventory, architecture, migration, testing, documentation, and enforcement tracks within a usable timeframe.

---

**Version**: 1.0.0
**Created**: 2026-07-13
**Authority**: COORDINATOR
**Domain**: developer_experience
**Agent**: scripts-mission-orchestrator
