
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

**MANDATORY FIRST ACTION** (binding for `/check`):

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


# /check - Verification & Integrity Command

**Command**: `/check [scope] [verification-type]`
**Agent**: `verification-integrity-commander`
**Category**: Quality Assurance
**Priority**: P0 - Critical

---

## Purpose

Comprehensive verification that claims and results from previous executions are true, tested, and verified. Maintains integrity of the platform's operational claims and LEGENDARY quality standards.

## Synopsis

```bash
/check [scope] [verification-type]
```

| Argument | Options | Default |
|----------|---------|---------|
| `scope` | `session`, `commit`, `reports`, `claims`, `all` | `session` |
| `verification-type` | `quick`, `thorough`, `forensic` | `thorough` |

## Verification Scopes

### Session Scope
- Validates session context claims
- Cross-references file changes
- Verifies metrics accuracy
- Confirms completion status

### Commit Scope
- Validates commit messages vs changes
- Checks file completeness
- Verifies compilation status
- Confirms test results

### Reports Scope
- Cross-references report metrics
- Validates statistical claims
- Verifies evidence support
- Confirms reproducibility

### All Scope
- Comprehensive platform verification
- All claims cross-referenced
- Full test execution
- Complete integrity audit

## Verification Levels

| Level | Duration | Coverage |
|-------|----------|----------|
| `quick` | < 30s | Syntax, existence, basic metrics |
| `thorough` | 1-5m | Full cross-reference, tests, analysis |
| `forensic` | 5-30m | Deep analysis, history, reproducibility |

## Examples

```bash
# Verify current session claims
/check session

# Deep commit verification
/check commit thorough

# Full platform forensic check
/check all forensic

# Quick sanity check
/check quick
```

## Output

### Verification Report
- Claims verified count
- Discrepancies found
- Confidence scores
- Recommended actions

### Status Levels
- **VERIFIED**: All claims confirmed
- **PARTIAL**: Some discrepancies found
- **FAILED**: Significant integrity issues

## Integration

- **AIAD**: Full integration with `/evolve`, `/commit`, `/test`
- **Telemetry**: Events for monitoring and alerting
- **Workflows**: Post-evolution, pre-commit, release checks

---

```yaml
command-spec:
  name: check
  version: "1.0.0"
  category: quality-assurance
  agent: verification-integrity-commander
  aliases:
    - verify
    - validate
  parameters:
    - name: scope
      type: string
      default: session
      options: [session, commit, reports, claims, all]
    - name: verification-type
      type: string
      default: thorough
      options: [quick, thorough, forensic]
  outputs:
    - verification_report
    - confidence_scores
  integration:
    aiad: true
    telemetry: true

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
