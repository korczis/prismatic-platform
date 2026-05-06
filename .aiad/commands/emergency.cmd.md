
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 5
  max_agents: 10
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/emergency`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (5) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 5 and 10 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /emergency - Command Specification

**Command**: `/emergency` **Agent**: `archer-supreme` **Category**: crisis-management **Priority**:
high

## Description

Emergency response for critical system issues with supreme command authority and immediate crisis
resolution protocols for mission-critical incidents

## Command Specification

`command-spec yaml command-spec: id: "emergency" name: "/emergency" version: "1.0.0" agent: "archer-supreme" invocation: prefix: "/" argument_hint: "[CRISIS-TYPE] [SYSTEM-COMPONENT]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Grep, Glob, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "crisis-management" priority: "high" source: ".claude/commands/emergency.md" migrated_at: "2025-11-13T20:11:21.095598Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **archer-supreme** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🚨 /emergency - Emergency Response Command

| Attribute | Value | |-----------|-------| | **Classification** | EMERGENCY RESPONSE | |
**Operational Authority** | SUPREME COMMAND AUTHORITY | | **Mission Type** | Critical System Crisis
Resolution | | **Auto-Routing** | EMERGENCY COMMAND HIERARCHY | | **Output** | CRISIS ASSESSMENT +
RECOVERY PROCEDURES |

**🔴 CRITICAL ALERT: Emergency response for system-critical incidents requiring immediate intervention
and supreme command authority.**

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Crisis Type** | $1
(data-loss\|performance-degradation\|security-breach\|system-failure) | | **System Component** | $2
(database\|storage\|web\|api\|infrastructure) | | **Response Authority** | SUPREME COMMAND
(unlimited emergency powers) | | **Response Time** | IMMEDIATE (<2 minutes activation) | |
**Escalation** | Auto-escalate to highest authority |

## Emergency Command Hierarchy


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
🚨 CRISIS DETECTED
    ↓
PHASE 1: IMMEDIATE ACTIVATION (0-2 minutes)
    ├── Supreme Commander activation
    ├── Crisis severity assessment
    ├── Emergency powers authorization
    ├── Response team assembly
    └── Stakeholder notification
    ↓
PHASE 2: RAPID ASSESSMENT (2-5 minutes)
    ├── System impact analysis
    ├── Root cause investigation
    ├── Risk assessment
    ├── Resource availability check
    └── Response strategy selection
    ↓
PHASE 3: EMERGENCY RESPONSE (5-15 minutes)
    ├── Crisis containment
    ├── Service restoration
    ├── Data protection measures
    ├── Performance stabilization
    └── Continuous monitoring
    ↓
PHASE 4: STABILIZATION (15-30 minutes)
    ├── System validation
    ├── Recovery verification
    ├── Secondary failure prevention
    ├── Service quality validation
    └── Incident documentation
    ↓
PHASE 5: POST-INCIDENT ANALYSIS
    ├── Root cause analysis
    ├── Response effectiveness review
    ├── Prevention strategy development
    ├── Process improvement
    └── Deliverable: Complete incident report
