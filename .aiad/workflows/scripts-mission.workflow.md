# Scripts Mission Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** — Achieve a coherent, enforced, evidence-driven Prismatic Automation Platform out of `./scripts/**/*.*`
**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Scripts Mission
**Version**: 1.0.0
**Classification**: Automation Subsystem Consolidation Operations
**Domain**: `scripts/**/*.*` — shell, Elixir (`.exs`), Python automation, Mix/`just`/Make/CI/git-hook integration
**Authority**: Scripts Consolidation Command
**Created**: 2026-07-13
**Source**: `.aiad/prompts/scripts-consolidation-mission.prompt.md` (39-section mission prompt, section 27 ten-phase migration strategy)

## Workflow Specification

```yaml
workflow-spec:
  id: "scripts-mission"
  name: "Scripts Mission"
  version: "1.0.0"
  description: "Evidence-driven, staged consolidation of ./scripts/**/*.* into one discoverable command surface, one metadata model, one canonical runtime bootstrap per language, one enforcement architecture, and one migration/deprecation policy — executed across ten bounded phases (A-J)"

  agents:
    coordinator: "scripts-consolidation-orchestrator"
    minimum_support:
      - "devops-operations-engineer"
      - "refactoring-coordinator"
      - "qa-testing-specialist"
      - "cicd-tooling-specialist"
    optional_specialists:
      - "security-audit-specialist"
      - "doc-specialist"
      - "quality-gates-specialist"
      - "deployment-rollback-specialist"
      - "dependency-optimization-specialist"
      - "technical-debt-reduction-specialist"
      - "code-consolidation-specialist"

  commands:
    primary:
      - "scripts-mission"
      - "scripts-discover"
    integration:
      - "/coordinate"
      - "/test"
      - "/fix"
      - "/quality"
      - "/tech-debt"

  phases:
    - id: "phase_a_discovery_and_architecture"
      name: "Phase A: Discovery and Architecture"
      duration: "estimated 2-4h (evidence gathering, no rewrites)"
      entry_criteria:
        - mission_context_loaded
        - git_baseline_captured
      exit_criteria:
        - full_inventory_complete
        - registry_schema_drafted
        - dependency_and_caller_graph_complete
        - duplicate_clusters_identified
        - risk_classification_complete
        - target_architecture_drafted
        - migration_order_defined

    - id: "phase_b_foundation"
      name: "Phase B: Foundation"
      duration: "estimated 3-6h"
      entry_criteria:
        - target_architecture_drafted
        - migration_order_defined
      exit_criteria:
        - canonical_shell_bootstrap_implemented
        - shared_libraries_implemented
        - registry_validator_implemented
        - command_discovery_implemented
        - doctor_command_implemented
        - output_and_exit_code_standards_documented
        - script_test_framework_ready

    - id: "phase_c_high_value_entry_points"
      name: "Phase C: High-Value Entry Points"
      duration: "estimated 4-8h"
      entry_criteria:
        - foundation_ready
      exit_criteria:
        - quality_gates_scripts_migrated
        - script_validation_migrated
        - documentation_generation_migrated
        - common_developer_workflows_migrated
        - migration_pattern_established

    - id: "phase_d_ci_and_hooks"
      name: "Phase D: CI and Hooks"
      duration: "estimated 2-4h"
      entry_criteria:
        - migration_pattern_established
      exit_criteria:
        - ci_definitions_delegate_to_canonical_commands
        - git_hooks_delegate_to_canonical_validators
        - duplicated_ci_hook_implementation_removed

    - id: "phase_e_deployment_and_recovery"
      name: "Phase E: Deployment and Recovery"
      duration: "estimated 6-12h (maximum caution)"
      entry_criteria:
        - ci_and_hooks_migrated
      exit_criteria:
        - deployment_scripts_consolidated
        - rollback_scripts_consolidated
        - disaster_recovery_scripts_consolidated
        - emergency_operations_consolidated
        - preflight_dry_run_audit_and_tests_present

    - id: "phase_f_domain_tools"
      name: "Phase F: Domain Tools"
      duration: "estimated 4-8h"
      entry_criteria:
        - deployment_and_recovery_consolidated
      exit_criteria:
        - domain_specific_scripts_migrated
        - false_uniformity_avoided_and_documented

    - id: "phase_g_generators_and_remediation"
      name: "Phase G: Generators and Remediation Scripts"
      duration: "estimated 2-4h"
      entry_criteria:
        - domain_tools_migrated
      exit_criteria:
        - generators_and_remediation_scripts_classified
        - one_time_scripts_archived_or_removed

    - id: "phase_h_deprecation_shims"
      name: "Phase H: Deprecation Shims"
      duration: "estimated 2-3h"
      entry_criteria:
        - generators_and_remediation_classified
      exit_criteria:
        - shims_added_only_where_callers_require_them
        - shim_delegation_tested
        - deprecation_documented_with_removal_milestone

    - id: "phase_i_documentation_and_enforcement"
      name: "Phase I: Documentation and Enforcement"
      duration: "estimated 3-5h"
      entry_criteria:
        - deprecation_shims_in_place
      exit_criteria:
        - documentation_generated_from_registry
        - root_navigation_docs_updated
        - doctrine_gates_enabled

    - id: "phase_j_final_cleanup"
      name: "Phase J: Final Cleanup"
      duration: "estimated 2-4h"
      entry_criteria:
        - documentation_and_enforcement_complete
      exit_criteria:
        - dead_duplicates_removed
        - stale_generated_files_removed
        - obsolete_aliases_removed
        - hardcoded_paths_removed
        - parallel_libraries_removed
        - temporary_migration_artifacts_removed

  triggers:
    - type: "command"
      commands: ["scripts-mission", "scripts-discover"]
    - type: "flag"
      flags: ["--scripts-drift-detected", "--scripts-consolidation-requested"]
    - type: "event"
      events: ["scripts_registry_missing", "scripts_doctrine_violation", "duplicate_script_responsibility_detected"]

  success_criteria:
    inventory_complete: "100% of tracked scripts/**/*.* files"
    architecture_delivered: true
    portability_clean: "zero hardcoded personal/machine-specific paths in maintained scripts"
    reliability_hardened: true
    dry_resolved: "duplicate clusters resolved or explicitly justified"
    testing_layered: "unit + contract + integration + failure-path coverage for stable commands"
    enforcement_active: "mix check.doctrines SCRIPT001-SCRIPT025 classes wired"
    documentation_current: true
    zero_regressions: true
```

## Overview

The Scripts Mission Workflow governs the systematic transformation of `./scripts/**/*.*` from an organically accumulated collection of shell, Elixir, and Python executables into a coherent **Prismatic Automation Platform** — one discoverable command surface, one canonical metadata model, one canonical runtime bootstrap per language, one dependency-direction rule for Mix/`just`/Make/CI/git-hooks, and one enforcement architecture that fails builds on regression rather than blessing a permanent baseline.

This workflow is the structural sibling of `route-alignment.workflow.md`, but instead of Phoenix route topology it harmonizes automation topology, and instead of route-align's ten intake-to-execution phases it is organized around the ten bounded migration phases defined in section 27 of `.aiad/prompts/scripts-consolidation-mission.prompt.md`: **Phase A** (Discovery and architecture) through **Phase J** (Final cleanup).

