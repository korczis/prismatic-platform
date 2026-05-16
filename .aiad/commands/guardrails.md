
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

**MANDATORY FIRST ACTION** (binding for `/guardrails`):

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


# Guardrails Check Command

**Command**: `/guardrails`
**Agent**: `cicd-guardrails-enforcer`
**Type**: Enforcement Command
**Version**: 1.0.0
**Created**: 2025-11-29 (CI/CD Unification Session)

## Purpose

Enforce the unified CI/CD workflow by detecting drift, validating canonical command usage, and generating fixes for any divergence between local development, Git hooks, GitLab CI, and GitHub Actions.

## Command Specification

```yaml
command-spec:
  name: guardrails
  version: 1.0.0
  agent: cicd-guardrails-enforcer
  category: enforcement
  authority: tactical
  classification: CICD_ENFORCEMENT

  parameters:
    - name: action
      type: string
      required: true
      enum:
        - check         # Full static validation + drift report
        - apply-fixes   # Generate merge-ready patches
        - policy-update # Update AIAD patterns
      description: Guardrails action to perform

    - name: scope
      type: string
      required: false
      enum: [all, hooks, gitlab, github, justfile, mix]
      default: all
      description: Scope of validation

    - name: output
      type: string
      required: false
      enum: [summary, detailed, patches]
      default: detailed
      description: Output format

  files_validated:
    - mix.exs
    - Justfile
    - .githooks/pre-commit
    - .githooks/pre-push
    - .gitlab-ci.yml
    - .gitlab-ci/*.yml
    - .github/workflows/*.yml
    - .aiad/patterns/*.md

  canonical_commands:
    fast: "mix check.fast"
    precommit: "mix check.precommit"
    ci: "mix check.ci"
    strict: "mix check.strict"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Syntax

```bash
# Full validation with drift report
/guardrails check

# Apply detected fixes
/guardrails apply-fixes

# Update AIAD patterns
/guardrails policy-update

# Validate specific scope
/guardrails check --scope=gitlab

# Get patch output only
/guardrails check --output=patches
```

## Output Structure

### Guardrails Check Output

```markdown
## 1. Drift Summary
- [ ] mix.exs: `check.precommit` alias present and correct
- [ ] Justfile: `precommit` recipe delegates to `mix check.precommit`
- [x] .githooks/pre-commit: Uses `mix check.precommit`
- [ ] .gitlab-ci/quality.yml: `quality:check` runs `mix check.precommit`
- [ ] .github/workflows/ci.yml: Smoke tests only, no duplication

## 2. Enforcement Verdict
**PASS** / **FAIL**

## 3. Fix Plan
1. Update `.gitlab-ci/deploy.yml` line 45: Change `action: rollback` to `action: stop`
2. Add missing `just format-check` recipe to Justfile
3. ...

## 4. Git Patches
\`\`\`diff
--- a/.gitlab-ci/deploy.yml
+++ b/.gitlab-ci/deploy.yml
@@ -42,7 +42,7 @@ deploy:rollback:
   environment:
     name: production
-    action: rollback
+    action: stop
\`\`\`

## 5. Post-Fix Validation Plan
\`\`\`bash
# Local validation
yamllint .gitlab-ci.yml .gitlab-ci/*.yml
just precommit

# CI will recheck
- quality:check
- quality:ci
\`\`\`
```

## Validation Rules

### Canonical Command Parity
All systems must use identical canonical commands:

| Layer | File | Must Use |
|-------|------|----------|
| Local | Justfile | `mix check.precommit`, `mix check.ci` |
| Hook | .githooks/pre-commit | `mix check.precommit` |
| Hook | .githooks/pre-push | `mix check.ci` |
| GitLab | quality:check | `mix check.precommit` |
| GitLab | quality:ci | `mix check.ci` |
| GitHub | ci.yml | Canonical commands or smoke tests |

### GitLab CI Schema Validation
- Valid environment actions: `start`, `stop`, `prepare`, `verify`, `access`
- Valid include syntax
- No deprecated keywords
- Proper YAML structure

### GitHub Actions Constraints
- Smoke tests only (not duplicating GitLab CI)
- Use canonical commands where applicable
- No custom quality gate logic

### Hook Correctness
- Must call canonical commands
- Proper shebang (`#!/bin/bash`)
- Exit on first error (`set -e`)
- Proper permissions (`chmod +x`)

## Critical Enforcement Rules

1. **Never invent new commands** - Only documented aliases permitted
2. **Never modify canonical aliases** - Unless explicitly authorized
3. **Never add new CI jobs** - Without mapping to canonical workflow
4. **Never delete deploy logic** - Deployment is sacrosanct
5. **Never weaken quality gates** - Gates can only be strengthened
6. **Minimal diffs only** - Surgical fixes, no over-engineering
7. **Anchor reasoning in canonical commands** - All decisions trace back
8. **Base on actual repository content** - No assumptions
9. **If unsure, STOP and ask** - Clarification before action

## Common Issues Detected

| Issue | Detection | Fix |
|-------|-----------|-----|
| Invalid env action | `action: rollback` | Change to `action: stop` |
| Non-canonical command | Custom script in hook | Replace with canonical |
| Duplicate CI job | GitHub duplicates GitLab | Remove or simplify |
| Missing hook | No pre-commit | Install via `just hooks-install` |
| Stale pattern | Pattern doesn't match impl | Update pattern file |

## Related Commands

- `/cicd-unified` - Full CI/CD workflow management
- `/gitlab-ci` - GitLab CI operations
- `/pre-push` - Pre-push check execution
- `/hooks` - Git hooks management

## Related Agents

- `cicd-guardrails-enforcer` - Primary enforcement agent
- `gitlab-ci-specialist` - GitLab expertise
- `quality-gate-enforcer` - Quality gates

## Related Patterns

- `.aiad/patterns/unified-developer-workflow.md`
- `.aiad/patterns/gitlab-ci-validation.md`

## Evolution Notes

**Source**: CI/CD Unification Session (2025-11-29)
**Innovation**: Declarative enforcement command for CI/CD consistency
**Pattern**: Static validation with actionable patches
**Mycelial Potential**: High - applicable to any project with multi-layer CI/CD

---

*Guardrails enforcement command ensuring zero divergence between canonical commands, Git hooks, and CI pipelines.*

**Maintained by**: AIAD Standard v1.0.0
**Last Updated**: 2025-11-29
**Command Path**: `.aiad/commands/guardrails.cmd.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
