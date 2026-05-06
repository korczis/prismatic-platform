
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/cicd-unified`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# Unified CI/CD Workflow Command

**Command**: `/cicd-unified`
**Agent**: `cicd-tooling-specialist`
**Type**: Domain Command
**Version**: 1.0.0
**Created**: 2025-11-29 (CI/CD Unification Session)

## Purpose

Orchestrate the unified CI/CD workflow across local development, Git hooks, GitLab CI, and GitHub Actions using canonical mix commands (`mix check.precommit`, `mix check.ci`).

## Command Specification

```yaml
command-spec:
  name: cicd-unified
  version: 1.0.0
  agent: cicd-tooling-specialist
  category: devops
  authority: tactical
  classification: DEVELOPMENT_WORKFLOW

  parameters:
    - name: action
      type: string
      required: true
      enum:
        - status          # Show workflow status across all systems
        - validate        # Validate canonical command alignment
        - repair          # Repair misalignment between systems
        - hooks-install   # Install Git hooks using core.hooksPath
        - precommit       # Run canonical precommit checks
        - ci              # Run canonical CI checks
        - sync            # Sync workflow definitions across systems
        - diagnose        # Full diagnostic of CI/CD infrastructure
      description: CI/CD workflow action to perform

    - name: target
      type: string
      required: false
      enum: [local, hooks, gitlab, github, all]
      default: all
      description: Target system(s) for the action

    - name: fix
      type: boolean
      required: false
      default: false
      description: Automatically apply fixes for detected issues

  canonical_commands:
    precommit: "mix check.precommit"
    ci: "mix check.ci"
    fast: "mix check.fast"
    strict: "mix check.strict"

  workflows:
    - unified-developer-workflow
    - git-hooks-integration
    - ci-pipeline-orchestration

  integration:
    - mix.exs (aliases)
    - Justfile
    - .githooks/pre-commit
    - .githooks/pre-push
    - .gitlab-ci.yml
    - .github/workflows/ci.yml

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Canonical Workflow Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                   UNIFIED CI/CD WORKFLOW                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│   LOCAL                  GIT HOOKS              CI PIPELINES    │
│   ──────                 ─────────              ────────────    │
│                                                                 │
│   just precommit    →    pre-commit    →    GitLab: quality:    │
│   just ci           →    pre-push      →    GitHub: ci.yml      │
│                                                                 │
│                     ALL DELEGATE TO:                            │
│                                                                 │
│                ┌──────────────────────┐                         │
│                │ mix check.precommit  │                         │
│                │ mix check.ci         │                         │
│                └──────────────────────┘                         │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## Mix Alias Definitions

```elixir
# CANONICAL ALIASES (Primary Entry Points)
defp aliases do
  [
    # Quick check (< 30 seconds)
    "check.fast": ["compile", "format --check-formatted"],

    # Pre-commit check (used by hooks and CI quality jobs)
    "check.precommit": [
      "format --check-formatted",
      "compile --warnings-as-errors --force",
      "credo --strict",
      "test"
    ],

    # Full CI check (used by push hooks and CI full jobs)
    "check.ci": [
      "format --check-formatted",
      "compile --warnings-as-errors --force",
      "credo --strict",
      "test --cover",
      "audit"
    ],

    # Strict mode (full analysis)
    "check.strict": [
      "check.ci",
      "quality.gates"
    ],

    # DEPRECATED (kept for backwards compatibility)
    precommit: ["check.precommit"],
    "pre.commit": ["check.precommit"],
    quality: ["check.precommit"],
    ci: ["check.ci"]
  ]
end
```

## Usage

### Show Workflow Status
```bash
/cicd-unified status
```
Displays alignment status across all CI/CD systems (local, hooks, GitLab, GitHub).

**Output**:
- Canonical command definitions
- Hook installation status
- GitLab CI alignment
- GitHub Actions alignment
- Inconsistency warnings

### Validate Alignment
```bash
/cicd-unified validate --target=all
```
Validates that all systems use the same canonical commands.

**Checks**:
- mix.exs aliases match expected definitions
- Justfile delegates to mix aliases
- Git hooks call canonical commands
- GitLab CI uses canonical commands
- GitHub Actions uses canonical commands

### Repair Misalignment
```bash
/cicd-unified repair --target=hooks --fix
```
Repairs detected misalignment between systems.

**Actions**:
- Updates hook scripts to use canonical commands
- Syncs Justfile recipes with mix aliases
- Updates CI pipeline job scripts

### Install Git Hooks
```bash
/cicd-unified hooks-install
```
Installs Git hooks using `git config core.hooksPath .githooks`.

