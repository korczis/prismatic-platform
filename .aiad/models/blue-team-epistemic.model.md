# Blue Team Epistemic Model

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: ACTIVE
**Classification**: Epistemic Defense Model
**Domain**: BLUE_TEAM

---

## Overview

The Blue Team Epistemic Model defines how defensive knowledge is structured, produced, consumed, and validated within the Prismatic Platform. Unlike traditional SOC/SIEM approaches that treat signals as "incidents" requiring human triage, this model treats all defensive signals as epistemic evidence -- data points that update the platform's belief state about its own integrity, availability, and correctness.

Blue Team knowledge is not about "alerts." It is about maintaining a continuously updated, formally grounded understanding of the platform's defensive posture.

---

## What Constitutes Defensive Knowledge

Defensive knowledge in Prismatic is any evidence that informs the platform's belief about:

1. **Boundary Integrity** -- Whether access control, input validation, and rate limiting are functioning within expected parameters.
2. **Operational Invariants** -- Whether quality floors, type contracts, and behavioral invariants hold.
3. **System Health** -- Whether resources, processes, and dependencies are within normal operating ranges.
4. **Temporal Consistency** -- Whether observed patterns match expected temporal baselines (drift detection).
5. **Provenance Chains** -- Whether actions can be traced to authenticated, authorized origins.

Defensive knowledge is NOT:
- Alert fatigue generators
- Incident tickets
- Compliance checkbox artifacts
- Uncontextualized log streams

---

## Signal Taxonomy

### Category 1: Authentication and Access Control Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `auth.login_success` | `PrismaticPerimeter.Security.Authentication` | Boundary confirmation | 0.95 |
| `auth.login_failure` | `PrismaticPerimeter.Security.Authentication` | Boundary pressure | 0.90 |
| `auth.token_expired` | `PrismaticPerimeter.Security.Token` | Temporal boundary | 0.95 |
| `auth.token_invalid` | `PrismaticPerimeter.Security.Token` | Boundary violation attempt | 0.92 |
| `auth.privilege_escalation_attempt` | `PrismaticPerimeter.Core.PrivilegeEscalationDetector` | High-severity boundary probe | 0.88 |
| `auth.rbac_denial` | `PrismaticPerimeter.Security.Authentication` | Authorization boundary | 0.95 |

### Category 2: Rate Limiting and Abuse Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `rate.limit_triggered` | `PrismaticPerimeter.Security.RateLimiter` | Resource boundary | 0.90 |
| `rate.burst_detected` | `PrismaticPerimeter.Security.RateLimiter` | Behavioral anomaly | 0.80 |
| `rate.sustained_pressure` | `PrismaticPerimeter.Security.RateLimiter` | Persistent probe | 0.85 |
| `rate.ip_blocked` | `PrismaticPerimeter.Security.RateLimiter` | Automated defense engaged | 0.92 |

### Category 3: Input Validation Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `input.validation_failure` | `PrismaticPerimeter.Security.InputValidator` | Data boundary | 0.90 |
| `input.injection_attempt` | `PrismaticPerimeter.Security.InputValidator` | Adversarial input | 0.85 |
| `input.schema_violation` | `PrismaticPerimeter.Security.InputValidator` | Contract violation | 0.92 |
| `input.encoding_anomaly` | `PrismaticPerimeter.Security.InputValidator` | Evasion indicator | 0.75 |

### Category 4: Health and Resource Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `health.check_pass` | `PrismaticPerimeter.Monitoring.HealthCheck` | Operational confirmation | 0.95 |
| `health.check_fail` | `PrismaticPerimeter.Monitoring.HealthCheck` | Operational degradation | 0.92 |
| `health.metric_threshold_breach` | `PrismaticPerimeter.Monitoring.MetricsCollector` | Resource boundary | 0.88 |
| `health.process_crash` | `PrismaticPerimeter.Monitoring.ContinuousMonitor` | Stability signal | 0.90 |
| `health.memory_pressure` | `PrismaticPerimeter.Monitoring.ContinuousMonitor` | Resource constraint | 0.85 |

### Category 5: Invariant and Quality Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `invariant.quality_floor_breach` | `PrismaticSafety.QualityFloorGuardian` | Quality regression | 0.95 |
| `invariant.trinity_gate_failure` | `PrismaticSafety.TranscendentTrinityGate` | Formal verification failure | 0.98 |
| `invariant.type_contract_violation` | `Dialyzer / Typespecs` | Type system breach | 0.95 |
| `invariant.nmnd_violation` | `PrismaticSafety.NmndCoordinator` | Doctrine violation | 0.92 |
| `invariant.epistemic_guardrail_hit` | `PrismaticSafety.EpistemologicalGuardrails` | Belief system anomaly | 0.88 |

