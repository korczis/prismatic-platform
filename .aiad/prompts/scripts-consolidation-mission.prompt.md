# Prismatic Platform: Complete `./scripts/**/*.*` Consolidation, Integration, DRY Refactor, Enforcement and DX Mission

> **Saved**: 2026-07-13
> **Type**: Standalone mission prompt template (not part of the route-align template family in `PROMPT_REGISTRY.md`)
> **Usage**: This is a concrete, task-specific mission prompt (not a generic placeholder template like `full-repo-doctrine-enforcement-mission.prompt.md`) — it is already scoped to `./scripts/**/*.*` and can be dispatched as-is via `/scripts-mission`.

---

You are operating inside the Prismatic Platform monorepo.

Your mission is to perform a complete, evidence-driven modernization of:

```text
./scripts/**/*.*
```

This is not a superficial cleanup.

Treat `scripts/` as a production-grade internal platform subsystem with:

* explicit architecture,
* machine-readable metadata,
* stable public interfaces,
* tested reusable libraries,
* deterministic execution,
* integration with Mix, `just`, Make, CI/CD and git hooks,
* documentation generated from sources of truth,
* enforcement against regression,
* observability,
* security controls,
* dependency validation,
* compatibility policy,
* migration governance,
* and measurable completion criteria.

The final result must be maintainable without requiring another repository-wide scripts rewrite in the near future.

Do not merely produce a report.

Inspect, design, implement, migrate, test, document, integrate, validate, and enforce the result.

---

## 0. OPERATING MODE

Use the strongest available Claude Code model and operate autonomously until the mission is complete or a genuine external blocker is proven.

Do not stop after planning.

Do not ask for permission between ordinary implementation phases.

Do not claim completion based on file creation, grep output, or plausible-looking documentation.

Completion requires verified behavior.

Apply the repository's current doctrines as discovered from the repository itself. Do not rely on stale counts, copied summaries, historical mythology, or assumptions.

At minimum, discover and follow the currently active equivalents of:

3NL, NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL, DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE, CZE, BURL, CDUP, TEAM, SCTX

Where doctrine names, definitions, commands or enforcement locations differ from this prompt, the checked-out repository is authoritative.

However, do not silently weaken this mission because a doctrine is missing, inconsistently documented or incompletely enforced. Record the discrepancy and repair the governance path where it falls within scope.

---

## 1. PRIMARY OBJECTIVE

Transform `./scripts/**/*.*` from an organically accumulated collection of executables into a coherent **Prismatic Automation Platform**.

The resulting system must provide:

1. One discoverable command surface.
2. One canonical metadata model.
3. One canonical runtime bootstrap per language.
4. One hierarchy of reusable libraries.
5. One standard for arguments, output, errors and exit codes.
6. One standard for destructive-operation controls.
7. One mechanism for dependency discovery and validation.
8. One mechanism for generating documentation and command indexes.
9. One test architecture.
10. One enforcement architecture.
11. One migration and deprecation policy.
12. One auditable ownership and lifecycle model.
13. One integration layer for Mix, `just`, Make, CI and git hooks.
14. Zero unexplained duplicate responsibilities.
15. Zero hidden machine-specific assumptions.
16. Zero undocumented public scripts.
17. Zero false success states.
18. Zero placeholder implementations.
19. Zero new parallel frameworks created merely to avoid understanding the existing system.

The objective is not to force every implementation into one language.

The objective is to make multiple implementation languages behave as one governed subsystem.

---

## 2. NON-NEGOTIABLE RULES

### 2.1 Evidence before modification

Before changing architecture:

* inventory every file under `scripts/`,
* inspect all callers and entry points,
* map dependencies,
* identify owners and domains where possible,
* determine actual runtime usage,
* distinguish active, internal, deprecated, generated, experimental and dead scripts,
* identify duplicate responsibilities,
* identify aliases and wrappers,
* identify CI-only and hook-only entry points,
* identify scripts referenced only in documentation,
* identify scripts that reference missing files,
* identify files that are executable but not intended as public commands,
* identify public scripts that lack executable permissions.

Do not classify a script as dead merely because repository search finds no caller. It may be an operator entry point. Require stronger evidence and document confidence.

### 2.2 No blind mass rewrite

Do not mechanically rewrite hundreds of files before defining contracts.

First establish: taxonomy, metadata schema, runtime standards, test strategy, migration policy, canonical command naming, canonical reusable libraries, validation rules.

Then migrate incrementally in coherent batches.

### 2.3 No fake DRY

DRY does not mean hiding every three lines behind abstraction.

Extract only behavior that is repeated, semantically equivalent, stable, independently testable, and clearer when centralized.

Do not create generic frameworks with vague names such as `helper`, `manager`, `engine`, `processor`, `utils2`, `common_new`, `framework_final`.

Every abstraction must represent a precise responsibility.

### 2.4 No compatibility fiction

Do not preserve every historical path forever.

Classify compatibility explicitly: `stable`, `internal`, `deprecated`, `removed`, `experimental`.

