# Purple Team Synthesis Architecture

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: ACTIVE
**Classification**: Architecture Document
**Domain**: Purple Team - Epistemic Synthesis Layer
**Authority**: L3-STRATEGIC

---

## Architectural Principle

Purple Team is the synthesis layer. It does not produce findings (Red) or defenses (Blue). It produces honesty -- the measurable, verifiable property that the system knows what it actually defends versus what it pretends to defend.

This architecture defines the engines, systems, and loop structures that make that honesty operational.

---

## System Overview

```
+=========================================================================+
|                    PURPLE SYNTHESIS LAYER                                |
|                                                                         |
|  +------------------+  +-------------------+  +---------------------+   |
|  | Red-to-Blue      |  | Regression        |  | Longitudinal        |   |
|  | Mapping Engine   |  | Trapping System   |  | Drift Tracker       |   |
|  +--------+---------+  +---------+---------+  +----------+----------+   |
|           |                      |                       |              |
|           +----------------------+-----------------------+              |
|                                  |                                      |
|                    +-------------v--------------+                       |
|                    | Closure State Machine      |                       |
|                    | (OPEN/PARTIAL/CLOSED/FALSE) |                       |
|                    +-------------+--------------+                       |
|                                  |                                      |
|                    +-------------v--------------+                       |
|                    | Metrics & Reporting Engine |                       |
|                    +----------------------------+                       |
+=========================================================================+
         |                    |                    |
    +----v----+         +----v----+          +----v----+
    |   RED   |         |  BLUE   |          | WHITE/  |
    | (finds) |         | (defends)|         | GRAY/   |
    +---------+         +---------+          | BLACK   |
                                             +---------+
```

---

## Component Architecture

### 1. Red-to-Blue Mapping Engine

The mapping engine maintains a bidirectional index between Red findings and Blue controls. Every Red finding must map to zero or more Blue controls. Every Blue control must map to zero or more Red findings it addresses.

**Design**:

```
RedFinding ---[mapped_by]--> PurpleMapping ---[addressed_by]--> BlueControl

PurpleMapping {
  finding_id:    RedFinding.id
  control_ids:   [BlueControl.id]
  coverage:      :full | :partial | :none
  confidence:    float (0.0 - 1.0)
  last_verified: DateTime
  verified_by:   agent_id
}
```

**Responsibilities**:
- Accept Red findings and identify relevant Blue controls
- Accept Blue controls and identify which Red findings they address
- Detect unmapped findings (no defense exists)
- Detect unmapped controls (defense without corresponding threat)
- Detect partial mappings (defense exists but does not fully address the finding)
- Maintain coverage confidence with time decay

**Data flow**:
```
Red Finding Emitted
    |
    v
Mapping Engine: Query Blue control index
    |
    +---> Match found: Create/update PurpleMapping with coverage assessment
    |
    +---> No match: Create PurpleMapping with coverage=:none, emit blind_spot signal
    |
    +---> Partial match: Create PurpleMapping with coverage=:partial, emit gap signal
```

### 2. Regression Trapping System

The regression trapping system prevents CLOSED findings from silently reopening. It does this by maintaining active traps -- automated checks that continuously validate that closed defenses remain effective.

**Design**:

```
RegressionTrap {
  finding_id:      RedFinding.id
  control_id:      BlueControl.id
  trap_type:       :metric_watch | :test_schedule | :alert_verify | :dependency_watch
  schedule:        cron expression
  last_executed:   DateTime
  last_result:     :pass | :fail | :degraded
  failure_count:   integer
  threshold:       integer (failures before FALSE_CLOSURE trigger)
}
```

**Trap Types**:

| Type | What It Watches | Trigger Condition |
|------|-----------------|-------------------|
| **metric_watch** | Effectiveness metric for a control | Metric drops below threshold |
| **test_schedule** | Automated test exercising attack path | Test fails or becomes stale |
| **alert_verify** | Alert threshold fires on synthetic event | Alert does not fire |
| **dependency_watch** | Infrastructure the control depends on | Dependency changes detected |

**Failure escalation**:
```
Trap executes on schedule
    |
    +---> Pass: Reset failure_count, log success
    |
    +---> Fail: Increment failure_count
              |
              +---> failure_count < threshold: Log warning, schedule retry
              |
              +---> failure_count >= threshold: Trigger FALSE_CLOSURE transition
```

### 3. Longitudinal Drift Tracker

The drift tracker monitors how the system's defensive posture changes over time. It detects slow degradation that individual point-in-time checks would miss.