### Category 6: Audit and Provenance Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `audit.gap_detected` | `PrismaticPerimeter.Audit.Exporter` | Provenance break | 0.85 |
| `audit.trail_tamper_indicator` | `PrismaticPerimeter.Audit.Exporter` | Integrity violation | 0.80 |
| `audit.unexplained_state_change` | `PrismaticSafety.SafetyAuditLog` | Causal gap | 0.78 |

### Category 7: Drift and Anomaly Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `drift.behavioral_deviation` | `PrismaticSafety.NormalizaceUcinkuDetection` | Temporal anomaly | 0.75 |
| `drift.configuration_change` | `PrismaticPerimeter.Monitoring.ContinuousMonitor` | State mutation | 0.85 |
| `drift.dependency_version_skew` | `PrismaticSafety.Dependency` | Supply chain signal | 0.80 |
| `drift.performance_regression` | `PrismaticPerimeter.Monitoring.MetricsCollector` | Capacity change | 0.82 |

### Category 8: Detection and Defense Signals

| Signal Type | Source Module | Evidence Class | Confidence Base |
|-------------|-------------|----------------|-----------------|
| `detection.attack_pattern_match` | `PrismaticAnnihilation.Defense` | Known threat pattern | 0.85 |
| `detection.defensive_coordinator_alert` | `PrismaticAnnihilation.DefensiveCoordinator` | Coordinated response | 0.88 |
| `detection.trust_boundary_violation` | `PrismaticPerimeter.Core.TrustBoundaries` | Boundary breach | 0.90 |
| `detection.influence_loop_detected` | `PrismaticSafety.InfluenceLoopDetector` | Feedback anomaly | 0.82 |

---

## Input/Output Interfaces

### Inputs (Signal Sources)

- Telemetry Events: `[:prismatic_*, :*, :*]`
- ETS State Tables: health, metrics, quality
- Process Messages: GenServer events
- Audit Log Streams: `PrismaticPerimeter.Audit`
- Quality DNA State: `.claude/quality-dna/`
- Trinity Gate: pass/fail/review results
- Annihilation Output: patterns, matches

### Outputs (Evidence Products)

- `BlueFinding` -> Purple Coordinator (defensive evidence for closure)
- `BlueInvariant` -> White Verifier Commander (invariants for formal verification)
- `BluePosture` -> Red Commander (defensive state for adversarial focus)
- `BlueMetrics` -> Observability Dashboard (aggregated health/quality metrics)
- `BlueAuditReport` -> Compliance Systems (provenance-complete audit evidence)

---

## Epistemic Processing Model

### Signal-to-Evidence Pipeline

1. Signal Classification (taxonomy lookup)
2. Confidence Assignment (base confidence * source weight * time decay)
3. Correlation Check (corroborate or contradict existing beliefs?)
4. Belief Update (Bayesian update of defensive posture)
5. Threshold Evaluation (does updated belief cross action thresholds?)
6. Evidence Packaging (structured output for consumers)

### Confidence Calculation

```
effective_confidence = base_confidence
                     * source_reliability_weight
                     * time_decay_factor(age_seconds)
                     * corroboration_bonus(independent_signals)
                     * contradiction_penalty(conflicting_signals)
```

- `base_confidence`: From signal taxonomy (0.0 - 1.0)
- `source_reliability_weight`: Historical accuracy of source module (0.5 - 1.0)
- `time_decay_factor`: `max(0.1, 1.0 - (age_seconds / 86400))` (24h full decay)
- `corroboration_bonus`: `min(1.5, 1.0 + (independent_signals * 0.1))`
- `contradiction_penalty`: `max(0.5, 1.0 - (conflicting_signals * 0.15))`

---

## Non-Goals

| Non-Goal | Rationale |
|----------|-----------|
| **SOC Operations** | No analyst queues, shift schedules, or escalation matrices. |
| **SIEM Functionality** | No log aggregation for external consumption. Internal evidence only. |
| **Alert Fatigue** | Beliefs update silently; only threshold crossings produce output. |
| **Incident Response Playbooks** | No runbooks or ticket creation. Evidence only. |
| **Threat Intelligence Feeds** | No external IOC ingestion. Platform-internal patterns only. |
| **Compliance Reporting** | Handled by perimeter compliance modules separately. |

---

## NABLA Integration

Blue Team evidence MUST comply with the 7 NABLA axioms:

1. **Signal Plurality**: Minimum 2 independent signals before belief update exceeds tau=0.80.
2. **Contradiction Evidence**: Conflicting signals preserved, never discarded.
3. **Absence Informative**: Missing expected signals tracked as evidence.
4. **Time Decay**: All evidence carries mandatory timestamps.
5. **Unknown Valid**: "Defensive posture unknown" is a valid state.
6. **Source Independence**: Two signals from same module count as one source.
7. **Provenance Mandatory**: Every belief traces back through signal chain to origin.

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

*Blue Team Epistemic Model v1.0.0 - Prismatic Platform*
*Created: 2026-01-31*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
