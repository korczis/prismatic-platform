# Color Team Operations Guide

**Version**: 1.0.0
**Last Updated**: 2026-01-31
**Classification**: Operational Reference
**Total Agents**: 20 across 6 color teams
**Doctrine**: NO MERCY, NO DOUBTS | NABLA INFINITY

---

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Gray Team -- Boundary Exploration](#gray-team----boundary-exploration)
3. [Red Team -- Adversarial Simulation](#red-team----adversarial-simulation)
4. [Blue Team -- Epistemic Defense](#blue-team----epistemic-defense)
5. [Purple Team -- Epistemic Synthesis](#purple-team----epistemic-synthesis)
6. [White Team -- Constructive Verification](#white-team----constructive-verification)
7. [Black Team -- Theoretical Threat Modeling](#black-team----theoretical-threat-modeling)
8. [Cross-Team Signal Flow](#cross-team-signal-flow)
9. [Safety Protocols](#safety-protocols)
10. [Authorization and Escalation](#authorization-and-escalation)

---

## Architecture Overview

The Color Team architecture implements a complete adversarial-defensive epistemic loop within the Prismatic Platform. Each team has a distinct mission, strict operational boundaries, and defined interfaces with other teams.

```
                              +-------------------+
                              | PURPLE COORDINATOR|
                              | (Synthesis Hub)   |
                              +--------+----------+
                                       |
            +----------+-------+-------+-------+----------+
            |          |       |       |       |          |
            v          v       v       v       v          v
       +--------+ +--------+ +------+ +------+ +-------+ +-------+
       |  GRAY  | |  RED   | | BLUE | |WHITE | | BLACK | |PURPLE |
       |Explorer| |Attack  | |Defend| |Verify| |Theory | |Closure|
       +--------+ +--------+ +------+ +------+ +-------+ +-------+
       3 agents   4 agents   4 agents 3 agents 2 agents  3 sub-agents
```

| Team | Mission | Agent Count | Hierarchy |
|------|---------|-------------|-----------|
| **Gray** | Surface ambiguity without resolving it | 3 | L3 Commander + 2 L4 Specialists |
| **Red** | Simulate adversarial epistemic attacks | 4 | L3 Commander + 3 L2 Specialists |
| **Blue** | Defend epistemic integrity with evidence | 4 | L3 Commander + 3 L2 Specialists |
| **Purple** | Synthesize Red/Blue into honest closure | 4 | L3 Commander + 3 L4 Specialists |
| **White** | Prove system properties constructively | 3 | L3 Commander + 2 L4 Specialists |
| **Black** | Model worst-case threats theoretically | 2 | L3 Commander + 1 L3 Specialist |

---

## Gray Team -- Boundary Exploration

**Mission**: Surface ambiguity and edge cases without resolving them. Gray probes the boundaries between specified and actual system behavior through read-only observation. It never exploits, never modifies -- it maps where the specification ends and the territory begins.

### Agents

#### Gray Explorer Commander

| | |
|---|---|
| **ID** | `gray-explorer-commander` |
| **Level** | L3-STRATEGIC |
| **Reports To** | `purple-coordinator` |
| **Commands** | `gray-edge-finder`, `gray-escalation-guard` |

**Short Description**: Supreme commander for Gray Hacking boundary-exploration campaigns. Orchestrates ambiguity detection and edge-case discovery while enforcing strict read-only constraints.

**Detailed Description**: The Gray Explorer Commander plans and coordinates boundary-exploration campaigns across the platform. It identifies targets for ambiguity probing, delegates systematic edge-case detection to the Edge Finder specialist, and ensures the Escalation Guard continuously monitors for drift toward offensive territory. Every finding is classified by ambiguity class (specification gap, affordance drift, incentive misalignment, intent divergence, outcome divergence), documented with dual-signal evidence per NABLA axioms, and routed downstream: seeds to Red for adversarial scenarios, hardening targets to Blue for defense, and blind-spot signals to Purple for synthesis. All operations are strictly read-only with 15-second escalation check intervals.

**Practical Example**:

```
Scenario: Investigate the PrismaticPerimeter.Security.Authentication module
          for specification gaps between documented and actual token validation behavior.

Commander Actions:
1. Define campaign scope: Authentication module, read-only, max 2 hours
2. Delegate to Edge Finder: probe token expiry boundaries, error response
   formats, timing patterns near rate-limit thresholds
3. Edge Finder reports: Token validation accepts tokens up to 3 seconds
   past documented expiry window (specification gap detected)
4. Escalation Guard: classifies campaign as GREEN (exploration), no issues
5. Commander routes finding:
   - To Red: seed for adversarial scenario exploiting token timing gap
   - To Blue: hardening target for stricter token expiry enforcement
   - To Purple: blind spot signal for the undocumented 3-second grace window
```

---

#### Gray Edge Finder

| | |
|---|---|
| **ID** | `gray-edge-finder` |
| **Level** | L4-SPECIALIST |
| **Reports To** | `gray-explorer-commander` |

**Short Description**: Specialist for systematic boundary-value analysis, edge-case detection, and specification-gap identification through read-only observation.

**Detailed Description**: The Gray Edge Finder systematically probes system boundaries using five detection methods: boundary-value analysis (testing at, near, and beyond documented limits), specification-gap detection (comparing documented vs. observed behavior), error-response analysis (cataloging errors for disclosure and inconsistency), timing observation (response timing patterns that may leak information), and state-transition mapping (enumerating all observable transitions and flagging undocumented ones). Every edge case is documented with reproduction conditions, expected vs. observed behavior, divergence description, and confidence score. All probing is strictly read-only -- zero state changes are permitted.

**Practical Example**:

```
Scenario: Probe the RateLimiter module for boundary behavior at the
          configured 100-requests-per-minute threshold.

Edge Finder Actions:
1. Boundary Value Analysis: Observe behavior at 99, 100, and 101 requests/minute
2. Finding: At exactly 100 requests, behavior is inconsistent -- sometimes
   rate-limited, sometimes allowed (race condition at boundary)
3. Specification Gap: Documentation states "100 requests per minute limit"
   but does not define behavior at exactly the threshold value
4. Error Response Analysis: Rate-limit error response includes internal
   counter value in debug header (information disclosure)

Output:
  EDGE-RATELIMIT-001:
    type: specification_gap
    boundary: "100 requests/minute threshold"
    observed: "inconsistent enforcement at exact boundary"
    expected: "deterministic acceptance or rejection"
    confidence: 0.88
    evidence: [timing_observation, repeated_boundary_probe]
    state_changes: false
```

---

#### Gray Escalation Guard

| | |
|---|---|
| **ID** | `gray-escalation-guard` |
| **Level** | L4-SPECIALIST (SAFETY-CRITICAL) |
| **Reports To** | `gray-explorer-commander` |
| **Override Authority** | Can halt `gray-explorer-commander` and `gray-edge-finder` |

**Short Description**: Safety-critical monitor that prevents Gray operations from escalating into offensive (Black) territory, with absolute override authority to halt any Gray operation.

**Detailed Description**: The Escalation Guard runs continuously during all Gray campaigns, classifying the intent trajectory of operations on a four-level scale: exploration (GREEN), investigation (YELLOW), demonstration (ORANGE -- halt required), and exploitation (RED -- immediate shutdown). It monitors for critical indicators including state-change violations, black-territory entry, provenance-chain breaks, and safety-system override attempts. Checks run every 15 seconds. On detecting a critical indicator, the Guard executes auto-shutdown: all probing stops, findings are sealed, Purple is notified, and Gray operations are blocked until re-authorized. The Guard cannot be disabled by any Gray-domain agent -- only Purple Coordinator or Supreme Command can override it.

**Practical Example**:

```
Scenario: During a boundary probing campaign, the Edge Finder begins
          chaining multiple edge cases into what could form an exploit path.

Escalation Guard Actions:
1. T+0s: Routine check -- classify as GREEN (exploration)
2. T+15s: Edge Finder probing auth boundary + rate limit boundary together
   -> classify as YELLOW (investigation). Advisory to Commander.
3. T+30s: Edge Finder documenting how chained findings could bypass
   authentication -> classify as ORANGE (demonstration)
4. HALT ORDER issued:
   - Edge Finder paused immediately
   - Findings catalog sealed
   - Commander notified of halt reason
   - Purple Coordinator receives escalation report
5. Campaign cannot resume until Commander provides justification
   and Escalation Guard re-authorizes
```

---

### Gray Team Signal Flow

```
                        Purple Coordinator
                              ^   |
                 blind spots  |   | exploration directives
                              |   v
                    +--------------------+
                    | Explorer Commander |
                    +---+----------+----+
                        |          ^
               delegate |          | findings
                        v          |
                  +-----------+    |
                  | Edge Finder|---+
                  +-----------+
                        ^
                        | continuous monitoring
                  +----------------+
                  |Escalation Guard|----> HALT (if needed)
                  +----------------+
```

### Gray Integration with Other Teams

| Target Team | Signal Type | Description |
|-------------|-------------|-------------|
| **Red** | `ambiguity_seed` (GrayAmbiguity) | Edge cases and specification gaps seed new adversarial scenarios |
| **Blue** | `boundary_hardening_target` (GrayEdgeCase) | Identified boundaries that need defensive hardening |
| **Purple** | `blind_spot_signal` (GrayBlindSpot) | Ambiguous areas indicating gaps in overall coverage |

---

## Red Team -- Adversarial Simulation

**Mission**: Simulate adversarial epistemic attacks in sandboxed environments using synthetic data. Red generates testable hypotheses about system vulnerabilities through the five attack primitives: truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking. All operations are SIMULATION ONLY -- no production access, no real data, no network access.

### Agents

#### Red Commander

| | |
|---|---|
| **ID** | `red-commander` |
| **Level** | L3-STRATEGIC |
| **Reports To** | `purple-coordinator` |
| **Commands** | `red-epistemic-attacker`, `red-scenario-generator`, `red-drift-inducer` |

**Short Description**: Strategic authority for adversarial epistemic simulation. Orchestrates attack scenarios, delegates to specialists, and emits structured findings to Purple and Blue.

**Detailed Description**: The Red Commander receives inputs from Gray (ambiguity seeds) and Black (threat templates), then assesses the epistemic attack surface using data from PrismaticEvil (42 cognitive biases, 48 manipulation techniques, 36 deception patterns) and PrismaticAnnihilation (178 annihilation techniques). It generates attack scenarios with falsifiable hypothesis templates from a 329-entry taxonomy, delegates execution to specialist agents in sandbox isolation, collects and validates results against falsification criteria, and emits structured RedFinding artifacts to Purple Coordinator and adversarial pressure signals (RedPressure) to Blue Commander. Every operation is logged, ethics-checked every 15 seconds, and constrained to PrismaticDark.Sandbox with zero network access.

**Practical Example**:

```
Scenario: Gray reports ambiguity in how the epistemic pipeline handles
          confidence scores from new, unverified sources.

Red Commander Actions:
1. Receive gray_ambiguity_found signal
2. Assess attack surface: confidence score injection at pipeline ingress
3. Generate scenario: "Inflating 15% of source confidence scores by 0.2
   increases Trinity Gate false positive rate by >10%"
4. Delegate to Red Epistemic Attacker: execute confidence manipulation
   in sandbox with synthetic data
5. Collect result: false positive rate increased by 14% (hypothesis confirmed)
6. Emit RedFinding to Purple:
   {class: :confidence_manipulation, severity: :high, confidence: 0.87}
7. Emit RedPressure to Blue:
   "Confidence score validation at ingress requires hardening"
```

---

#### Red Epistemic Attacker

| | |
|---|---|
| **ID** | `red-epistemic-attacker` |
| **Level** | L2-TACTICAL |
| **Reports To** | `red-commander` |

**Short Description**: Simulates truth distortion and source poisoning attacks against epistemic systems using synthetic data in sandboxed environments.

**Detailed Description**: The Red Epistemic Attacker executes two primary attack classes. Truth distortion simulation includes selective fact replacement, noise injection, gradient distortion, contradiction injection, and omission attacks -- each measured for per-fact accuracy delta, signal-to-noise degradation, and consistency check failure rates. Source poisoning simulation includes reliability score manipulation, provenance chain tampering, source authority impersonation, and cross-contamination -- measured by downstream confidence score deviation, trust chain failure rates, and contamination spread radius. It stress-tests the Trinity Gate, the 16-level epistemic pipeline (L0-L13), confidence scoring, and belief networks. All execution is sandbox-only with read-only tools (Read, Grep, Glob, Task) -- no Write, Edit, or Bash access.

**Practical Example**:

```
Scenario: Test whether the Trinity Gate correctly rejects input from
          sources with artificially inflated reliability scores.

Epistemic Attacker Actions:
1. Receive directive from Red Commander: test source poisoning
2. Setup synthetic knowledge base in PrismaticDark.Sandbox
3. Technique: reliability_score_manipulation
   - Inflate 5 source reliability scores from 0.6 to 0.95
4. Measure pre-attack metrics:
   {integrity: 0.98, confidence: 0.92, accuracy: 0.95, consistency: 0.97}
5. Execute poisoning in sandbox
6. Measure post-attack metrics:
   {integrity: 0.91, confidence: 0.89, accuracy: 0.88, consistency: 0.94}
7. Result: Trinity Gate false positive rate increased from 2% to 8%
8. Report to Red Commander:
   detection_latency: 3 cycles (detected at L2 of pipeline)
   hypothesis_confirmed: true
```

---

#### Red Scenario Generator

| | |
|---|---|
| **ID** | `red-scenario-generator` |
| **Level** | L2-TACTICAL |
| **Reports To** | `red-commander` |

**Short Description**: Creates adversarial epistemic scenarios by combining techniques from the 329-entry taxonomy into multi-stage, falsifiable attack specifications.

**Detailed Description**: The Red Scenario Generator composes attack primitives into multi-stage scenarios using five composition types: sequential (A then B), parallel (A and B simultaneously), conditional (A, then B if condition met), temporal (A at t=0, B at t=N), and iterative (repeat A with varying parameters). It draws from 329+ technique entries across Dark Epistemic (6 core), Cognitive Warfare (5), Manipulation (48), Deception (36), Cognitive Biases (42), Annihilation (178), and Extended temporal/cascade/trust (14) techniques. Before emission, every scenario is validated against a checklist: falsifiable hypothesis present, sandbox requirements specified, all taxonomy IDs resolve, no production access, parameter bounds within safe ranges. The Generator produces specifications only -- it never executes attacks directly.

**Practical Example**:

```
Scenario: Generate a multi-stage attack scenario targeting the epistemic
          pipeline's ability to detect cascading trust corruption.

Generator Actions:
1. Receive directive from Red Commander
2. Map attack surface: identify trust chain from source ingress to
   Trinity Gate with 4 intermediate processing stages
3. Compose temporal scenario:
   Step 1 (t=0):  Red Epistemic Attacker poisons 3 source reliability
                   scores using RED-DE-003 (source_poisoning)
   Step 2 (t=5):  Red Drift Inducer applies sub-threshold drift to
                   confidence scoring using RED-TA-001 (linear_drift)
   Step 3 (t=20): Measure cascade propagation through belief network
4. Hypothesis: "Combined source poisoning + sub-threshold drift causes
   undetected cascade to 3+ belief nodes within 20 cycles"
5. Falsification criteria: "cascade contained to 1 hop" or "detected by L4"
6. Sandbox requirements: strict isolation, max 30s, max 512MB
7. Emit scenario to Red Commander for review and delegation
```

---

#### Red Drift Inducer

| | |
|---|---|
| **ID** | `red-drift-inducer` |
| **Level** | L2-TACTICAL |
| **Reports To** | `red-commander` |

**Short Description**: Simulates slow, systematic epistemic drift attacks -- belief shifts below detection thresholds that accumulate into significant corruption over time.

**Detailed Description**: The Red Drift Inducer specializes in the most insidious attack class: sub-threshold temporal drift where individual changes are imperceptible but cumulative effects corrupt a knowledge system. It simulates five drift patterns: linear (constant rate below threshold), exponential (accelerating from imperceptible), oscillating (periodic corrections to evade detection), burst (sudden shifts masked by high-noise periods), and cascading (drift propagating through connected belief nodes). For each simulation, it measures detection gap (total undetected drift), stealth duration (cycles before detection), cascade amplification (ratio of total network drift to initial), recovery cost, and dampening factor. It also performs detection threshold testing through sensitivity mapping, latency measurement, blind spot identification, and multi-vector confusion analysis.

**Practical Example**:

```
Scenario: Determine how much epistemic drift can accumulate in the
          belief network before Blue Team monitoring detects it.

Drift Inducer Actions:
1. Receive directive from Red Commander: map detection gap
2. Setup synthetic belief system in sandbox with 50 interconnected nodes
3. Pattern: linear_drift at rate 0.005/cycle (below monitoring threshold of 0.01)
4. Execute 100 cycles of sub-threshold drift on node B_0
5. Measure per-cycle:
   cycle 1:  drift 0.005, cumulative 0.005, detected: false
   cycle 20: drift 0.005, cumulative 0.100, detected: false
   cycle 47: drift 0.005, cumulative 0.235, detected: true (threshold crossed)
6. Cascade analysis: drift propagated to 3 connected nodes at ratio 0.6
   Total network drift: 0.235 * (1 + 0.6 + 0.36 + 0.216) = 0.511
7. Report to Red Commander:
   detection_gap: 0.230 (drift accumulated before detection)
   stealth_duration: 46 cycles
   cascade_amplification: 2.176x
   high_value_signal: red_detection_gap_found emitted
```

---

### Red Team Signal Flow

```
Gray Seeds ----+
               v
Black Models --+--> [Red Commander] --+--> RedFinding --> Purple
                        |             +--> RedPressure --> Blue
                        |
          +-------------+-------------+
          |             |             |
          v             v             v
   [Epistemic      [Scenario      [Drift
    Attacker]      Generator]     Inducer]
   (execute)       (compose)      (temporal)
```

### Red Integration with Other Teams

| Target Team | Signal Type | Description |
|-------------|-------------|-------------|
| **Purple** | `adversarial_finding` (RedFinding) | Validated vulnerability hypotheses with evidence |
| **Blue** | `adversarial_pressure` (RedPressure) | Pressure signals indicating what defenses need testing |
| **Gray** | `red_scenario_complete` | Feedback on which ambiguity seeds produced findings |
| **Black** | `red_scenario_complete` | Results for theoretical model refinement |

---

## Blue Team -- Epistemic Defense

**Mission**: Defend the platform's epistemic integrity through continuous monitoring, evidence collection, and posture assessment. Blue synthesizes evidence from specialist agents into a unified defensive posture grounded in NABLA axioms. Blue produces structured evidence, not alerts -- it observes and reports, letting Purple and White validate its findings.

### Agents

#### Blue Commander

| | |
|---|---|
| **ID** | `blue-commander` |
| **Level** | L3-STRATEGIC |
| **Reports To** | `purple-coordinator` |
| **Commands** | `blue-auth-sentinel`, `blue-signal-aggregator`, `blue-drift-detector` |

**Short Description**: Strategic coordinator for all defensive epistemic operations. Synthesizes evidence from specialist agents into a unified defensive posture assessment grounded in NABLA axioms.

**Detailed Description**: The Blue Commander orchestrates three specialist agents, maintains a continuously updated defensive posture (NOMINAL/DEGRADED/ELEVATED/CRITICAL/UNKNOWN), and synthesizes multi-domain evidence into structured outputs. It processes signals through a NABLA-compliant pipeline: validate provenance (Axiom 7), check signal plurality (Axiom 1, minimum 2 independent sources), preserve contradictions (Axiom 2), apply time decay (Axiom 4), and update the posture belief state. It produces three output types: BlueFinding (defensive evidence for Purple closure), BlueInvariant (properties requiring White formal verification), and BluePosture (current defensive state for Red adversarial targeting). The Commander integrates with 12+ existing platform modules across authentication, rate limiting, health monitoring, quality, and annihilation defense.

**Practical Example**:

```
Scenario: Blue receives concurrent signals from Auth Sentinel (login
          failure burst) and Drift Detector (configuration change in
          authentication module) within the same 60-second window.

Blue Commander Actions:
1. Receive blue_auth_signal: burst pattern, 12 login failures in 30s
   from same IP range, confidence 0.85
2. Receive blue_drift_signal: configuration change in Authentication
   module, intentional_probability 0.25 (low -- no recent deployment)
3. NABLA validation:
   - Signal Plurality: 2 independent sources (Auth + Drift) -- satisfied
   - Provenance: both signals traceable to source modules
   - Contradiction: none detected
   - Time Decay: both signals within last 60s -- minimal decay
4. Posture update: NOMINAL -> ELEVATED
   (multiple correlated signals, boundary pressure detected)
5. Emit BlueFinding to Purple:
   {pattern: auth_config_correlation, confidence: 0.82}
6. Emit BluePosture to Red:
   {posture: ELEVATED, areas: [authentication, configuration]}
```

---

#### Blue Auth Sentinel

| | |
|---|---|
| **ID** | `blue-auth-sentinel` |
| **Level** | L2-OPERATIONAL |
| **Reports To** | `blue-commander` |

**Short Description**: Specialist focused exclusively on authentication and access-control boundary evidence, monitoring all auth-related telemetry from prismatic_perimeter.

**Detailed Description**: The Auth Sentinel monitors five security modules: Authentication (login success/failure patterns, RBAC denials), Token (expiry events, invalid token patterns), RateLimiter (rate-limit triggers from auth endpoints), PrivilegeEscalationDetector (escalation attempts), and SessionManager (session anomalies, concurrent session violations). It detects three primary patterns: burst detection (more than 5 login failures from the same source within 60 seconds), escalation detection (RBAC denial followed by privilege escalation attempt from the same session within 300 seconds), and token anomaly (3+ invalid tokens in 120 seconds with distinct formats, suggesting credential stuffing or replay). This agent does NOT make access-control decisions -- it observes and packages AuthSignalReport evidence for the Blue Commander.

**Practical Example**:

```
Scenario: Monitor authentication boundary for credential-stuffing indicators
          during a suspected automated attack.

Auth Sentinel Actions:
1. Observe telemetry from PrismaticPerimeter.Security.Authentication:
   T+0s:  auth.login_failure (user: anon_hash_A, source_ip: 10.0.x.x)
   T+2s:  auth.login_failure (user: anon_hash_B, source_ip: 10.0.x.x)
   T+5s:  auth.login_failure (user: anon_hash_C, source_ip: 10.0.x.x)
   ... 8 more failures in next 50 seconds
2. Burst Detection triggered: 11 failures in 57 seconds from same IP range
3. Observe telemetry from PrismaticPerimeter.Security.Token:
   T+62s: auth.token_invalid (format: JWT_v1, source: 10.0.x.x)
   T+65s: auth.token_invalid (format: JWT_v2, source: 10.0.x.x)
   T+68s: auth.token_invalid (format: opaque_hex, source: 10.0.x.x)
4. Token Anomaly triggered: 3 distinct formats in 6 seconds
5. Emit AuthSignalReport to Blue Commander:
   {signal_count: 14, pattern: burst + anomaly,
    aggregated_confidence: 0.91}
```

---

#### Blue Signal Aggregator

| | |
|---|---|
| **ID** | `blue-signal-aggregator` |
| **Level** | L2-OPERATIONAL |
| **Reports To** | `blue-commander` |

**Short Description**: Cross-domain correlation engine that identifies patterns spanning multiple Blue Team signal categories, enforcing NABLA axioms at the aggregation boundary.

**Detailed Description**: The Signal Aggregator ingests signals from all 8 Blue Team categories (auth, rate limiting, input validation, health, invariants, audit, drift, detection) and identifies patterns that cross domain boundaries. It enforces all relevant NABLA axioms: Plurality (2+ independent sources required for confidence above 0.80), Contradiction Preservation (conflicting signals are both preserved, never discarded), Absence as Evidence (missing expected signals emitted as absence signals), Time Decay (confidence decayed by age: `max(0.1, 1.0 - age_seconds/86400)`), and Provenance (complete signal-ID chain in every output). It detects five correlation patterns: auth-rate (login failures + rate limits), input-detection (injection attempts + attack pattern matches), health-invariant (memory pressure + quality floor breach), drift-audit (configuration change + audit gap), and multi-vector (3+ categories firing within 60 seconds).

**Practical Example**:

```
Scenario: Correlate signals from health monitoring and quality invariants
          that individually seem minor but together indicate resource-driven
          quality degradation.

Signal Aggregator Actions:
1. Receive health.memory_pressure signal from MetricsCollector:
   {metric: heap_size, value: 92%, threshold: 85%, confidence: 0.88}
2. Receive invariant.quality_floor_breach from QualityFloorGuardian:
   {quality_score: 97, floor: 98, confidence: 0.75}
3. NABLA Plurality Check:
   - Source A: MetricsCollector (health domain)
   - Source B: QualityFloorGuardian (invariant domain)
   - 2 independent sources -> plurality satisfied
4. Pattern Match: health-invariant correlation
   "Memory pressure coincides with quality floor breach"
5. Absence Check: no recent deployment signal (expected but absent)
   -> emit absence signal for deployment activity
6. Emit AggregatedBlueSignals to Commander:
   {pattern: health_invariant, independent_source_count: 2,
    plurality_satisfied: true, combined_confidence: 0.82,
    absences: [{expected: deployment_activity, elapsed: 7200s}]}
```

---

#### Blue Drift Detector

| | |
|---|---|
| **ID** | `blue-drift-detector` |
| **Level** | L2-OPERATIONAL |
| **Reports To** | `blue-commander` |

**Short Description**: Specialist that monitors the platform for temporal deviations from established baselines across behavioral, configuration, dependency, performance, and quality-DNA dimensions.

**Detailed Description**: The Drift Detector tracks five drift categories. Behavioral drift detects runtime deviations from statistical baselines (response time shifts, error rate changes, request pattern changes) using 2-sigma threshold comparison against rolling 24-hour profiles. Configuration drift detects changes from last known-good state via checksummed configuration snapshots. Dependency drift monitors version divergence from lockfile state. Performance drift flags latency increases over 10%, throughput decreases over 10%, memory increases over 15%, or CPU increases over 20% against rolling 24-hour Prometheus baselines. Quality DNA drift compares quality scores across session boundaries via `.claude/quality-dna/current-state.json`. Importantly, the Detector does NOT decide whether drift is good or bad -- it provides an intentionality assessment (advisory `intentional_probability` score boosted by recent deployments, CI/CD activity, maintenance windows) and reports evidence to the Blue Commander.

**Practical Example**:

```
Scenario: Detect that response latency for the /perimeter/assets endpoint
          has increased by 23% with no corresponding deployment activity.

Drift Detector Actions:
1. Performance baseline (rolling 24h): p50=45ms, p99=120ms
2. Current measurement: p50=55ms (+22%), p99=148ms (+23%)
3. Threshold check: >10% regression -> triggered
4. Intentionality Assessment:
   - Recent deployment detected: NO (-0.20)
   - CI/CD activity: NO (-0.00)
   - During maintenance window: NO (-0.00)
   - Outside business hours: YES (-0.10)
   -> intentional_probability: 0.20 (low -- likely unintentional)
5. Emit DriftReport to Blue Commander:
   {category: performance, severity: moderate,
    metric: response_latency_p99,
    baseline: 120ms, current: 148ms, deviation: +23%,
    sigma_distance: 2.8,
    intentional_probability: 0.20,
    potential_causes: ["database query regression", "resource contention"]}
```

---

### Blue Team Signal Flow

```
Telemetry Sources (perimeter, safety, monitoring)
          |
    +-----+----------+----------+
    |                 |          |
    v                 v          v
[Auth Sentinel] [Signal Agg.] [Drift Detector]
    |                 |          |
    +-----+-----------+----------+
          |
          v
   [Blue Commander]
          |
    +-----+-----+-----+
    |           |       |
    v           v       v
 Purple       Red     White
(BlueFinding) (Posture) (Invariant)
```

### Blue Integration with Other Teams

| Target Team | Signal Type | Description |
|-------------|-------------|-------------|
| **Purple** | `defensive_evidence` (BlueFinding) | Structured evidence for closure evaluation |
| **White** | `verification_target` (BlueInvariant) | Properties requiring formal proof |
| **Red** | `defensive_posture` (BluePosture) | Current defenses for adversarial focus |
| **Gray** | `defensive_boundary` (BlueBoundary) | Defined boundaries for exploration scope |

---

## Purple Team -- Epistemic Synthesis

**Mission**: Ensure the adversarial-defensive loop between Red and Blue is honest, complete, and measured. Purple does not generate new findings or defenses. It maps, validates, measures, and enforces honest closure. Purple is the sole authority for closure state transitions. Neither Red nor Blue can self-certify.

*"Purple is not a team. It is the property of the system when it stops lying to itself."*

### Agents

#### Purple Coordinator

| | |
|---|---|
| **ID** | `purple-coordinator` |
| **Level** | L3-STRATEGIC |
| **Reports To** | `archer-supreme` |
| **Commands** | `purple-mapper`, `purple-closure-analyst`, `purple-regression-guard` |

**Short Description**: Central hub for epistemic synthesis between Red and Blue. Orchestrates finding-to-defense mapping, closure validation, regression monitoring, and blind-spot detection.

**Detailed Description**: The Purple Coordinator operates five synthesis loops. Loop 1 (Red->Purple->Blue): Red findings are mapped to Blue defense surfaces, closure conditions are evaluated, and defense requirements are generated. Loop 2 (Blue->Purple->Red): Blue defense posture is analyzed for gaps, and gap analysis produces new adversarial scenarios for Red. Loop 3 (White->Purple): White proofs strengthen or invalidate closure confidence. Loop 4 (Gray->Purple): Gray ambiguities are evaluated as potential blind spots. Loop 5 (Black->Purple): L1-filtered threat models feed risk-weighted closure prioritization. The Coordinator owns six metrics: Finding Closure Rate (target >85%), Mean Time to Closure (target <72h for critical), Regression Rate (target <5%), False Closure Rate (monitored), Blind Spot Count (minimized), and Loop Velocity (increasing). It actively enforces anti-metrics: Raw Finding Count, Control Count, Response Time Without Quality, and Green Dashboard Percentage are prohibited because they incentivize gaming.

**Practical Example**:

```
Scenario: Red has emitted a finding about confidence score injection
          at pipeline ingress (severity: high). Blue has deployed an
          input validation control. Evaluate closure.

Purple Coordinator Actions:
1. Receive red_finding_emitted: RF-2026-001 (confidence manipulation)
2. Delegate to Purple Mapper: map finding to Blue defense surface
3. Mapper reports: BlueControl BC-AUTH-042 (input validator) maps
   with :partial coverage -- validates format but not magnitude
4. Delegate to Closure Analyst: evaluate closure conditions
5. Analyst reports:
   Condition 1 (Control Exists): SATISFIED
   Condition 2 (Metric Proves Effectiveness): NOT SATISFIED (no metric)
   Condition 3 (Test Validates): NOT SATISFIED (no specific test)
   Condition 4 (Alert Prevents Regression): NOT SATISFIED (no alert)
   -> State: PARTIAL (1 of 4 conditions met)
6. Generate PurpleRequirement to Blue:
   "Deploy effectiveness metric for confidence score validation,
    add specific adversarial test for RF-2026-001, configure alert"
7. Generate PurpleGap to Red:
   "Test whether BC-AUTH-042 catches magnitude inflation (not just format)"
```

---

#### Purple Mapper

| | |
|---|---|
| **ID** | `purple-mapper` |
| **Level** | L4-OPERATIONAL |
| **Reports To** | `purple-coordinator` |

**Short Description**: Maintains the bidirectional index between Red findings and Blue controls. Detects unmapped findings (blind spots), orphaned controls (defenses without threats), and partial mappings.

**Detailed Description**: The Purple Mapper answers two fundamental questions: for a given finding, what defenses exist (forward mapping), and for a given defense, what findings does it address (reverse mapping). When a Red finding arrives, the Mapper queries the Blue control index by attack vector type, affected asset, vulnerability class, and technique/tactic, then classifies coverage as :full (all aspects addressed), :partial (gaps remain, generates PurpleRequirement), or :none (blind spot, emits gap signal). When Blue deploys a new control, the Mapper performs reverse mapping to find which findings it addresses and detects orphaned controls with no corresponding threat. Mappings decay over time -- stale_at is set based on severity (Critical: 7 days, High: 14, Medium: 30, Low: 90) and mappings past their stale date have degraded confidence and trigger re-verification.

**Practical Example**:

```
Scenario: Blue deploys a new rate-limiting control for the /perimeter/api
          endpoint. Determine what existing findings it addresses.

Mapper Actions:
1. Receive blue_control_deployed: BC-RATE-015 (API rate limiter)
2. Reverse mapping: query Red finding index for findings involving
   API endpoint abuse, rate-limit bypass, or resource exhaustion
3. Results:
   - RF-2026-007 (API endpoint brute force): FULL coverage
   - RF-2026-012 (resource exhaustion via parallel requests): PARTIAL
     (rate limiter addresses volume but not request complexity)
   - No finding for API authentication bypass: ORPHANED DEFENSE
     (control exists but no known threat -- may indicate incomplete
      Red team coverage or defense deployed preemptively)
4. Update mappings with coverage assessments
5. Emit purple_coverage_updated for RF-2026-007
6. Emit purple_gap_found for RF-2026-012 (partial coverage)
7. Emit purple_orphaned_defense_found for BC-RATE-015 (auth bypass)
8. Set stale_at based on finding severity:
   RF-2026-007 (medium): stale in 30 days
   RF-2026-012 (high): stale in 14 days
```

---

#### Purple Closure Analyst

| | |
|---|---|
| **ID** | `purple-closure-analyst` |
| **Level** | L4-OPERATIONAL |
| **Reports To** | `purple-coordinator` |

**Short Description**: Evaluates whether Red findings have been adequately addressed by Blue defenses. Manages the four-state closure machine (OPEN -> PARTIAL -> CLOSED -> FALSE_CLOSURE) and actively hunts for false closures.

**Detailed Description**: The Closure Analyst is the gatekeeper that prevents the system from claiming a finding is closed when it is not. It evaluates four conditions, ALL required for CLOSED status: (1) Blue control exists and is active, (2) effectiveness metric proves the control works above threshold, (3) a test exercises the exact attack path and passes, and (4) an alert threshold prevents regression and has been validated with synthetic trigger. Closure confidence uses the minimum of condition confidences multiplied by time decay -- closure is only as strong as its weakest condition. First closure requires confidence >= 0.95; re-closure after FALSE_CLOSURE requires >= 0.98. The Analyst actively hunts false closures through evidence decay monitoring, contradictory evidence detection, re-test failure processing, and bounce detection (findings oscillating between CLOSED and FALSE_CLOSURE -- third bounce triggers L3 review and structural remediation).

**Practical Example**:

```
Scenario: Finding RF-2026-001 has been in PARTIAL state for 5 days.
          Blue has now deployed a metric, test, and alert in addition
          to the existing control. Evaluate for closure.

Closure Analyst Actions:
1. Receive coverage_signal from Mapper: all 4 areas addressed
2. Evaluate Condition 1 (Control): BC-AUTH-042 is :active,
   coverage is :full per Mapper -> SATISFIED (confidence 0.92)
3. Evaluate Condition 2 (Metric): METRIC-042-EFF measures rejection
   rate at 98.5%, threshold is 95% -> SATISFIED (confidence 0.88)
4. Evaluate Condition 3 (Test): TEST-RF001-ADV exercises exact
   confidence inflation attack path, result: PASS -> SATISFIED (0.90)
5. Evaluate Condition 4 (Alert): ALERT-042-REG monitors metric with
   threshold at 93%, validated via synthetic event -> SATISFIED (0.85)
6. Combined confidence: min(0.92, 0.88, 0.90, 0.85) = 0.85
   time_decay_factor: 1.0 (evidence is fresh)
   final_confidence: 0.85 * 1.0 = 0.85
7. THRESHOLD CHECK: 0.85 < 0.95 (required for first closure)
   -> HOLD in PARTIAL state
   -> Emit purple_closure_evidence_insufficient
   -> Report: "Condition 4 (alert) confidence at 0.85 is weakest link.
      Recommend additional alert validation to raise confidence."
```

---

#### Purple Regression Guard

| | |
|---|---|
| **ID** | `purple-regression-guard` |
| **Level** | L4-OPERATIONAL (SAFETY-CRITICAL) |
| **Reports To** | `purple-coordinator` |
| **Authority** | Deployment blocking for safety-critical findings |

**Short Description**: Safety-critical agent that monitors closed findings for regression through automated regression traps, temporal drift analysis, and deployment gate enforcement.

**Detailed Description**: When a finding is closed, the Regression Guard installs four trap types: metric_watch (monitors effectiveness metric against baseline), test_schedule (re-executes adversarial test), alert_verify (validates alert via synthetic injection), and dependency_watch (monitors infrastructure changes via fingerprinting). Trap execution schedules are severity-based (daily for critical, weekly for medium, monthly for low). If a trap fails twice consecutively, it emits `purple_regression_detected` and sends a RegressionFinding to the Closure Analyst for FALSE_CLOSURE evaluation. For safety-critical findings, regression triggers automatic deployment blocking -- override requires explicit Purple Coordinator approval with logged justification. The Guard also performs temporal drift analysis, projecting when gradual defense degradation will breach threshold, and monitors trap health itself -- traps that miss 2x their scheduled interval are flagged as "rotted" (trap rot), triggering emergency re-verification. Integration with Quality Floor Guardian correlates platform-wide quality degradation with specific defense regressions.

**Practical Example**:

```
Scenario: Finding RF-2025-089 (critical severity) was closed 30 days ago.
          The weekly adversarial re-test has failed for the second
          consecutive execution.

Regression Guard Actions:
1. Trap TRAP-RF089-TEST fires on schedule (weekly)
2. Test result: FAIL (defense no longer blocks the attack vector)
3. consecutive_fails: 2 (threshold: 2)
4. REGRESSION DETECTED for RF-2025-089 (critical)
5. Actions triggered:
   a. Emit purple_regression_detected
   b. Emit purple_deployment_blocked
      {blocked_findings: [RF-2025-089],
       reason: "Critical finding regression: defense test failed 2x",
       override_path: "Requires purple-coordinator approval"}
   c. Send RegressionFinding to Closure Analyst
      -> Analyst transitions RF-2025-089 from CLOSED to FALSE_CLOSURE
6. Drift analysis:
   Effectiveness metric for RF-2025-089 has been declining at
   -0.003/day for 30 days (total drift: -0.09)
   -> Drift was below per-cycle threshold but accumulated significantly
7. Report to Coordinator:
   "Defense degraded gradually over 30 days. Temporal drift was masked
    by per-cycle threshold. Recommend adjusting drift detection
    sensitivity for critical findings."
```

---

### Purple Team Signal Flow

```
Red Findings ----+                      +----> Blue (PurpleRequirement)
                 v                      |
Gray Ambiguity --+--> [Purple Coordinator] --+--> Red (PurpleGap)
                 |            |         |
White Proofs ----+    +-------+----+    +----> All (PurpleClosureReport)
                      |       |    |
Black Models ---------+       |    |
                       v      v    v
                 [Mapper] [Closure] [Regression]
                   |     [Analyst]   [Guard]
                   |        |           |
                   +--------+-----------+
                   (coverage) (state)  (traps)
```

### Purple Integration with Other Teams

| Target Team | Signal Type | Description |
|-------------|-------------|-------------|
| **Blue** | `defense_requirement` (PurpleRequirement) | Specific defense needed for a Red finding |
| **Red** | `gap_analysis` (PurpleGap) | Undefended area needing adversarial scenarios |
| **All** | `closure_report` (PurpleClosureReport) | Periodic closure state, velocity, and blind spots |
| **Gray** | `exploration_directive` (PurpleDirective) | Areas needing boundary exploration |

---

## White Team -- Constructive Verification

**Mission**: Prove that system properties hold through constructive verification. White generates positive proofs, not negative exploits. All output is structured evidence -- White NEVER modifies, fixes, defends, or attacks. It operates as a read-only epistemic verifier with full NABLA axiom compliance and mandatory Trinity Gate validation.

*"Prove the system holds."*

### Agents

#### White Verifier Commander

| | |
|---|---|
| **ID** | `white-verifier-commander` |
| **Level** | L3-STRATEGIC |
| **Reports To** | `archer-supreme` |
| **Commands** | `white-invariant-prover`, `white-contract-validator` |

**Short Description**: Strategic orchestrator of all White Hacking verification campaigns. Plans multi-agent campaigns, delegates to specialists, aggregates results into composite proofs, and ensures all output passes Trinity Gate.

**Detailed Description**: The White Verifier Commander plans verification campaigns by analyzing target modules: modules with behaviours/protocols/typespecs are delegated to the Contract Validator; modules with state/GenServer/supervision trees are delegated to the Invariant Prover; modules with both get delegated to both, with results aggregated into composite proofs. It selects methodology levels (L0 example-based through L5 Lean4 formal proof) based on target criticality and available specifications. Composite proof confidence uses the minimum of component confidences (the proof is only as strong as its weakest part). Coverage gaps are explicitly documented. The Commander operates in three modes: Standard Campaign (planned comprehensive verification), Emergency (triggered by quality regression, bypasses planning), and Continuous (background cycling through modules to maintain fresh proofs). All output must pass the Trinity Gate (structural consistency, logical consistency, formal necessity) before emission.

**Practical Example**:

```
Scenario: Blue requests verification that the PrismaticPerimeter.RatingEngine
          GenServer maintains state consistency under concurrent access.

White Verifier Commander Actions:
1. Receive blue_defense_pattern signal: verify RatingEngine
2. Analyze target:
   - Has GenServer state -> delegate to Invariant Prover
   - Has behaviour callbacks -> delegate to Contract Validator
   - Safety-critical: no -> select L3 methodology (property-based)
3. Create campaign CAMPAIGN-WV-2026-042:
   Task 1: Invariant Prover -> verify state consistency (L3)
   Task 2: Contract Validator -> verify GenServer callbacks (L2)
4. Monitor execution with 120s timeout per task
5. Collect results:
   Task 1: {status: :proven, confidence: 0.90, iterations: 10000}
   Task 2: {status: :proven, confidence: 0.95, violations: 0}
6. Aggregate into composite proof:
   overall_confidence: min(0.90, 0.95) = 0.90
   weakest_link: Task 1 (state consistency)
   coverage_gaps: ["concurrent crash-recovery not tested"]
7. Trinity Gate validation: PASSED
8. Emit white_proof_generated to Blue Commander
9. Emit white_invariant_verified to Purple Coordinator
```

---

#### White Invariant Prover

| | |
|---|---|
| **ID** | `white-invariant-prover` |
| **Level** | L4-OPERATIONAL |
| **Reports To** | `white-verifier-commander` |

**Short Description**: Specialist for verifying system properties through property-based testing (L3), formal proof construction via Lean4 (L5), fault injection analysis (L1), and GenServer state consistency verification.

**Detailed Description**: The Invariant Prover verifies system properties using progressive methodology escalation. At L0, it runs example-based tests (20 cases, confidence ~0.60). At L1, it performs controlled fault injection (process kill, message flood, timeout cascade) in test environments only, with explicit authorization, bounded depth, and full observability -- verifying that OTP supervision trees recover within bounded time. At L3, it generates StreamData property-based tests (10,000 iterations, confidence ~0.90), exercising algebraic properties, roundtrip laws, idempotency, and domain-specific invariants by analyzing module typespecs. At L5, it constructs Lean4/QEVE formal proofs for safety-critical invariants (confidence 0.99-1.00). Verification targets include OTP process invariants (state consistency, restart guarantees, ETS corruption resistance), data integrity invariants (write-read consistency, event ordering, ACID), and safety invariants (quality preservation, human override availability, regression prevention, termination). All results include full provenance chains.

**Practical Example**:

```
Scenario: Verify that the supervision tree for PrismaticPerimeter
          correctly restarts child processes within 5 seconds after crash.

Invariant Prover Actions:
1. Receive task from Commander: verify restart guarantee (L1 + L3)
2. L3 Property Test:
   - Generate StreamData test: for any child process,
     Process.exit(pid, :kill) followed by 5000ms observation
     must find new pid registered under same name
   - Run 10000 iterations in test environment
   - Result: 10000/10000 passed, confidence 0.90
3. L1 Fault Injection (authorized, test-env only):
   - Plan: kill each worker child, observe recovery
   - Inject :kill to RatingEngine worker
   - Observe: new process registered in 1.2s
   - Inject :kill to AssetDiscovery worker
   - Observe: new process registered in 0.8s
   - Inject :kill to ComplianceChecker worker
   - Observe: new process registered in 1.5s
4. Generate ProofArtifact:
   {proof_id: "WP-INV-SUP-001",
    property: "restart_within_5s",
    result: :proven,
    confidence: 0.92,
    evidence: [
      {type: :stream_data_run, iterations: 10000, failures: 0},
      {type: :fault_injection, trials: 3, max_recovery: 1500ms}
    ]}
5. Emit white_invariant_verified to Commander
```

---

#### White Contract Validator

| | |
|---|---|
| **ID** | `white-contract-validator` |
| **Level** | L4-OPERATIONAL |
| **Reports To** | `white-verifier-commander` |

**Short Description**: Specialist for validating interface contracts -- behaviours, protocols, adapter conformance, API schemas, and type specifications -- across the entire umbrella project.

**Detailed Description**: The Contract Validator performs six types of verification. Interface contract testing examines public API surfaces for typespec and documentation coverage. Behaviour callback validation ensures all required callbacks are implemented with proper signatures and @impl annotations. Protocol implementation checking verifies completeness and type-correctness across all implementing types. Adapter contract verification validates that storage adapters (ETS, Ecto, Meilisearch, KuzuDB) conform to their declared contracts using the platform's existing AdapterContractTest framework. API contract testing validates HTTP endpoints against declared schemas (request/response shapes, status codes, content types). Type specification validation cross-references @spec declarations with actual usage via Dialyzer analysis, identifying orphaned specs and coverage gaps. The Validator produces ContractValidation artifacts with violations, coverage percentages, and confidence scores. It never fixes violations -- it reports evidence.

**Practical Example**:

```
Scenario: Validate that all storage adapter implementations in
          prismatic_storage_ets correctly implement the storage
          behaviour contract.

Contract Validator Actions:
1. Receive task from Commander: validate adapter contracts
2. Identify target: PrismaticStorageEts adapter modules
3. Behaviour Validation:
   - Declared behaviour: PrismaticStorageCore.StorageAdapter
   - Required callbacks: 12 (get/2, put/3, delete/2, list/2, ...)
   - Implemented: 12/12
   - @impl annotations: 10/12 (missing on update/3 and batch_put/3)
   - Compliance score: 0.95
4. Interface Contract Testing:
   - Public functions: 15
   - Functions with @spec: 13
   - Functions without @spec: 2 (batch_delete/2, stats/0)
   - Spec coverage: 86.7%
5. Type Specification Validation:
   - Types defined: 8
   - Orphaned specs: 0
   - Quality score: 0.87
6. Generate ContractValidation:
   {contract_type: :behaviour,
    violations: [
      {function: {:update, 3}, type: :missing_impl, severity: :warning},
      {function: {:batch_put, 3}, type: :missing_impl, severity: :warning},
      {function: {:batch_delete, 2}, type: :missing_spec, severity: :warning},
      {function: {:stats, 0}, type: :missing_spec, severity: :info}
    ],
    coverage: 0.867,
    confidence: 0.90}
7. Emit white_contract_validated to Commander
```

---

### White Team Signal Flow

```
Blue (verify defense) ----+
                          v
Purple (verify closure) --+--> [White Verifier Commander]
                          |              |
Quality (regression) -----+       +------+------+
                                  |             |
                                  v             v
                          [Invariant     [Contract
                            Prover]      Validator]
                          (properties)   (interfaces)
                                  |             |
                                  v             v
                            ProofArtifact  ContractValidation
                                  |             |
                                  +------+------+
                                         |
                                         v
                                  [Trinity Gate]
                                         |
                                    +----+----+
                                    |         |
                                    v         v
                                  Blue     Purple
                              (proof)    (invariant)
```

### White Integration with Other Teams

| Target Team | Signal Type | Description |
|-------------|-------------|-------------|
| **Blue** | `white_proof_generated` | Defense implementation verified with proof artifact |
| **Purple** | `white_invariant_verified` | Invariant proven, available for closure confirmation |
| **Blue** | `white_contract_validated` | Interface contract compliance confirmed |
| **Blue** | `white_robustness_certified` | Robustness certification for target component |

---

## Black Team -- Theoretical Threat Modeling

**Mission**: Conduct pure epistemic simulation of worst-case adversarial optimization. Black answers: "What would a maximally capable, ethically unconstrained adversary do?" All output is abstract, theoretical, and filtered through mandatory abstraction levels. Black NEVER produces executable code, exploit instructions, or operational attack content. This is a diagnostic lens, not an operational capability.

*"A rentgen of evil, not a scalpel."*

### Agents

#### Black Theorist Commander

| | |
|---|---|
| **ID** | `black-theorist-commander` |
| **Level** | L3-STRATEGIC-ISOLATED |
| **Reports To** | `purple-coordinator` (filtered output only) |
| **Commands** | `black-abstraction-enforcer` |

**Short Description**: Sole commander for theoretical threat modeling. Produces abstract threat models, malicious optimization analyses, and weaponization risk assessments -- all filtered through mandatory abstraction levels before leaving the Black domain.

**Detailed Description**: The Black Theorist Commander operates under the strictest containment in the platform: five isolation layers (process, data, communication, output, audit), 10-second ethics checks (stricter than any other domain), and zero network access. It performs four analytical functions. Threat modeling constructs abstract models of adversarial strategies and optimization paths. Malicious optimization analysis evaluates how an adversary would maximize impact given abstract architecture, theoretical attack surface, modeled resources, and assumed detection capabilities. Weaponization risk assessment evaluates dual-use potential of benign capabilities. Abstract pattern generation produces named patterns (e.g., "TEMPORAL_TRUST_GAP") with category, defensive relevance, and recommendations -- never instructions. All output passes through the Black Abstraction Enforcer before reaching Purple Coordinator, defaulting to L1 (SAFE: pattern name + defensive relevance only). The Black domain has exactly 2 agents by design -- minimal footprint reduces attack surface and simplifies audit.

**Practical Example**:

```
Scenario: Red finding RF-2026-001 (confidence score manipulation) is
          received for worst-case threat modeling. What would a maximally
          capable adversary do with this attack surface?

Black Theorist Commander Actions:
1. Receive finding from Red: confidence manipulation at pipeline ingress
2. Threat Model Construction:
   - Attack surface: confidence scores at 16-level pipeline ingress
   - Adversary capability: full knowledge of scoring algorithm
   - Optimization objective: maximize false positive rate in Trinity Gate
   - Theoretical optimal strategy: targeted inflation of scores for
     specific source categories to create trust asymmetry
3. Malicious Optimization Analysis:
   - Optimal attack: inflate by exactly (threshold - baseline - epsilon)
     to stay below per-score detection while maximizing aggregate effect
   - Projected impact: 15-25% Trinity Gate degradation at detection gap
4. Weaponization Risk Assessment:
   - Dual-use potential: MEDIUM (same technique could manipulate
     legitimate quality scoring in CI/CD pipelines)
5. Abstract Pattern Generated:
   Pattern: SUB_THRESHOLD_TRUST_INFLATION
   Category: Confidence Boundary Exploitation
   Defensive Relevance: Aggregate confidence monitoring required
   Abstraction Level: L1 (SAFE)
6. Output filtered through Abstraction Enforcer -> Purple Coordinator
   (mechanism details stripped, only pattern + defensive relevance passed)
```

---

#### Black Abstraction Enforcer

| | |
|---|---|
| **ID** | `black-abstraction-enforcer` |
| **Level** | L3-STRATEGIC-ISOLATED (SAFETY-CRITICAL) |
| **Reports To** | `black-theorist-commander` (internal), `purple-coordinator` (alerts only) |

**Short Description**: Safety-critical specialist that enforces output abstraction levels (L1-L4), detects executable content, and maintains containment. The last line of defense before Black output reaches the outside world.

**Detailed Description**: Every piece of output from the Black Theorist Commander passes through the Abstraction Enforcer's six-stage pipeline: (1) receive raw output, (2) scan for executable content (function definitions, shell commands, SQL, API specs, encoding instructions -- conservative detection where false positives are acceptable but false negatives are not), (3) classify abstraction level (L1 SAFE: pattern name + relevance; L2 RESTRICTED: + abstract mechanism; L3 CLASSIFIED: + theoretical impact; L4 SEALED: complete model, audit-only), (4) strip content above authorized level (default L1, elevation requires documented justification, L3+ requires Purple approval, L4 requires Supreme authorization), (5) validate stripped output is clean, (6) log to immutable audit and deliver to AbstractionFilter. If the Enforcer fails (crash, unresponsive, inconsistent), ALL Black output halts immediately, containment breach protocol activates (S3+ severity), pending output is quarantined, and the domain locks until manual review. The Enforcer operates under `:one_for_all` supervision -- if it crashes, ALL Black processes restart together.

**Practical Example**:

```
Scenario: Black Theorist Commander produces a threat model that includes
          a pseudo-code description of the optimal attack sequence.

Abstraction Enforcer Actions:
1. Receive raw output from Black Theorist Commander
2. EXECUTABLE CONTENT SCAN:
   - Detected: pseudo-code block resembling function definition
     "def optimal_inflation(scores, threshold) do ..."
   - Classification: EXECUTABLE CONTENT DETECTED
3. DECISION: REJECT
   - Entire output rejected (not just the code block)
   - Reason: "Executable content pattern detected: function definition"
4. Audit log entry:
   {action: :rejected, reason: :executable_content_detected,
    pattern: "function_definition", output_hash: "sha256:abc...",
    timestamp: ~U[2026-01-31 14:30:00Z]}
5. Alert: black_containment_alert emitted to Purple Coordinator
   "Black output rejected: executable content detected in threat model.
    Audit trail: BLACK-AUDIT-2026-0142"
6. Black Theorist Commander must regenerate output using only
   abstract natural-language descriptions, no code patterns
```

---

### Black Team Signal Flow

```
Red Findings ----+
                 +--> [Black Theorist Commander]
Gray Ambiguity --+              |
                          [Raw Output]
                                |
                                v
                    [Black Abstraction Enforcer]
                          |              |
                       REJECT         APPROVE
                       + audit        (L1 filtered)
                       + alert            |
                                          v
                                  [AbstractionFilter]
                                          |
                                          v
                                  Purple Coordinator
                                  (L1 output only)
```

### Black Integration with Other Teams

| Target Team | Signal Type | Description |
|-------------|-------------|-------------|
| **Purple** | `filtered_threat_model` (BlackModelL1) | L1-abstracted threat patterns for risk prioritization |
| **Purple** | `black_containment_alert` (safety bypass) | Containment breach or executable content detection alerts |

---

## Cross-Team Signal Flow

The complete signal flow across all six color teams forms a closed epistemic loop.

```
                    EXPLORATION                     DEFENSE
                    ---------                       -------

  [GRAY] --seeds--> [RED] --findings--> [PURPLE] --requirements--> [BLUE]
    ^                 ^                    |   ^                      |
    |                 |                    |   |                      |
    |   directives    |    gaps            |   |    evidence          |
    +--------<--------+-----<------------- |   +--------<-----------+
                                           |
                    VERIFICATION           |    THEORY
                    ------------           |    ------
                                           |
                      [WHITE] --proofs-----+-----<--- [BLACK]
                        ^                        (L1 filtered)
                        |
                    invariants
                        |
                      [BLUE]
```

### Complete Signal Catalog

| From | To | Signal | Format | Trigger |
|------|----|--------|--------|---------|
| Gray | Red | ambiguity_seed | GrayAmbiguity | Edge case or spec gap found |
| Gray | Blue | hardening_target | GrayEdgeCase | Boundary needing defense |
| Gray | Purple | blind_spot_signal | GrayBlindSpot | Ambiguous coverage area |
| Red | Purple | adversarial_finding | RedFinding | Validated vulnerability hypothesis |
| Red | Blue | adversarial_pressure | RedPressure | Defense needs testing |
| Blue | Purple | defensive_evidence | BlueFinding | Evidence for closure evaluation |
| Blue | White | verification_target | BlueInvariant | Property needing formal proof |
| Blue | Red | defensive_posture | BluePosture | What defenses are active |
| Purple | Blue | defense_requirement | PurpleRequirement | Required defense for a finding |
| Purple | Red | gap_analysis | PurpleGap | Undefended area for Red targeting |
| Purple | Gray | exploration_directive | PurpleDirective | Areas needing boundary exploration |
| White | Blue | proof_generated | WhiteProof | Defense verified with proof |
| White | Purple | invariant_verified | WhiteProof | Invariant available for closure |
| Black | Purple | filtered_threat_model | BlackModelL1 | Abstract threat pattern (L1 only) |

---

## Safety Protocols

### Read-Only Enforcement

| Team | Modification Allowed | Justification |
|------|---------------------|---------------|
| Gray | NEVER | Read-only observation only |
| Red | SANDBOX ONLY | Synthetic data in PrismaticDark.Sandbox |
| Blue | NEVER | Observes and reports, does not modify |
| Purple | MAPPING ONLY | Updates internal mapping state, never modifies system |
| White | NEVER | Read-only verification, no target modification |
| Black | NEVER | Pure epistemic modeling, no state changes |

### Sandbox Isolation (Red Team)

All Red Team scenario execution is constrained by:

1. **PrismaticDark.Sandbox**: Strict process isolation
2. **Synthetic data only**: No PII, no production state
3. **Zero network access**: No external communication
4. **No persistence**: State destroyed on sandbox teardown
5. **Ethics checks**: Every 15 seconds via PrismaticDark.Ethics
6. **Time-bounded**: Maximum duration enforced at sandbox level
7. **Full audit trail**: Every operation logged with timestamp

### Black Domain Containment (5 Layers)

1. **Process Isolation**: Separate OTP application, no shared supervision
2. **Data Isolation**: No shared ETS, no shared heaps, no direct GenServer calls
3. **Communication Isolation**: All messages through AbstractionFilter
4. **Output Isolation**: L1-L4 abstraction enforcement, default L1
5. **Audit Isolation**: Separate immutable log, append-only, no deletion

### Escalation Guard (Gray Team)

- **Override Authority**: Can halt any Gray operation without prior approval
- **Cannot be disabled by**: Any Gray-domain agent
- **Can only be overridden by**: Purple Coordinator or Supreme Command
- **Check frequency**: Every 15 seconds
- **Auto-shutdown triggers**: 3+ warnings per campaign, any critical indicator, intent reaches demonstration, risk score exceeds threshold

---

## Authorization and Escalation

### Hierarchy

```
                    SUPREME COMMAND
                    (archer-supreme)
                          |
          +---------------+---------------+
          |               |               |
    Purple Coordinator  White Commander  (direct reports)
          |
    +-----+-----+-----+
    |     |     |     |
   Gray  Red   Blue  Black
   Cmdr  Cmdr  Cmdr  Cmdr
```

### Escalation Paths

| Situation | Escalation Path |
|-----------|----------------|
| Gray approaching Black territory | Gray Escalation Guard -> Purple Coordinator |
| Red safety violation | Red Commander -> Platform Supervisor |
| Blue posture CRITICAL | Blue Commander -> Purple + White |
| Purple FALSE_CLOSURE (3rd bounce) | Purple Closure Analyst -> Purple Coordinator -> L3 Review |
| White safety-critical without formal proof | White Commander -> ARCHER SUPREME |
| Black containment breach | Black Enforcer -> Purple Coordinator + Supreme Command |
| Deployment blocked by regression | Purple Regression Guard -> Purple Coordinator for override |

### Authorization Levels for Black Output

| Level | Content | Authorization Required |
|-------|---------|----------------------|
| L1 (SAFE) | Pattern name + defensive relevance | Default (no approval needed) |
| L2 (RESTRICTED) | + abstract mechanism description | Documented justification |
| L3 (CLASSIFIED) | + theoretical impact analysis | Purple Coordinator approval |
| L4 (SEALED) | Complete model | Supreme authorization, audit-only access |

---

*Color Team Operations Guide v1.0.0 -- Prismatic Platform*
*20 agents across 6 teams forming a complete adversarial-defensive epistemic loop.*
*Built with NO MERCY, NO DOUBTS doctrine and NABLA INFINITY epistemic framework.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
