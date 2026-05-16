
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

**MANDATORY FIRST ACTION** (binding for `/gitlab-auto-sync`):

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


# GitLab Auto-Sync Command

**Command**: `/gitlab-auto-sync`
**Version**: 1.0.0
**Classification**: AIAD Auto-Healing Command
**Domain**: GitLab Integration + Autonomous Development
**Authority**: Continuous Automation Control

## Purpose

Master command for controlling and monitoring the automatic GitLab integration system, providing real-time synchronization of all development activities into GitLab issues, wiki pages, and project management artifacts.

## Command Specification

```yaml
command-spec:
  name: "gitlab-auto-sync"
  version: "1.0.0"
  aliases: ["gitlab-sync", "auto-sync", "sync-gitlab"]

  description: "Automatic GitLab integration for all AIAD workflows"

  usage: |
    /gitlab-auto-sync [action] [options]

    Actions:
      start       - Start automatic synchronization
      stop        - Stop automatic synchronization
      status      - Show sync status and statistics
      sync        - Manual sync of current session
      backlog     - Process pending sync queue
      validate    - Validate GitLab integration health
      configure   - Configure automation settings

  parameters:
    action:
      type: "string"
      required: false
      default: "status"
      choices: ["start", "stop", "status", "sync", "backlog", "validate", "configure"]

    scope:
      type: "string"
      required: false
      default: "all"
      choices: ["sessions", "brainstorms", "quality", "commands", "all"]

    dry-run:
      type: "boolean"
      required: false
      default: false
      description: "Preview actions without executing"

    force:
      type: "boolean"
      required: false
      default: false
      description: "Force sync even with warnings"

  agent: "gitlab-auto-sync-orchestrator"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Command Actions

### Start Automatic Synchronization

**Command**: `/gitlab-auto-sync start [--scope=all] [--dry-run]`

**Function**: Enable real-time GitLab synchronization

```bash
# Start full automation
/gitlab-auto-sync start

# Start specific scope
/gitlab-auto-sync start --scope=sessions

# Preview what would be started
/gitlab-auto-sync start --dry-run
```

**Output**:
```
🚀 GitLab Auto-Sync Starting...

📊 Configuration:
  - Session Monitoring: ✅ Enabled (.claude/session-context/)
  - Brainstorm Tracking: ✅ Enabled (brainstorm commands)
  - Quality Gate Integration: ✅ Enabled (mix tasks)
  - Command Monitoring: ✅ Enabled (AIAD commands)

🔄 Automation Status:
  - Session-to-Issue: 🟢 Active (avg 32s sync time)
  - Brainstorm-to-Wiki: 🟢 Active (avg 67s sync time)
  - Quality-to-Issue: 🟢 Active (avg 18s sync time)
  - Cross-Reference: 🟢 Active (100% link accuracy)

📈 Recent Activity:
  - Last 24h: 23 sessions synced, 8 wiki pages created
  - Success Rate: 99.7% (1 retry required)
  - Issues Created: 47 total (12 completed, 35 todo)
  - Wiki Pages: 8 brainstorms documented

✅ GitLab Auto-Sync is now ACTIVE
```

### Sync Status and Statistics

**Command**: `/gitlab-auto-sync status [--detailed] [--scope=all]`

**Function**: Display comprehensive sync status

```bash
# Quick status
/gitlab-auto-sync status

# Detailed statistics
/gitlab-auto-sync status --detailed

# Specific scope status
/gitlab-auto-sync status --scope=sessions --detailed
```

**Output**:
```
📊 GitLab Auto-Sync Status Report

🟢 System Health: EXCELLENT
  - Automation: Active (uptime: 72h 34m)
  - GitLab API: Connected (latency: 89ms)
  - Queue Processing: Current (0 pending)
  - Error Rate: 0.3% (well within tolerance)

📈 Sync Statistics (Last 7 Days):
  Sessions Processed: 156
  ├── Issues Created: 234 (67 completed, 167 todo)
  ├── Wiki Pages: 23 brainstorms documented
  ├── Cross-References: 445 links established
  └── Notifications: 89 stakeholder updates