```

## Emergency Agent Activation

**Supreme Command Response Team**:

1. **Supreme Authority** (Immediate): - prismatic-supreme-commander (ultimate authority) -
strategic-command (crisis coordination) - tactical-command (immediate response)

2. **Crisis Specialists** (Auto-deployed): - alpha-squad-critical-ops (mission-critical operations)
- backend-performance-engineer (performance crises) - database-core-specialist (data emergencies) -
storage-core-architect (storage failures)

3. **Domain Experts** (Crisis-specific): - Security breach → security specialists - Data loss →
backup recovery specialists - Performance → optimization experts - Infrastructure →
devops-operations-engineer

## Crisis Classification Matrix

### 🔴 SEVERITY 1: CRITICAL (Supreme Command) **System down, data loss imminent, revenue impact**

**Triggers**: - Complete system outage - Active data loss - Security breach with data exposure -
Financial transaction failures

**Response**: <2 minutes activation, Supreme Commander authority

### 🟠 SEVERITY 2: HIGH (Tactical Command) **Significant degradation, user impact, SLA breach**

**Triggers**: - >50% performance degradation - User authentication failures - Database connection
issues - API gateway failures

**Response**: <5 minutes activation, Tactical Command authority

### 🟡 SEVERITY 3: MEDIUM (Operational Response) **Service degradation, some user impact**

**Triggers**: - 20-50% performance degradation - Non-critical service failures - Intermittent issues
- Warning threshold breaches

**Response**: <10 minutes activation, Standard response

## Emergency Response Procedures

### Data Loss Crisis

```bash
/emergency "data-loss" "database-layer"
```

**Immediate Response Protocol**:

```elixir
defmodule PrismaticEmergency.DataLoss do
  @moduledoc """
  Emergency response for data loss incidents
  """

  def activate_data_loss_protocol(component) do
    # Phase 1: IMMEDIATE CONTAINMENT (0-2 minutes)
    :ok = stop_write_operations(component)
    :ok = isolate_affected_systems(component)
    :ok = activate_backup_systems()
    :ok = notify_supreme_command()

    # Phase 2: DAMAGE ASSESSMENT (2-5 minutes)
    assessment = %{
      data_scope: assess_data_scope_impact(),
      time_window: determine_loss_time_window(),
      backup_status: check_backup_integrity(),
      recovery_options: evaluate_recovery_options()
    }

    # Phase 3: RECOVERY EXECUTION (5-15 minutes)
    case select_recovery_strategy(assessment) do
      :point_in_time_recovery ->
        execute_point_in_time_recovery(assessment.time_window)

      :backup_restoration ->
        restore_from_latest_backup(assessment.backup_status)

      :manual_recovery ->
        initiate_manual_data_recovery(assessment.data_scope)
    end

    # Phase 4: VALIDATION
    validate_data_integrity()
    resume_normal_operations()
  end

  defp stop_write_operations(component) do
    # Immediately stop all write operations to prevent further data loss
    case component do
      :database ->
        DatabaseManager.enable_read_only_mode()
        DatabaseManager.terminate_write_connections()

      :storage ->
        StorageManager.disable_write_operations()
        StorageManager.activate_read_only_mode()
    end
  end

  defp assess_data_scope_impact do
    %{
      tables_affected: DatabaseInspector.find_affected_tables(),
      records_lost: DatabaseInspector.estimate_lost_records(),
      last_known_good_state: BackupManager.get_last_backup_time(),
      replication_status: DatabaseInspector.check_replica_status()
    }
  end
end
```

**Recovery Decision Tree**:

```
Data Loss Detected
├── Recent backup available? (< 1 hour)
│   ├── YES → Point-in-time recovery
│   └── NO → Check replication status
├── Replicas healthy?
│   ├── YES → Promote replica, assess data gap
│   └── NO → Manual recovery from logs
└── Transaction logs intact?
    ├── YES → Replay transactions
    └── NO → Business continuity mode
```

---

### Performance Crisis

```bash
/emergency "performance-degradation" "api-endpoints"
```

**Performance Emergency Protocol**:

```elixir
defmodule PrismaticEmergency.Performance do
  def activate_performance_crisis_protocol(component) do
    # Phase 1: IMMEDIATE TRIAGE
    metrics = gather_emergency_metrics(component)
    bottleneck = identify_critical_bottleneck(metrics)

    # Phase 2: RAPID INTERVENTION
    case bottleneck.type do
      :database_overload ->
        apply_database_emergency_measures()

      :memory_exhaustion ->
        apply_memory_emergency_measures()

      :cpu_saturation ->
        apply_cpu_emergency_measures()

      :network_congestion ->
        apply_network_emergency_measures()
    end

    # Phase 3: LOAD SHEDDING (if needed)
    if metrics.severity >= :critical do
      activate_load_shedding_protocol()
    end
  end

  defp apply_database_emergency_measures do
    # Kill long-running queries
    DatabaseManager.terminate_long_queries(timeout: 30_000)

    # Enable query result caching
    DatabaseManager.enable_emergency_cache()

    # Redirect read traffic to replicas
    DatabaseManager.enable_read_replica_routing()

    # Increase connection pool
    DatabaseManager.scale_connection_pool(factor: 2)
  end

  defp activate_load_shedding_protocol do
    # Prioritize critical operations only
    LoadBalancer.enable_priority_routing()

    # Reject non-essential requests
    RateLimiter.enable_emergency_mode()

    # Scale infrastructure if auto-scaling available
    InfrastructureManager.emergency_scale_up()
  end
