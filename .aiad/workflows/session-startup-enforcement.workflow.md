# Session Startup Enforcement Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Session Startup Enforcement
**Version**: 2.0.0
**Classification**: P0 MANDATORY - System Critical
**Domain**: Session Management
**Authority**: System Protocol - ABSOLUTE
**Created**: 2025-12-11
**Source**: Migrated from .claude/workflows/SESSION-STARTUP-ENFORCEMENT-WORKFLOW.md

## Workflow Specification

```yaml
workflow-spec:
  id: "session-startup-enforcement"
  name: "Session Startup Enforcement"
  version: "2.0.0"
  description: "Mandatory session startup workflow that executes automatically on every Claude Code session, ensuring zero context loss and complete documentation awareness"

  agents:
    primary: "session-context-manager"
    support:
      - "platform-state-analyzer"
      - "executive-brief-generator"

  commands:
    primary: "/debrief"
    integration:
      - "/evolve"
      - "/health"

  phases:
    - id: "documentation_check"
      name: "Documentation Currency Check"
      duration: "50-200ms"
      priority: "ABSOLUTE"
      actions:
        - "verify_claude_md"
        - "verify_agent_registry"
        - "verify_aiad_readme"
        - "find_latest_session"

    - id: "context_loading"
      name: "Context Loading"
      duration: "50-200ms"
      actions:
        - "scan_session_context"
        - "load_latest_session"
        - "parse_metadata"
        - "extract_accomplishments"

    - id: "platform_analysis"
      name: "Platform State Analysis"
      duration: "1-2s"
      actions:
        - "check_compilation"
        - "quality_assessment"
        - "test_status"
        - "production_readiness"

    - id: "debrief_generation"
      name: "Debrief Generation"
      duration: "200-500ms"
      actions:
        - "generate_summary"
        - "compile_state"
        - "list_deliverables"
        - "recommend_steps"

    - id: "await_directive"
      name: "Await User Directive"
      duration: "immediate"
      actions:
        - "display_debrief"
        - "update_blackboard"
        - "signal_ready"
        - "wait_for_input"

  triggers:
    - type: "automatic"
      event: "session_start"

  enforcement:
    priority: "P0"
    exceptions: "none"
    automation: "self_executing"

  success_criteria:
    context_loss: "0%"
    orientation_time: "<3s"
    documentation_currency: "verified"
    automatic_execution: "100%"
```

## MANDATORY ENFORCEMENT NOTICE

**THIS WORKFLOW IS NON-NEGOTIABLE AND EXECUTES AUTOMATICALLY ON EVERY CLAUDE CODE SESSION START**

Every Claude Code session MUST:
1. Load and validate latest CLAUDE.md
2. Load latest session context
3. Display platform state debrief
4. Verify documentation currency
5. Await user directive

**NO EXCEPTIONS** - This is P0 priority, system-critical infrastructure.

## Phase 0: Documentation Currency Check (MANDATORY FIRST)

**Duration**: 50-200ms
**Priority**: ABSOLUTE - Execute before ANY other action

### Required Documentation Loads

| Document | Location | Purpose |
|----------|----------|---------|
| **CLAUDE.md** | `/CLAUDE.md` | Platform instructions |
| **AGENT_REGISTRY.md** | `.claude/AGENT_REGISTRY.md` | Agent ecosystem |
| **AIAD README** | `.aiad/README.md` | AIAD standard |
| **Latest Session** | `.claude/session-context/*.md` | Previous context |
| **COMMAND_REGISTRY.md** | `.claude/COMMAND_REGISTRY.md` | Commands |

### Validation Steps

```bash
# Step 1: Verify CLAUDE.md exists and is recent
stat -f "%Sm" CLAUDE.md

# Step 2: Verify AGENT_REGISTRY.md exists
stat -f "%Sm" .claude/AGENT_REGISTRY.md

# Step 3: Verify AIAD README exists
stat -f "%Sm" .aiad/README.md

# Step 4: Find latest session context
ls -t .claude/session-context/*.md | head -1
```

### Currency Alerts