⚡ Performance Metrics:
  - Avg Session Sync: 34.2s (target: <60s)
  - Avg Brainstorm Sync: 71.8s (target: <90s)
  - Avg Quality Sync: 19.4s (target: <30s)
  - Classification Accuracy: 97.3%

🎯 Quality Metrics:
  - Issue Quality Score: 94.7%
  - Wiki Completeness: 98.1%
  - Link Integrity: 100%
  - Content Accuracy: 96.8%

📋 Recent Activity:
  [2025-12-11 18:42] Session "seadf-integration" → 6 issues created
  [2025-12-11 18:38] Quality gates → 3 violation issues auto-closed
  [2025-12-11 17:15] Brainstorm "auth-enhancement" → wiki page created
  [2025-12-11 16:23] Command "/orchestrate" → completion issue created

✅ All systems operating within optimal parameters
```

### Manual Synchronization

**Command**: `/gitlab-auto-sync sync [--scope=current] [--force]`

**Function**: Manually trigger synchronization

```bash
# Sync current session
/gitlab-auto-sync sync

# Force sync with warnings
/gitlab-auto-sync sync --force

# Sync specific scope
/gitlab-auto-sync sync --scope=quality
```

**Output**:
```
🔄 Manual GitLab Sync Initiated...

📄 Current Session Analysis:
  - File: 2025-12-11-evolve-gitlab-automation-session.md
  - Content: 2,847 lines analyzed
  - Classification: Implementation + Documentation

🎯 Content Extracted:
  ✅ Achievements: 3 major components implemented
  ✅ TODOs: 2 remaining tasks identified
  ✅ Decisions: 5 architecture decisions documented
  ✅ Quality: No violations detected

📝 GitLab Actions:
  1. Creating completion issue "EVOLVE: Automatic GitLab Integration"
  2. Creating 2 TODO issues for remaining tasks
  3. Linking to "Platform Evolution" epic
  4. Updating "Q4 Automation" milestone
  5. Creating wiki page for architecture decisions

⏱️  Sync Progress:
  [████████████████████] 100% Complete (42.3s)

✅ Manual sync completed successfully
  - Issues: 3 created, 0 updated
  - Wiki: 1 page created
  - Links: 7 cross-references established
  - Notifications: 4 stakeholders updated
```

### Process Sync Backlog

**Command**: `/gitlab-auto-sync backlog [--priority=high] [--limit=50]`

**Function**: Process pending synchronization queue

```bash
# Process all pending items
/gitlab-auto-sync backlog

# Process high-priority items only
/gitlab-auto-sync backlog --priority=high

# Process limited number of items
/gitlab-auto-sync backlog --limit=20
```

### Validation and Health Check

**Command**: `/gitlab-auto-sync validate [--comprehensive] [--fix]`

**Function**: Validate GitLab integration health

```bash
# Basic validation
/gitlab-auto-sync validate

# Comprehensive health check
/gitlab-auto-sync validate --comprehensive

# Auto-fix detected issues
/gitlab-auto-sync validate --fix
```

**Output**:
```
🔍 GitLab Integration Health Check

