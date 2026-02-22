# Evidence Enforcement Pipeline

**Version**: 1.0.0
**Status**: Production Ready
**Category**: Quality Assurance
**Trigger**: on_issue_close, on_commit, nightly
**Authority**: ARCHER SUPREME
**Last Updated**: 2025-12-20

---

## Pipeline Specification

```pipeline-spec
name: evidence-enforcement
version: 1.0.0
category: quality
trigger_events:
  - on_issue_close
  - on_commit_push
  - schedule: "0 2 * * *"
inputs:
  - issue_id: optional
  - commit_hash: optional
  - force: boolean
outputs:
  - compliance_report
  - evidence_comments
  - metrics_update
```

---

## Description

The Evidence Enforcement Pipeline ensures every closed GitLab issue has traceable commit evidence. This pipeline runs automatically on issue closure, commit push, and nightly scans to maintain 100% evidence compliance.

---

## Pipeline Stages

### Stage 1: Issue Discovery

```yaml
stage: discovery
description: Identify issues requiring evidence
actions:
  - fetch_closed_issues
  - filter_unprocessed
  - prioritize_by_age
output: issue_list
```

### Stage 2: Evidence Check

```yaml
stage: evidence_check
description: Check existing evidence status
actions:
  - scan_issue_comments
  - detect_evidence_pattern
  - mark_status
output: issues_needing_evidence
```

### Stage 3: Commit Matching

```yaml
stage: commit_matching
description: Match commits to issues
actions:
  - fetch_recent_commits
  - pattern_match_references
  - keyword_correlation
  - temporal_proximity_check
output: matched_pairs
```

### Stage 4: Evidence Application

```yaml
stage: evidence_application
description: Add evidence comments
actions:
  - format_evidence_comment
  - post_to_gitlab
  - verify_success
output: applied_evidence
```

### Stage 5: Reporting

```yaml
stage: reporting
description: Generate compliance report
actions:
  - aggregate_metrics
  - generate_report
  - update_dashboard
  - emit_telemetry
output: compliance_report
```

---

## Matching Algorithms

### 1. Direct Reference Matching

```regex
Patterns:
  - #(\d+)
  - Issue #(\d+)
  - Fixes #(\d+)
  - Closes #(\d+)
  - Resolves #(\d+)
```

### 2. Keyword Correlation

```yaml
issue_keywords:
  - mock
  - stub
  - placeholder
  - TODO
  - FIXME
  - bug
  - feature
  - enhancement

commit_keywords:
  - fix
  - feat
  - refactor
  - chore
  - implement
  - add
  - remove
  - update
```

### 3. Conventional Commit Analysis

```regex
Pattern: ^(fix|feat|refactor|chore|docs|test|perf)\(([^)]+)\):(.+)$
Groups: [type, scope, subject]
Matching: scope or subject correlates with issue title/description
```

### 4. Temporal Proximity

```yaml
window: 48_hours
logic: Commits made shortly before issue closure likely related
weight: 0.3
```

---

## Evidence Format

### Standard Format

```markdown
**Evidence:** Fixed in commit [HASH](URL) - MESSAGE
```

### Multiple Commits

```markdown
**Evidence:** Resolved in multiple commits:
- [HASH1](URL1) - MESSAGE1
- [HASH2](URL2) - MESSAGE2
```

### Low Confidence Match

```markdown
**Evidence (Auto-matched, review recommended):**
Potentially fixed in commit [HASH](URL) - MESSAGE
```

---

## Integration Points

### Quality Gates

```elixir
# .githooks/pre-commit
evidence_check:
  enabled: true
  fail_on_missing: false
  warn_on_missing: true
```

### GitLab CI

```yaml
evidence-scan:
  stage: post-deploy
  script:
    - mix evidence.enforce
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
```

### Telemetry

```elixir
# Emitted events
[:evidence, :enforcement, :scan, :start]
[:evidence, :enforcement, :scan, :complete]
[:evidence, :enforcement, :evidence, :added]
[:evidence, :enforcement, :match, :failed]
```

---

## Metrics

| Metric | Description | Target |
|--------|-------------|--------|
| `evidence_coverage` | % of closed issues with evidence | 100% |
| `auto_match_rate` | % of issues auto-matched | >90% |
| `manual_review_rate` | % requiring manual review | <10% |
| `time_to_evidence` | Avg time from close to evidence | <1 min |
| `match_accuracy` | Correct match rate | >99% |

---

## Error Handling

### GitLab API Errors

```yaml
strategy: retry_with_backoff
max_retries: 3
backoff_ms: [1000, 2000, 4000]
on_failure: log_and_continue
```

### No Matching Commits

```yaml
strategy: flag_for_review
action: create_issue_label "needs-evidence"
notification: weekly_digest
```

### Rate Limiting

```yaml
max_requests_per_minute: 100
throttle_strategy: token_bucket
queue_overflow: defer_to_next_scan
```

---

## Configuration

```yaml
evidence_enforcement:
  enabled: true
  auto_apply: true
  confidence_threshold: 0.85
  max_commits_to_search: 100
  patterns:
    references:
      - "#(\\d+)"
      - "Issue #(\\d+)"
      - "Fixes #(\\d+)"
    keywords:
      - mock
      - stub
      - placeholder
  schedule:
    nightly: "0 2 * * *"
    on_close: immediate
    on_push: immediate
```

---

## Related Pipelines

- `quality-gates.pipeline` - Quality enforcement
- `gitlab-sync.pipeline` - GitLab synchronization
- `commit-coordination.pipeline` - Commit management

---

**Pipeline Status**: Active
**Auto-Execute**: Enabled
**Compliance**: MANDATORY

*"Every closure tells a story. Evidence makes it true."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