### Key Features

- **📋 Evidence Before Modification** — full inventory, caller graphs, and duplicate-cluster analysis precede any rewrite (mission section 2.1, 2.2)
- **🚫 No Blind Mass Rewrite** — contracts (taxonomy, metadata schema, runtime standard, test strategy) are established in Phase A/B before Phase C-J migrate anything (mission section 2.2)
- **🔁 Recurring Phase Checkpoint** — after *every* phase, without exception: focused tests, script validation, affected doctrine gates, diff inspection, migration-log update, evidence-based reassessment of the next phase (mission section 27, closing paragraph)
- **🛡️ Staged Enforcement** — new `SCRIPT001`-`SCRIPT025` doctrine classes are ratcheted in, not dumped as an unmanaged wall of failures (mission section 26)
- **📊 Machine-Generated Truth** — registry, command index, docs tables, and final statistics are all generated from the canonical registry, never hand-maintained (mission section 2.7, section 9)

---

## Phase A: Discovery and Architecture

### Purpose

Deliver the evidence base and target architecture — inventory, registry schema, dependency graph, duplicate clusters, risk classification, target architecture, migration order — **without** performing broad rewrites (mission section 27, Phase A definition).

### Actions

#### Full Inventory (mission section 5)

Build the canonical inventory of every tracked file under `scripts/`, capturing at minimum the fields defined in the mission's inventory schema: `path`, `basename`, `extension`, `language`, `executable`, `tracked`, `symlink`, `size_bytes`, `line_count`, `shebang`, `public_entrypoint`, `visibility`, `domain`, `category`, `lifecycle`, `owner`, `description`, `canonical_command`, `aliases`, `callers`, `calls`, `sources_libraries`, `external_dependencies`, `environment_variables`, `config_files`, `input_files`, `output_files`, `network_access`, `secret_access`, `database_access`, `container_access`, `privilege_requirement`, `destructive`, `idempotent`, `interactive`, `ci_usage`, `hook_usage`, `just_usage`, `make_usage`, `mix_usage`, `documentation_refs`, `test_refs`, `platforms`, `timeout_policy`, `retry_policy`, `logging_mode`, `structured_output`, `exit_code_contract`, `last_git_change`, `confidence`, `notes`.

Use a hybrid approach (mission section 5): explicit per-script metadata for public/sensitive commands, statically inferred metadata where reliable, centrally maintained exceptions where necessary, and validation that rejects unknown or inconsistent states. Store the canonical registry at a repository-conventional path (e.g. `scripts/registry.yml`, `.aiad/registries/scripts.yml`) — choose exactly one source of truth; generate secondary formats, never hand-maintain duplicates.

#### Discovery Analyses (mission section 6)

Perform and persist all eight structured discovery analyses:

1. **File taxonomy** (6.1) — derive coherent domains (bootstrap, quality, testing, deployment, disaster recovery, OSINT, AIAD, documentation, code generation, remediation, legacy, internal libraries, etc.) from the repository's actual usage, not from preserving meaningless historical folder boundaries.
2. **Duplicate responsibility analysis** (6.2) — detect duplicate basenames, near-identical filenames, multiple deployment orchestrators, multiple emergency rollback paths, multiple quality runners, repeated root resolution / color-logging / cleanup-trap / confirmation-prompt / Docker-Fly-Kubernetes-wrapper / JSON-output / retry-loop / port-check code, and equivalent Elixir/shell scripts performing the same transformation. Use normalized hashes, token similarity, AST-aware comparison where feasible, and semantic review.
3. **Caller graph** (6.3) — script-to-script, Mix-to-script, `just`-to-script, Make-to-script, CI-to-script, hook-to-script, and docs-to-script edges. Detect missing targets, cycles, undocumented entry points, wrapper chains, dead aliases, reversed abstractions, and gate bypasses.
4. **Environment/portability analysis** (6.4) — hardcoded `/Users/...` or `/home/...` paths, repository-specific usernames, hardcoded worktrees, GNU/BSD incompatibilities, macOS-only/Linux-only commands, implicit CWD assumptions, `sed -i`/`readlink -f` incompatibilities, root-privilege assumptions, secrets in env or args.
5. **Reliability analysis** (6.5) — missing strict mode, unsafe globbing/`eval`/`xargs`/`find -exec sh`, bare `rm -rf`, missing cleanup traps, swallowed exit statuses, retries without budgets, network calls without timeouts, untested rollback paths, help-vs-implementation divergence.
6. **Security and secrets analysis** (6.6) — secrets in logs or CLI args, curl-pipe-shell, unverified downloads, missing checksum/signature checks, insecure TLS flags, accidental production defaults, unsafe database resets.
7. **Documentation analysis** (6.7) — undocumented public scripts, stale usage examples, obsolete-path references, hand-written statistics that should be generated.
8. **Test analysis** (6.8) — existing script tests, test frameworks in use, fixture patterns, missing shared-library coverage, missing contract/failure-path tests, flaky tests.

Do not classify a script as dead merely because repository search finds no caller (mission section 2.1) — it may be an operator entry point; require stronger evidence and record confidence explicitly.

#### Target Architecture Draft (mission section 7)

Design the target tree (`bin/`, `lib/{shell,elixir,python}/`, `commands/`, `internal/`, `migrations/`, `tests/{unit,contract,integration,fixtures,support}/`, `schemas/`, `registry.yml`, `generated/`) as an architectural example, not a mandatory layout. Every proposed file move must improve ownership, discoverability, encapsulation, testing, security, or lifecycle governance — never move files merely to produce a prettier tree.

### Decision Point / Recurring Checkpoint (applies after Phase A, as after every phase)

