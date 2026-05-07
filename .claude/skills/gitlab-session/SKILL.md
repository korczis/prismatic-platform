---
"name": "gitlab-session"
"description": "Smart GitLab session management - auto-create issues, sync context, track progress programmatically"
"argument-hint": "[SESSION-OPERATION] [--issue-template=standard|quality|feature] [--sync-mode=auto|manual]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write, WebFetch"
"version": "1.0.0"
"category": "session-management"
"classification": "GITLAB SESSION COORDINATION"
"operational-authority": "Session-GitLab Integration"
"mission-type": "Automated Session Context Management"
"auto-routing": "GITLAB API SPECIALIST"
"output": "GITLAB ISSUE + SESSION CONTEXT + PROGRESS TRACKING"
"requires-user-input": "false"
"interactive": "optional"
"estimated-duration": "30s-2 minutes"
"success-metrics": "GitLab issue created/updated, context synchronized, progress tracked"
"quality-gates": "GitLab API validation, issue format compliance, context integrity"
---

**Supreme Command Note**: GITLAB-SESSION addresses the critical bottleneck identified in platform analysis: manual GitLab workflow management. It provides programmatic GitLab API integration, eliminating the manual issue creation and progress tracking that blocks development workflows.

## Critical Problem Solved

**Before**: Manual workflow - create GitLab issue, manually update, manually link to session context
**After**: Automated workflow - session start triggers GitLab API, context syncs automatically, progress updates real-time

**Impact**: Removes primary development bottleneck, enables full Trinity System integration

## Core Operations

### Session Initialization
```bash
# Automatic session start
/gitlab-session start --type=feature --title="Implement user authentication"
```

**Process**:
1. Check for existing session context (`.claude/session-context/LATEST_SESSION.md`)
2. Create GitLab issue via API with session metadata
3. Link issue to session context file (URL in description)
4. Initialize session tracking in quality DNA
5. Create branch if needed (`feature/session-ISSUE-ID`)

**Expected Output**:
```markdown
# 🔗 GitLab Session Initialized

## Issue Created
- **Issue**: https://gitlab.com/korczis/prismatic-platform/-/issues/1457
- **Title**: Implement user authentication
- **Labels**: `session-active`, `feature`, `authentication`
- **Branch**: feature/session-1457
- **Assignee**: @korczis

## Session Context
- **File**: .claude/session-context/2026-02-17-user-authentication-session.md
- **Frame Stack**: Initialized (Frame 0)
- **Quality DNA**: Updated with session start

## Trinity Integration
- **GitLab**: ✅ Connected (API validated)
- **AIAD**: ✅ Agent coordination enabled
- **Self-Healing**: ✅ Session monitoring active

Next: Begin work - all commits will auto-update issue #1457
```

### Progress Synchronization
```bash
# Automatic sync (runs after major actions)
/gitlab-session sync --mode=auto
```

**Smart Detection**:
- New commits → Update issue with commit messages
- Quality gate passes → Add ✅ quality status
- Test results → Update test coverage metrics
- File changes → Link modified files to issue
- Agent activity → Document agent coordination

**Real-Time Updates**:
```markdown
# Automated GitLab Issue Update (Issue #1457)

## Session Progress (Updated: 2026-02-17 14:23:45)

### Files Modified (3)
- ✅ apps/prismatic_auth/lib/auth_service.ex (authenticated user management)
- ✅ apps/prismatic_web/lib/controllers/auth_controller.ex (web endpoints)
- 🔄 apps/prismatic_auth/test/auth_service_test.exs (in progress)

### Quality Status
- **Compilation**: ✅ Zero warnings
- **Quality Gates**: ✅ 12/13 checks pass (1 typespec missing)
- **Test Coverage**: 94.2% → 96.8% (+2.6%)
- **Performance**: ✅ All endpoints < 100ms

### Agent Activity
- `auth-security-specialist`: JWT implementation analysis
- `test-coverage-specialist`: Test generation for auth flows
- `quality-guardian-supreme`: Quality validation complete

### Next Actions
- [ ] Complete auth_service_test.exs (remaining typespec)
- [ ] Add OAuth2 integration tests
- [ ] Update documentation
```

## Issue Template System

### Standard Template
```bash
/gitlab-session start --template=standard --title="Fix sidebar positioning"
```

**Generated Issue**:
```markdown
## Session: Fix sidebar positioning

**Session ID**: 2026-02-17-sidebar-fix
**Context File**: [session-context.md](link-to-file)
**Branch**: feature/session-1458

### Objective
Fix sidebar positioning across promo site templates

### Success Criteria
- [ ] All 15 templates have consistent sidebar placement
- [ ] TailwindCSS rebuilt and validated
- [ ] Zola build completes without errors
- [ ] No visual regressions

### Session Tracking
- **Quality Score**: Will be tracked automatically
- **Files Modified**: Will be updated as session progresses
- **Agent Coordination**: AIAD agents will be documented here

### Auto-Generated Updates
This issue will be automatically updated as session progresses.
```

### Quality Template
```bash
/gitlab-session start --template=quality --title="Eliminate unsafe map access violations"
```

**Enhanced Quality Tracking**:
- Violation count tracking
- Before/after quality scores
- Specific quality gate results
- Regression test creation status

### Feature Template
```bash
/gitlab-session start --template=feature --title="Add dark mode support"
```

**Feature Development Tracking**:
- Feature requirement checklist
- Implementation milestone tracking
- Test coverage requirements
- Documentation status

## Context Synchronization

### Automatic Context Upload
```bash
# Triggered automatically on major session events
/gitlab-session upload-context --event=commit
```