When old script paths are still materially used, retain thin compatibility shims with: a deprecation warning, a target removal milestone, tests proving delegation, documentation of the canonical replacement.

Do not retain duplicate implementations behind both paths.

### 2.5 No bypasses

Do not use `git commit --no-verify`, `SKIP_*=1`, `IGNORE_FAILURE=1`, `|| true`, `set +e` to hide relevant failures.

Limited use of controlled non-zero status inspection is allowed only where the exit status is itself input to logic. It must be explicit, locally scoped and tested.

### 2.6 Do not mutate unrelated user work

Before editing: `git status --short`, `git diff --stat`, `git diff`. Record the baseline.

Do not revert or rewrite unrelated existing changes. If files already contain user modifications, preserve them and make surgical edits.

### 2.7 Every claim must be reproducible

All final statistics must be generated by commands or machine-readable reports committed as appropriate.

Never hardcode repository counts into documentation if they can drift.

---

## 3. REQUIRED INITIAL CONTEXT LOAD

Read, in repository-defined priority order, at least:

```text
.claude/session-context/LATEST_SESSION.md
CLAUDE.md
AGENTS.md
.aiad/README.md
.claude/AGENT_REGISTRY.md
.claude/COMMAND_REGISTRY.md
.claude/modules/reference/protocols/core-enforcement-protocols.md
.aiad/policies/**/*.md
scripts/**/CLAUDE.md
scripts/**/AGENTS.md
scripts/**/README*
justfile
Justfile
Makefile
mix.exs
.github/workflows/**/*
.gitlab-ci/**/*
.gitlab-ci.yml
.githooks/**/*
config/**/*
```

Read only files that exist.

Use repository-native indexed discovery tools where available, especially Git-tree based commands. Fall back to `git ls-files`, `rg`, `find` or language-aware inspection only where needed.

Do not scan `_build`, `deps`, vendored assets, generated reports or caches unless a specific investigation requires them.

---

## 4. BASELINE AND SAFETY CAPTURE

Before implementation, create a reproducible baseline.

Capture:

```bash
git rev-parse --show-toplevel
git branch --show-current
git rev-parse HEAD
git status --short
git diff --stat
git diff --name-only
```

Run the repository's currently supported fast validation commands before changes. Examples to discover, not blindly assume:

```bash
mix quality.gates.check --fast
mix check.doctrines --fast
mix compile --warnings-as-errors
mix format --check-formatted
mix credo --strict
just check
make check
```

Record: commands that exist, commands that pass, commands that fail, whether failures predate this mission, whether failures are in scope, exact logs or machine-readable summaries.

Do not "fix the baseline" by editing baseline counts unless the underlying violations were actually removed.

Create a session artifact following current SCTX rules.

---

## 5. FULL INVENTORY

Build a canonical inventory of every tracked file under `scripts/`.

At minimum capture:

```yaml
path:
basename:
extension:
language:
executable:
tracked:
symlink:
size_bytes:
line_count:
shebang:
public_entrypoint:
visibility:
domain:
category:
lifecycle:
owner:
description:
canonical_command:
aliases:
callers:
calls:
sources_libraries:
external_dependencies:
environment_variables:
config_files:
input_files:
output_files:
network_access:
secret_access:
database_access:
container_access:
privilege_requirement:
destructive:
idempotent:
interactive:
ci_usage:
hook_usage:
just_usage:
make_usage:
mix_usage:
documentation_refs:
test_refs:
platforms:
timeout_policy:
retry_policy:
logging_mode:
structured_output:
exit_code_contract:
last_git_change:
confidence:
notes:
```

Do not require every field to be manually embedded in every script immediately.

Implement a hybrid approach: explicit per-script metadata for public and sensitive commands, statically inferred metadata where reliable, centrally maintained exceptions where necessary, validation that prevents unknown or inconsistent states.

Store the canonical machine-readable registry in an appropriate path discovered from repository conventions, for example: `scripts/registry.yml`, `scripts/registry.json`, `.aiad/registries/scripts.yml`, `priv/automation/scripts.json`.

Choose one canonical source of truth. Do not maintain equivalent metadata manually in multiple formats. Generate secondary formats.

---

## 6. DISCOVERY ANALYSES

Perform and persist structured findings for each of the following.

### 6.1 File taxonomy

Classify scripts into coherent domains such as: bootstrap, development, quality, testing, coverage, doctrine enforcement, CI, git hooks, deployment, release, rollback, disaster recovery, infrastructure, local services, observability, performance, benchmarking, security, compliance, data migration, data seeding, OSINT, AIAD, agent orchestration, documentation, code generation, remediation, maintenance, packaging, demos, experiments, legacy, internal libraries, test fixtures.

Derive the actual taxonomy from the repository. Do not preserve meaningless historical folder boundaries merely because they exist.

### 6.2 Duplicate responsibility analysis