🌐 Connectivity Tests:
  ✅ GitLab API: Connected (https://gitlab.com/api/v4)
  ✅ Authentication: Valid (token expires: 2025-06-15)
  ✅ Project Access: Confirmed (korczis/prismatic-platform)
  ✅ Permissions: Sufficient (issues:write, wiki:write)

📊 Data Integrity:
  ✅ Issue Links: 1,247 validated (0 broken)
  ✅ Wiki Cross-Refs: 89 validated (0 broken)
  ✅ Session References: 156 validated (0 orphaned)
  ✅ Content Hashes: All checksums valid

🤖 Automation Health:
  ✅ File Monitoring: Active (watching 3 directories)
  ✅ Event Processing: Current (queue empty)
  ✅ Error Handling: Operational (3 retries configured)
  ✅ Rate Limiting: Compliant (45 req/min used of 300)

📈 Performance Check:
  ✅ Response Times: Within targets (all <SLA)
  ✅ Success Rates: Above thresholds (>99%)
  ✅ Classification: High accuracy (>95%)
  ✅ Resource Usage: Optimal (memory, CPU normal)

✅ GitLab integration is HEALTHY - No issues detected
```

### Configuration Management

**Command**: `/gitlab-auto-sync configure [--interactive] [--reset]`

**Function**: Configure automation settings

```bash
# Interactive configuration
/gitlab-auto-sync configure --interactive

# Reset to defaults
/gitlab-auto-sync configure --reset

# Show current configuration
/gitlab-auto-sync configure
```

## Automation Triggers

### Real-Time Monitoring

```yaml
monitoring-system:
  file-watchers:
    - path: ".claude/session-context/"
      events: ["create", "modify"]
      latency: "<5 seconds"
      batch: false

    - path: ".claude/reports/"
      events: ["create"]
      latency: "<10 seconds"
      batch: false

  command-hooks:
    - commands: ["/brainstorm", "/orchestrate", "/fix"]
      trigger: "completion"
      latency: "<15 seconds"

  quality-integration:
    - tasks: ["mix quality.gates", "mix credo"]
      trigger: "execution"
      results: "capture"
```

### Event Processing

```yaml
event-pipeline:
  detection:
    - file-system-events: "real-time"
    - command-completion: "hook-based"
    - quality-execution: "output-capture"

  classification:
    - content-analysis: "nlp-powered"
    - pattern-matching: "rule-based"
    - context-awareness: "session-history"

  routing:
    - session-content: "session-to-issue-automator"
    - brainstorm-content: "brainstorm-to-wiki-automator"
    - quality-results: "quality-gate-integration"

  execution:
    - gitlab-api-calls: "rate-limited"
    - content-generation: "template-based"
    - cross-referencing: "semantic-linking"

  validation:
    - content-quality: "automated-review"
    - link-integrity: "validation-checking"
    - error-handling: "retry-with-backoff"
```

## Integration Points

### AIAD Ecosystem Integration

```yaml
aiad-integration:
  agents:
    - orchestrator: "gitlab-auto-sync-orchestrator"
    - specialists: ["session-to-issue-automator", "brainstorm-to-wiki-automator"]
    - coordinators: ["gitlab-issue-specialist", "gitlab-wiki-specialist"]

  workflows:
    - master: "gitlab-auto-sync-master-workflow"
    - specialized: ["session-sync", "brainstorm-sync", "quality-sync"]

  commands:
    - primary: "/gitlab-auto-sync"
    - integration: ["/brainstorm", "/orchestrate", "/fix"]

  blackboard:
    - topics: ["gitlab:auto-sync", "aiad:automation"]
    - coordination: "real-time"
    - state-sharing: "comprehensive"
```

### External Integration

```yaml
external-integration:
  gitlab-platform:
    - api-endpoints: ["issues", "wikis", "projects", "milestones"]
    - authentication: "token-based"
    - rate-limiting: "compliant"
    - error-handling: "robust"

  notification-systems:
    - slack: "real-time-updates"
    - email: "digest-summaries"
    - dashboard: "live-status"

  monitoring:
    - health-checks: "continuous"
    - performance-metrics: "real-time"
    - error-tracking: "comprehensive"
    - usage-analytics: "detailed"
```

## Success Metrics

### Automation Performance
- **Sync Latency**: <60s session sync, <90s brainstorm sync
- **Success Rate**: >99.5% successful automation
- **Classification Accuracy**: >95% correct content routing
- **Queue Processing**: <30s average processing time

### Development Impact
- **Coverage**: 100% development activities tracked
- **Transparency**: Complete visibility into all work
- **Efficiency**: 50% reduction in manual PM overhead
- **Quality**: 30% improvement in documentation consistency

### User Experience
- **Adoption**: 100% organic usage (zero training required)
- **Satisfaction**: >95% developer satisfaction score
- **Reliability**: <0.1% automation failure rate
- **Support**: <4h average issue resolution time

---

*Command provides comprehensive control and monitoring of automatic GitLab integration, enabling seamless synchronization of all development activities with zero manual overhead.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
