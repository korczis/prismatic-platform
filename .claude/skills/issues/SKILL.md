---
name: issues
description: Intelligent issue tracking command for automatic extraction, management, and synchronization.
---

# /issues Command

Intelligent issue tracking command for automatic extraction, management, and synchronization.

## Command Specification

```yaml
command-spec:
  id: issues
  name: "Issue Tracking"
  version: "1.0.0"
  category: project_management

  parameters:
    - name: action
      type: string
      required: true
      values: [extract, list, start, complete, progress, sync, report]
      description: "Action to perform"

    - name: target
      type: string
      required: false
      description: "Issue ID, hierarchical ID, or file path"

    - name: options
      type: string
      required: false
      description: "Additional options (--mode, --system, --percent)"

  examples:
    - "/issues extract path/to/spec.md"
    - "/issues list --status in_progress"
    - "/issues start L1.2.3"
    - "/issues progress L1.2.3 75"
    - "/issues complete L1.2.3"
    - "/issues sync github"
    - "/issues report"
```

## Description

The `/issues` command provides comprehensive issue tracking capabilities:

## Actions

### extract - Extract Issues from Text

Extract issues from a file or text:

```
/issues extract path/to/specification.md
/issues extract --mode hybrid --source "my-project"
```

**Options:**

- `--mode`: Extraction mode (pattern, llm, hybrid)
- `--source`: Source identifier for tracking
- `--auto-start`: Auto-start first issue

**Example:**

```
/issues extract docs/ARCHITECTURE.md --mode hybrid

Extracted 15 issues from docs/ARCHITECTURE.md:
- L1.1 [architecture] Design storage layer (20 min)
- L1.2 [architecture] Define API contracts (15 min)
- L2.1 [implementation] Implement ETS adapter (30 min)
...

Total: 15 issues, 4.5 hours estimated
```

### list - List Issues

List issues with optional filters:

```
/issues list
/issues list --status in_progress
/issues list --priority p1 --labels implementation
```

**Filters:**

- `--status`: Filter by status (todo, in_progress, blocked, review, done)
- `--priority`: Filter by priority (p0, p1, p2, p3)
- `--labels`: Filter by labels
- `--assignee`: Filter by assignee

**Example:**

```
/issues list --status in_progress

In Progress Issues (3):
┌──────────┬────────────────────────────┬──────────┬──────────┐
│ ID       │ Title                      │ Progress │ Time     │
├──────────┼────────────────────────────┼──────────┼──────────┤
│ L1.2.3   │ Implement auth middleware  │ 60%      │ 45/60min │
│ L2.1.1   │ Design dashboard layout    │ 30%      │ 15/30min │
│ L3.4     │ Write integration tests    │ 10%      │ 5/60min  │
└──────────┴────────────────────────────┴──────────┴──────────┘
```

### start - Start Working on Issue

Begin work on an issue:

```
/issues start L1.2.3
/issues start L1.2.3 --assignee @korczis
```

**Example:**

```
/issues start L1.2.3

Started: L1.2.3 - Implement auth middleware
Status: todo → in_progress
Started at: 2025-12-10T10:30:00Z
Estimated: 60 minutes

Next steps:
1. Review related files: lib/auth/*.ex
2. Check dependencies: L1.2.1, L1.2.2 (completed ✓)
3. Run tests: mix test test/auth/
```

### progress - Update Progress

Update issue progress percentage:

```
/issues progress L1.2.3 75
/issues progress L1.2.3 100  # Auto-completes when 100%
```

**Example:**

```
/issues progress L1.2.3 75

Updated: L1.2.3 - Implement auth middleware
Progress: 60% → 75%
Time logged: +15 minutes (total: 60/60min)
ETA: 15 minutes remaining

Status: in_progress (unchanged)
```

### complete - Complete Issue

Mark issue as done:

```
/issues complete L1.2.3
/issues complete L1.2.3 --skip-review
```

**Example:**

```
/issues complete L1.2.3

Completing: L1.2.3 - Implement auth middleware

Pre-completion checks:
✓ All tests passing
✓ Quality gates satisfied
✓ No blocking issues

Status: in_progress → done
Completed at: 2025-12-10T11:15:00Z
Actual time: 65 minutes (estimated: 60)

Triggered: issue-completed.pipe
Unblocked: L1.2.4, L2.1.1 (2 issues)
```

### sync - Sync to External System

Synchronize issues with external tracker:

```
/issues sync github
/issues sync gitlab --dry-run
/issues sync jira --project PLAT
```

**Systems:**

- `github` - GitHub Issues
- `gitlab` - GitLab Issues
- `jira` - Jira Issues
- `linear` - Linear Issues

**Example:**

```
/issues sync github

Syncing to GitHub (myorg/myrepo)...

Results:
- Created: 5 issues
- Updated: 8 issues
- Closed: 3 issues
- Errors: 0

Created Issues:
- #142: [L1.2.3] Implement auth middleware
- #143: [L1.2.4] Add session handling
...

View at: https://github.com/myorg/myrepo/issues
```

### report - Generate Report

Generate issue tracking report:

```
/issues report
/issues report --format markdown
/issues report --period week
```

**Example:**

```
/issues report

# Issue Tracking Report
Generated: 2025-12-10T11:30:00Z

## Summary
- Total issues: 45
- Completed: 28 (62%)
- In progress: 8 (18%)
- Blocked: 2 (4%)
- Todo: 7 (16%)

## Time Tracking
- Estimated total: 32 hours
- Actual total: 28.5 hours
- Velocity: 112% (ahead of estimate)

## This Week
- Completed: 12 issues
- Started: 5 issues
- Average completion time: 45 min

## Blocked Issues
1. L2.3.1 - Waiting for API spec (blocked 2 days)
2. L3.1.2 - External dependency unavailable

## Recommendations
1. Prioritize unblocking L2.3.1
2. Consider splitting L3.4 (large estimate)
3. Review estimates for similar tasks
```

## Integration

### With Agents

The command integrates with:

- `issue-tracking-specialist` - Core issue management
- `code-specialist` - Code-related issue updates
- `test-specialist` - Test completion validation
- `review-specialist` - Code review workflow

### With Pipelines

Triggers these pipelines:

- `issue-created.pipe` - After extraction
- `issue-started.pipe` - On start
- `issue-completed.pipe` - On completion
- `issue-blocked.pipe` - When blocked

### With External Systems

Supports bidirectional sync with:

- GitHub Issues (labels, milestones, assignees)
- GitLab Issues (labels, milestones, assignees)
- Jira (projects, sprints, custom fields)
- Linear (projects, cycles, priorities)

## Configuration

Add to `.claude/settings.json`:

```json
{
  "issues": {
    "default_extraction_mode": "hybrid",
    "auto_sync_system": "github",
    "sync_on_complete": true,
    "time_tracking": true,
    "pipelines_enabled": true
  }
}
```

## Tips

1. **Batch Extraction**: Extract from multiple files at once
1. **Smart Dependencies**: Let the system infer dependencies
1. **Regular Syncs**: Sync to external systems frequently
1. **Progress Updates**: Update progress as you work
1. **Use Labels**: Leverage the label taxonomy for filtering

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
