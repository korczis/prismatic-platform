# Blue Team Component Map

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: ACTIVE
**Classification**: Domain Architecture Map
**Domain**: BLUE_TEAM

---

## Overview

This document maps existing Prismatic Platform modules into Blue Team epistemic sub-domains. Every module listed here already exists in the codebase. The Blue Team does not introduce new runtime components -- it provides an epistemic overlay that treats the outputs of these modules as defensive evidence.

---

## Sub-Domain 1: Auth and Access Control

**Epistemic Function**: Boundary integrity evidence for authentication and authorization.

| Module | App | Function | Signal Types |
|--------|-----|----------|-------------|
| `PrismaticPerimeter.Security.Authentication` | `prismatic_perimeter` | JWT validation, login verification, RBAC enforcement | `auth.login_success`, `auth.login_failure`, `auth.rbac_denial` |
| `PrismaticPerimeter.Security.Token` | `prismatic_perimeter` | Token lifecycle management, expiry, validation | `auth.token_expired`, `auth.token_invalid` |
| `PrismaticPerimeter.Core.PrivilegeEscalationDetector` | `prismatic_perimeter` | Privilege escalation attempt detection | `auth.privilege_escalation_attempt` |
| `PrismaticPerimeter.Security.SessionManager` | `prismatic_perimeter` | Session state tracking, concurrent session limits | `auth.session_anomaly` |

### Data Flow

```
Login Request
  -> Authentication (JWT verify)
  -> Token Validation (expiry, signature)
  -> RBAC Check (role, permission)
  -> Session Manager (state tracking)
  -> [Blue Team: auth signal emitted to Auth Sentinel]
```

---

## Sub-Domain 2: Rate Limiting and Abuse Detection

**Epistemic Function**: Resource boundary evidence and behavioral anomaly detection.

| Module | App | Function | Signal Types |
|--------|-----|----------|-------------|
| `PrismaticPerimeter.Security.RateLimiter` | `prismatic_perimeter` | Request rate enforcement, burst detection, IP blocking | `rate.limit_triggered`, `rate.burst_detected`, `rate.sustained_pressure`, `rate.ip_blocked` |
| `PrismaticPerimeter.Security.RequestThrottler` | `prismatic_perimeter` | Per-endpoint throttling, adaptive limits | `rate.throttle_engaged` |

### Data Flow

```
Incoming Request
  -> Rate Limiter (token bucket / sliding window)
  -> Burst Detection (statistical analysis)
  -> IP Reputation (block decision)
  -> [Blue Team: rate signal emitted to Signal Aggregator]
```

---

## Sub-Domain 3: Input Validation

**Epistemic Function**: Data boundary evidence at system ingress points.

| Module | App | Function | Signal Types |
|--------|-----|----------|-------------|
| `PrismaticPerimeter.Security.InputValidator` | `prismatic_perimeter` | Schema validation, injection detection, encoding checks | `input.validation_failure`, `input.injection_attempt`, `input.schema_violation`, `input.encoding_anomaly` |
| `PrismaticPerimeter.Core.TrustBoundaries` | `prismatic_perimeter` | Trust boundary enforcement between components | `detection.trust_boundary_violation` |

### Data Flow

```
User Input
  -> Schema Validation (type, format, range)
  -> Injection Detection (SQL, XSS, command)
  -> Encoding Validation (UTF-8, normalization)
  -> Trust Boundary Check (component isolation)
  -> [Blue Team: input signal emitted to Signal Aggregator]
```

---

## Sub-Domain 4: Observability

**Epistemic Function**: System health evidence from metrics, health checks, and continuous monitoring.

| Module | App | Function | Signal Types |
|--------|-----|----------|-------------|
| `PrismaticPerimeter.Monitoring.HealthCheck` | `prismatic_perimeter` | Endpoint health checks, dependency status | `health.check_pass`, `health.check_fail` |
| `PrismaticPerimeter.Monitoring.MetricsCollector` | `prismatic_perimeter` | Prometheus metrics collection, threshold evaluation | `health.metric_threshold_breach`, `drift.performance_regression` |
| `PrismaticPerimeter.Monitoring.ContinuousMonitor` | `prismatic_perimeter` | Real-time process monitoring, resource tracking | `health.process_crash`, `health.memory_pressure`, `drift.configuration_change` |

### Data Flow

```
System State
  -> Health Checks (periodic probes)
  -> Metrics Collection (counters, gauges, histograms)
  -> Continuous Monitor (process/resource surveillance)
  -> Threshold Evaluation (breach detection)
  -> [Blue Team: health/drift signals emitted to Signal Aggregator + Drift Detector]
```

---

## Sub-Domain 5: Detection

**Epistemic Function**: Attack pattern evidence from the annihilation subsystem's defensive capabilities.

| Module | App | Function | Signal Types |
|--------|-----|----------|-------------|
| `PrismaticAnnihilation.Defense` | `prismatic_annihilation` | 150 epistemic attack pattern matching | `detection.attack_pattern_match` |
| `PrismaticAnnihilation.DefensiveCoordinator` | `prismatic_annihilation` | Coordinated multi-pattern response | `detection.defensive_coordinator_alert` |
| `PrismaticAnnihilation.TrinityBridge` | `prismatic_annihilation` | Bridge to Trinity Gate for formal verification | (forwarded to invariant sub-domain) |
| `PrismaticAnnihilation.HealthAssessor` | `prismatic_annihilation` | System health assessment from detection perspective | `health.detection_subsystem_status` |
| `PrismaticSafety.InfluenceLoopDetector` | `prismatic_safety` | Feedback loop anomaly detection | `detection.influence_loop_detected` |

