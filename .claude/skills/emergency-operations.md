# Emergency Operations

Critical skill for managing emergency deployments, rapid recovery, incident response, and crisis management across the platform with immediate response protocols.

## Core Knowledge

Emergency operations provide rapid response capabilities for critical platform incidents:
- **Emergency Deployments**: Rapid hotfix deployment with minimal validation
- **Incident Response**: Immediate crisis management and escalation procedures
- **System Recovery**: Platform restoration after critical failures
- **Crisis Management**: Coordinated emergency response across all systems
- **Business Continuity**: Maintaining operations during critical incidents

## Emergency Classifications

### Incident Severity Levels
| Level | Classification | Response Time | Authority Required |
|-------|---------------|---------------|-------------------|
| **P0 - Critical** | Platform down/data loss | <5 minutes | Emergency authorization |
| **P1 - High** | Major feature unavailable | <15 minutes | Senior approval |
| **P2 - Medium** | Performance degradation | <1 hour | Standard approval |
| **P3 - Low** | Minor issues | <4 hours | Regular workflow |

### Emergency Authority Levels
```bash
# Emergency authorization hierarchy
COSMIC_CLEARANCE          # Unlimited emergency authority
EMERGENCY_OPERATIONS       # Critical incident authority
RAPID_RESPONSE            # High-priority incident authority
STANDARD_ESCALATION       # Normal incident response
```

## Immediate Response Protocols

### Emergency Assessment (0-2 minutes)
```bash
# Immediate platform status assessment
mix emergency.assess --platform-status --critical-services --user-impact

# Incident classification and severity determination
mix emergency.classify --severity-level --impact-scope --response-protocol

# Emergency team activation
mix emergency.activate --incident-response-team --on-call-escalation --stakeholder-notification
```

### Crisis Communication (0-5 minutes)
```bash
# Emergency notification system
mix emergency.notify --stakeholders --severity critical --channels all

# Status page updates
mix emergency.status --update immediate --user-communication --transparency

# Internal communication activation
mix emergency.comms --incident-room --stakeholder-updates --timeline-tracking
```

## Emergency Deployment Operations

### Hotfix Deployment (5-15 minutes)
```bash
# Emergency hotfix deployment
mix emergency.deploy --hotfix --critical --bypass-normal-process --rollback-ready

# Minimal validation deployment
mix emergency.deploy --fast-track --critical-path-tests-only --monitoring-enhanced

# Emergency rollback preparation
mix emergency.rollback --prepare --automated-triggers --health-monitoring
```

### Emergency Infrastructure Operations
```bash
# Emergency infrastructure scaling
mix emergency.scale --immediate --resources unlimited --cost-override

# Emergency failover activation
mix emergency.failover --activate --secondary-region --traffic-redirect

# Emergency backup activation
mix emergency.backup --activate --restore-point --data-recovery
```

## System Recovery Operations

### Platform Recovery
```bash
# Critical system recovery
mix emergency.recover --platform --critical-services --data-integrity-first

# Service restoration prioritization
mix emergency.restore --priority critical-path --user-facing-first --monitoring-real-time

# System health validation post-recovery
mix emergency.validate --system-health --critical-functions --user-access
```

### Data Recovery
```bash
# Emergency data recovery
mix emergency.data --recover --backup-latest --integrity-verification --minimal-downtime

# Database emergency procedures
mix emergency.database --recover --failover --replication-restore --consistency-check

# File system recovery
mix emergency.filesystem --recover --backup-restore --permissions-fix --access-validation
```

## Incident Response Workflows

### Incident Command Structure
```bash
# Incident commander assignment
mix emergency.command --assign-ic --authority emergency --communication-lead

# Technical response team coordination
mix emergency.team --technical-lead --system-experts --vendor-contacts

# Communication and stakeholder management
mix emergency.stakeholders --executive-updates --user-communication --media-relations
```

### Investigation and Root Cause Analysis
```bash
# Emergency investigation initiation
mix emergency.investigate --immediate --evidence-collection --timeline-reconstruction

# Root cause analysis (parallel to recovery)
mix emergency.rca --parallel-investigation --evidence-preservation --causal-analysis

# Post-incident review scheduling
mix emergency.post-incident --schedule --participants --lessons-learned --action-items
```

## Emergency Monitoring and Alerting

### Enhanced Monitoring
```bash
# Emergency monitoring activation
mix emergency.monitor --enhanced --real-time --all-metrics --alert-threshold-lowered

# Critical path monitoring
mix emergency.monitor --critical-path --user-experience --business-metrics --system-health

# Executive dashboard activation
mix emergency.dashboard --executive --real-time --status-summary --recovery-progress
```

### Alert Escalation
```bash
# Emergency alert escalation
mix emergency.alerts --escalate immediate --all-channels --executive-notification

# On-call escalation automation
mix emergency.oncall --escalate --skip-normal-rotation --expert-activation

# Vendor and partner notification
mix emergency.vendors --notify --sla-invocation --support-escalation --technical-assistance
```