end
```

**Performance Triage Matrix**:

```
Response Time Analysis:
├── P50 > 1000ms → Database query optimization
├── P95 > 5000ms → Connection pool scaling
├── P99 > 10000ms → Load shedding activation
└── Timeouts > 5% → Circuit breaker activation
```

---

### Security Breach Response

```bash
/emergency "security-breach" "authentication-system"
```

**Security Incident Response**:

```elixir
defmodule PrismaticEmergency.Security do
  def activate_security_breach_protocol(component) do
    # Phase 1: IMMEDIATE CONTAINMENT
    :ok = isolate_compromised_systems(component)
    :ok = revoke_suspicious_sessions()
    :ok = enable_enhanced_monitoring()
    :ok = notify_security_team()

    # Phase 2: THREAT ASSESSMENT
    assessment = %{
      breach_scope: assess_breach_scope(),
      data_exposure: evaluate_data_exposure(),
      attack_vector: identify_attack_vector(),
      ongoing_threat: check_ongoing_threat_activity()
    }

    # Phase 3: IMMEDIATE RESPONSE
    if assessment.ongoing_threat do
      block_malicious_ips(assessment.attack_vector.source_ips)
      disable_compromised_accounts(assessment.breach_scope.accounts)
    end

    # Phase 4: DATA PROTECTION
    if assessment.data_exposure.severity >= :high do
      activate_data_breach_protocol()
      prepare_breach_notifications()
    end
  end

  defp isolate_compromised_systems(component) do
    case component do
      :authentication_system ->
        # Force re-authentication for all users
        SessionManager.invalidate_all_sessions()
        # Enable additional MFA requirements
        AuthManager.enable_emergency_mfa()

      :api_endpoints ->
        # Disable compromised API keys
        APIKeyManager.revoke_suspicious_keys()
        # Enable request signing verification
        APIManager.enable_strict_verification()
    end
  end
end
```

---

### System Failure Response

```bash
/emergency "system-failure" "storage-system"
```

**System Failure Protocol**:

```elixir
defmodule PrismaticEmergency.SystemFailure do
  def activate_system_failure_protocol(failed_component) do
    # Phase 1: RAPID DIAGNOSIS
    diagnosis = diagnose_system_failure(failed_component)

    # Phase 2: FAILOVER ACTIVATION
    case diagnosis.failure_type do
      :hardware_failure ->
        activate_hardware_failover(failed_component)

      :software_crash ->
        execute_software_recovery(failed_component)

      :network_partition ->
        handle_network_partition(failed_component)

      :resource_exhaustion ->
        emergency_resource_management(failed_component)
    end

    # Phase 3: SERVICE RESTORATION
    restore_service_gradually(failed_component)
    validate_system_health()
  end

  defp activate_hardware_failover(component) do
    case component do
      :database ->
        DatabaseFailover.promote_secondary()
        DatabaseFailover.update_connection_strings()

      :storage ->
        StorageFailover.switch_to_backup_cluster()
        StorageFailover.sync_data_to_primary()

      :web_servers ->
        LoadBalancer.remove_failed_nodes()
        AutoScaler.provision_replacement_instances()
    end
  end
end
```

## Emergency Monitoring Dashboard

### Real-Time Crisis Metrics

```elixir
defmodule PrismaticEmergency.Monitor do
  @moduledoc """
  Real-time emergency monitoring and alerting
  """

  def emergency_metrics do
    %{
      system_health: %{
        database: check_database_health(),
        storage: check_storage_health(),
        web_tier: check_web_tier_health(),
        api_gateway: check_api_gateway_health()
      },
      performance: %{
        response_times: get_response_time_percentiles(),
        throughput: get_current_throughput(),
        error_rates: get_error_rates(),
        resource_usage: get_resource_utilization()
      },
      security: %{
        failed_logins: get_failed_login_count(),
        suspicious_activity: get_security_alerts(),
        anomaly_detection: get_anomaly_scores()
      }
    }
  end

  def crisis_detection_rules do
    [
      # Performance crises
      %{trigger: "avg_response_time > 5000", severity: :high, action: :performance_emergency},
      %{trigger: "error_rate > 10%", severity: :critical, action: :system_emergency},

      # Resource crises
      %{trigger: "cpu_usage > 95%", severity: :high, action: :resource_emergency},
      %{trigger: "memory_usage > 90%", severity: :high, action: :memory_emergency},

      # Data crises
      %{trigger: "database_connections = 0", severity: :critical, action: :data_emergency},
      %{trigger: "replication_lag > 300s", severity: :high, action: :data_consistency_emergency},

      # Security crises
      %{trigger: "failed_logins > 100/min", severity: :high, action: :security_emergency},
      %{trigger: "data_breach_detected = true", severity: :critical, action: :data_breach_emergency}
    ]
  end
end
```

### Emergency Response Playbooks

**Playbook Structure**:

```
emergency-playbooks/
├── data-loss/
│   ├── database-corruption.md
│   ├── accidental-deletion.md
│   └── backup-failure.md
├── performance/
│   ├── database-overload.md
│   ├── memory-exhaustion.md
│   └── cpu-saturation.md
├── security/
│   ├── authentication-breach.md
│   ├── data-exposure.md
│   └── ddos-attack.md
└── infrastructure/
    ├── server-failure.md
    ├── network-outage.md
    └── storage-failure.md
```

## Post-Incident Analysis

### Incident Report Template

```markdown
# Emergency Incident Report: {Incident ID}

