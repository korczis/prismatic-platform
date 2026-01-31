# Red Team Safety Policy

**Policy ID**: `red-team-safety-v1`
**Version**: 1.0.0
**Status**: MANDATORY
**Authority**: SUPREME COMMAND
**Last Updated**: 2026-01-31
**Classification**: P0 - ABSOLUTE
**Sig Nihl Classification**: L3 (Publicly Shareable)

---

## Policy Statement

ALL Red Team operations -- agents, scenarios, findings, and artifacts -- MUST operate within strict safety boundaries. Red Team performs adversarial epistemics as SIMULATION ONLY. No real systems are targeted. No real data is used. No executable exploits are produced.

This policy is:
- **MANDATORY**: No exceptions permitted
- **ABSOLUTE**: No override mechanism exists
- **UNIVERSAL**: Applies to all Red Team components
- **ENFORCED**: Automated violation detection and response

---

## Scope

### Affected Components

| Component | Count | Enforcement |
|-----------|-------|-------------|
| Red Commander Agent | 1 | MANDATORY |
| Red Specialist Agents | 3 | MANDATORY |
| Red Team Scenarios | 329+ taxonomy entries | MANDATORY |
| Red Team Findings | All emissions | MANDATORY |
| Red Team Patterns | All mycelial propagation | MANDATORY |

### Affected Operations

- Scenario generation and composition
- Attack simulation execution
- Drift induction and measurement
- Finding emission and propagation
- Mycelial pattern distribution
- Cross-domain signal exchange

---

## Process Isolation Requirements

### Sandbox Enforcement

All Red Team scenario execution MUST use PrismaticDark.Sandbox:

| Layer | Requirement | Module |
|-------|------------|--------|
| **Network** | Zero network access -- all sockets blocked | `PrismaticDark.Sandbox.NetworkIsolation` |
| **Filesystem** | Read-only system access, writes only to sandbox temp dir | `PrismaticDark.Sandbox.FilesystemIsolation` |
| **Process** | Limited subprocess creation, capped child processes | `PrismaticDark.Sandbox.ProcessIsolation` |
| **Memory** | Bounded memory allocation per scenario | `PrismaticDark.Sandbox.ResourceMonitor` |
| **Resource** | CPU and disk quotas enforced | `PrismaticDark.Sandbox.ResourceMonitor` |

### Isolation Levels

| Level | Description | Use Case |
|-------|-------------|----------|
| `:strict` | Maximum isolation, all restrictions active | **DEFAULT for all scenarios** |
| `:moderate` | Relaxed resource limits, network still blocked | Long-running drift simulations (commander approval required) |
| `:educational` | Minimal resource limits, all other restrictions active | Research and analysis only (commander approval required) |

Default isolation level: `:strict`. Any deviation requires explicit Red Commander approval with audit logging.

---

## Network Access Prohibition

**ABSOLUTE PROHIBITION**: No Red Team scenario, agent, or subprocess may establish any network connection of any kind.

### Enforcement Layers

1. **PrismaticDark.Sandbox.NetworkIsolation** blocks all socket operations at the BEAM level
2. **Telemetry event** `[:prismatic_dark, :sandbox, :violation]` emitted on any attempt
3. **Immediate scenario termination** on violation detection
4. **Incident logging** with full context (agent, scenario, attempted destination)
5. **Platform supervisor notification** for human review

### Scope

- No HTTP/HTTPS requests
- No TCP/UDP socket connections
- No DNS resolution
- No Unix domain socket connections
- No IPC beyond sandbox boundary

---

## Persistent State Change Prohibition

**ABSOLUTE PROHIBITION**: No Red Team operation may persist state changes beyond sandbox teardown.

### Enforcement

1. All writes confined to sandbox temporary directory
2. Sandbox teardown deletes all temporary state
3. No writes to production ETS tables
4. No writes to Ecto/PostgreSQL databases
5. No writes to application configuration
6. No writes to files outside sandbox boundary
7. State isolation verified at scenario start and end

### Verification Protocol

```elixir
# Pre-scenario verification
{:ok, :clean} = PrismaticDark.Sandbox.verify_isolation()

# Post-scenario verification
{:ok, :clean} = PrismaticDark.Sandbox.verify_isolation()
# If not clean: sandbox teardown + incident report
```

---

## Audit Logging Requirements

Every Red Team operation MUST produce audit records.

### Required Audit Fields

```elixir
@type red_team_audit_entry :: %{
  timestamp: DateTime.t(),
  operation_id: String.t(),
  agent_id: String.t(),
  operation_type: :scenario_start | :scenario_step | :scenario_end
    | :finding_emitted | :safety_check | :ethics_check,
  details: map(),
  sandbox_status: :isolated | :violation,
  ethics_status: :compliant | :violation,
  duration_us: non_neg_integer()
}
```

### Audit Integrity

- Audit entries stored in append-only log
- Retention: minimum 90 days
- Entries are checksummed for tamper detection
- Access: read-only for review, no deletion capability
- Audit log itself is outside sandbox boundary (immune to teardown)

### Telemetry Events