Detect: duplicate basenames, near-identical filenames, multiple deployment orchestrators, multiple emergency rollback paths, multiple quality runners, repeated environment validation, repeated root resolution, repeated color/logging code, repeated command detection, repeated cleanup traps, repeated confirmation prompts, repeated Docker/Fly/Kubernetes wrappers, repeated JSON output code, repeated retry loops, repeated timeout handling, repeated git cleanliness checks, repeated port checks, repeated service lifecycle logic, equivalent Elixir and shell scripts performing the same transformation, copied code with minor naming differences.

Use evidence: normalized hashes, token similarity, AST-aware comparison where feasible, function-level similarity, command sequence similarity, semantic review.

Produce clusters with:

```yaml
cluster_id:
responsibility:
members:
similarity:
canonical_candidate:
migration_strategy:
risk:
evidence:
```

### 6.3 Caller graph

Build a graph of: script-to-script calls, Mix-to-script calls, `just`-to-script calls, Make-to-script calls, CI-to-script calls, hook-to-script calls, docs-to-script references, scripts-to-Mix calls, scripts-to-container tooling, scripts-to-network services.

Detect: missing targets, cycles, undocumented entry points, wrapper chains, dead aliases, reversed abstractions, scripts that bypass canonical gates.

### 6.4 Environment and portability analysis

Detect: hardcoded `/Users/...`, hardcoded `/home/...`, repository-specific usernames, hardcoded worktrees, hardcoded architecture assumptions, GNU/BSD command incompatibilities, macOS-only commands, Linux-only commands, implicit current working directory assumptions, dependence on interactive shells, dependence on local aliases, implicit PATH mutations, unvalidated binary requirements, shell-specific behavior, locale-sensitive parsing, date-command incompatibilities, `sed -i` incompatibilities, `readlink -f` assumptions, root privilege assumptions, `/opt` assumptions, secrets in environment or arguments, non-portable temporary-file handling.

### 6.5 Reliability analysis

Detect: missing strict mode, unsafe globbing, unquoted expansion, word splitting, command injection opportunities, unsafe `eval`, unsafe `xargs`, unsafe `find -exec sh`, bare `rm -rf`, path traversal, uncontrolled working-directory changes, missing cleanup traps, temp-file races, partial-write risks, false success after failed commands, swallowed exit statuses, indefinite waits, retries without budgets, network calls without timeout, destructive operations without dry-run, mutation before validation, rollback paths that are not tested, scripts whose help output and implementation diverge.

### 6.6 Security and secrets analysis

Detect: secrets printed to logs, secrets passed as CLI arguments, insecure temp files, credentials persisted, overly broad permissions, curl-pipe-shell behavior, unverified downloads, missing checksum/signature checks, insecure TLS flags, production access without explicit environment selection, accidental production defaults, dangerous Docker socket use, unsafe database resets, missing confirmation or change ticket context for high-risk operations.

### 6.7 Documentation analysis

Detect: undocumented public scripts, stale usage examples, scripts referenced under obsolete paths, duplicate command documentation, commands documented but missing, generated statistics written manually, contradictory instructions, undocumented environment variables, missing examples, missing failure and recovery instructions.

### 6.8 Test analysis

Identify: existing script tests, test frameworks, fixture patterns, command smoke tests, Docker-based integration tests, CI-only tests, missing coverage of shared libraries, missing contract tests, missing failure-path tests, flaky tests, tests that assert implementation details instead of behavior.

---

## 7. TARGET ARCHITECTURE

Design and implement a target architecture based on actual repository requirements.

A likely shape is:

```text
scripts/
├── bin/                    # canonical public entry points, only where useful
├── lib/
│   ├── shell/
│   │   ├── bootstrap.sh
│   │   ├── paths.sh
│   │   ├── log.sh
│   │   ├── output.sh
│   │   ├── errors.sh
│   │   ├── dependencies.sh
│   │   ├── platform.sh
│   │   ├── process.sh
│   │   ├── filesystem.sh
│   │   ├── git.sh
│   │   ├── network.sh
│   │   ├── retry.sh
│   │   ├── locking.sh
│   │   ├── confirmation.sh
│   │   ├── telemetry.sh
│   │   └── cleanup.sh
│   ├── elixir/
│   └── python/
├── commands/
│   ├── quality/
│   ├── deploy/
│   ├── services/
│   ├── docs/
│   ├── aiad/
│   └── ...
├── internal/
├── migrations/
├── tests/
│   ├── unit/
│   ├── contract/
│   ├── integration/
│   ├── fixtures/
│   └── support/
├── schemas/
├── registry.yml
├── README.md
└── generated/
```

This is an architectural example, not a mandatory tree.

Do not move files merely to make a pretty tree. Every move must improve one or more of: ownership, discoverability, encapsulation, testing, security, caller clarity, lifecycle governance.

Prefer a staged migration over a repository-wide path explosion.

---

## 8. CANONICAL COMMAND SURFACE

Provide one coherent operator interface.

Evaluate whether the canonical interface should be `./scripts/prismatic <domain> <command>`, `just <domain>-<command>`, `mix prismatic.<domain>.<command>`, or a layered combination.

Recommended layering:

1. **Mix tasks** for behavior that fundamentally belongs in the Elixir application or needs application context.
2. **`just` recipes** for human-friendly repository workflows.
3. **scripts** for portable orchestration, infrastructure interaction and language-specific utilities.
4. **Make** only as a compatibility or external-tooling bridge where still justified.
5. **CI definitions** invoke canonical commands rather than reimplementing command sequences.
6. **git hooks** invoke fast canonical validators rather than copying logic.

Do not create circular delegation such as `just -> shell -> mix -> shell -> just`.

Define a direction-of-dependency rule and enforce it. A reasonable default:

```text
human/CI entrypoint
    -> just or Mix task
        -> domain implementation
            -> shared libraries
```

Shell scripts may invoke Mix tasks where application semantics are required. Mix tasks should not invoke arbitrary human workflow wrappers.

Document and test the chosen dependency direction.

---

## 9. SCRIPT METADATA CONTRACT

Every public script must have machine-readable metadata.

Choose one of: registry-only metadata, structured header metadata, or generated registry plus structured annotations.

Example conceptual metadata:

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

Validate: unique IDs, unique canonical commands, valid paths, lifecycle values, required owners, destructive controls, dependency declarations, documentation links, test requirements, aliases, deprecation data.

Generate: command index, markdown reference, shell completion, JSON registry, dependency report, lifecycle report, docs tables.

Do not hand-maintain generated outputs.

---

## 10. SHELL RUNTIME STANDARD

Create one canonical shell bootstrap.

All maintained Bash entry points should converge on a standard equivalent to:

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

Adjust implementation to repository needs.

The bootstrap must provide: repository root resolution, safe strict mode, error traps, cleanup registration, predictable locale, color policy, TTY detection, structured output mode, verbosity, dependency checks, platform detection, temporary directories, lock management, timeout helpers, retry budgets, dry-run semantics, command execution wrappers, secret redaction, telemetry hooks, standard exit codes.

Avoid globally changing behavior in ways that break sourced libraries.

Separate: entrypoint bootstrap, pure sourceable libraries, command implementations.

Sourceable libraries must not: exit the caller unexpectedly, change directories globally, mutate shell options without restoration, print during import, parse command-line arguments during import, perform network calls during import.

---

## 11. ELIXIR SCRIPT STANDARD

Audit all `.exs` scripts.

Classify each as: legitimate standalone script, development-only script, one-time migration, code generator, diagnostic, demo, behavior that belongs in a Mix task, behavior that belongs in an application module, obsolete script.

Migrate application-aware behavior into tested Mix tasks or application modules.

Use `.exs` only where standalone scripting is genuinely appropriate.

All maintained Elixir automation must have: module boundaries where non-trivial, `@moduledoc`, `@spec`, typed options, deterministic error handling, explicit exit behavior, no hardcoded repository paths, no hidden reliance on `Mix.env`, tests for reusable logic, documented invocation, structured output where operator tooling consumes results.

One-time migrations must have: immutable identity, idempotency or explicit non-idempotency, preconditions, postconditions, audit output, rollback guidance, lifecycle status, prohibition against accidental recurring execution.

---

## 12. PYTHON SCRIPT STANDARD

Audit all Python scripts.

For maintained Python automation: require Python version explicitly, use `pathlib`, resolve repository root dynamically, use `argparse` or an approved CLI library, use typed functions, avoid global side effects, separate CLI parsing from business logic, emit deterministic exit codes, use structured logging, redact secrets, declare dependencies, avoid undeclared pip-state assumptions, test with the repository's chosen Python test tooling, lint and type-check according to current repository standards.

Where Python scripts merely perform text transformations easily and more reliably implemented in Elixir already available in the repository, evaluate consolidation.

Do not rewrite valuable Python analysis code into Elixir merely for aesthetic uniformity.

---

## 13. STANDARD CLI CONTRACT

All public commands must follow a coherent CLI contract.

Required common options where relevant: `-h, --help`, `--version`, `--verbose`, `--quiet`, `--json`, `--no-color`, `--dry-run`, `--check`, `--force`, `--yes`, `--timeout`.

Do not expose meaningless options to commands that cannot support them.

Rules:

* `--help` exits `0`.
* invalid usage exits with a standard usage code.
* machine-readable output must go to stdout.
* human diagnostics and errors must go to stderr.
* JSON mode must not be contaminated by banners or ANSI codes.
* quiet mode must preserve errors.
* dry-run must perform all safe discovery and validation but no mutation.
* destructive commands must support dry-run unless technically impossible and documented.
* `--yes` may bypass an interactive prompt but must never bypass authorization, preconditions or policy gates.
* non-interactive CI execution must never hang waiting for input.

Define and document standard exit codes. Recommended categories:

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

Use repository conventions if stronger.

---

## 14. DYNAMIC CONFIGURATION

Eliminate duplicated hardcoded configuration.

Create canonical sources for: repository paths, app lists, service definitions, environment names, deployment targets, hostnames, ports, artifact paths, output directories, timeouts, retry budgets, health-check endpoints, required tool versions, feature flags.