## Business Continuity Operations

### Service Degradation Management
```bash
# Graceful service degradation
mix emergency.degrade --graceful --non-critical-features --performance-preservation

# Feature flagging for emergency mode
mix emergency.features --disable-non-critical --preserve-core --performance-mode

# Emergency capacity management
mix emergency.capacity --prioritize-critical --resource-reallocation --load-shedding
```

### Communication and User Experience
```bash
# Emergency user communication
mix emergency.users --communicate-transparent --status-updates --expectation-setting

# Customer support activation
mix emergency.support --emergency-mode --additional-staff --escalation-priority

# Public relations management
mix emergency.pr --crisis-communication --media-response --reputation-management
```

## Recovery Validation and Testing

### Emergency Recovery Testing
```bash
# Emergency procedures testing (regular drills)
mix emergency.test --procedures --simulation --team-readiness --response-time

# Chaos engineering for emergency preparedness
mix emergency.chaos --controlled --failure-scenarios --response-validation

# Business continuity testing
mix emergency.bc-test --full-scenario --stakeholder-participation --process-validation
```

### Post-Emergency Validation
```bash
# System integrity validation post-emergency
mix emergency.validate --system-integrity --data-consistency --service-availability

# Performance baseline restoration
mix emergency.performance --baseline-validation --optimization --monitoring-normalization

# Security posture validation
mix emergency.security --posture-check --vulnerability-assessment --access-review
```

## Emergency Documentation and Learning

### Incident Documentation
```bash
# Real-time incident documentation
mix emergency.document --real-time --timeline --decisions --impact-assessment

# Evidence collection and preservation
mix emergency.evidence --collect --preserve --analysis-ready --audit-trail

# Stakeholder communication log
mix emergency.log --communications --decisions --escalations --outcomes
```

### Post-Incident Learning
```bash
# Post-incident review facilitation
mix emergency.review --blameless --lessons-learned --process-improvements --action-items

# Knowledge base updates
mix emergency.kb --update --procedures --contacts --lessons-learned --best-practices

# Training and preparedness improvements
mix emergency.training --update --scenarios --team-preparation --skill-development
```

## Emergency Automation

### Automated Response Systems
```bash
# Emergency automation triggers
mix emergency.automation --triggers-health-based --response-automated --human-oversight

# Self-healing system activation
mix emergency.self-heal --activate --automated-recovery --monitoring-enhanced

# Automated escalation systems
mix emergency.auto-escalate --failure-thresholds --response-time-limits --authority-levels
```

### Emergency Runbooks
```bash
# Emergency runbook execution
mix emergency.runbook --execute --scenario-specific --automated-steps --human-checkpoints

# Dynamic runbook updates
mix emergency.runbook --update-real-time --lessons-incorporated --team-feedback

# Runbook testing and validation
mix emergency.runbook --test --accuracy --completeness --usability --effectiveness
```

## Platform-Specific Emergency Procedures

### Elixir/OTP Emergency Operations
```bash
# OTP system emergency procedures
mix emergency.otp --supervisor-restart --application-recovery --node-clustering

# Hot code deployment for emergency fixes
mix emergency.hot-deploy --code-replacement --minimal-disruption --rollback-ready

# Distributed system recovery
mix emergency.distributed --node-recovery --cluster-reformation --state-synchronization
```

### Database Emergency Operations
```bash
# Database emergency procedures
mix emergency.db --failover --backup-restore --replication-recovery --consistency-repair

# Query performance emergency optimization
mix emergency.db-performance --query-optimization --index-creation --resource-allocation

# Data corruption emergency response
mix emergency.data-corruption --detection --isolation --recovery --integrity-verification
```

## Emergency Metrics and KPIs

| Metric | Target | Critical Threshold | Emergency Response |
|--------|---------|------------------|-------------------|
| **Detection Time** | <2 minutes | >5 minutes | Alert escalation |
| **Response Time** | <5 minutes | >15 minutes | Process review |
| **Recovery Time** | <30 minutes | >2 hours | Escalation to executive |
| **User Impact Duration** | <15 minutes | >1 hour | Customer communication |

## Rules and Constraints

- **Human life and data integrity priority**: Always prioritize safety and data preservation
- **Communication transparency**: Honest, frequent communication with all stakeholders
- **Documentation mandatory**: All emergency actions must be documented in real-time
- **Post-incident review required**: Every emergency must have a blameless post-incident review
- **Continuous improvement**: Emergency procedures must be regularly updated and tested

## Anti-Patterns to Avoid

- Making emergency changes without proper documentation
- Skipping post-incident reviews for "simple" emergencies
- Over-using emergency procedures for non-critical issues
- Making emergency decisions without proper authority
- Failing to communicate with stakeholders during incidents

## Related Skills

- `archer-supreme-operations.md` - COSMIC CLEARANCE authority for critical emergencies
- `deployment-operations.md` - Emergency deployment procedures
- `advanced-quality-enforcement.md` - Quality validation during emergency operations
- `session-context-management.md` - Emergency incident documentation