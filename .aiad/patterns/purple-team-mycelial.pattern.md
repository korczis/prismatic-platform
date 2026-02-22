# Purple Team Mycelial Network Pattern

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: ACTIVE
**Classification**: Mycelial Network Pattern
**Domain**: Purple Team - Epistemic Synthesis Layer

---

## Overview

This pattern documents the Purple Team's role as a hub node in the Prismatic Platform mycelial network. Purple is the synthesis layer -- it does not produce signals, it connects them. Its network position reflects this: it receives from all color teams and emits synthesis products that close the adversarial-defensive loop.

---

## Network Topology

### Purple as Hub

Purple occupies the central synthesis position in the color-team mycelial network. It is the only node that receives signals from all five other color domains and emits signals back to the two operational domains (Red and Blue).

```
                         +-------+
                         | BLACK |
                         |threat |
                         |models |
                         +---+---+
                             |
                             | black_risk_assessed (L1 only)
                             |
+-------+    red_finding     +-------+     defense_required    +------+
|  RED  +--emitted---------->+PURPLE +----(PurpleRequirement)->+ BLUE |
|       |                    |       |                         |      |
| finds |<---gap_analysis----+       +<---blue_defense_pattern-+builds|
|       |    (PurpleGap)     |       |                         |ctrls |
+-------+                    +--+-+--+                         +------+
                                | |
                +---------------+ +---------------+
                |                                 |
           +----v---+                        +----v----+
           | WHITE  |                        |  GRAY   |
           | proofs |                        | ambig   |
           +--------+                        +---------+
```

### Signal Flow Matrix

| Source | Signal | Direction | Destination | Purpose |
|--------|--------|-----------|-------------|---------|
| Red | `red_finding_emitted` | Red -> Purple | purple-coordinator | New finding to map |
| Blue | `blue_defense_pattern` | Blue -> Purple | purple-coordinator | Defense posture update |
| Blue | `blue_anomaly_detected` | Blue -> Purple | purple-coordinator | Anomaly for correlation |
| White | `white_proof_generated` | White -> Purple | purple-closure-analyst | Proof for closure evidence |
| Gray | `gray_ambiguity_found` | Gray -> Purple | purple-coordinator | Potential blind spot |
| Black | `black_risk_assessed` | Black -> Purple | purple-coordinator | Threat model (L1 filtered) |
| Purple | `purple_closure_achieved` | Purple -> All | broadcast | Finding fully closed |
| Purple | `purple_regression_detected` | Purple -> Red, Blue | targeted | Defense regression found |
| Purple | `purple_blind_spot_found` | Purple -> Red | targeted | Exploration needed |
| Purple | `purple_false_closure_warning` | Purple -> Blue | targeted | Defense inadequacy |
| Purple | `purple_loop_velocity_report` | Purple -> All | broadcast | System learning speed |
| Purple | `purple_drift_alert` | Purple -> Blue | targeted | Effectiveness degradation |

### Channel Configuration

```yaml
propagation_channels:
  primary: "mcp:purple_synthesis"
  secondary: "mcp:closure_intelligence"
  tertiary: "mcp:regression_signals"

channel_properties:
  purple_synthesis:
    bandwidth: high
    reliability: guaranteed
    ordering: causal
    description: "Main synthesis results -- closure reports, gap analyses, requirements"

  closure_intelligence:
    bandwidth: medium
    reliability: guaranteed
    ordering: strict
    description: "Closure state transitions -- must be ordered to prevent race conditions"

  regression_signals:
    bandwidth: low
    reliability: best_effort
    ordering: none
    description: "Regression trap results -- high volume, tolerate occasional loss"
```

---

## Synthesis Patterns

### Pattern 1: Finding-to-Defense Mapping

**Trigger**: `red_finding_emitted` signal received
**Agent**: purple-mapper
**Flow**:

```
1. Receive RedFinding from red-commander
2. Query Blue control index for matching defenses
3. Classify mapping: :full, :partial, :none
4. If :none -> emit purple_blind_spot_found
5. If :partial -> emit PurpleRequirement with gap specifics
6. If :full -> feed to closure evaluation
7. Store PurpleMapping with confidence and timestamp
```

**Mycelial effect**: Finding-to-defense mappings propagate to closure intelligence channel, enabling downstream closure analysis without re-querying.

### Pattern 2: Closure Loop Completion

**Trigger**: All 4 closure conditions satisfied for a finding
**Agent**: purple-closure-analyst
**Flow**:

```
1. Verify control_exists (Blue evidence)
2. Verify metric_proves (Blue metric data)
3. Verify test_validates (automated test result)
4. Verify alert_prevents (alert validation result)
5. All 4 pass -> transition to CLOSED, emit purple_closure_achieved
6. Any fail -> remain in PARTIAL, emit status update
7. Store evidence artifacts with provenance
```

**Mycelial effect**: `purple_closure_achieved` broadcasts to all color teams, updating their view of the system's defensive state.

### Pattern 3: Regression Detection

**Trigger**: Scheduled regression trap execution
**Agent**: purple-regression-guard
**Flow**:

```
1. Execute regression trap (metric_watch | test_schedule | alert_verify | dependency_watch)
2. If pass -> reset failure count, log
3. If fail -> increment failure count
4. If failure_count >= threshold -> emit purple_regression_detected
5. Trigger FALSE_CLOSURE transition on affected finding
6. Notify Blue (defense degraded) and Red (vector may be re-exploitable)
```

**Mycelial effect**: `purple_regression_detected` triggers both Blue remediation and Red re-testing, closing the loop bidirectionally.

### Pattern 4: Blind Spot Surfacing

**Trigger**: Unmapped finding detected OR `gray_ambiguity_found` received
**Agent**: purple-coordinator
**Flow**:

```
1. Identify area with no Red testing AND no Blue defense
2. Or: receive Gray ambiguity report indicating uncertain coverage
3. Validate as genuine blind spot (not just unmapped)
4. Emit purple_blind_spot_found to Red for exploration
5. Update BSC metric
6. Track blind spot until resolved (Red tests + Blue defends)
```

**Mycelial effect**: Blind spot signals propagate to Red with exploration priority, creating new Red findings that feed back into the primary loop.

### Pattern 5: Drift Alerting

**Trigger**: Longitudinal metric shows degradation trend
**Agent**: purple-coordinator (via DriftTracker)
**Flow**:

```
1. Monitor effectiveness metrics over sliding windows (7d, 30d, 90d)
2. Calculate trend: improving, stable, degrading
3. If degrading AND rate > threshold -> emit purple_drift_alert
4. Target Blue for remediation before regression occurs
5. Track whether drift continues or stabilizes
```

**Mycelial effect**: Drift alerts provide early warning before regression traps fire, enabling proactive defense maintenance.

---

## Cross-Domain Flow Documentation

### Complete Signal Lifecycle: Finding Discovery to Closure

```
1. Red discovers vulnerability
   -> emits: red_finding_emitted

2. Purple Mapper receives finding
   -> maps to Blue defense surface
   -> creates PurpleMapping

3. If no defense exists:
   -> emits: purple_blind_spot_found
   -> Purple generates: PurpleRequirement -> Blue
   -> Blue builds control

4. Blue deploys control
   -> emits: blue_defense_pattern

5. Purple Closure Analyst evaluates:
   -> control exists? check
   -> metric proves effectiveness? check
   -> test validates? check
   -> alert prevents regression? check

6. All 4 conditions met:
   -> transition: PARTIAL -> CLOSED
   -> emits: purple_closure_achieved
   -> installs regression trap

7. Regression trap fires on schedule:
   -> pass: confidence maintained
   -> fail: emits purple_regression_detected
   -> transition: CLOSED -> FALSE_CLOSURE

8. FALSE_CLOSURE investigation:
   -> confirmed false: transition back to OPEN, restart from step 3
   -> false alarm: transition back to CLOSED
```