Prefer reading existing repository configuration over introducing a new parallel config tree. Examples: derive umbrella apps from `mix.exs`, derive releases from release configuration, derive services from Docker Compose or service registry, derive CI jobs from actual CI definitions, derive doctrines from policy registry, derive commands from script registry, derive documentation tables from metadata.

Do not parse human-oriented text when a machine-readable source exists.

When no source exists, create exactly one authoritative machine-readable source and document ownership.

---

## 15. DEPENDENCY MANAGEMENT

Build a dependency declaration and validation system.

For each public command detect or declare: command-line binaries, language runtimes, package managers, environment variables, secrets, network services, files, directories, containers, operating systems, CPU architecture, privileges.

Implement `./scripts/prismatic doctor` and `./scripts/prismatic doctor <command>` or the canonical equivalent.

Doctor output must support: human format, JSON format, actionable remediation, version checks, optional versus required dependencies, platform-specific instructions, no secret values.

Do not auto-install privileged dependencies without explicit operator action.

Installation helpers must be separate from validation.

---

## 16. DESTRUCTIVE OPERATION POLICY

Classify commands by risk: `read_only`, `local_mutation`, `repository_mutation`, `data_mutation`, `infrastructure_mutation`, `production_mutation`, `irreversible`.

For risky commands require, as appropriate: explicit environment, explicit target, dry-run, preflight validation, git-state validation, authentication validation, current-context display, confirmation phrase, non-interactive safeguards, operation ID, audit log, lock, timeout, rollback path, post-validation.

Production must never be the implicit default.

Avoid confirmation prompts that merely ask `Continue? [y/N]`. For high-risk operations require target-aware confirmation, for example: `Type production-eu-west-1 to continue:`.

Never print secret values in preflight summaries.

---

## 17. CONCURRENCY, LOCKING AND IDEMPOTENCY

Scripts that mutate shared state must define concurrency behavior.

Implement reusable locking where required: repository mutation lock, deployment target lock, migration lock, local service lock, generated artifact lock.

Locks must: include ownership metadata, have stale-lock handling, clean up safely, avoid PID-reuse assumptions where possible, support CI concurrency behavior, produce actionable errors.

Classify idempotency: `idempotent`, `conditionally_idempotent`, `non_idempotent`, `unknown`. Unknown is not acceptable for stable destructive commands.

---

## 18. OBSERVABILITY

Integrate scripts into repository observability without creating surveillance theater.

Capture appropriate events: `script.started`, `script.completed`, `script.failed`, `script.timed_out`, `script.rollback_started`, `script.rollback_completed`, `dependency.missing`, `policy.rejected`.

Include: command ID, version or commit, environment, duration, exit category, operation ID, sanitized arguments, CI metadata where available.

Do not capture: secrets, tokens, raw credentials, sensitive payloads, personal data without explicit need.

Provide a local no-op or structured-file fallback.

Telemetry failure must not silently convert a successful command into failure unless telemetry is itself a required compliance control.

---

## 19. TEST ARCHITECTURE

Implement layered tests.

### 19.1 Static validation

Validate: shebangs, executable bits, registry consistency, metadata schemas, path references, no hardcoded personal paths, no banned patterns, no unquoted dangerous expansions where detectable, no invalid shell syntax, no missing source files, no duplicate command IDs, no undocumented stable commands, no broken aliases, no generated-file drift.

Use appropriate tools: `shellcheck`, `shfmt`, `bash -n`, `mix format`, `mix compile`, Credo, Python lint/type checks, JSON Schema/YAML validation.

Do not add tools without integrating installation, version pinning, docs and CI.

### 19.2 Unit tests

Test shared libraries independently: path resolution, logging, JSON output, redaction, retries, timeouts, locking, platform detection, dependency checks, confirmation, cleanup traps, error propagation.

Use an established shell test framework if already present and fit for purpose. If multiple shell test frameworks exist, consolidate deliberately.

### 19.3 Contract tests

Every stable public command must have at least: help contract, invalid argument contract, missing dependency contract where relevant, JSON-output contract where supported, dry-run contract where supported, exit-code contract, no-working-directory-assumption contract.

### 19.4 Integration tests

Test representative workflows: quality orchestration, documentation generation, local service lifecycle, packaging, non-production deployment simulation, rollback simulation, registry generation, CI invocation.

Use fixtures and fakes. Do not hit production.

### 19.5 Golden tests

Use golden files sparingly for: generated command reference, JSON schemas, deterministic summaries. Normalize timestamps and machine-specific paths.

### 19.6 Mutation and failure-path testing

Verify that: failed subcommands propagate failure, partial work is cleaned up, locks are released, timeouts terminate children, signals are handled, retries stop at budget, rollback failures are reported separately, JSON remains valid on failure.

### 19.7 Portability tests

Where supported, test on: Linux, macOS, CI container environment.

Do not falsely claim Windows support unless actually implemented and tested.

---

## 20. PERFORMANCE

Measure before optimizing.

Identify slow command families.

Capture: startup latency, repeated Mix startup, repeated repository scans, repeated dependency checks, sequential work that is safely parallelizable, redundant external calls, repeated Docker invocations, repeated parsing of large registries.

