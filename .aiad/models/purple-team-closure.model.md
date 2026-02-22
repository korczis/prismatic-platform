# Purple Team Closure Model

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: ACTIVE
**Classification**: Epistemic Synthesis Model
**Domain**: Purple Team - Epistemic Synthesis Layer
**Authority**: L3-STRATEGIC

---

## Foundational Axiom

Purple Team is NOT a team. It is a PROPERTY of the system when it stops lying to itself.

Purple does not introduce new signals. It connects, validates, and measures what Red finds and Blue defends. The closure model defines when that loop is honest versus when it is pretending to be closed.

---

## What Closure Means

A Red finding is CLOSED when ALL of the following conditions are simultaneously true:

1. **Blue Control Exists**: A specific, documented defensive control addresses the finding
2. **Metric Proves Effectiveness**: Quantitative evidence demonstrates the control works under operational conditions
3. **Test Validates**: An automated test exercises the exact attack path and confirms the defense holds
4. **Alert Threshold Prevents Regression**: A monitoring threshold exists that will fire if the defense degrades

Closure is NOT:
- Having a ticket marked "resolved"
- Having a control deployed without measurement
- Having a test that passes but does not exercise the actual attack vector
- Having a metric that looks good but measures the wrong thing

---

## Closure States

### State Machine

```
                 +-----------+
                 |   OPEN    |
                 +-----+-----+
                       |
            finding acknowledged,
            control work begins
                       |
                       v
                 +-----------+
                 |  PARTIAL  |
                 +-----+-----+
                       |
            all 4 closure conditions
            verified simultaneously
                       |
                       v
                 +-----------+
                 |  CLOSED   |
                 +-----+-----+
                       |
            regression detected OR
            false closure discovered
                       |
                       v
                 +-----------+       validation proves
                 |  FALSE    +-----> closure was genuine
                 |  CLOSURE  |       (return to CLOSED)
                 +-----------+
                       |
            confirmed false:
            control inadequate
                       |
                       v
                 +-----------+
                 |   OPEN    |
                 +-----------+
```

### State Definitions

#### OPEN

The finding exists. No adequate defense has been verified.

**Entry conditions**:
- New Red finding emitted
- FALSE_CLOSURE confirmed as genuine failure
- Regression detected on previously CLOSED finding

**Required data**:
- Finding ID (from Red)
- Attack vector description
- Severity classification
- Discovery timestamp
- Source agent/tool

#### PARTIAL

Defense work is in progress but not all four closure conditions are met.

**Entry conditions**:
- At least one closure condition is satisfied
- Remaining conditions are actively being worked

**Required data**:
- All OPEN data
- Which closure conditions are satisfied (bitmask)
- Which conditions remain unsatisfied
- Responsible Blue agent/control owner
- Target closure date

**Condition tracking**:
```
PARTIAL state tracks a 4-bit closure vector:
  [control_exists, metric_proves, test_validates, alert_prevents]

Examples:
  [1, 0, 0, 0] = Control deployed, nothing else verified
  [1, 1, 0, 0] = Control deployed + metric shows effectiveness
  [1, 1, 1, 0] = Missing only the regression alert
  [1, 0, 1, 0] = Control exists and test passes, but no effectiveness metric
```

#### CLOSED

All four closure conditions verified simultaneously. The loop is honest.

**Entry conditions**:
- All four closure conditions pass validation
- Validation performed by Purple (not by Red or Blue self-assessment)
- Evidence artifacts stored and timestamped

**Required data**:
- All PARTIAL data
- Closure timestamp
- Evidence artifact references (control ID, metric ID, test ID, alert ID)
- Validation agent (Purple Closure Analyst)
- Confidence score (0.0-1.0)
- Next scheduled re-verification date

#### FALSE_CLOSURE

The most dangerous state. The system believed the finding was closed, but it was not.

**Entry conditions**:
- Re-verification fails on a CLOSED finding
- Red re-test penetrates a supposedly defended vector
- Metric drift detected (effectiveness decayed below threshold)
- Alert threshold found to be misconfigured or non-functional
- Test discovered to not exercise the actual attack path

**Required data**:
- All CLOSED data
- False closure detection method
- Which closure condition(s) failed
- Time spent in false CLOSED state (exposure window)
- Impact assessment of the exposure window
- Root cause of the false closure

---

## False Closure Detection

False closure is the most critical failure mode in the Purple Team model. A system that believes it is defended when it is not is worse than a system that knows it is exposed.

### Detection Methods

#### 1. Periodic Re-Verification

Every CLOSED finding is re-verified on a schedule proportional to its severity.

| Severity | Re-Verification Interval |
|----------|--------------------------|
| Critical | 7 days |
| High | 14 days |
| Medium | 30 days |
| Low | 90 days |

#### 2. Red Re-Testing

Red team periodically retests CLOSED findings using the original attack vector plus variations. If penetration succeeds, the finding transitions immediately to FALSE_CLOSURE.

#### 3. Metric Drift Monitoring

Effectiveness metrics are tracked longitudinally. If a metric decays below its effectiveness threshold, the finding transitions to FALSE_CLOSURE even if the test still passes (the test may be stale).

#### 4. Alert Validation

Alert thresholds are tested by injecting synthetic events that should trigger them. Non-firing alerts indicate FALSE_CLOSURE.

#### 5. Control Dependency Analysis

If a control depends on infrastructure that changes (library update, config change, deployment), all findings closed by that control are flagged for re-verification.

### False Closure Severity Classification