Per mission section 27's closing paragraph, before declaring Phase A exit criteria met: run the focused tests available at this stage (there is no runtime code yet, so this means validating that inventory/registry-draft artifacts parse and are internally consistent), run script validation (registry schema lint against the drafted schema), run the affected doctrine gates (`mix check.doctrines --fast` scoped to `scripts/` if it already recognizes the domain, otherwise record as not-yet-applicable), inspect the diff (Phase A should touch **no runtime scripts** — only new inventory/registry/report artifacts — any unexpected runtime diff is a red flag), update the migration log (mission section 38 ledger: `batch`, `scope`, `findings`, `decisions`, `files_changed`, `tests_run`, `results`, `regressions`, `remaining`, `next_batch`), and reassess Phase B's scope based on what the duplicate-cluster and caller-graph evidence actually showed (a cluster with high risk/low confidence should shrink Phase B's foundation scope or add an explicit spike).

### Validation Checkpoints (mission section 34 matrix, Phase A subset)

- Registry schema validation (draft schema self-validates; no scripts reference it yet)
- Broken-reference validation (documentation-to-script references inventoried, not yet fixed)
- `bash -n` as a read-only sanity pass over discovered shell scripts (discovery only, no edits)
- No `mix format` / `mix compile` / `mix credo` / `mix test` obligations yet unless Phase A produces Elixir-side inventory tooling — if it does, that tooling itself must pass the full Elixir gate

### Worked Example — Duplicate Cluster Shape (mission section 6.2)

```yaml
cluster_id: deploy-orchestrators-001
responsibility: "Deploy the production release through validated pipeline"
members:
  - scripts/deploy.sh
  - scripts/deploy-production.sh
  - scripts/deploy_final.sh
similarity: 0.87
canonical_candidate: scripts/deploy-production.sh
migration_strategy: "extract shared preflight/rollback logic to lib/shell; retire deploy.sh and deploy_final.sh behind a deprecation shim"
risk: "high — production mutation path"
evidence: "AST-similarity 0.87; identical Fly.io release commands; deploy.sh last modified 14 months ago with no CI caller; deploy_final.sh referenced only in docs/automation/MIGRATION.md"
```

### Quality Gates

- [ ] Every tracked file under `scripts/` appears in the inventory
- [ ] All eight discovery analyses (6.1-6.8) produced and persisted
- [ ] Duplicate clusters include canonical_candidate, migration_strategy, risk, and evidence
- [ ] Target architecture justifies every proposed move against ownership/discoverability/encapsulation/testing/security/lifecycle
- [ ] Migration order is evidence-ranked, not assumed

### Error Handling

- **Ambiguous "dead" classification** → require a second evidence source (git blame recency, CI log grep, operator interview) before marking dead
- **Duplicate cluster with unclear canonical candidate** → do not select by "longest" or "newest" file (mission section 28); escalate for explicit behavioral comparison
- **No canonical taxonomy fits** → derive a new domain category from actual usage rather than forcing a mismatched historical bucket

---

## Phase B: Foundation

### Purpose

Implement the canonical bootstrap, shared libraries, registry validator, command discovery, `doctor`, output/exit-code standards, and test framework — the substrate every later phase migrates onto (mission section 27, Phase B definition).

### Actions

#### Shell Runtime Standard (mission section 10)

Converge all maintained Bash entry points on one canonical bootstrap. The mission's own reference shape:

```bash
#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_SOURCE="${BASH_SOURCE[0]}"
SCRIPT_DIR="$(cd -- "$(dirname -- "$SCRIPT_SOURCE")" && pwd -P)"
REPO_ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null || true)"

if [[ -z "$REPO_ROOT" ]]; then
  printf 'error: unable to resolve repository root\n' >&2
  exit 3
fi

# shellcheck source=...
source "$REPO_ROOT/scripts/lib/shell/bootstrap.sh"
```

The bootstrap must provide: repository root resolution, safe strict mode, error traps, cleanup registration, predictable locale, color policy, TTY detection, structured output mode, verbosity, dependency checks, platform detection, temporary directories, lock management, timeout helpers, retry budgets, dry-run semantics, command execution wrappers, secret redaction, telemetry hooks, and standard exit codes. Sourceable libraries must never exit the caller unexpectedly, change directories globally, mutate shell options without restoration, print during import, parse CLI args during import, or perform network calls during import (mission section 10, closing constraints).

#### Script Metadata Contract (mission section 9)

Every public script gets machine-readable metadata, following the mission's conceptual shape:

```yaml
id: deploy.production
path: scripts/commands/deploy/production.sh
summary: Deploy the production release through the canonical validated pipeline.
visibility: public
lifecycle: stable
owner: platform-infrastructure
platforms:
  - linux
destructive: true
requires_confirmation: true
supports_dry_run: true
requires_clean_git: true
dependencies:
  commands:
    - git
    - docker
    - flyctl
  env:
    - PRISMATIC_ENV
outputs:
  human: true
  json: true
exit_codes:
  0: success
  2: usage_error
  3: dependency_error
  4: validation_error
  5: execution_error
  6: rollback_error
```

Validate uniqueness of IDs and canonical commands, valid paths, lifecycle values, required owners, destructive controls, dependency declarations, documentation links, test requirements, aliases, and deprecation data. Generate — never hand-maintain — the command index, markdown reference, shell completion, JSON registry, dependency report, and lifecycle report (mission section 9, closing).

#### Standard CLI Contract and Exit Codes (mission section 13)

Implement the common option surface (`-h/--help`, `--version`, `--verbose`, `--quiet`, `--json`, `--no-color`, `--dry-run`, `--check`, `--force`, `--yes`, `--timeout`) only where a command can actually support it, and the standard exit-code categories:

```text
0   success
2   usage error
3   missing dependency or unsupported platform
4   validation or precondition failure
5   execution failure
6   partial failure
7   rollback or recovery failure
8   policy rejection
9   timeout
10  lock conflict
```

#### Dependency Discovery — `doctor` (mission section 15)

Implement `./scripts/prismatic doctor` (or the canonical discovered equivalent) supporting human and JSON output, version checks, optional-vs-required dependency distinction, platform-specific remediation, and zero secret values in output. Keep installation helpers separate from validation.

#### Test Framework (mission section 19.1-19.2)

Stand up static validation (shellcheck, shfmt, `bash -n`, registry/metadata schema validation) and unit tests for the shared libraries (path resolution, logging, JSON output, redaction, retries, timeouts, locking, platform detection, dependency checks, confirmation, cleanup traps, error propagation) before any command migration begins.

### Decision Point / Recurring Checkpoint

After Phase B: run the new script unit tests against every shared library function before anything depends on them; run script validation (`shellcheck`, `shfmt -d`, `bash -n`) across the new `lib/shell/*.sh` and any `doctor`/registry-validator Elixir modules; run the affected doctrine gates (`mix compile --warnings-as-errors`, `mix credo --strict`, `mix format --check-formatted` if any Elixir landed, plus the newly-defined `SCRIPT004`/`SCRIPT006`/`SCRIPT007` classes in staged/advisory mode); inspect the diff to confirm Phase B touched only foundation files (`lib/shell/*`, `lib/elixir/*`, registry schema, doctor, test harness) and migrated zero existing commands yet; update the migration ledger with which shared-library functions are now considered stable contracts; reassess Phase C's entry-point selection using the duplicate-cluster risk scores from Phase A — start with the lowest-risk, highest-caller-count cluster.

### Validation Checkpoints (section 34 subset)

- `shellcheck` and `shfmt -d` on every new `lib/shell/*.sh` file
- `bash -n` on the bootstrap and every sourceable library
- `mix format --check-formatted`, `mix compile --warnings-as-errors`, `mix credo --strict` for any Elixir-side registry validator / `doctor` module
- Script unit tests for shared libraries (new; must all pass, none skipped)
- Registry schema validation (the schema itself, plus a fixture instance)

### Quality Gates

- [ ] Bootstrap resolves repository root safely and fails closed (`exit 3`) when it cannot
- [ ] No sourceable library exits the caller, changes directory globally, or performs I/O during import
- [ ] Every defined exit code is documented and has at least one test asserting it
- [ ] `doctor` never prints a secret value
- [ ] Registry schema rejects an intentionally malformed fixture (negative test)

### Error Handling

- **Bootstrap breaks an existing sourced script** → keep entrypoint bootstrap, pure libraries, and command implementations strictly separated per section 10; do not let a "convenience" global option change break silent callers
- **`doctor` requires privileged install** → never auto-install; only validate and report remediation
- **Registry schema too strict for legitimate edge case** → extend the schema deliberately with a documented exception, not a silent bypass

---

## Phase C: High-Value Entry Points

### Purpose

Migrate first the commands that establish the pattern for everything after: quality gates, script validation, documentation generation, and common developer workflows (mission section 27, Phase C definition).

### Actions

#### Select and Migrate Pattern-Setting Commands

Choose the highest-value, evidence-ranked entry points from Phase A's caller graph and duplicate-cluster analysis — typically the quality-gate runner, the script/registry validator itself, the documentation generator, and the most-invoked developer workflow scripts. Migrate each onto the Phase B bootstrap and metadata contract, assign canonical command IDs (mission section 28: `quality.check`, `docs.generate`, not `quality-final.sh`), and add contract tests before declaring the migration done (mission section 19.3): help contract, invalid-argument contract, dependency contract, JSON-output contract where supported, dry-run contract where supported, exit-code contract, no-working-directory-assumption contract.

#### Establish the Canonical Command Surface (mission section 8)

Confirm the dependency-direction rule discovered/decided in Phase A is enforced starting here:

```text
human/CI entrypoint
    -> just or Mix task
        -> domain implementation
            -> shared libraries
```

Shell scripts may invoke Mix tasks where application semantics are required; Mix tasks must not invoke arbitrary human-workflow wrappers. Document and test this direction so Phase D and Phase F migrations inherit it rather than re-deciding it per script.

### Decision Point / Recurring Checkpoint

After Phase C: run the focused test suites for exactly the migrated commands (quality-gate contract tests, doc-generation golden tests, workflow-script contract tests) — not the full repository suite yet; run script validation (`shellcheck`/`shfmt`/`bash -n`) on the migrated files plus a regression pass on Phase B's shared libraries they now depend on; run the affected doctrine gates, specifically `mix check.doctrines` scoped to the migrated command IDs and `mix quality.gates.check --fast` since the quality-gate runner itself is in scope; inspect the diff to confirm old duplicate paths are either removed or reduced to a documented shim (not left as silent parallel implementations); update the migration ledger with the concrete before/after command mapping for each migrated entry point; reassess Phase D's CI/hook scope — a command that changed its CLI contract in Phase C must have every CI/hook caller identified before Phase D touches them.

### Validation Checkpoints (section 34 subset)

- Full static pass: `shellcheck`, `shfmt -d`, `bash -n` on migrated files
- `mix test`, `mix credo --strict`, `mix check.doctrines` scoped to migrated command IDs
- Script contract tests for every migrated stable command (help/invalid-arg/dependency/JSON/dry-run/exit-code/no-CWD-assumption per section 19.3)
- Generated-docs-drift check if documentation generation itself was migrated in this phase

### Quality Gates

- [ ] Each migrated command has a unique canonical ID and registry entry
- [ ] Each migrated command has contract tests covering all seven contract dimensions from 19.3 where applicable
- [ ] No migrated command silently retains a duplicate implementation on its old path
- [ ] Dependency-direction rule holds for every migrated command (no `just -> shell -> mix -> shell -> just` cycles)

### Error Handling

- **Migrated command breaks an existing CI job** → the caller graph from Phase A should have caught this; if not, treat as a Phase A evidence gap, patch the graph, and re-run Phase C's checkpoint before proceeding
- **Contract test reveals undocumented legacy behavior relied upon by callers** → preserve behavior explicitly and document it rather than "fixing" it silently mid-migration

---

## Phase D: CI and Hooks

### Purpose

Remove duplicated implementation from CI definitions and git hooks; make them delegate to the canonical commands migrated in Phase C (mission section 27, Phase D definition; mission sections 24-25).

### Actions

#### CI Refactor (mission section 24)

Refactor GitHub Actions and GitLab CI definitions to invoke canonical gates rather than reimplementing command sequences. Provide stages for registry/schema validation, shell syntax, shell formatting, ShellCheck, Elixir script validation, Python validation, unit tests, contract tests, generated-doc drift, banned-path validation, and security validation. Use changed-file optimization only where correctness is preserved — a change to a shared script library must trigger all affected script tests, ideally via an impact resolver built from the Phase A dependency graph. Do not duplicate long command sequences across GitHub and GitLab CI; centralize behavior in canonical repository commands so CI YAML orchestrates instead of reimplementing.

#### Git Hook Refactor (mission section 25)

Review all script-related git hooks. Pre-commit performs only fast deterministic checks (changed-script syntax, registry consistency, metadata presence, banned-path detection, formatting drift, fast generated-file consistency). Pre-push may run heavier tests. Every hook calls a canonical validator — never copies validation logic into the hook file itself. Preserve the repository's existing prohibition on bypassing hooks; document legitimate emergency-recovery procedures without normalizing bypass behavior.

### Decision Point / Recurring Checkpoint

After Phase D: run the focused tests for the specific CI stages and hooks that changed (simulate hook execution locally against a representative diff, do not just read the YAML); run script validation on the refactored CI/hook definitions themselves (YAML lint, referenced-command existence checks); run the affected doctrine gates — this is exactly where `SCRIPT015 direct CI duplication` and `SCRIPT016 direct hook duplication` become enforceable, so run them and confirm they now pass against the refactored definitions; inspect the diff to prove CI/hooks got *shorter* (delegating) not merely *reformatted* (still duplicating); update the migration ledger with which CI stages/hooks now delegate vs. which still have a documented, time-boxed exception; reassess Phase E's scope — deployment/rollback hooks are the highest-risk hook category and should not proceed until this phase's regression tests are green.

### Validation Checkpoints (section 34 subset)

- `mix check.doctrines` including `SCRIPT015`/`SCRIPT016` duplication classes
- Local hook-execution dry run against a representative changed-file set
- Broken-reference validation (CI/hook invocations resolve to real canonical commands, not removed paths)
- Script contract tests for any command whose CLI surface CI/hooks depend on

### Quality Gates

- [ ] No CI job reimplements a command sequence that already exists as a canonical command
- [ ] No git hook contains validation logic beyond "call the canonical validator"
- [ ] Pre-commit remains fast (heavy checks demonstrably deferred to pre-push/CI per section 20's fast-hook budget)
- [ ] Every CI/hook invocation resolves to a real, currently-registered command ID

### Error Handling

- **CI stage cannot yet delegate (canonical command not ready)** → keep the old implementation with an explicit, dated exception recorded in the migration ledger, not a silent parallel path
- **Hook bypass discovered in the wild** → do not add a "fix" that further enables bypass; escalate per the TEAM no-bypass doctrine referenced by CLAUDE.md

---

## Phase E: Deployment and Recovery

### Purpose

Consolidate deployment, verification, rollback, disaster recovery, and emergency operations with maximum caution — requiring preflight, dry-run, audit, and tests for every change (mission section 27, Phase E definition).

### Actions

#### Destructive-Operation Policy (mission section 16)

Classify every deployment/recovery command by risk: `read_only`, `local_mutation`, `repository_mutation`, `data_mutation`, `infrastructure_mutation`, `production_mutation`, `irreversible`. For risky commands, require as appropriate: explicit environment, explicit target, dry-run, preflight validation, git-state validation, authentication validation, current-context display, confirmation phrase, non-interactive safeguards, operation ID, audit log, lock, timeout, rollback path, post-validation. Production must never be the implicit default. Avoid bare `Continue? [y/N]` prompts for high-risk operations — require target-aware confirmation such as `Type production-eu-west-1 to continue:`. Never print secret values in preflight summaries.

#### Concurrency, Locking, Idempotency (mission section 17)

Implement reusable locking for deployment-target locks and migration locks: ownership metadata, stale-lock handling, safe cleanup, no PID-reuse assumptions where avoidable, CI-concurrency-aware behavior, actionable errors. Classify idempotency explicitly (`idempotent`, `conditionally_idempotent`, `non_idempotent`); `unknown` is not acceptable for a stable destructive command.

#### Duplicate Consolidation for This Domain (mission section 28)

Apply the explicit-command-ID rule from section 28 to this exact domain: `deploy.production`, `deploy.staging`, `deploy.local`, `deploy.fly`, `deploy.kubernetes`, `rollback.production`, `rollback.release`, `verify.production`, `verify.release` — never `deploy.sh`, `deploy-new.sh`, `deploy-final.sh`, `deploy-production-2.sh`. For each duplicate cluster identify actual callers, identify behavioral differences, define canonical behavior, select the canonical implementation (never by "longest or newest"), extract shared logic if warranted, migrate callers, add a compatibility shim only if still needed, test both old and new paths, document deprecation, then remove the obsolete implementation.

### Decision Point / Recurring Checkpoint

After Phase E: run focused tests against fixtures/fakes — never against production (mission section 19.4) — for every migrated deployment/rollback/recovery command, including simulated rollback; run script validation and contract tests with special attention to the dry-run contract and the confirmation-phrase contract for irreversible operations; run the affected doctrine gates including `SCRIPT008 unsafe destructive command` and `SCRIPT009 missing dry-run`; inspect the diff line-by-line for this phase more than any other phase — an unintended production-default change here is the highest-blast-radius mistake possible in this mission; update the migration ledger with the risk classification and safeguard checklist per migrated command; reassess Phase F's scope only once every irreversible-classified command in this phase has a tested rollback path.

### Validation Checkpoints (section 34 subset)

- Full static + contract test matrix from Phase C/D, applied to deployment/rollback/recovery commands specifically
- Integration tests using fixtures/fakes simulating deploy → verify → rollback cycles, never hitting production
- Security validation (section 32) specifically for secret handling in deploy/rollback paths
- `mix check.doctrines` including `SCRIPT008`, `SCRIPT009`, `SCRIPT017 missing dependency declaration`

### Quality Gates

- [ ] Every `production_mutation` or `irreversible` command requires explicit target + confirmation phrase + dry-run support (unless dry-run is technically impossible and that is documented)
- [ ] Every risky command has a tested, non-theoretical rollback path
- [ ] No preflight output prints a secret value
- [ ] Locking behavior tested under simulated concurrent invocation

### Error Handling

- **Rollback path exists but was never actually exercised** → this counts as `unknown` idempotency/reliability; block phase exit until a real (fixture-based) rollback test runs
- **Consolidation would remove a path still used by an undiscovered caller** → re-run the Phase A caller graph query before removal; err toward a deprecation shim over deletion when in doubt

---

## Phase F: Domain Tools

### Purpose

Migrate domain-specific scripts (OSINT, AIAD orchestration, benchmarking, data seeding, etc.) onto the foundation without forcing false uniformity across genuinely different domains (mission section 27, Phase F definition).

### Actions

#### Domain-Aware Migration

Using the taxonomy from Phase A (6.1), migrate each domain's scripts onto the canonical bootstrap, metadata contract, and CLI/exit-code standard established in Phase B — while explicitly *not* collapsing distinct domain responsibilities into one generic abstraction. Per mission section 2.3, extract shared behavior only where it is repeated, semantically equivalent, stable, independently testable, and clearer when centralized; do not introduce vague-named frameworks (`helper`, `manager`, `engine`, `processor`, `utils2`, `common_new`, `framework_final`).

#### Python Script Standard Where Relevant (mission section 12)

For Python automation inside a migrated domain: explicit Python version requirement, `pathlib` for paths, dynamic repository-root resolution, `argparse` or an approved CLI library, typed functions, no global side effects, CLI parsing separated from business logic, deterministic exit codes, structured logging, secret redaction, declared dependencies, tests using the repository's chosen Python tooling. Evaluate consolidation into Elixir only where a Python script performs a trivial text transformation already available in Elixir — do not rewrite valuable Python analysis code merely for aesthetic uniformity.

### Decision Point / Recurring Checkpoint

After Phase F: run the focused tests for each migrated domain's commands independently (a benchmarking-script regression must not block an unrelated OSINT-script migration from being evidenced separately); run script validation and, for Python, the repository's chosen lint/type-check tooling; run the affected doctrine gates scoped to the domains touched this batch; inspect the diff to confirm no new generic "framework" module was introduced with a vague name; update the migration ledger per domain, since Phase F is likely to span multiple batches; reassess whether remaining domain tools genuinely belong in Phase F or should be reclassified into Phase G (generators/remediation) based on what Phase A's lifecycle field says about them.

### Validation Checkpoints (section 34 subset)

- Static + unit + contract tests per domain, run independently per domain batch
- Python validation tooling (lint/type-check) for any migrated Python scripts
- `mix check.doctrines` scoped per domain
- Generated-docs-drift check for domain command reference tables

### Quality Gates

- [ ] No cross-domain abstraction was created without at least two real, evidenced call sites
- [ ] Every migrated domain command has a canonical ID reflecting its actual domain, not a forced generic bucket
- [ ] Python scripts retained as Python have a documented reason (not merely "aesthetic uniformity" avoidance in reverse)

### Error Handling

- **Domain script resists the standard CLI contract** → document the specific technical reason (e.g. genuinely cannot support `--dry-run`) rather than silently omitting the option
- **Temptation to build one generic "domain runner" framework** → refuse per section 2.3 unless the responsibility is proven repeated and stable across domains

---

## Phase G: Generators and Remediation Scripts

### Purpose

Classify every generator and remediation script as `maintained`, `one-time`, `archived`, or `removed` (mission section 27, Phase G definition).

### Actions

#### Lifecycle Classification and Archiving (mission section 31)

For each generator/remediation script, determine whether it is a legitimate standalone script, a one-time migration, a code generator that should remain maintained, or an obsolete artifact. For one-time scripts: decide whether evidence/audit value requires retention; if so, move to an explicit archive/migrations area; record execution status if known; prevent accidental re-execution; remove the executable bit unless still intentionally executable; document lifecycle. Do not retain sensitive or obsolete operational scripts merely for nostalgia — git already is the historical record (mission section 31, closing).

#### Generated Artifact Policy (mission section 30)

For every generated artifact under `scripts/` and related docs, define: source, generator command, deterministic output, whether committed, drift validation, and cleanup behavior. Generated files carry a header where the format allows:

```text
Generated file. Do not edit directly.
Source: ...
Command: ...
```

Never commit transient logs, local reports, or machine-specific outputs; update `.gitignore` surgically.

### Decision Point / Recurring Checkpoint

After Phase G: run focused tests validating that archived one-time scripts are genuinely non-executable and cannot run by accident (a "test" here is largely a static assertion, not a runtime exercise); run script validation confirming generated-artifact headers are present and drift checks pass; run the affected doctrine gates, particularly any classes touching executable-bit and generated-file consistency; inspect the diff to confirm classification decisions (`maintained`/`one-time`/`archived`/`removed`) match what actually happened to each file, not just what the registry claims; update the migration ledger with the full classification table; reassess Phase H's shim scope — only scripts classified `maintained` with old-path callers still active need a Phase H shim.

### Validation Checkpoints (section 34 subset)

- Registry lifecycle-field validation (every generator/remediation script has a definitive, non-`unknown` lifecycle)
- Generated-docs-drift validation for generator outputs
- `mix check.doctrines` for generated-artifact and executable-bit classes
- Broken-reference validation (archived scripts no longer referenced as if still live)

### Quality Gates

- [ ] Every generator/remediation script has an explicit lifecycle value, none left `unknown`
- [ ] Archived one-time scripts have their executable bit removed unless documented otherwise
- [ ] Every generated artifact under `scripts/` has a `Generated file. Do not edit directly.` header where the format allows it

### Error Handling

- **Uncertain whether a one-time script already ran in production** → record `confidence: low` and preserve rather than delete; do not guess
- **Generated artifact accidentally committed as if hand-authored** → add the header, wire drift validation, and stop future accidental hand-edits at review time

---

## Phase H: Deprecation Shims

### Purpose

Add compatibility shims only where callers still materially require old paths — never as a blanket safety net (mission section 27, Phase H definition; mission section 2.4).

### Actions

#### Compatibility Classification (mission section 2.4)

Classify every retired path explicitly as `stable`, `internal`, `deprecated`, `removed`, or `experimental`. Where an old script path is still materially used, retain a thin shim with: a deprecation warning, a target removal milestone, tests proving delegation to the canonical replacement, and documentation of the canonical replacement. Never retain duplicate implementations behind both the old and new paths simultaneously.

#### Shim Testing

Every shim must have a test proving it delegates correctly (not merely that it runs) — invoking the old path and asserting the canonical command actually executed with equivalent arguments, and that the deprecation warning is emitted (to stderr, not contaminating JSON stdout per section 13's output contract).

### Decision Point / Recurring Checkpoint

After Phase H: run the focused delegation tests for every shim added this batch; run script validation confirming shims emit warnings on stderr only and preserve JSON-mode stdout cleanliness; run the affected doctrine gates, in particular `SCRIPT012 broken alias` and `SCRIPT013 deprecated path past removal date` (the latter should currently report `not yet due` for freshly-added shims, proving the check is wired correctly); inspect the diff to confirm no shim silently duplicates logic instead of delegating; update the migration ledger with the shim's removal-milestone date so Phase J's cleanup has a concrete trigger list; reassess whether any shim added here is actually unnecessary because Phase A/D evidence already showed zero live callers — remove speculative shims rather than keeping them "just in case."

### Validation Checkpoints (section 34 subset)

- Script contract tests: shim → canonical delegation, deprecation-warning emission, stderr/stdout separation
- `mix check.doctrines` including `SCRIPT012`, `SCRIPT013`
- Generated-docs-drift for `docs/automation/DEPRECATIONS.md`

### Quality Gates

- [ ] Every shim has a documented target removal milestone
- [ ] Every shim is proven, by test, to delegate rather than duplicate
- [ ] No shim exists for a path with zero evidenced live callers

### Error Handling

- **Shim needed for a caller only discovered late (e.g. an external CI runner)** → add it, but flag as a Phase A evidence gap and backfill the caller graph rather than treating it as a one-off exception
- **Shim accidentally becomes permanent** → enforce the removal milestone via `SCRIPT013`; do not let deprecation become a second permanent path

---

## Phase I: Documentation and Enforcement

### Purpose

Generate documentation from the registry, update navigation indexes, and enable the doctrine gates that were staged through Phases A-H (mission section 27, Phase I definition; mission sections 21, 26).

### Actions

#### Documentation Architecture (mission section 21)

Deliver, adapted to repository conventions: `scripts/README.md`, `docs/automation/ARCHITECTURE.md`, `docs/automation/COMMAND_REFERENCE.md`, `docs/automation/CONTRIBUTING.md`, `docs/automation/TESTING.md`, `docs/automation/SECURITY.md`, `docs/automation/MIGRATION.md`, `docs/automation/TROUBLESHOOTING.md`, `docs/automation/DEPRECATIONS.md`, `docs/automation/OWNERSHIP.md`. `scripts/README.md` states purpose, canonical entry point, common workflows, command discovery, `doctor` usage, development rules, links to detailed docs, and an explicit statement that direct invocation of internal scripts is unsupported. The command reference is generated from the registry — never hand-written — with summary, usage, options, examples, dependencies, environment variables, risk level, dry-run behavior, exit codes, related commands, and lifecycle per entry. Update root navigation documents (`CLAUDE.md`, `AGENTS.md`, root `README.md`, command registries, DX docs) as navigation nodes, not duplicated encyclopedias (mission section 21, closing).

#### Doctrine Enforcement Activation (mission section 26)

Wire the `SCRIPT001`-`SCRIPT025` diagnostic classes into `mix check.doctrines`, each carrying code, severity, path, line where available, explanation, remediation, and machine-readable representation, with `fast`/`full`/`changed`/`json` modes where the architecture allows. Do not enable a gate that reports hundreds of untriaged failures and then blesses a permanent baseline — use staged enforcement: inventory, classify, remediate critical issues, record explicit temporary debt with owner/rationale/issue-reference/expiry/exact-scope, ratchet counts downward, define expiry, and block *new* regressions immediately even while legacy debt is still being paid down.

### Decision Point / Recurring Checkpoint

After Phase I: run the full generated-documentation build and diff it against what is committed (zero drift expected); run script validation across the entire `scripts/` tree now that enforcement is being turned on, to see exactly what would newly fail; run the affected doctrine gates in `full` mode (not just `fast`) since this is the phase that flips gates from staged/advisory to blocking; inspect the diff for every root navigation document touched, confirming they remain thin navigation nodes rather than growing into duplicated encyclopedias; update the migration ledger with the enforcement ratchet's current baseline count and its expiry-bound debt items; reassess Phase J's cleanup list using exactly the newly-enabled gate output — Phase J should shrink that list to zero, not merely document it.

### Validation Checkpoints (section 34 subset)

- Generated-docs-drift validation across the full documentation deliverable set (all ten documents)
- Registry schema validation in `full` mode
- Broken-reference validation across all root and `docs/automation/` cross-references
- `mix check.doctrines --full` including all `SCRIPT001`-`SCRIPT025` classes, with any remaining findings recorded as scoped, expiring waivers — never a blanket waiver

### Quality Gates

- [ ] All ten documentation deliverables from section 21 exist and are current
- [ ] Command reference is machine-generated, not hand-maintained
- [ ] Every enabled `SCRIPT0xx` gate blocks new regressions even where legacy debt is still being ratcheted down
- [ ] Any temporary waiver has owner, rationale, issue/reference, expiry, and exact scope — no blanket waivers

### Error Handling

- **Full-mode gate reveals a wall of untriaged legacy findings** → do not silently soften the gate; convert to explicit, individually-scoped, expiring waivers and continue enforcing against new violations
- **Generated doc drifts immediately after commit** → the generator itself has a determinism bug; fix the generator, not the committed output

---

## Phase J: Final Cleanup

### Purpose

Remove dead duplicates, stale generated files, obsolete aliases, hardcoded paths, parallel libraries, and temporary migration artifacts (mission section 27, Phase J definition).

### Actions

#### Systematic Removal Sweep

Using the enforcement output from Phase I as the authoritative punch list, remove: any duplicate implementation left behind a since-migrated canonical command, any generated file that is stale relative to its current generator, any alias whose target no longer exists, any hardcoded personal or machine-specific path missed by earlier phases (mission section 29 — validate with a regression test that no maintained runtime path contains a personal username), any parallel "common"/"framework" library that duplicates a Phase B shared library, and any temporary artifact created purely to support the migration itself (scratch inventories, superseded drafts of the registry, one-off comparison scripts).

#### Hardcoded-Path Regression Guard (mission section 29)

For fixture content that legitimately requires historical paths, move it into explicit test fixtures and scope the production path-scanner to exclude only that exact fixture context — never silence the hardcoded-path validation globally.

### Decision Point / Recurring Checkpoint

After Phase J: run the full repository-affected test suites (not just this batch's files) since this phase is the last chance to catch a regression introduced by removal; run script validation across the entire `scripts/` tree one final time; run every doctrine gate in full/blocking mode, since Phase J is expected to be the phase where the ratcheted baseline reaches its final, minimal, fully-explained state; inspect the full cumulative diff since the mission's git baseline (mission section 4) to confirm nothing unrelated was mutated; update the migration ledger with the final batch closing out every `next_batch` item opened in prior phases; reassess against the mission's own section 36 completion criteria — if any criterion is not met, the mission is not `COMPLETE` and the final response must say so honestly.

### Validation Checkpoints (section 34 subset — full matrix, exactly as the mission's own section 34 specifies)

```bash
mix format --check-formatted
mix compile --warnings-as-errors
mix credo --strict
mix test
mix check.doctrines
mix quality.gates.check
shellcheck ...
shfmt -d ...
bash -n ...
python validation...
script unit tests...
script contract tests...
generated docs drift...
registry schema validation...
broken-reference validation...
```

Plus a final `git diff --check` and a final `git status --short` confirming the working tree matches exactly the intended set of committed changes.

### Quality Gates

- [ ] Zero duplicate implementations remain behind any migrated canonical command
- [ ] Zero maintained runtime path contains a personal username or machine-specific path (regression-tested)
- [ ] Zero parallel "common"/"framework" library duplicates a Phase B shared library
- [ ] Zero temporary migration-only artifact remains committed
- [ ] Full validation matrix passes, or every failure is a pre-existing, clearly labeled, out-of-scope failure

### Error Handling

- **Removal breaks a caller missed by every prior phase's evidence** → this is the last safety net; if it happens, the caller graph itself needs a regression fix, not just the immediate break
- **Full validation matrix cannot pass repository-wide** → per mission section 34, run all directly affected suites, run the broadest feasible validation, clearly separate pre-existing failures, and do not claim repository-wide green status that is not true

---

## Recurring Checkpoint Protocol (All Phases A-J)

This protocol is not optional boilerplate — mission section 27's closing paragraph applies it identically **after every single phase**, and each phase section above instantiates it with phase-specific artifacts. The six recurring steps, generically:

1. **Run focused tests** — the tests relevant to what actually changed in that phase's batch, not the entire suite (except Phase J, which explicitly widens to full-affected-suite scope as the mission's final gate).
2. **Run script validation** — static and/or contract validation appropriate to what exists at that point in the migration (a schema in Phase A, shared libraries in Phase B, full command contracts from Phase C onward).
3. **Run affected doctrine gates** — scoped to what that phase could plausibly violate; gates ratchet from advisory/staged (Phases A-H) to fully blocking (Phase I-J).
4. **Inspect the diff** — every phase has a distinct "diff should look like this" expectation; an unexpected diff shape is itself a signal to stop and investigate before continuing.
5. **Update the migration log** — the section 38 ledger (`batch`, `scope`, `findings`, `decisions`, `files_changed`, `tests_run`, `results`, `regressions`, `remaining`, `next_batch`) is the auditable record that the final response format (Phase-independent, see below) draws from.
6. **Reassess the next phase based on evidence** — later phases are not a fixed script; each phase's actual scope is adjusted by what the evidence from the prior phase showed (e.g. a duplicate cluster that turned out low-risk shrinks Phase E's caution budget; one that turned out high-risk expands it).

---

## Integration Points

### MCP Blackboard Communication

```elixir
# Phase state sharing
PrismaticMcp.Blackboard.write("scripts_mission_state", %{
  phase: "phase_c_high_value_entry_points",
  progress: 35,
  findings: %{scripts_total: 812, duplicate_clusters: 27, migrated_commands: 14},
  timestamp: DateTime.utc_now()
})

# Agent coordination
PrismaticMcp.Blackboard.subscribe("scripts_mission_coordination")
```

### GitLab Integration

```yaml
gitlab_integration:
  issue_creation:
    - automatic_issue_generation_per_duplicate_cluster
    - progress_tracking_updates_per_phase
    - completion_notification
  merge_request:
    - one_mr_per_phase_batch_where_practical
    - validation_results_posting
    - review_assignment
```

### Quality Gate Integration

```bash
# Pre-commit hooks (fast, delegating only — Phase D)
.githooks/pre-commit.d/scripts-registry-consistency-check
.githooks/pre-commit.d/scripts-hardcoded-path-check

# CI pipeline (Phase D/I)
mix check.doctrines
mix scripts.validate
mix scripts.docs --check-drift
```

---

## Success Metrics

### Primary KPIs (mirroring mission section 36 completion criteria)

```yaml
success_metrics:
  inventory:
    files_inventoried: "100% of tracked scripts/**/*.*"
    public_entry_points_classified: "100%"
    stable_commands_with_owner_metadata_docs_tests: "100%"

  architecture:
    canonical_command_interface_exists: true
    dependency_direction_documented_and_enforced: true
    shared_libraries_consolidated: true
    unexplained_parallel_frameworks: 0
    circular_orchestration: 0

  portability:
    hardcoded_personal_paths_in_maintained_scripts: 0
    supported_platforms_declared: true

  reliability:
    destructive_commands_without_safeguards: 0
    production_as_implicit_default: false

  dry:
    unresolved_unjustified_duplicate_clusters: 0

  testing:
    shared_libraries_unit_tested: "100%"
    stable_commands_with_contract_tests: "100%"

  enforcement:
    script0xx_classes_wired: "SCRIPT001-SCRIPT025"
    unscoped_blanket_waivers: 0

  documentation:
    section_21_deliverables_current: "10/10"
```

---

## Emergency Protocols

### Critical Failure Response

```yaml
emergency_protocols:
  detection:
    - deployment_or_rollback_script_regression_in_phase_e
    - production_default_accidentally_introduced
    - doctrine_gate_falsely_reports_green
  response:
    - immediate_revert_of_the_offending_migration_commit
    - stakeholder_notification
    - incident_documentation_in_migration_ledger
  recovery:
    - root_cause_analysis_against_the_relevant_phase_checkpoint
    - fix_implementation_with_a_new_regression_test
    - re_run_the_recurring_checkpoint_for_that_phase_before_resuming
```

### Escalation Matrix

```yaml
escalation_levels:
  level_1_automated:
    - migration_commit_revert
    - doctrine_gate_re_run
  level_2_human:
    - senior_developer_notification
    - phase_e_deployment_owner_notification
  level_3_emergency:
    - platform_lead_escalation
    - PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE_review_if_invoked
```

---

## Usage Examples

### Discovery Only (Phase A)

```bash
/scripts-mission --phase=A --dry-run
```

### Foundation Through First Migrations

```bash
/scripts-mission --through-phase=C
```

### Full Mission, Autonomous Through Completion Criteria

```bash
/scripts-mission "consolidate scripts/ into a governed automation platform" --execute
```

### Deployment/Recovery Domain Only (Highest Caution)

```bash
/scripts-mission --phase=E --focus=deploy,rollback --dry-run --with-tests
```

---

## Agent Integration

### Required Agent Capabilities

```yaml
agent_requirements:
  scripts_consolidation_orchestrator:
    - workflow_coordination
    - multi_agent_communication
    - state_management
    - migration_ledger_maintenance

  devops_operations_engineer:
    - ci_cd_pipeline_refactor
    - deployment_and_rollback_consolidation
    - infrastructure_dependency_validation

  refactoring_coordinator:
    - safe_code_transformation
    - duplicate_cluster_resolution
    - dependency_management

  qa_testing_specialist:
    - script_test_architecture
    - contract_and_failure_path_test_generation
    - regression_detection

  cicd_tooling_specialist:
    - ci_hook_delegation_refactor
    - impact_resolver_for_shared_library_changes

  security_audit_specialist:
    - destructive_operation_review
    - secret_leakage_detection
    - curl_pipe_shell_and_unverified_download_detection
```

### Agent Communication Protocol

```elixir
defmodule ScriptsMissionProtocol do
  @typedoc "Agent communication message"
  @type message :: %{
    from: agent_id(),
    to: agent_id(),
    phase: workflow_phase(),
    action: atom(),
    payload: term(),
    timestamp: DateTime.t()
  }

  @doc "Broadcast phase completion, including the section 38 ledger entry"
  def phase_complete(phase, ledger_entry) do
    PrismaticMcp.Blackboard.broadcast({:phase_complete, phase, ledger_entry})
  end

  @doc "Request specialist assistance for a specific migration batch"
  def request_assistance(specialist_type, context) do
    PrismaticMcp.Blackboard.request({:assistance, specialist_type, context})
  end
end
```

---

## Quality Assurance

### Continuous Validation

```yaml
continuous_validation:
  automated_monitoring:
    - registry_schema_drift_checks
    - duplicate_command_id_detection
    - hardcoded_path_regression_scanning
  performance_monitoring:
    - doctor_and_discovery_command_latency
    - registry_validation_runtime
  regression_detection:
    - contract_test_preservation
    - generated_docs_drift_detection
```

### Compliance Framework

```yaml
compliance_requirements:
  platform_standards:
    - shell_runtime_standard_adherence
    - elixir_script_standard_adherence
    - python_script_standard_adherence
  quality_gates:
    - zero_compilation_warnings
    - comprehensive_contract_test_coverage
    - documentation_completeness
  operational_excellence:
    - staged_enforcement_ratchet_active
    - waivers_scoped_and_expiring
```

---

## Documentation Standards

### Section 21 Deliverable Set (adapted to repository conventions)

```yaml
documentation_deliverables:
  scripts_readme: "scripts/README.md"
  architecture: "docs/automation/ARCHITECTURE.md"
  command_reference: "docs/automation/COMMAND_REFERENCE.md"
  contributing: "docs/automation/CONTRIBUTING.md"
  testing: "docs/automation/TESTING.md"
  security: "docs/automation/SECURITY.md"
  migration: "docs/automation/MIGRATION.md"
  troubleshooting: "docs/automation/TROUBLESHOOTING.md"
  deprecations: "docs/automation/DEPRECATIONS.md"
  ownership: "docs/automation/OWNERSHIP.md"
```

### Operational Documentation

```yaml
operational_docs:
  runbook:
    - common_migration_scenarios
    - troubleshooting_procedures
    - escalation_protocols
  monitoring:
    - registry_and_doctrine_gate_metrics
  maintenance:
    - waiver_expiry_review_procedure
    - lifecycle_reclassification_procedure
```

---

## Future Enhancements

Scoped strictly to plausible follow-on work within this mission's own domain — not speculative platform mythology:

```yaml
roadmap:
  near_term:
    - extend_mix_scripts_graph_for_visual_dependency_inspection
    - richer_otel_spans_around_doctor_and_registry_validation
  medium_term:
    - shell_completion_generation_for_the_canonical_command_surface
    - impact_resolver_reuse_across_ci_and_local_pre_push
```

---

## Conclusion

Scripts Mission Workflow provides the same comprehensive, safety-first, evidence-driven approach as the Route Alignment Workflow, applied instead to the automation subsystem under `./scripts/**/*.*`. Through ten bounded phases — Discovery and Architecture, Foundation, High-Value Entry Points, CI and Hooks, Deployment and Recovery, Domain Tools, Generators and Remediation, Deprecation Shims, Documentation and Enforcement, and Final Cleanup — it converts an organically accumulated script collection into a governed Prismatic Automation Platform, with a recurring checkpoint (tests, validation, doctrine gates, diff inspection, ledger update, evidence-based reassessment) enforced identically after every phase.

**Status**: Ready for Execution
**Certification**: [NO MERCY | NO DOUBTS] CERTIFIED
**Authority**: Scripts Consolidation Command

---

## Required Final Response Format

Per `.aiad/prompts/scripts-consolidation-mission.prompt.md` section 37, the mission's final response — regardless of how many phases were completed — must contain exactly the following, and no less:

**Mission result** — one of: `COMPLETE`, `COMPLETE WITH EXPLICIT WAIVERS`, `PARTIALLY COMPLETE DUE TO PROVEN EXTERNAL BLOCKER`. Do not use `COMPLETE` if mandatory gates remain unresolved.

**Baseline** — branch, commit, initial dirty state, pre-existing failures.

**Inventory summary** — total files by language, public entry points, internal libraries, deprecated, archived, removed, duplicate clusters resolved. All values must be generated.

**Architecture delivered** — describe the canonical interface, registry, libraries, dependency direction and enforcement.

**Files changed** — grouped by: runtime, tests, CI/hooks, docs, governance, migrations.

**Validation evidence** — for every command: command, result, duration, relevant summary.

**Remaining risks** — only concrete risks, no generic "future improvements".

**Waivers** — for each: exact rule, exact path, owner, rationale, expiry, tracking reference.

**Migration map** — old command paths and canonical replacements.

**Final doctrine verdict** — report each applicable doctrine as `PASS`, `PASS WITH EXPLICIT WAIVER`, `NOT APPLICABLE`, or `FAIL`, with evidence.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Automation Architecture](/docs/automation/ARCHITECTURE.md) | [Mission Prompt](../prompts/scripts-consolidation-mission.prompt.md)

---

*Built with precision. Optimized for automation-subsystem consolidation.*
*Version 1.0.0 | Scripts Mission Workflow | NO MERCY, NO DOUBTS | 2026-07-13*