Optimize through: caching with explicit invalidation, single-pass inventory, indexed Git queries, batching, controlled parallelism, avoiding repeated application startup, reusable generated manifests.

Do not introduce persistent daemons unless benefits and lifecycle are proven.

Set performance budgets for: command discovery, `doctor`, fast validation, registry validation, documentation generation, pre-commit checks.

Fast hooks must remain fast. Heavy checks belong in pre-push or CI unless risk requires otherwise.

---

## 21. DOCUMENTATION ARCHITECTURE

Create a documentation structure that is generated where possible.

Required deliverables:

```text
scripts/README.md
docs/automation/ARCHITECTURE.md
docs/automation/COMMAND_REFERENCE.md
docs/automation/CONTRIBUTING.md
docs/automation/TESTING.md
docs/automation/SECURITY.md
docs/automation/MIGRATION.md
docs/automation/TROUBLESHOOTING.md
docs/automation/DEPRECATIONS.md
docs/automation/OWNERSHIP.md
```

Adapt paths to repository conventions.

`scripts/README.md` must provide: purpose, canonical entry point, common workflows, command discovery, doctor usage, development rules, links to detailed docs, clear statement that direct invocation of internal scripts is unsupported.

Architecture document must explain: layers, dependency direction, languages, registry, generated outputs, enforcement, relation to Mix/`just`/Make/CI/hooks, lifecycle model.

Command reference generated from registry — each command must include: summary, usage, options, examples, dependencies, environment variables, risk level, dry-run behavior, exit codes, related commands, lifecycle.

Contributing guide must explain: when to create a script, when to create a Mix task, when to add a `just` recipe, naming, metadata, testing, security, documentation, review checklist, deprecation process.

Troubleshooting must be symptom-oriented and actionable. Do not write ceremonial prose.

Update relevant root documentation: `CLAUDE.md`, `AGENTS.md`, root `README.md`, command registries, architecture indexes, DX docs, contributor docs. Keep root documents as navigation nodes, not duplicated encyclopedias.

---

## 22. DX INTEGRATION

Provide excellent operator and contributor experience.

Implement, where justified: `./scripts/prismatic list`, `search deploy`, `info deploy.production`, `doctor`, `doctor deploy.production`, `docs`, `validate`.

Equivalent Mix or `just` interfaces are acceptable.

Add: shell completion generation, command suggestions for typos, grouped help, examples, clear remediation, no unexplained stack traces for expected operator errors, detailed stack traces in debug mode, JSON output for tooling, deterministic non-interactive behavior.

Integrate with `just`: `just scripts-list`, `scripts-doctor`, `scripts-check`, `scripts-test`, `scripts-docs`.

Use actual naming conventions discovered in the repository. Avoid duplicating implementation inside recipes. Recipes should delegate.

---

## 23. MIX INTEGRATION

Create or update canonical Mix tasks where repository semantics justify them.

Potential task surface: `mix scripts.list`, `scripts.validate`, `scripts.docs`, `scripts.graph`, `scripts.doctor`, `scripts.test`.

Do not create Mix tasks merely as shell wrappers if they add no value.

Mix tasks are justified when they: inspect umbrella configuration, use application modules, validate Elixir-aware metadata, generate docs, participate in doctrine checks, provide structured data.

Reusable logic belongs in modules, not directly inside large `Mix.Task.run/1` functions.

Add tests for task behavior and underlying modules.

---

## 24. CI/CD INTEGRATION

Refactor CI definitions to invoke canonical gates.

At minimum provide stages for: registry/schema validation, shell syntax, shell formatting, ShellCheck, Elixir script validation, Python validation, unit tests, contract tests, generated-doc drift, banned-path validation, security validation, portability checks where available.

Use changed-file optimization only if correctness is preserved. A change to shared script libraries must trigger all affected script tests. Build an impact resolver from the dependency graph where practical.

Do not duplicate long command sequences across GitHub and GitLab CI. Centralize behavior in canonical repository commands. CI YAML should orchestrate, not reimplement.

---

## 25. GIT HOOK INTEGRATION

Review all script-related git hooks.

Pre-commit should perform only fast deterministic checks, such as: changed script syntax, registry consistency, metadata presence, banned path detection, formatting drift, generated-file consistency if fast.

Pre-push may run heavier tests.

Hooks must call canonical validators. Do not copy validation logic into hook files.

Enforce the repository's prohibition against bypassing hooks where currently required. Document legitimate emergency recovery procedures without normalizing bypass behavior.

---

## 26. DOCTRINE ENFORCEMENT

Integrate scripts governance into the existing doctrine engine.

Add or extend checks so violations become machine-detectable.

Required classes:

