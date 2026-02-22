# GitLab Issue Sync Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Classification**: Integration Workflow
**Authority**: Tactical Coordination
**Status**: Production Ready

---

## Workflow Specification

```workflow-spec
id: gitlab-issue-sync-workflow
version: 1.0.0
classification: integration-workflow

phases:
  - id: validate
    name: Validate Configuration
    timeout_ms: 5000

  - id: load
    name: Load Internal Issues
    timeout_ms: 10000

  - id: map
    name: Map Labels and States
    timeout_ms: 5000

  - id: sync
    name: Synchronize to GitLab
    timeout_ms: 60000

  - id: report
    name: Generate Report
    timeout_ms: 5000

triggers:
  - on-commit
  - periodic
  - manual

dependencies:
  - gitlab-issue-sync-specialist
  - prismatic-issues-tracker
```

---

## Purpose

End-to-end workflow for synchronizing internal issues to GitLab with validation, mapping, and comprehensive reporting.

## Phases

### Phase 1: Validate Configuration (5s max)
1. Check `GITLAB_TOKEN` is set
2. Verify `GITLAB_PROJECT_ID` exists
3. Test API connectivity
4. Validate project access

**Success Criteria**: All configuration valid, API accessible

### Phase 2: Load Internal Issues (10s max)
1. Fetch all issues from internal tracker
2. Apply filters (status, priority, labels)
3. Load issue history and metadata
4. Identify sync candidates

**Success Criteria**: Issues loaded, candidates identified

### Phase 3: Map Labels and States (5s max)
1. Map internal labels to GitLab scoped labels
2. Translate 8-state lifecycle to open/closed
3. Map priorities to GitLab labels
4. Prepare issue payloads

**Label Mapping**:
| Internal | GitLab |
|----------|--------|
| architecture | type::architecture |
| implementation | type::implementation |
| testing | type::testing |
| bug | type::bug |
| p0 | priority::critical |
| p1 | priority::high |

**Success Criteria**: All issues mapped correctly

### Phase 4: Synchronize to GitLab (60s max)
1. Create new issues (not yet synced)
2. Update existing issues (state changed)
3. Close completed issues
4. Add comments for significant changes

**Success Criteria**: All operations completed, errors logged

### Phase 5: Generate Report (5s max)
1. Count created/updated/closed
2. List any errors
3. Update sync metadata
4. Emit telemetry events

**Success Criteria**: Report generated, events emitted

## Error Handling

### Non-Blocking Mode
- Sync failures don't block development
- Errors logged with full context
- Retry scheduled for failed operations

### Retry Strategy
- Exponential backoff (1s, 2s, 4s, 8s)
- Max 3 retries per operation
- Circuit breaker for API issues

## Integration Points

### Pre-Commit Hook
```bash
# .githooks/pre-commit (Phase 5)
if [ -f "./.githooks/gitlab-issue-enforcer.sh" ]; then
    ./.githooks/gitlab-issue-enforcer.sh
fi
```

### AutoSync GenServer
```elixir
# Periodic sync every 5 minutes
Prismatic.Issues.AutoSync.start_link([])
```

### Telemetry
```elixir
# Events emitted
[:prismatic, :issues, :autosync, :sync_start]
[:prismatic, :issues, :autosync, :sync_complete]
[:prismatic, :issues, :autosync, :sync_error]
```

## Monitoring

### Dashboard
- Sync success rate
- Issues synced per hour
- Error rate trend
- Latency percentiles

### Alerts
- Sync failure rate > 10%
- API connectivity issues
- Authentication failures

## Related

- Agent: `gitlab-issue-sync-specialist`
- Command: `/gitlab-sync`
- Documentation: `docs/GITLAB_ISSUE_TRACKING.md`

---

**Authority**: ARCHER SUPREME
**Created**: 2025-12-11
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