| Classification | Definition |
|----------------|------------|
| **FC-CRITICAL** | Critical finding was falsely closed for >7 days |
| **FC-HIGH** | High finding falsely closed OR critical falsely closed for <7 days |
| **FC-MEDIUM** | Medium finding falsely closed for >30 days |
| **FC-LOW** | Low finding falsely closed OR short-duration false closure |

---

## Closure State Machine Transitions

### Valid Transitions

```
OPEN     -> PARTIAL        : first closure condition met
PARTIAL  -> PARTIAL        : additional condition met (same state, updated vector)
PARTIAL  -> CLOSED         : all 4 conditions verified
PARTIAL  -> OPEN           : all progress reverted (control removed, etc.)
CLOSED   -> FALSE_CLOSURE  : re-verification fails
FALSE_CLOSURE -> OPEN      : confirmed false, control inadequate
FALSE_CLOSURE -> CLOSED    : investigation proves closure was genuine (false alarm)
```

### Invalid Transitions (Enforced)

```
OPEN -> CLOSED             : FORBIDDEN (cannot skip PARTIAL)
CLOSED -> OPEN             : FORBIDDEN (must pass through FALSE_CLOSURE investigation)
FALSE_CLOSURE -> PARTIAL   : FORBIDDEN (must return to OPEN for full re-closure)
Any -> Any (self-close)    : FORBIDDEN (Red cannot close own findings, Blue cannot verify own controls)
```

### Transition Events

Each transition emits a telemetry event:

```elixir
:telemetry.execute(
  [:purple_team, :closure, :transition],
  %{duration_in_state_ms: duration},
  %{
    finding_id: finding_id,
    from_state: from,
    to_state: to,
    trigger: trigger_reason,
    agent: validating_agent,
    timestamp: DateTime.utc_now()
  }
)
```

---

## Closure Metrics

These are the metrics that matter. They measure whether the system is actually learning from what it finds.

### Primary Metrics

#### Finding Closure Rate (FCR)

Percentage of findings that reach genuine CLOSED state.

```
FCR = (CLOSED findings) / (Total findings ever opened) * 100
```

Target: >85% within SLA. Below 70% indicates systemic failure to close the loop.

#### Mean Time to Closure (MTTC)

Average time from OPEN to CLOSED, excluding time spent in FALSE_CLOSURE.

```
MTTC = avg(closure_timestamp - open_timestamp) for all findings reaching CLOSED
```

Track by severity tier. Critical findings MTTC should be <72 hours.

#### Regression Rate (RR)

Percentage of CLOSED findings that transition to FALSE_CLOSURE.

```
RR = (findings entering FALSE_CLOSURE) / (findings ever reaching CLOSED) * 100
```

Target: <5%. Above 10% indicates controls are not durable.

#### False Closure Rate (FalseR)

Percentage of FALSE_CLOSURE findings confirmed as genuine failures (not false alarms).

```
FalseR = (FALSE_CLOSURE confirmed as real) / (all FALSE_CLOSURE entries) * 100
```

High FalseR (>80%) means the system is genuinely failing to close. Low FalseR (<20%) means detection is too sensitive.

#### Blind Spot Count (BSC)

Number of areas where Red has not tested and Blue has not defended.

```
BSC = |attack_surface| - |union(red_tested, blue_defended)|
```

The hardest metric to measure honestly. Requires mapping the entire attack surface and admitting what has not been examined.

#### Loop Velocity (LV)

How fast the Red-Purple-Blue loop completes a full cycle.

```
LV = findings_closed_per_cycle / cycle_duration_days
```

Measures system learning speed. Increasing LV means the system is getting faster at incorporating adversarial findings into defenses.

### Anti-Metrics (Do NOT Use These)

These metrics feel useful but actively mislead:

| Anti-Metric | Why It Misleads |
|-------------|-----------------|
| **Raw Finding Count** | More findings means Red is doing its job. Optimizing for fewer findings incentivizes Red to stop looking. |
| **Control Count** | A single effective control beats ten ineffective ones. |
| **Response Time Without Quality** | Fast response that does not close the loop creates false confidence. |
| **Findings With Controls %** | Having a control means nothing if the control is not proven effective. Rewards existence over function. |
| **Green Dashboard %** | Green dashboards incentivize gaming. Measure "verified green" instead. |

---

## Epistemic Integration

### Nabla Infinity Alignment

| Axiom | Application in Closure Model |
|-------|------------------------------|
| **Signal Plurality** | Closure requires evidence from multiple independent sources (Red test, Blue metric, automated test, alert validation) |
| **Contradiction Evidence** | FALSE_CLOSURE preserves both the closure evidence and the contradiction evidence |
| **Absence Informative** | Blind Spot Count tracks what is NOT tested as a first-class metric |
| **Time Decay** | Closure confidence decays over time, triggering re-verification |
| **Unknown Valid** | "We do not know if this is defended" is a valid and important state |
| **Source Independence** | Red verification and Blue self-assessment are independent signals |
| **Provenance Mandatory** | Every closure state transition traceable to agent and evidence |

### Confidence Thresholds

| Context | Threshold |
|---------|-----------|
| CLOSED state entry | >= 0.95 (all evidence must be high confidence) |
| FALSE_CLOSURE detection trigger | >= 0.80 (trigger investigation) |
| Blind spot identification | >= 0.60 (flag for exploration) |
| Metric drift alert | >= 0.70 (flag for re-verification) |

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

  closure_rules:
    no_self_closure: true
    no_skip_partial: true
    false_closure_investigation_mandatory: true
    re_verification_schedule_mandatory: true
    evidence_artifacts_required: true
    anti_metric_prohibition: true
```

---

*Purple Team Closure Model v1.0.0 - Prismatic Platform*
*The system is honest only when it measures what it actually defends, not what it hopes it defends.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
