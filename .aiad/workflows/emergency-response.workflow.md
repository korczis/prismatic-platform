# Emergency Response Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Emergency Response
**Version**: 1.0.0
**Classification**: Crisis Response | P0 Operations
**Domain**: Crisis Management
**Authority**: ARCHER SUPREME
**Created**: 2025-12-11
**Source**: Synthesized from emergency protocols

## Workflow Specification

```yaml
workflow-spec:
  id: "emergency-response"
  name: "Emergency Response"
  version: "1.0.0"
  description: "Crisis response workflow for critical system issues with rapid assessment, coordinated multi-squad response, and comprehensive recovery procedures"

  agents:
    primary: "archer-supreme"
    support:
      - "alpha-squad-commander"
      - "bravo-squad-commander"
      - "charlie-squad-commander"
      - "infrastructure-specialist"
      - "qa-validation-specialist"

  commands:
    primary: "/emergency"
    integration:
      - "/archer-supreme"
      - "/fix"
      - "/health"

  phases:
    - id: "rapid_assessment"
      name: "Rapid Assessment"
      duration: "2-5min"
      actions:
        - "identify_severity"
        - "classify_type"
        - "assess_scope"
        - "determine_response"

    - id: "squad_deployment"
      name: "Squad Deployment"
      duration: "1-2min"
      actions:
        - "activate_squads"
        - "assign_missions"
        - "establish_coordination"

    - id: "parallel_response"
      name: "Parallel Response"
      duration: "15-60min"
      actions:
        - "alpha_operations"
        - "bravo_operations"
        - "charlie_operations"
        - "progress_monitoring"

    - id: "stabilization"
      name: "Stabilization"
      duration: "5-15min"
      actions:
        - "verify_resolution"
        - "run_health_checks"
        - "confirm_stability"

    - id: "documentation"
      name: "Post-Incident Documentation"
      duration: "10-20min"
      actions:
        - "create_incident_report"
        - "document_lessons"
        - "update_runbooks"

  triggers:
    - type: "command"
      command: "/emergency"
    - type: "event"
      event: "critical_failure"
    - type: "alert"
      alert: "production_down"

  success_criteria:
    response_time: "<5 minutes"
    resolution_time: "<1 hour (P0)"
    regression: "0"
    documentation: "complete"
```

## Overview

Crisis response workflow for critical system issues with rapid assessment, coordinated multi-squad response, and comprehensive recovery procedures.

## Emergency Classifications

### P0 - Critical (PRODUCTION DOWN)

**Characteristics**:
- Production system unavailable
- Data loss risk
- All users affected
- Revenue/business impact

**Response Time**: <5 minutes
**Resolution Target**: <1 hour
**Authority**: ARCHER SUPREME

### P1 - High (MAJOR DEGRADATION)

**Characteristics**:
- Significant feature unavailable
- Performance severely degraded
- Many users affected
- Customer-facing impact

**Response Time**: <15 minutes
**Resolution Target**: <4 hours
**Authority**: Platform Command

### P2 - Medium (PARTIAL IMPACT)

**Characteristics**:
- Non-critical feature affected
- Workaround available
- Limited users affected
- Minor business impact

**Response Time**: <1 hour
**Resolution Target**: <24 hours
**Authority**: Domain Command

## Phase 1: Rapid Assessment (2-5 minutes)

### Identify Severity

```markdown
## Severity Assessment

**Symptoms**:
- [List observable symptoms]

**Impact**:
- Users affected: [number/percentage]
- Features impacted: [list]
- Business impact: [revenue/operations]

**Classification**: [P0/P1/P2]
```

### Classify Type

**Types**:
1. **Infrastructure Failure** - Servers, network, databases
2. **Application Error** - Code bugs, crashes, exceptions
3. **Data Corruption** - Database issues, inconsistencies
4. **Security Incident** - Breaches, attacks, vulnerabilities
5. **Performance Crisis** - Slowdowns, timeouts, capacity
6. **Integration Failure** - External API, dependencies

### Determine Response Level

| Severity | Squads | Coordination |
|----------|--------|--------------|
| P0 | ALL | ARCHER SUPREME |
| P1 | ALPHA + BRAVO | Platform Command |
| P2 | Single Squad | Domain Command |

## Phase 2: Squad Deployment (1-2 minutes)

### Squad Roles

**ALPHA Squad** - Critical Operations
- P0 fixes
- Production deployments
- Data recovery
- Security response

**BRAVO Squad** - Rapid Response
- Quick fixes
- Configuration changes
- Rollbacks
- Monitoring