**Design**:

```
DriftRecord {
  entity_type:    :finding | :control | :mapping | :metric
  entity_id:      string
  metric_name:    string
  values:         [{timestamp, value}]  -- time series
  trend:          :improving | :stable | :degrading | :unknown
  drift_rate:     float (change per day)
  alert_threshold: float
}
```

**Drift types monitored**:
- Control effectiveness decay over time
- Finding recurrence patterns
- Closure velocity trends
- Blind spot growth rate
- False closure frequency trends

**Detection**:
```
On each metric update:
    |
    v
Calculate trend over sliding window (7d, 30d, 90d)
    |
    +---> trend == :degrading AND drift_rate > alert_threshold
    |         |
    |         v
    |     Emit purple_drift_alert signal
    |
    +---> trend == :stable or :improving
              |
              v
          Log and continue monitoring
```

---

## Loop Diagrams

### Loop 1: Red -> Purple -> Blue (Finding to Defense Requirement)

This is the primary forward loop. A Red finding is discovered, Purple analyzes it and maps it to the Blue defense surface, then generates a specific defense requirement.

```
+-------+                  +--------+                  +------+
|  RED  |  finding_emitted |PURPLE  | defense_required | BLUE |
|       +----------------->+        +----------------->+      |
|       |                  |        |                  |      |
| Finds |                  | Maps,  |                  |Builds|
| vulns |                  | scores,|                  |ctrl  |
|       |                  | routes |                  |      |
+-------+                  +--------+                  +------+

Signal: red_finding_emitted -> purple_coordinator -> purple_mapper
Output: PurpleRequirement -> blue-commander
```

### Loop 2: Blue -> Purple -> Red (Defense Posture to Gap Analysis)

This is the reverse loop. Blue reports its defense posture, Purple analyzes gaps against the known threat landscape, then generates new adversarial scenarios for Red to test.

```
+------+                   +--------+                  +-------+
| BLUE |  defense_posture  |PURPLE  |  gap_analysis    |  RED  |
|      +------------------>+        +----------------->+       |
|      |                   |        |                  |       |
|Reports|                  | Gap    |                  | Tests |
|posture|                  | finds, |                  | new   |
|      |                   | blind  |                  | paths |
+------+                   +--------+                  +-------+

Signal: blue_defense_pattern -> purple_coordinator -> purple_mapper
Output: PurpleGap -> red-commander
```

### Loop 3: White -> Purple (Verification Feeds Closure)

White (formal verification) provides proof artifacts that strengthen or weaken closure evidence.

```
+-------+                  +--------+
| WHITE |  proof_generated |PURPLE  |
|       +----------------->+        |
|       |                  |        |
|Proves |                  |Closure |
|or     |                  |analyst |
|refutes|                  |updates |
+-------+                  +--------+

Signal: white_proof_generated -> purple_closure_analyst
Effect: Strengthen closure confidence OR trigger FALSE_CLOSURE
```

### Loop 4: Gray -> Purple (Ambiguity Feeds Blind Spot Detection)

Gray (ambiguity exploration) provides reports on uncertain findings that may indicate blind spots.

```
+------+                   +--------+
| GRAY |  ambiguity_found  |PURPLE  |
|      +------------------>+        |
|      |                   |        |
|Finds |                   |Blind   |
|ambig |                   |spot    |
|areas |                   |eval    |
+------+                   +--------+

Signal: gray_ambiguity_found -> purple_coordinator
Effect: Increment BSC if blind spot confirmed, route to Red for exploration
```

### Loop 5: Black -> Purple (Threat Models Feed Risk Assessment, Filtered)

Black (threat modeling) provides threat models filtered to L1 operational classification. Purple uses these to risk-weight its closure prioritization.

```
+-------+                  +--------+
| BLACK |  risk_assessed   |PURPLE  |
|       +----------------->+        |
| (L1   |                  |        |
| filter)|                 |Repri-  |
|       |                  |oritize |
+-------+                  +--------+

Signal: black_risk_assessed -> purple_coordinator
Effect: Re-prioritize OPEN findings by threat model relevance
Note: Only L1 (operational) classification accepted. L2+ filtered at source.
```

---

## Failure Modes

These are the ways the synthesis layer can silently break. Each one is more dangerous than a visible failure because the system continues to report status without that status being accurate.

### FM-1: Silent Mapping Staleness

**Description**: The Red-to-Blue mapping becomes stale because neither Red nor Blue reports changes, and Purple does not proactively re-verify.