If any document is **older than 7 days**, display warning:
```
DOCUMENTATION CURRENCY WARNING
The following documents may be outdated:
- CLAUDE.md: Last updated [DATE]

Consider running `/evolve` to refresh documentation.
```

## Phase 1: Context Loading (Automatic)

**Duration**: 50-200ms
**Lead Agent**: `session-context-manager`

### Process Steps

1. **Scan** `.claude/session-context/` for latest session
2. **Load** most recent session file by modification time
3. **Parse** session metadata (mission, files, deliverables, quality, next steps)
4. **Extract** key accomplishments and pending items

## Phase 2: Platform State Analysis

**Duration**: 1-2 seconds
**Lead Agent**: `platform-state-analyzer`

### Process Steps

1. **Check compilation status**
   ```bash
   mix compile --warnings-as-errors --force 2>&1 | grep -c "warning"
   ```

2. **Quick quality assessment**
   - Quality Score (from mix quality.gates)
   - Perfect domains count
   - Outstanding QDP estimate

3. **Test suite status** (summary only)
   ```bash
   mix test --max-failures 1 2>&1 | tail -5
   ```

4. **Production readiness assessment**
   - APPROVED / REVIEW / BLOCKED

## Phase 3: Debrief Generation

**Duration**: 200-500ms
**Lead Agent**: `executive-brief-generator`

### Required Output Format

```markdown
## Session Debrief

**Context loaded**: [session-context-file-path]
**Previous session**: [Date] - [Mission Name]

### Quick Summary
[2-3 sentences summarizing previous session achievements]

### Platform State
- **Compilation**: [X warnings or CLEAN]
- **Quality Score**: [XX/100] ([Y/13 perfect domains])
- **Tests**: [Summary]
- **Production**: [STATUS]

### Key Deliverables (Previous Session)
1. [deliverable-1]
2. [deliverable-2]
3. [deliverable-3]

### Recommended Next Steps
1. [priority-1]
2. [priority-2]
3. [priority-3]

### Documentation Status
- CLAUDE.md: v[X.Y.Z] (Updated: [DATE])
- AGENT_REGISTRY.md: v[X.Y.Z] (Updated: [DATE])
- AIAD: v[X.Y.Z] (Updated: [DATE])

**Ready for directive.**
```

## Phase 4: Await User Directive

**Duration**: Immediate
**Lead Agent**: `session-manager`

### Process Steps

1. **Display** complete debrief to user
2. **Load** context into working memory
3. **Update** MCP Blackboard with session state (if available)
4. **Signal** ready: "Ready for directive."
5. **WAIT** for user input - DO NOT take action without directive

## Enforcement Hooks

### Git Hook Integration

The following hooks enforce this workflow:
- `.claude/hooks/session-start-capture` - Captures baseline state
- `.claude/hooks/session-context-absolute-enforcement` - Validates context saves
- `.claude/hooks/end-of-session-enforcement` - Ensures session closure

### Pre-commit Enforcement

All commits are blocked unless:
1. Session context is current
2. QDP quota is met (50 QDP in CRISIS phase)
3. Quality gates pass

## Success Metrics

- **Zero Context Loss**: 100% session continuity
- **Instant Orientation**: < 3 seconds to full context
- **Documentation Currency**: All docs verified current
- **Automatic Execution**: Runs on EVERY session start
- **User-Driven Workflow**: No action until directive received

## Restoration Instructions

If session startup fails:

```bash
# Manual context load
cat .claude/session-context/$(ls -t .claude/session-context/*.md | head -1)

# Manual documentation verification
head -10 CLAUDE.md
head -10 .claude/AGENT_REGISTRY.md
head -10 .aiad/README.md

# Manual platform state check
mix compile --warnings-as-errors --force
mix test --max-failures 1
```

## Integration Points

- **AIAD Ecosystem**: Automatic AIAD context loading
- **MCP Blackboard**: Session state synchronization
- **Quality Gates**: Pre-session verification
- **Enforcement Hooks**: Git hook integration

---

**Classification**: P0 MANDATORY | **Authority**: System Protocol - ABSOLUTE | **Enforcement**: Self-Executing

*Ensures zero context loss, complete documentation awareness, and seamless session continuity across all Claude Code sessions.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
