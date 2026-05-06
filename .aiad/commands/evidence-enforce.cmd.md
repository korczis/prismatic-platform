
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

**MANDATORY FIRST ACTION** (binding for `/evidence-enforce`):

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


# /evidence-enforce Command

**Version**: 1.0.0
**Status**: Production Ready
**Authority**: ARCHER SUPREME
**Last Updated**: 2025-12-20

---

## Command Specification

```command-spec
name: evidence-enforce
description: Enforce evidence linking on all closed GitLab issues
category: quality
priority: critical
auto_execute: true
triggers:
  - on_issue_close
  - on_commit_push
  - nightly_scan

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Usage

```bash
# Full enforcement scan
/evidence-enforce

# Check specific issue range
/evidence-enforce --issues 900-945

# Generate report only (no modifications)
/evidence-enforce --dry-run

# Force re-scan of already processed issues
/evidence-enforce --force
```

---

## Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `--issues` | range | all | Issue ID range to process |
| `--dry-run` | bool | false | Preview without modifications |
| `--force` | bool | false | Re-process already evidenced issues |
| `--report` | string | - | Generate report (markdown/json/csv) |
| `--commit-pattern` | regex | auto | Pattern to match commits |

---

## Workflow

### Step 1: Scan Closed Issues

```elixir
# Fetch all closed issues from GitLab
closed_issues = GitLab.list_issues(state: :closed)
```

### Step 2: Check Evidence Status

```elixir
# For each issue, check if evidence comment exists
issues_without_evidence =
  closed_issues
  |> Enum.filter(&missing_evidence?/1)
```

### Step 3: Match Commits

```elixir
# Match commits based on issue patterns
commit_matches = CommitMatcher.find_matching_commits(issue)
```

### Step 4: Add Evidence

```elixir
# Add evidence comment to issue
GitLab.add_comment(issue_id, format_evidence(commit))
```

### Step 5: Generate Report

```elixir
# Generate compliance report
Report.generate(:evidence_enforcement, results)
```

---

## Commit Matching Patterns

The command automatically matches commits to issues based on:

1. **Issue Reference**: `#123`, `Issue #123`, `Fixes #123`
2. **Conventional Commits**: `fix(scope):`, `feat(scope):`
3. **File Patterns**: Commits affecting files mentioned in issue
4. **Keyword Matching**: `mock`, `stub`, `placeholder`, `TODO`

---

## Evidence Format

### Standard Format

```markdown
**Evidence:** Fixed in commit [HASH](URL) - MESSAGE
```

### Multiple Commits

```markdown
**Evidence:** Fixed in multiple commits:
- [HASH1](URL1) - MESSAGE1
- [HASH2](URL2) - MESSAGE2
```

### Partial Fix

```markdown
**Evidence (Partial):** Addressed in commit [HASH](URL) - MESSAGE
**Note:** Additional work may be required.
```

---

## Integration with Quality Gates

```yaml
quality_gate:
  name: evidence-enforcement
  severity: blocking
  check:
    - all_closed_issues_have_evidence
  on_failure:
    - notify_team
    - block_merge
```

---

## Metrics and Reporting

### Tracked Metrics

- Total closed issues
- Issues with evidence
- Issues without evidence
- Auto-matched commits
- Manual review required
- Evidence accuracy rate

### Report Output

```markdown
# Evidence Enforcement Report
Date: 2025-12-20
Project: prismatic-platform

## Summary
- Total Closed Issues: 935
- Issues with Evidence: 935 (100%)
- Auto-Matched: 890 (95.2%)
- Manual Review: 45 (4.8%)

## Details
[Issue-by-issue breakdown...]
```

---

## Error Handling

### Missing Evidence

```
Warning: Issue #123 has no evidence
Action: Searching for matching commits...
Result: Found commit abc123 (confidence: 95%)
Applied: Evidence comment added
```

### No Matching Commit

```
Warning: Issue #456 has no matching commits
Action: Flagging for manual review
Result: Added to manual review queue
```

---

## Automation Schedule

| Trigger | Frequency | Action |
|---------|-----------|--------|
| Issue Close | Immediate | Add evidence |
| Commit Push | Immediate | Link to issues |
| Nightly Scan | 02:00 UTC | Full scan |
| Weekly Report | Sunday 00:00 UTC | Generate report |

---

## Related Commands

- `/quality-enforce` - Full quality enforcement
- `/gitlab-sync` - Sync GitLab state
- `/commit` - Create commits with auto-linking

---

**Command Status**: Production
**Auto-Execute**: Enabled
**Compliance**: MANDATORY

*"Every closure deserves its evidence. Every commit tells a story."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
