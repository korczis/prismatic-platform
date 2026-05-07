---
"name": "pre-push"
"description": "local quality enforcement mirroring CI pipeline Problem Solved: Git hooks not installed leads to"
---

# Pre-Push Command

**Created**: 2025-11-28 (Evolution based on CI/CD Diagnostic Session) **Pattern Source**: Unified
local quality enforcement mirroring CI pipeline **Problem Solved**: Git hooks not installed leads to
CI failures on push

## Command Specification

`command-spec yaml command-spec: id: "pre-push" name: "/pre-push" agent: "cicd-coordinator" category: "quality-assurance" purpose: "Run the exact same quality checks locally that CI will run remotely" description: | Unified local quality command that executes all checks that CI/CD pipeline will enforce. This prevents push failures by catching issues before push. Addresses the critical finding: local git hooks are often NOT INSTALLED, causing developers to discover quality issues only when CI rejects their push. capabilities: - "Zero-warning compilation (dev/test/prod) - same as CI" - "Credo strict mode enforcement - same as CI" - "Code formatting validation - same as CI" - "Static analysis (String.to_atom, Process.sleep, guards)" - "TODO format validation" - "Optional: Full test suite" - "Hook installation verification and guidance" parameters: - name: "scope" type: "string" required: false default: "standard" options: ["quick", "standard", "full", "ci-mirror"] description: | quick: format + compile only (~10s) standard: format + compile + credo (~30s) full: standard + tests (~2-5min) ci-mirror: exact CI pipeline locally (~5-10min) - name: "env" type: "string" required: false default: "all" options: ["dev", "test", "prod", "all"] description: "Which MIX_ENV to compile" - name: "fix" type: "boolean" required: false default: false description: "Auto-fix formatting issues before checking" - name: "install-hooks" type: "boolean" required: false default: false description: "Install git hooks if not already installed" workflow: - "Check if git hooks are installed (warn if not)" - "Optionally install hooks with --install-hooks" - "Optionally auto-fix format with --fix" - "Run format check (mix format --check-formatted)" - "Run compilation (mix compile --warnings-as-errors --force)" - "Run Credo (mix credo --strict)" - "Run static analysis gates (mix quality.gates)" - "Optionally run tests (--scope full/ci-mirror)" - "Report results with guidance on failures" success_criteria: - "Zero compilation warnings in selected environments" - "All Credo strict checks pass" - "Code properly formatted" - "All static analysis gates pass" - "Tests pass (if --scope full/ci-mirror)" integration: commands: - "/quality-gates" # Delegates to for gate enforcement - "/test" # For full scope test execution - "/hooks" # For hook management tooling: justfile: "just pre-commit" mix_alias: "mix precommit" git_hook: ".githooks/pre-push" ci_alignment: github_workflow: ".github/workflows/quality-gates.yml" gitlab_ci: ".gitlab-ci.yml"`

## Usage Examples

```bash
# Quick check before push (10 seconds)
/pre-push quick

# Standard check (recommended, 30 seconds)
/pre-push
/pre-push standard

# Full check with tests (2-5 minutes)
/pre-push full

# Mirror exact CI pipeline (what CI will run)
/pre-push ci-mirror

# Auto-fix formatting first
/pre-push --fix

# Check only dev environment
/pre-push --env dev

# Install hooks and run check
/pre-push --install-hooks
```

## Implementation Details

### Quick Scope (~10 seconds)

```bash
mix format --check-formatted
mix compile --warnings-as-errors --force
```

### Standard Scope (~30 seconds)

```bash
mix format --check-formatted
MIX_ENV=dev mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors --force
mix credo --strict
```

### Full Scope (~2-5 minutes)

```bash
# Standard scope plus:
mix test --cover
```

### CI-Mirror Scope (~5-10 minutes)

```bash
# Exact CI pipeline commands:
mix format --check-formatted
MIX_ENV=dev mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors --force
MIX_ENV=prod mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix test --cover
```

## Error Guidance

### On Format Failure

```
❌ Code not formatted
💡 Run: mix format
   Or use: /pre-push --fix
```

### On Compilation Warning

```
❌ Compilation warnings detected
💡 To see warnings: mix compile --force
   CI will fail with these warnings.
   Fix all warnings before pushing.
```

### On Credo Failure

```
❌ Credo violations detected
💡 Run: mix credo --strict
   Review and fix all violations.
   Priority: high/critical first.
```

### On Hooks Not Installed

```
⚠️  Git hooks not installed!
   Your commits won't be checked locally.

💡 Install hooks:
   just hooks-install
   Or: /pre-push --install-hooks

   This ensures quality checks run before every commit,
   preventing CI failures.
```

## Relationship to Existing Tools

| Tool | Scope | When to Use | |------|-------|-------------| | `just check` | ~30s | Quick dev
feedback | | `just pre-commit` | ~1-2min | Before committing | | `/pre-push` | Configurable | Before
pushing (recommended) | | `/quality-gates` | Comprehensive | Full gate validation | | CI Pipeline |
Full | Automatic on push |

## Evolution Context

**Problem Identified**: CI/CD diagnostic session (2025-11-28) found: - Git hooks NOT installed in
`.git/hooks/` - 3 overlapping GitHub Actions workflows - Redundant tooling across Justfile, Mix
aliases, scripts - Developers discovering issues only at CI rejection

**Solution**: Single unified command that: 1. Warns about missing hooks 2. Runs exact same checks as
CI 3. Provides clear fix guidance 4. Offers configurable scope for different needs

**Expected Impact**: - 90%+ reduction in CI push failures - Faster feedback loop (local vs CI) -
Clearer developer workflow - Single source of truth for quality checks

---

**Evolution Source**: CI/CD Diagnostic Session 2025-11-28 **Implementation Priority**: High
(addresses critical developer friction) **Validation**: Aligns with GitHub Actions quality-gates.yml

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