```text
SCRIPT001 unknown public script
SCRIPT002 duplicate command ID
SCRIPT003 broken registry path
SCRIPT004 missing metadata
SCRIPT005 hardcoded personal path
SCRIPT006 missing executable bit
SCRIPT007 unsupported shebang
SCRIPT008 unsafe destructive command
SCRIPT009 missing dry-run
SCRIPT010 missing test
SCRIPT011 undocumented stable command
SCRIPT012 broken alias
SCRIPT013 deprecated path past removal date
SCRIPT014 generated docs drift
SCRIPT015 direct CI duplication
SCRIPT016 direct hook duplication
SCRIPT017 missing dependency declaration
SCRIPT018 unbounded network call
SCRIPT019 swallowed failure
SCRIPT020 unsafe temporary file
SCRIPT021 secret leakage risk
SCRIPT022 import side effect
SCRIPT023 dependency cycle
SCRIPT024 unsupported platform assumption
SCRIPT025 unowned stable command
```

Adapt codes to repository conventions.

Every diagnostic must include: code, severity, path, line where available, explanation, remediation, machine-readable representation.

Support `fast`, `full`, `changed`, `json` modes where architecture allows.

Do not add a gate that reports hundreds of untriaged failures and then blesses a baseline forever. Use staged enforcement: inventory, classify, remediate critical issues, establish explicit temporary debt records, ratchet counts downward, define expiry, block regressions immediately.

Temporary waivers must include: owner, rationale, issue/reference, expiry, exact scope. No blanket waiver.

---

## 27. MIGRATION STRATEGY

Execute migration in bounded phases.

**Phase A: Discovery and architecture** — deliver inventory, registry schema, dependency graph, duplicate clusters, risk classification, target architecture, migration order. No broad rewrites yet.

**Phase B: Foundation** — implement canonical bootstrap, shared libraries, registry validator, command discovery, doctor, output and exit-code standards, test framework.

**Phase C: High-value entry points** — migrate first: quality gates, script validation, documentation generation, common developer workflows. These establish the pattern.

**Phase D: CI and hooks** — remove duplicated implementation and delegate to canonical commands.

**Phase E: Deployment and recovery** — consolidate with maximum caution: deployment, verification, rollback, disaster recovery, emergency operations. Require preflight, dry-run, audit and tests.

**Phase F: Domain tools** — migrate domain-specific scripts without forcing false uniformity.

**Phase G: Generators and remediation scripts** — classify as: maintained, one-time, archived, removed.

**Phase H: Deprecation shims** — add only where callers still require old paths.

**Phase I: Documentation and enforcement** — generate docs, update indexes, enable gates.

**Phase J: Final cleanup** — remove dead duplicates, stale generated files, obsolete aliases, hardcoded paths, parallel libraries, temporary migration artifacts.

After every phase: run focused tests, run script validation, run affected doctrine gates, inspect diff, update migration log, reassess next phase based on evidence.

---

## 28. DUPLICATE CONSOLIDATION RULES

For each duplicate cluster: identify actual callers, identify behavioral differences, define canonical behavior, select canonical implementation, extract shared logic if appropriate, migrate callers, add compatibility shim only if needed, test old and new paths, document deprecation, remove obsolete implementation.

Never consolidate by selecting the longest or newest file blindly.

For duplicate names such as deployment, rollback, verification or quality scripts, preserve domain specificity through explicit command IDs rather than ambiguous filenames.

Example — use `deploy.production`, `deploy.staging`, `deploy.local`, `deploy.fly`, `deploy.kubernetes`, `rollback.production`, `rollback.release`, `verify.production`, `verify.release` — not `deploy.sh`, `deploy-new.sh`, `deploy-final.sh`, `deploy-production-2.sh`.

---

## 29. HARD-CODED PATH REMEDIATION

Remove all machine-specific repository paths from maintained scripts.

Use a canonical root resolver.

For fixture content requiring historical paths, move it into explicit test fixtures and ensure production scanners exclude only that exact fixture context.

Do not silence hardcoded-path validation globally.

Validate no maintained runtime path contains personal usernames.

Add regression tests.

---

## 30. GENERATED ARTIFACT POLICY

Identify generated files under `scripts/` and related docs.

For every generated artifact define: source, generator command, deterministic output, whether committed, drift validation, cleanup behavior.

Generated files must contain a header where format allows:

```text
Generated file. Do not edit directly.
Source: ...
Command: ...
```

Do not commit transient logs, local reports or machine-specific outputs.

Update `.gitignore` surgically.

---

## 31. ARCHIVING AND ONE-TIME SCRIPTS

Do not leave historical one-off scripts mixed with stable commands.

For one-time scripts: determine whether evidence or audit value requires retention, move to an explicit archive/migrations area where appropriate, record execution status if known, prevent accidental execution, remove executable bit unless still intentionally executable, document lifecycle.

Do not retain sensitive or obsolete operational scripts merely for nostalgia. Git already exists as the historical record.

---

## 32. SECURITY VALIDATION

Add dedicated checks for: `curl | sh`, `wget | sh`, unverified binary downloads, disabled TLS verification, secret-like values, commands containing credentials, unsafe `eval`, world-writable files, dangerous recursive deletion, production defaults, direct database destructive commands, Docker socket access, root execution, temp file safety, command injection through untrusted inputs.

For each finding: prove reachability, assess severity, remediate, test.

Do not produce alarmist false positives without review.

---

## 33. DOCUMENTATION LANGUAGE