**Symptom**: Mappings show high coverage, but the actual attack surface has changed.

**Mitigation**: Mandatory re-verification schedule on all mappings. Time decay on mapping confidence. Mappings older than their re-verification interval are automatically flagged.

### FM-2: Regression Trap Rot

**Description**: Regression traps stop executing because of infrastructure changes (test environment broken, metric endpoint moved, alert system reconfigured). The traps still exist but are no longer functional.

**Symptom**: CLOSED findings show as stable, but traps have not actually run.

**Mitigation**: Traps must report execution timestamps. Traps that have not executed within 2x their schedule are automatically flagged as DEGRADED. Degraded traps trigger re-verification.

### FM-3: Metric Gaming

**Description**: Blue teams optimize for Purple metrics rather than for actual defense effectiveness. Controls are built to pass the test rather than to defend the vector.

**Symptom**: High FCR but controls are brittle. Regression Rate spikes when Red uses novel variations.

**Mitigation**: Red re-testing must include variations of the original vector, not just replay. Loop Velocity is tracked alongside FCR to detect gaming (high FCR + low LV = suspicious).

### FM-4: Blind Spot Accumulation

**Description**: Blind spots accumulate faster than they are explored. The system knows about them but does not prioritize reducing them.

**Symptom**: BSC grows steadily. Red focuses on known areas rather than exploring blind spots.

**Mitigation**: BSC trend is a first-class metric. Growing BSC triggers automatic re-prioritization of Red exploration toward blind spot areas.

### FM-5: False Closure Normalization

**Description**: FALSE_CLOSURE becomes so common that the team normalizes it. Investigation becomes perfunctory. Findings are rapidly re-closed without genuine remediation.

**Symptom**: High FalseR + low MTTC on re-closures. Findings bounce between CLOSED and FALSE_CLOSURE repeatedly.

**Mitigation**: Track "bounce count" -- findings that enter FALSE_CLOSURE more than once. Bouncing findings escalate to L3 review. Re-closure after FALSE_CLOSURE requires stricter evidence threshold (0.98 instead of 0.95).

### FM-6: Loop Disconnection

**Description**: One or more color-team loops silently disconnects. Purple stops receiving signals from a team, but does not notice because the remaining loops still produce activity.

**Symptom**: Decreasing signal volume from one team without corresponding decrease in that team's actual activity.

**Mitigation**: Purple tracks signal volume per source team. Signal volume that drops below rolling average - 2 standard deviations triggers a disconnection alert.

---

## Integration Points

### Telemetry Events

```elixir
# Mapping events
[:purple_team, :mapping, :created]
[:purple_team, :mapping, :updated]
[:purple_team, :mapping, :stale_detected]

# Closure events
[:purple_team, :closure, :transition]
[:purple_team, :closure, :false_closure_detected]
[:purple_team, :closure, :re_verification_completed]

# Regression events
[:purple_team, :regression, :trap_executed]
[:purple_team, :regression, :trap_failed]
[:purple_team, :regression, :trap_degraded]

# Drift events
[:purple_team, :drift, :detected]
[:purple_team, :drift, :alert_triggered]

# Loop health events
[:purple_team, :loop, :completed]
[:purple_team, :loop, :disconnection_detected]
[:purple_team, :loop, :signal_volume_anomaly]

# Blind spot events
[:purple_team, :blind_spot, :detected]
[:purple_team, :blind_spot, :resolved]
[:purple_team, :blind_spot, :accumulation_alert]
```

### Elixir Module Structure

```
PrismaticPurple
  |-- Coordinator          # GenServer: main orchestration hub
  |-- MappingEngine        # Red-to-Blue mapping index
  |-- ClosureStateMachine  # State machine for finding closure
  |-- RegressionTrapper    # Trap management and execution
  |-- DriftTracker         # Longitudinal drift monitoring
  |-- MetricsEngine        # FCR, MTTC, RR, FalseR, BSC, LV calculation
  |-- LoopHealth           # Loop connectivity monitoring
  |-- BlindSpotDetector    # Blind spot identification and tracking
```

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

  architecture_rules:
    mapping_staleness_max_days: 30
    trap_execution_max_skip: 2x_schedule
    false_closure_bounce_escalation: 2
    signal_volume_anomaly_stddev: 2
    re_closure_evidence_threshold: 0.98
```

---

*Purple Team Synthesis Architecture v1.0.0 - Prismatic Platform*
*Architecture for honesty, not for comfort.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