### Loop Health Monitoring

Purple monitors signal volume from each source team to detect silent disconnections.

```
Expected signal rates:
  red_finding_emitted:    >= 1/week (active testing cadence)
  blue_defense_pattern:   >= 1/week (active defense development)
  white_proof_generated:  >= 1/month (formal verification cadence)
  gray_ambiguity_found:   variable (exploration-dependent)
  black_risk_assessed:    >= 1/month (threat model refresh cadence)

Alert on: signal_volume < rolling_average - 2*stddev for any source
```

---

## Agent Network Topology

### Purple Domain Agents

| Agent | Role | Network Position | Signals In | Signals Out |
|-------|------|------------------|------------|-------------|
| **purple-coordinator** | Hub commander | Central hub | All inbound | All outbound |
| **purple-mapper** | Finding-to-defense mapping | Spoke | red_finding, blue_defense | mapping results to coordinator |
| **purple-closure-analyst** | Closure state management | Spoke | mapping results, white proofs | closure transitions to coordinator |
| **purple-regression-guard** | Regression trap monitoring | Spoke | scheduled triggers | regression alerts to coordinator |

### Internal Communication

```
purple-coordinator (hub)
    |
    +---> purple-mapper (delegated: new findings)
    |         |
    |         +---> returns PurpleMapping to coordinator
    |
    +---> purple-closure-analyst (delegated: closure eval)
    |         |
    |         +---> returns closure state transition to coordinator
    |
    +---> purple-regression-guard (delegated: re-verification)
              |
              +---> returns trap results to coordinator
```

---

## Emergence Properties

### Emergent Behaviors to Monitor

| Behavior | Description | Detection |
|----------|-------------|-----------|
| **Closure acceleration** | System closes findings faster over time as patterns are learned | LV trend analysis |
| **Blind spot clustering** | Blind spots cluster in specific domains, indicating systemic gaps | BSC spatial analysis |
| **Regression correlation** | Regressions correlate with specific infrastructure changes | Regression event correlation |
| **False closure patterns** | Certain control types are more prone to false closure | FalseR per control type |
| **Cross-domain amplification** | Findings in one domain predict findings in adjacent domains | Cross-mapping frequency |

### Emergence Sensitivity

```yaml
emergence_sensitivity: 0.95

detection_thresholds:
  closure_acceleration: "LV increases >20% over 30 days"
  blind_spot_clustering: "3+ blind spots in same domain within 14 days"
  regression_correlation: "2+ regressions linked to same infrastructure change"
  false_closure_pattern: "FalseR >30% for specific control type"
  cross_domain_amplification: "finding in domain A predicts finding in domain B within 7 days"
```

---

## Pattern Compliance

### NO MERCY / NO DOUBTS Alignment

- All signal routing is deterministic, not probabilistic
- Signal loss triggers explicit alerts, not silent degradation
- Loop health is monitored as a first-class metric
- Anti-metrics are enforced at the signal level (signals carrying anti-metric data are rejected)

### Nabla Infinity Alignment

- Signal plurality: all synthesis conclusions require signals from at minimum 2 independent sources
- Contradiction evidence: conflicting signals are preserved and surfaced, not resolved silently
- Provenance mandatory: every signal carries source agent, timestamp, and confidence
- Time decay: signal confidence decays, requiring refresh for continued use

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

  network_rules:
    signal_loss_tolerance: zero
    loop_health_monitoring: mandatory
    anti_metric_signal_rejection: true
    cross_domain_provenance: mandatory
    emergence_detection: active
```

---

*Purple Team Mycelial Network Pattern v1.0.0 - Prismatic Platform*
*The network is honest when every signal has provenance and every loop is measured.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