Follow the active CZE doctrine.

Human-facing explanatory documentation should use the repository-required language, currently expected to be Czech where doctrine says so.

Technical identifiers, command names, code, log levels and conventional commit prefixes remain English.

Generated command reference may be bilingual only if the repository convention requires it.

Do not mechanically translate established technical terms into unusable inventions.

---

## 34. VALIDATION COMMANDS

Discover and execute the actual current command set.

The final validation matrix must cover at least:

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

Use targeted tests during development and full validation before completion.

If full repository tests are too large or already failing: run all directly affected suites, run the broadest feasible validation, clearly separate pre-existing failures, provide reproducible evidence, do not claim repository-wide green status.

No fabricated "100% coverage". Report actual coverage and meaningful behavioral coverage.

---

## 35. REQUIRED DELIVERABLES

At completion, provide all of the following.

**35.1 Machine-readable artifacts**: canonical script registry, registry schema, dependency graph, command graph, duplicate cluster report, lifecycle report, risk report, validation report, migration mapping, deprecation registry.

**35.2 Runtime artifacts**: canonical entry point, canonical shared runtime libraries, doctor command, list/search/info commands, validation command, documentation generator, completion generator where implemented.

**35.3 Tests**: unit tests, contract tests, integration tests, failure-path tests, portability checks, regression tests for discovered defects.

**35.4 Integrations**: Mix, `just`, Make where retained, CI, git hooks, doctrine engine, docs indexes, DX tooling.

**35.5 Documentation**: architecture, command reference, contributing, testing, security, migration, troubleshooting, deprecations, ownership.

**35.6 Final reports**: a concise executive report and a detailed engineering report. The reports must distinguish: facts, measurements, decisions, remaining risks, temporary waivers, pre-existing failures, work completed, work intentionally out of scope.

---

## 36. COMPLETION CRITERIA

The mission is complete only when all applicable criteria pass.

**Inventory**: every tracked `scripts/**/*.*` file is inventoried; every public entry point is classified; every stable command has an owner, metadata, documentation, and tests appropriate to risk.

**Architecture**: canonical command interface exists; dependency direction is documented and enforced; shared runtime libraries are consolidated; no unexplained parallel `common` frameworks remain; no circular orchestration exists.

**Portability**: no maintained script contains hardcoded personal repository paths; working directory assumptions are eliminated or explicit; supported platforms are declared; platform-specific behavior is isolated and tested.

**Reliability**: failures propagate correctly; public scripts have standardized exit behavior; network operations have timeouts; retry loops have budgets; temp files are safe; cleanup and signals are handled; destructive commands have appropriate safeguards; production is never an implicit target.

**DRY**: duplicate responsibility clusters were resolved or explicitly justified; CI/hooks/docs do not duplicate script implementation or generated data; configuration has canonical sources.

**Testing**: shared shell libraries are unit-tested; public stable commands have contract tests; critical workflows have integration tests; failure paths are tested; generated documentation drift is tested; registry drift is tested.

**Enforcement**: new unmanaged scripts, hardcoded personal paths, undocumented stable commands, duplicate command IDs, and dangerous destructive scripts all fail validation; shared-library changes trigger affected tests; waivers are scoped and expire.

**Documentation**: `scripts/README.md`, architecture docs, generated command reference, contributor instructions, root navigation docs, and deprecated-path documentation are all current.

**Validation**: formatting passes for changed files; compilation passes for affected Elixir code; static script validation passes; script test suites pass; relevant doctrine gates pass; generated artifacts are clean; final `git diff --check` passes; final report is evidence-backed.

---

## 37. REQUIRED FINAL RESPONSE FORMAT

Your final response must contain:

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

## 38. EXECUTION DISCIPLINE

Keep a live mission ledger.

After each implementation batch record:

```yaml
batch:
scope:
findings:
decisions:
files_changed:
tests_run:
results:
regressions:
remaining:
next_batch:
```

Re-read the diff after each batch.

Do not allow scope to drift into unrelated application features.

However, modify adjacent files when necessary to integrate scripts correctly with: Mix tasks, `justfile`, Makefile, CI, hooks, doctrine checks, documentation, runtime configuration. That integration is explicitly in scope.

---

## 39. FIRST ACTIONS

Begin now with the following sequence:

1. Load current session and doctrine context.
2. Capture git baseline.
3. Discover repository-native validation commands.
4. Inventory every file under `scripts/`.
5. Build caller and dependency graphs.
6. Identify duplicate responsibility clusters.
7. Identify all hardcoded personal and machine-specific paths.
8. Identify current shared libraries and competing bootstrap patterns.
9. Identify all integrations from Mix, `just`, Make, CI and hooks.
10. Produce the target architecture and staged migration plan.
11. Immediately proceed into foundation implementation.
12. Continue through migration, testing, documentation and enforcement.
13. Stop only when completion criteria are satisfied or a proven external blocker prevents further execution.

Do not respond with a proposal alone. Perform the work.

No mercy toward duplication. No doubts unsupported by investigation. No fake abstractions. No false green status. No scripts subsystem left behind.