**Actions**:
- Sets `core.hooksPath` to `.githooks`
- Verifies hook permissions (chmod +x)
- Validates hook scripts

### Run Precommit Checks
```bash
/cicd-unified precommit
```
Runs the canonical precommit check: `mix check.precommit`

**Includes**:
- `format --check-formatted`
- `compile --warnings-as-errors --force`
- `credo --strict`
- `test`

### Run CI Checks
```bash
/cicd-unified ci
```
Runs the canonical CI check: `mix check.ci`

**Includes**:
- All precommit checks
- `test --cover`
- `audit`

### Sync Workflow Definitions
```bash
/cicd-unified sync --target=all
```
Synchronizes workflow definitions across all systems.

**Syncs**:
- mix.exs aliases → Justfile recipes
- Canonical commands → Git hooks
- Canonical commands → GitLab CI
- Canonical commands → GitHub Actions

### Full Diagnostic
```bash
/cicd-unified diagnose
```
Performs comprehensive diagnostic of CI/CD infrastructure.

**Analyzes**:
- mix.exs alias definitions
- Justfile recipe consistency
- Git hook installation and content
- GitLab CI configuration
- GitHub Actions workflows
- Dependency versions
- Quality gate definitions

## Implementation Metrics (from Unification Session)

### Line Count Reduction

| System | Before | After | Reduction |
|--------|--------|-------|-----------|
| GitLab CI | 2,023 | 459 | 77% |
| GitHub Actions | 5,795 | 2,576 | 55% |
| Git Hooks | 410 | 67 | 84% |

### Consistency Improvements

- **Precommit Behavior**: Previously inconsistent (`precommit` vs `pre.commit`)
- **Hook Installation**: Previously manual, now uses `core.hooksPath`
- **CI Scripts**: Previously duplicated logic, now delegate to mix aliases

## Quality Gate Integration

### Mandatory Gates (Enforced by Canonical Commands)

1. **Format Check** - `mix format --check-formatted`
2. **Zero Warnings** - `mix compile --warnings-as-errors --force`
3. **Credo Strict** - `mix credo --strict`
4. **Tests Pass** - `mix test`
5. **Audit** - `mix audit` (CI only)

### Gate Configuration

```yaml
quality_gates:
  precommit:
    format: { tolerance: 0, blocking: true }
    warnings: { tolerance: 0, blocking: true }
    credo: { mode: strict, blocking: true }
    tests: { coverage: 95%, blocking: true }

  ci:
    all_precommit_gates: true
    audit: { blocking: true }
    coverage_report: { required: true }
```

## Error Handling

### Common Issues and Fixes

| Issue | Cause | Fix |
|-------|-------|-----|
| Hooks not running | `core.hooksPath` not set | `just hooks-install` |
| Precommit fails locally | Different behavior than CI | `/cicd-unified repair` |
| CI uses wrong commands | Legacy script not updated | `/cicd-unified sync` |
| Warnings in CI only | Different MIX_ENV | Check env-specific code |

## Related Commands

- `/gitlab-ci` - GitLab CI management
- `/evolve-quality-gates` - Quality gate evolution
- `/test` - Test execution
- `/deploy` - Deployment orchestration

## Related Agents

- `cicd-tooling-specialist` - Primary agent
- `gitlab-ci-specialist` - GitLab integration
- `qa-testing-specialist` - Testing coordination
- `deployment-commander` - Deployment coordination

## Related Files

- `mix.exs` - Canonical alias definitions
- `Justfile` - Task runner recipes
- `.githooks/pre-commit` - Pre-commit hook
- `.githooks/pre-push` - Pre-push hook
- `.gitlab-ci.yml` - GitLab CI configuration
- `.gitlab-ci/` - Modular GitLab CI templates
- `.github/workflows/ci.yml` - GitHub Actions CI
- `docs/guides/development/CLI-CHEATSHEET.md` - Developer reference

## Evolution Notes

**Source**: CI/CD Unification Session (2025-11-29)
**Innovation**: Single source of truth for quality checks across all systems
**Pattern**: Canonical commands delegated through all tooling layers
**Mycelial Potential**: High - workflow patterns applicable to all projects
**Business Impact**: 55-84% code reduction, consistent developer experience

---

*Unified CI/CD workflow command ensuring consistent quality gates across local development, Git hooks, and CI pipelines through canonical mix command delegation.*

**Maintained by**: AIAD Standard v1.0.0
**Last Updated**: 2025-11-29
**Command Path**: `.aiad/commands/cicd-unified.cmd.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
