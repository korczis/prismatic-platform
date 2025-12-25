# /gitlab-sync Command

**Classification**: Issue Tracking Integration
**Authority**: Tactical Execution
**Status**: Production Ready

---

## Command Specification

```command-spec yaml
id: "gitlab-sync"
name: "/gitlab-sync"
version: 1.0.0
classification: integration-command
agent: gitlab-issue-sync-specialist

parameters:
  - name: mode
    type: enum
    values: [sync, dry-run, status, list]
    default: sync
    description: Operation mode

  - name: filters
    type: object
    optional: true
    description: Filter issues by status, priority, labels

triggers:
  - slash-command: /gitlab-sync
  - cli: mix issues sync gitlab
```

---

## Purpose

Synchronize issues between Prismatic Platform and GitLab with bidirectional support, automatic label mapping, and comprehensive state management.

## Usage

### Slash Command
```
/gitlab-sync                    # Full sync to GitLab
/gitlab-sync dry-run            # Preview changes
/gitlab-sync status             # Show sync status
/gitlab-sync list               # List synced issues
```

### CLI Equivalent
```bash
mix issues sync gitlab          # Full sync
mix issues sync gitlab --dry-run # Preview
mix issues list                 # List all issues
```

## Workflow

1. **Load Issues**: Fetch all internal issues from tracker
2. **Filter**: Apply status/priority/label filters
3. **Map Labels**: Convert internal labels to GitLab scoped labels
4. **Translate State**: Convert 8-state to GitLab open/closed
5. **Sync**: Create/update/close issues on GitLab
6. **Report**: Display sync results

## Output

### Sync Mode
```
GitLab Issue Sync Complete
  Created: 3 issues
  Updated: 5 issues
  Closed: 1 issue
  Errors: 0
```

### Dry-Run Mode
```
GitLab Issue Sync (DRY RUN)
  Would create: 3 issues
  Would update: 5 issues
  Would close: 1 issue
```

### Status Mode
```
GitLab AutoSync Status
  Enabled: true
  Auto-sync: true
  Sync on completion: true
  Last sync: 2025-12-11 08:15:00
  Sync count: 42
  Error count: 0
```

## Configuration

Requires environment variables:
- `GITLAB_TOKEN` - GitLab Personal Access Token
- `GITLAB_PROJECT_ID` - Target project (e.g., korczis/prismatic-platform)
- `GITLAB_ENABLED` - Enable/disable integration
- `GITLAB_AUTO_SYNC` - Enable automatic sync

## Error Handling

- Non-blocking operation (doesn't stop on errors)
- Comprehensive logging
- Retry with exponential backoff
- Telemetry events emitted

## Related

- Agent: `gitlab-issue-sync-specialist`
- Workflow: `gitlab-sync-workflow`
- Documentation: `docs/GITLAB_ISSUE_TRACKING.md`

---

**Authority**: ARCHER SUPREME
**Created**: 2025-12-11
**Status**: Production Ready