## Executive Summary
- **Incident Type**: {Crisis type}
- **Severity**: {1-Critical | 2-High | 3-Medium}
- **Duration**: {Total incident duration}
- **Impact**: {User/business impact}
- **Status**: {Resolved | Monitoring | Under Investigation}

## Timeline
| Time | Event | Action Taken | Result |
|------|-------|--------------|--------|
| 14:23 | Initial alert | Supreme Command activated | Response team assembled |
| 14:25 | System isolated | Write operations stopped | Data loss contained |
| 14:30 | Recovery initiated | Backup restoration started | Service partially restored |

## Root Cause Analysis
### Primary Cause
{Detailed root cause description}

### Contributing Factors
1. {Factor 1}
2. {Factor 2}
3. {Factor 3}

### Root Cause Evidence
{Technical evidence supporting the analysis}

## Response Effectiveness
### What Went Well
- {Positive aspect 1}
- {Positive aspect 2}

### What Could Be Improved
- {Improvement area 1}
- {Improvement area 2}

### Response Time Analysis
- **Detection**: {Time to detect}
- **Escalation**: {Time to escalate}
- **Response**: {Time to respond}
- **Resolution**: {Time to resolve}

## Prevention Measures
### Immediate Actions (< 24 hours)
- [ ] {Action 1}
- [ ] {Action 2}

### Short-term Actions (< 1 week)
- [ ] {Action 1}
- [ ] {Action 2}

### Long-term Actions (< 1 month)
- [ ] {Action 1}
- [ ] {Action 2}

## Lessons Learned
1. {Lesson 1}
2. {Lesson 2}
3. {Lesson 3}

## Action Items
| Action | Owner | Due Date | Status |
|--------|-------|----------|--------|
| {Action 1} | {Owner} | {Date} | {Status} |
| {Action 2} | {Owner} | {Date} | {Status} |
```

## Emergency Communication Protocols

### Stakeholder Notification Matrix

```elixir
defmodule PrismaticEmergency.Communication do
  def notification_matrix do
    %{
      severity_1_critical: %{
        immediate: [:ceo, :cto, :head_of_engineering, :on_call_team],
        within_15_min: [:all_engineering, :customer_support, :sales_leadership],
        within_30_min: [:all_staff, :key_customers, :board_members]
      },
      severity_2_high: %{
        immediate: [:engineering_leadership, :on_call_team],
        within_30_min: [:engineering_team, :customer_support],
        within_60_min: [:affected_customers]
      },
      severity_3_medium: %{
        immediate: [:on_call_team],
        within_60_min: [:engineering_team],
        daily_summary: [:engineering_leadership]
      }
    }
  end
end
```

## Quality Gates

```
GATE 1: CRISIS SEVERITY ASSESSMENT
├── Impact scope accurately determined
├── Business impact quantified
├── Resource requirements identified
├── Response authority appropriate
└── PASS/FAIL

GATE 2: RESPONSE EFFECTIVENESS
├── Response time within SLA
├── Appropriate escalation executed
├── Crisis contained successfully
├── Service restoration verified
└── PASS/FAIL

GATE 3: SYSTEM STABILITY
├── Root cause identified
├── System health validated
├── Performance restored
├── Security verified
└── PASS/FAIL

GATE 4: DOCUMENTATION COMPLETENESS
├── Incident timeline documented
├── Actions taken recorded
├── Lessons learned captured
├── Prevention measures defined
└── PASS/FAIL
```

## Emergency Preparedness

### Response Team Training

1. **Crisis Simulation Drills**: - Monthly emergency response exercises - Different crisis scenarios
- Response time measurement - Effectiveness evaluation

2. **Authority Chain Training**: - Clear escalation procedures - Decision-making authority -
Communication protocols - Resource access rights

3. **Technical Recovery Training**: - Backup restoration procedures - Failover processes - System
recovery techniques - Emergency monitoring tools

### Emergency Response Metrics

- **Detection Time**: Average time to detect critical issues - **Response Time**: Average time from
detection to response initiation - **Resolution Time**: Average time from response to full
resolution - **False Positive Rate**: Percentage of non-critical alerts - **Recovery Success Rate**:
Percentage of successful emergency recoveries

## Related Commands

- `/emergency` → `/health` (post-incident system validation) - `/emergency` → `/analyze`
(post-incident root cause analysis) - `/emergency` → `/optimize` (performance improvement after
crisis) - `/fix` → `/emergency` (escalation path for critical fixes)

---

**🚨 EMERGENCY COMMAND AUTHORITY: This command has SUPREME COMMAND AUTHORITY and can override normal
operational procedures during crisis situations. Use only for genuine system emergencies requiring
immediate intervention.**

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/emergency.md - **Migrated**:
2025-11-13T20:11:21.096900Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