**CHARLIE Squad** - Intelligence
- Root cause analysis
- Impact assessment
- Communication
- Documentation

### Activation Protocol

```bash
# Activate squads via MCP Blackboard
/emergency activate --squads alpha,bravo,charlie --severity P0

# Or manual activation
/orchestrate "ARCHER SUPREME: P0 Emergency - [DESCRIPTION]"
```

## Phase 3: Parallel Response (15-60 minutes)

### ALPHA Operations

**Focus**: Critical path restoration

```markdown
ALPHA MISSION:
1. Assess production state
2. Identify blocking issues
3. Implement emergency fixes
4. Verify restoration
```

### BRAVO Operations

**Focus**: Support and mitigation

```markdown
BRAVO MISSION:
1. Implement workarounds
2. Scale resources if needed
3. Monitor system health
4. Prepare rollback
```

### CHARLIE Operations

**Focus**: Analysis and communication

```markdown
CHARLIE MISSION:
1. Analyze root cause
2. Track timeline of events
3. Prepare status updates
4. Document findings
```

### Coordination Protocol

**Communication Channel**: MCP Blackboard + SSE Events

**Status Updates**: Every 5 minutes

**Escalation Triggers**:
- No progress in 15 minutes
- New critical issues discovered
- Resource constraints

## Phase 4: Stabilization (5-15 minutes)

### Verify Resolution

```bash
# System health check
mix health.check

# Compilation verification
mix compile --warnings-as-errors --force

# Test suite
mix test

# Quality gates
mix quality.gates
```

### Health Checks

```markdown
## Stabilization Checklist

- [ ] Production accessible
- [ ] All critical features working
- [ ] Performance within SLA
- [ ] No error spikes in logs
- [ ] Monitoring alerts cleared
- [ ] User reports resolved
```

### Confirm Stability

**Criteria**:
- No new errors for 10 minutes
- Performance metrics normalized
- All health checks passing
- No pending issues

## Phase 5: Post-Incident Documentation (10-20 minutes)

### Incident Report

Location: `.claude/incidents/YYYY-MM-DD-<incident-id>.md`

```markdown
# Incident Report: [TITLE]

**ID**: INC-YYYYMMDD-###
**Severity**: P0/P1/P2
**Duration**: [start] - [end]
**Status**: RESOLVED

## Timeline
- [HH:MM] Event detected
- [HH:MM] Response initiated
- [HH:MM] Root cause identified
- [HH:MM] Fix implemented
- [HH:MM] Verified resolved

## Root Cause
[Description]

## Resolution
[Actions taken]

## Impact
- Users affected: [number]
- Duration: [minutes]
- Business impact: [description]

## Lessons Learned
- What went well
- What could improve
- Action items

## Prevention
- Short-term fixes
- Long-term improvements
```

### Update Runbooks

If new failure mode discovered, update relevant runbook.

## Rollback Procedures

### Application Rollback

```bash
# Identify last known good version
git log --oneline | head -10

# Revert to previous deployment
fly deploy --image <previous-image-tag>

# Or git revert
git revert HEAD
git push origin main
```

### Database Rollback

```bash
# Point-in-time recovery (if configured)
fly postgres restore --time <timestamp>

# Or manual migration rollback
mix ecto.rollback --step 1
```

### Configuration Rollback

```bash
# Revert configuration changes
git checkout HEAD~1 -- config/
git commit -m "revert: rollback config changes"
git push
```

## Communication Templates

### Status Update Template

```markdown
## Status Update - [TIME]

**Incident**: [ID]
**Status**: INVESTIGATING / IN PROGRESS / RESOLVED

**Current State**:
- [System status]

**Actions Being Taken**:
- [Current activities]

**ETA**: [Estimated resolution time]

**Next Update**: [Time]
```

### Resolution Announcement

```markdown
## Incident Resolved - [ID]

The incident affecting [services] has been resolved.

**Duration**: [start] - [end]
**Impact**: [summary]
**Root Cause**: [brief description]

Normal operations have resumed. We apologize for any inconvenience.
```

## Integration Points

- **MCP Blackboard**: Real-time coordination
- **AIAD Agents**: Multi-squad orchestration
- **Monitoring**: Alert integration
- **CI/CD**: Deployment rollback
- **Communication**: Status broadcasting

---

**Classification**: Crisis Response | **Authority**: ARCHER SUPREME | **Priority**: P0

*Crisis response workflow enabling rapid multi-squad coordination for critical system issues with comprehensive recovery procedures.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