### Data Flow

```
System Activity
  -> Pattern Matching (150 epistemic attack patterns)
  -> Defensive Coordinator (multi-pattern correlation)
  -> Influence Loop Detector (feedback anomalies)
  -> Trinity Bridge (formal verification forwarding)
  -> [Blue Team: detection signals emitted to Commander]
```

---

## Sub-Domain 6: Invariants

**Epistemic Function**: Quality, formal verification, and doctrine compliance evidence.

| Module | App | Function | Signal Types |
|--------|-----|----------|-------------|
| `PrismaticSafety.QualityFloorGuardian` | `prismatic_safety` | Autonomous quality monitoring (100-95% enforcement) | `invariant.quality_floor_breach` |
| `PrismaticSafety.TranscendentTrinityGate` | `prismatic_safety` | 4-layer formal verification (structural, logical, modal, consciousness) | `invariant.trinity_gate_failure` |
| `PrismaticSafety.NmndCoordinator` | `prismatic_safety` | NO MERCY NO DOUBTS doctrine compliance | `invariant.nmnd_violation` |
| `PrismaticSafety.EpistemologicalGuardrails` | `prismatic_safety` | Epistemic belief system boundary enforcement | `invariant.epistemic_guardrail_hit` |
| `PrismaticSafety.ImmutableCore` | `prismatic_safety` | Core invariant protection | `invariant.immutable_core_violation` |
| `PrismaticSafety.EvolutionaryImmunity` | `prismatic_safety` | Evolution safety bounds enforcement | `invariant.evolution_safety_breach` |

### Data Flow

```
Code/State Change
  -> Quality Floor Guardian (score monitoring)
  -> Trinity Gate (formal verification)
  -> NM/ND Coordinator (doctrine check)
  -> Epistemic Guardrails (belief boundaries)
  -> Immutable Core (invariant protection)
  -> [Blue Team: invariant signals emitted to Commander -> White Verifier]
```

---

## Sub-Domain 7: Audit

**Epistemic Function**: Provenance chain evidence and action traceability.

| Module | App | Function | Signal Types |
|--------|-----|----------|-------------|
| `PrismaticPerimeter.Audit.Exporter` | `prismatic_perimeter` | Audit trail export, gap detection, tamper indicators | `audit.gap_detected`, `audit.trail_tamper_indicator` |
| `PrismaticSafety.SafetyAuditLog` | `prismatic_safety` | Safety-critical action logging, unexplained state tracking | `audit.unexplained_state_change` |

### Data Flow

```
System Actions
  -> Audit Log (action recording with timestamps)
  -> Gap Detection (missing expected audit entries)
  -> Tamper Detection (integrity verification)
  -> State Change Tracking (causal chain analysis)
  -> [Blue Team: audit signals emitted to Commander]
```

---

## Cross-Domain Signal Flow

```
+------------------+     +------------------+     +------------------+
| Auth & Access    |     | Rate Limiting    |     | Input Validation |
| (Sub-Domain 1)   |     | (Sub-Domain 2)   |     | (Sub-Domain 3)   |
+--------+---------+     +--------+---------+     +--------+---------+
         |                        |                        |
         v                        v                        v
+--------+------------------------+------------------------+---------+
|                    BLUE SIGNAL AGGREGATOR                           |
|              (cross-domain correlation engine)                     |
+--------+------------------------+------------------------+---------+
         |                        |                        |
         v                        v                        v
+--------+---------+     +--------+---------+     +--------+---------+
| Observability    |     | Detection        |     | Invariants       |
| (Sub-Domain 4)   |     | (Sub-Domain 5)   |     | (Sub-Domain 6)   |
+--------+---------+     +--------+---------+     +--------+---------+
         |                        |                        |
         v                        v                        v
+--------+------------------------+------------------------+---------+
|                    BLUE TEAM COMMANDER                              |
|              (posture assessment + evidence synthesis)              |
+---------+-------------------+-------------------+---------+--------+
          |                   |                   |         |
          v                   v                   v         v
     Purple Team         Red Team          White Team    Audit
    (BlueFinding)      (BluePosture)    (BlueInvariant) (Sub-Domain 7)
```

---

## Module Count Summary

| Sub-Domain | Module Count | Primary App |
|-----------|-------------|-------------|
| Auth & Access Control | 4 | prismatic_perimeter |
| Rate Limiting & Abuse | 2 | prismatic_perimeter |
| Input Validation | 2 | prismatic_perimeter |
| Observability | 3 | prismatic_perimeter |
| Detection | 5 | prismatic_annihilation / prismatic_safety |
| Invariants | 6 | prismatic_safety |
| Audit | 2 | prismatic_perimeter / prismatic_safety |
| **Total** | **24** | |

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

*Blue Team Component Map v1.0.0 - Prismatic Platform*
*Created: 2026-01-31*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