**Process**:
1. Read current session context file
2. Extract key decisions, progress, challenges
3. Update GitLab issue description with structured summary
4. Maintain version history in issue comments
5. Link to full context file in repository

### Bidirectional Sync
**GitLab → Session**: Issue label changes reflected in session priorities
**Session → GitLab**: Session progress automatically updates issue status

## Advanced Features

### Multi-Session Coordination
```bash
/gitlab-session coordinate --sessions=all-active
```

**Cross-Session Analysis**:
- Detect overlapping file modifications
- Identify dependency conflicts
- Suggest session merge/reorder
- Coordinate agent resource allocation

### Session Analytics
```bash
/gitlab-session analytics --timeframe=7-days
```

**Metrics Dashboard**:
```markdown
# 📊 Session Analytics (Last 7 Days)

## Session Performance
- **Sessions Completed**: 12/15 (80% success rate)
- **Average Duration**: 2h 34m
- **Quality Score Impact**: +8.2 points average
- **Agent Efficiency**: 94% (agents completed assigned tasks)

## Bottleneck Analysis
- **Top Delay**: Quality gate violations (avg 23 min delay)
- **Most Time-Consuming**: Compilation warnings (avg 15 min)
- **Quickest Resolution**: Test creation (avg 3 min)

## Success Patterns
- **Best Time to Start**: 9-11 AM (highest success rate: 95%)
- **Optimal Session Length**: 1.5-3 hours (92% completion)
- **Most Effective Agent Combos**: quality-guardian + compilation-specialist (98% success)
```

### Emergency Session Recovery
```bash
/gitlab-session recover --session-id=PLAT-1456
```

**Recovery Process**:
- Detect interrupted sessions (no completion status)
- Analyze partial progress from GitLab + quality DNA
- Restore session context and frame stack
- Resume from last successful checkpoint
- Update GitLab issue with recovery status

## GitLab API Integration

### Required Environment
```bash
export GITLAB_TOKEN="glpat-xxxxxxxxxxxxxxxxxxxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
export GITLAB_API_URL="https://gitlab.com/api/v4"
```

### API Operations
| Operation | GitLab API Call | Frequency |
|-----------|----------------|-----------|
| **Create Issue** | POST /projects/:id/issues | Session start |
| **Update Issue** | PUT /projects/:id/issues/:issue_iid | Every commit, quality check |
| **Add Comment** | POST /projects/:id/issues/:issue_iid/notes | Major milestones |
| **Create Branch** | POST /projects/:id/repository/branches | Session start (optional) |
| **Update Labels** | PUT /projects/:id/issues/:issue_iid | Status changes |

### Rate Limiting & Reliability
- **Rate Limit**: 300 requests/minute (GitLab free tier)
- **Retry Strategy**: Exponential backoff on 429 responses
- **Circuit Breaker**: Disable API after 5 consecutive failures
- **Fallback Mode**: Continue session without GitLab sync if API unavailable

## Integration with Platform Systems

### Quality DNA Integration
```bash
# Triggered automatically
/gitlab-session sync-quality-dna --session=current
```

**Quality Score Tracking**:
- Before/after session quality scores
- Quality improvement attribution to session
- Cross-app quality impact analysis
- Quality regression early warning

### AIAD Agent Coordination
**Agent Assignment Tracking**:
- Which agents were deployed for session
- Agent performance metrics (completion time, success rate)
- Agent resource utilization
- Cross-agent collaboration patterns

### Trinity System Integration
**Complete Trinity Coordination**:
1. **GitLab**: Issue management, progress tracking, branch coordination
2. **AIAD**: Agent deployment, task coordination, expertise routing
3. **Self-Healing**: Quality monitoring, automatic recovery, system health

## Error Handling & Edge Cases

### GitLab API Failures
```bash
# Manual recovery when API fails
/gitlab-session fallback --mode=local-only
```

**Fallback Strategy**:
- Continue session in local-only mode
- Store updates in local queue
- Retry API sync when service recovers
- Merge local changes when API available

### Session Conflicts
```bash
# Detect and resolve session conflicts
/gitlab-session resolve-conflict --sessions=PLAT-1456,PLAT-1457
```

**Conflict Types**:
- **File Overlap**: Both sessions modify same files
- **Agent Competition**: Both sessions request same specialist agents
- **Quality Gate Blocking**: One session's quality violations block another
- **GitLab Branch Conflicts**: Multiple sessions on same branch

## Performance & Efficiency

### Session Startup Time
- **Cold Start**: 15-30 seconds (GitLab API + context initialization)
- **Warm Start**: 3-5 seconds (existing session resume)
- **Emergency Recovery**: 10-15 seconds (context restoration)

### Background Sync
- **Commit Hooks**: Auto-sync on every commit (<2 seconds)
- **Quality Gates**: Sync after each quality check (<1 second)
- **Agent Activity**: Batch sync every 5 minutes (reduces API calls)

### Session History
- **Context Files**: Preserved permanently in `.claude/session-context/`
- **GitLab Issues**: Permanent record with full history
- **Quality DNA**: Long-term quality trend tracking
- **Agent Performance**: Historical agent effectiveness analysis

## Tips for Maximum Efficiency

1. **Start Every Session**: Always begin with `/gitlab-session start`
2. **Let Sync Happen**: Don't disable auto-sync - it prevents issues
3. **Use Templates**: Choose appropriate issue template for context
4. **Review Analytics**: Check weekly session performance for optimization
5. **Handle Conflicts Early**: Resolve session conflicts before they block progress

**GitLab Session Status**: ✅ Active (NEW - High Priority)
**Version**: 1.0.0
**Last Updated**: 2026-02-17
**Integration**: GitLab API v4, Quality DNA, Trinity System, AIAD Agents

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
