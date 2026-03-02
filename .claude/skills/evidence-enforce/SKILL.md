---
name: evidence-enforce
description: Enforce evidence linking on all closed GitLab issues with comprehensive audit trails and forensic documentation
---

# /evidence-enforce - Evidence Enforcement Command

**Version**: 1.0.0
**Status**: Production Ready
**Authority**: ARCHER SUPREME
**Last Updated**: 2025-12-20

---

## Command Specification

```yaml
command-spec:
  name: evidence-enforce
  description: Enforce evidence linking on all closed GitLab issues
  category: quality
  priority: critical
  auto_execute: true
  triggers:
    - on_issue_close
    - on_commit_push
    - nightly_scan
```

---

## Purpose

Enforce evidence linking on all closed GitLab issues with comprehensive audit trails, commit matching, and forensic documentation to ensure complete traceability and compliance.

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

- **Issue ID References**: `#123`, `issue-123`, `closes #123`
- **Branch Name Patterns**: `feature/issue-123`, `fix-123`
- **Commit Message Keywords**: `fix`, `implement`, `resolve`
- **Temporal Correlation**: Commits near issue close date
- **Author Matching**: Same author as issue assignee

---

## Evidence Format

Generated evidence includes:

```markdown
## Evidence Linking

**Commit**: `abc123ef` - Brief commit message
**Author**: John Doe <john@example.com>
**Date**: 2025-12-20T14:30:00Z
**Branch**: feature/issue-123

**Changes**:
- Modified: `lib/module.ex` (+25, -10)
- Added: `test/module_test.exs` (+45, -0)

**Verification**: ✅ Automated evidence linking by /evidence-enforce
```

---

## Quality Gates

- ✅ All closed issues must have evidence
- ✅ Evidence must include commit hash
- ✅ Evidence must include author information
- ✅ Evidence must include file changes summary
- ✅ Evidence timestamp must be valid

---

## Integration

### GitLab Webhooks
- Automatic trigger on issue close
- Real-time evidence enforcement
- Immediate compliance verification

### CI/CD Pipeline
```yaml
evidence_check:
  stage: quality
  script:
    - /evidence-enforce --dry-run
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
```

---

## Enforcement Block

```yaml
enforcement:
  doctrine: "evidence-based-development"
  version: "1.0.0"
  compliance: mandatory
  audit_trail: required
  forensic_documentation: enabled
```

---

## Related Documentation

- [Evidence Policy](.aiad/policies/enforced-evidence.policy.md)
- [GitLab Integration](docs/integrations/gitlab.md)
- [Audit Trail Requirements](.aiad/policies/audit-trail.policy.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)