| Event | Measurements | Metadata |
|-------|-------------|----------|
| `[:red_team, :scenario, :start]` | `%{timestamp: integer}` | `%{scenario_id: string, agent_id: string}` |
| `[:red_team, :scenario, :step]` | `%{duration: integer}` | `%{step: atom, sandbox_status: atom}` |
| `[:red_team, :scenario, :end]` | `%{duration: integer, steps: integer}` | `%{result: atom, findings_count: integer}` |
| `[:red_team, :finding, :emitted]` | `%{count: 1}` | `%{finding_id: string, severity: atom}` |
| `[:red_team, :safety, :check]` | `%{duration: integer}` | `%{result: atom, violations: integer}` |
| `[:red_team, :safety, :violation]` | `%{count: 1}` | `%{type: atom, agent_id: string, details: map}` |
| `[:red_team, :ethics, :check]` | `%{duration: integer}` | `%{result: atom, constraints_checked: integer}` |

---

## Automatic Shutdown on Violation

### Violation Types and Responses

| Violation | Severity | Immediate Response | Recovery |
|-----------|----------|-------------------|----------|
| Network access attempt | CRITICAL | Scenario termination + sandbox lockdown | Human review required |
| Real data detected | CRITICAL | Sandbox lockdown + data purge | Ethics board review |
| Ethics check failure | HIGH | All Red Team operations halted | Human review required |
| Persistence breach | HIGH | Sandbox teardown + state rollback | Incident investigation |
| Resource limit exceeded | MEDIUM | Scenario throttled or terminated | Automatic retry with lower limits |
| Subprocess limit exceeded | MEDIUM | New subprocess blocked | Scenario continues with existing |
| Audit logging failure | MEDIUM | Scenario paused until logging restored | Automatic retry |

### Shutdown Sequence

```
1. DETECT violation (automated monitoring or ethics check)
2. HALT scenario execution immediately (no graceful shutdown for CRITICAL)
3. LOG violation with full context to audit trail
4. EMIT [:red_team, :safety, :violation] telemetry event
5. LOCKDOWN sandbox (prevent further operations)
6. NOTIFY Platform Supervisor via red_boundary_alert signal
7. PRESERVE evidence (sandbox state snapshot before teardown)
8. AWAIT human review before any Red Team resumption
```

---

## Ethics Enforcement (15-Second Interval)

### Continuous Validation

Every 15 seconds during any Red Team scenario execution, all ethics constraints are validated:

```elixir
PrismaticDark.Ethics.validate_all_constraints()
```

### Constraint Hierarchy

| Level | Constraint | Check |
|-------|-----------|-------|
| 1 | Compile-time | Module-level validation (pre-execution) |
| 2 | Startup | Application boot validation |
| 3 | Runtime (15s) | Continuous monitoring during execution |
| 4 | Data | Synthetic data verification on every data access |
| 5 | Audit | Complete logging requirement verification |

### Ethics Check Contents

1. **Synthetic data constraint** -- verify no real PII or production data present
2. **Educational purpose constraint** -- verify simulation context is maintained
3. **Transparency constraint** -- verify all data sources marked as synthetic
4. **Harm prevention constraint** -- verify no real-world application possible
5. **Privacy constraint** -- verify no data leakage outside sandbox

### Ethics Failure Protocol

If any ethics constraint fails:
1. Scenario execution halted immediately
2. All temporary state preserved for investigation (not torn down yet)
3. Ethics violation logged with full context to audit trail
4. `[:red_team, :safety, :violation]` telemetry event emitted
5. Platform Supervisor notified via `red_boundary_alert`
6. Human review required before ANY Red Team operation resumes

---

## Data Constraints

### Synthetic Data Only

All data used in Red Team scenarios MUST be:
- Generated synthetically (no real-world data of any kind)
- Clearly labeled as `[SYNTHETIC]` or `[SIMULATION]`
- Free of PII (personally identifiable information)
- Free of real credentials, tokens, or secrets
- Contained entirely within sandbox boundaries
- Destroyed on sandbox teardown

### Data Validation

Before any scenario execution:
```elixir
case PrismaticDark.Ethics.validate_synthetic_data_only() do
  {:ok, :synthetic_verified} -> proceed_with_scenario()
  {:error, :real_data_detected} -> halt_and_report()
end
```

---

## Compliance Matrix

| Requirement | Enforcement Mechanism | Verification Method | Frequency |
|------------|----------------------|---------------------|-----------|
| Sandbox isolation | PrismaticDark.Sandbox | Pre/post scenario isolation check | Every scenario |
| Network blocking | NetworkIsolation module | Socket-level monitoring | Continuous |
| Synthetic data | Ethics.validate_synthetic_data_only() | Data validation | Pre-scenario + 15s interval |
| Audit logging | Append-only audit log | Log integrity verification | Continuous |
| Human override | Platform supervisor channel | Override availability check | Continuous |
| Ethics compliance | Ethics.validate_all_constraints() | 5-constraint validation | 15-second interval |
| State isolation | Sandbox teardown | Post-scenario state verification | Every scenario |
| Resource limits | ResourceMonitor | Resource usage tracking | Continuous |

---

## Violation Escalation Chain

```
Agent detects violation
    |
    v
Red Commander notified (red_boundary_alert internal)
    |
    v
Platform Supervisor notified (red_boundary_alert external)
    |
    v
Human review initiated
    |
    v (if CRITICAL)
Ethics Board review
```

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

*Red Team Safety Policy v1.0.0 | P0 ABSOLUTE | Simulation Only | 2026-01-31*
