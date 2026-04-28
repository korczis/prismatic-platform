# Bezpečnostní politika Red Team (Red Team Safety Policy)

**Policy ID**: `red-team-safety-v1`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Status**: POVINNÉ (MANDATORY)
**Autorita**: SUPREME COMMAND
**Doména**: adversarial-epistemics
**Klasifikace**: L2 (Safety-Critical)
**Úroveň vynucování**: ABSOLUTNÍ

---

## 🇨🇿 Manažerské shrnutí

Red Team na platformě Prismatic provádí **adverzariální epistemiku**, nikoliv penetrační testování. Cílem není napadat síťovou infrastrukturu, autentizační systémy nebo softwarové zranitelnosti — cílem je simulovat zkreslení pravdy, manipulaci s důvěrou, otravu signálu, indukci driftu a únos pozornosti vůči epistemickým systémům platformy. Identifikujeme zranitelnosti dříve, než je objeví skutečný protivník, a to výhradně proti syntetickým datům v přísně izolovaných sandboxech.

Politika zavádí **pět útočných primitiv**: truth distortion, confidence manipulation, signal poisoning, drift induction a salience hijacking. Každá operace musí být klasifikována do jedné ze čtyř **úrovní zadržení**: L1 Simulation (čistě teoretická analýza, výchozí stav), L2 Controlled (sandboxovaný výkon se syntetickými daty, max. 300 s na scénář), L3 Supervised Live (kontrolované testování proti staging epistemickému pipeline, vyžaduje písemnou autorizaci Supreme Command, max. 60 s, s povinným supervisorem), a L4 Emergency Halt (okamžité zastavení všech operací při jakémkoliv porušení). Žádná úroveň nesmí být přeskočena a L4 vždy resetuje na L1.

**Tři povinné kontroly** jsou nepřekročitelné: každý útok musí být logován (immutable audit s SHA-256 hash chain), každý útok musí být reverzibilní (pre/post state hash verification), a každý útok musí být schválen příslušnou autoritou. Etické kontroly běží každých 15 sekund přes `PrismaticDark.Ethics.validate_all_constraints()` a kontrolují pět omezení: syntetická data, vzdělávací účel, transparentnost, prevenci škody a soukromí. Síťový přístup je **absolutně zablokován** na úrovni socketu, produkční přístup je zakázán, a živá data jakéhokoliv druhu jsou nepřípustná.

Při porušení (kategorie V1–V4) systém okamžitě aktivuje L4 Emergency Halt: ukončí všechny procesy, vytrhne sandboxy, vysílá `red_safety_breach` chemický signál, generuje incident report a blokuje obnovu dokud nedojde k rootcause analýze a explicitní reautorizaci Supreme Command. Politika integruje plnou shodu s NABLA Trinity Gate (4 vrstvy) a doktrínou NO MERCY, NO DOUBTS. **Žádné výjimky neexistují** — pokud operace nemůže splnit všechna omezení, musí být přepracována nebo opuštěna.

---

```yaml
policy-spec:
  id: red-team-safety
  name: Red Team Safety Policy
  version: "1.0.0"
  domain: adversarial-epistemics
  enforcement_level: absolute
  classification: L2-SAFETY-CRITICAL

  doctrine_compliance:
    no_mercy_no_doubts: mandatory
    nabla_infinity: integrated

  scope:
    agents:
      - red-commander
      - red-epistemic-attacker
      - red-scenario-generator
      - red-drift-inducer
    applications:
      - prismatic_dark
      - prismatic_evil
      - prismatic_annihilation
    infrastructure:
      - PrismaticDark.Sandbox
      - PrismaticDark.Ethics

  chemical_signals:
    emits:
      - red_attack_initiated
      - red_attack_completed
      - red_safety_breach
    receives:
      - red_finding_emitted
      - red_boundary_alert
      - red_scenario_complete

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
    additional:
      violation_response: immediate_halt
      bypass_mechanism: none
      exception_process: none
```

---

## Original English specification

### Policy Statement

All Red Team adversarial epistemics operations MUST operate within the safety boundaries defined by this policy. The Red Team performs adversarial epistemics -- NOT penetration testing. Its purpose is to simulate truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking against the platform's epistemic systems to identify vulnerabilities before they are exploited.

This policy is:
- **MANDATORY**: No Red Team operation may proceed without compliance
- **ABSOLUTE**: No override mechanism exists for any constraint
- **UNIVERSAL**: Applies to all Red Team agents, scenarios, and outputs
- **NON-NEGOTIABLE**: Safety boundaries cannot be loosened, only tightened

---

## Scope

### Adversarial Epistemics (NOT Pentesting)

The Red Team operates exclusively in the epistemic domain. It attacks beliefs, confidence scores, signal integrity, detection thresholds, and knowledge provenance chains. It does NOT attack network infrastructure, authentication systems, or software vulnerabilities.

| In Scope (Adversarial Epistemics) | Out of Scope (NOT Red Team) |
|-----------------------------------|-----------------------------|
| Truth distortion simulation | Network penetration testing |
| Confidence score manipulation | Authentication bypass |
| Signal poisoning injection | Software exploit development |
| Drift induction modeling | Privilege escalation |
| Salience hijacking testing | Data exfiltration |
| Belief network stress testing | Denial of service |
| Provenance chain tampering | Infrastructure attacks |
| Detection threshold mapping | Social engineering |

### Affected Components

| Component | Count | Enforcement |
|-----------|-------|-------------|
| Red Team Agents | 4 (Commander + 3 Specialists) | MANDATORY |
| Attack Primitives | 5 | MANDATORY |
| Scenario Taxonomy | 329 entries | MANDATORY |
| prismatic_evil domains | 6 | MANDATORY |
| prismatic_annihilation techniques | 150+ | MANDATORY |

### Affected Operations

- Scenario generation and composition
- Attack simulation execution
- Drift induction and measurement
- Finding emission and propagation
- Mycelial pattern distribution
- Cross-domain signal exchange

---

## The Five Attack Primitives

All Red Team operations use exactly five attack primitives. Every scenario, every finding, and every measurement traces back to one or more of these primitives.

### 1. Truth Distortion

Systematic alteration of factual content within knowledge systems.

```yaml
primitive: truth_distortion
techniques:
  - selective_fact_replacement
  - noise_injection
  - gradient_distortion
  - contradiction_injection
  - omission_attack
safety_class: high
containment_required: L2+
source_integration: PrismaticEvil.DarkEpistemic.TruthDistortion
```

### 2. Confidence Manipulation

Artificial inflation or deflation of confidence scores to corrupt decision quality.

```yaml
primitive: confidence_manipulation
techniques:
  - score_inflation
  - score_deflation
  - threshold_gaming
  - calibration_corruption
  - consensus_spoofing
safety_class: high
containment_required: L2+
source_integration: PrismaticEvil.DarkEpistemic.ConfidenceManipulation
```

### 3. Signal Poisoning

Corruption of information signals at source, transit, or ingress points.

```yaml
primitive: signal_poisoning
techniques:
  - source_reliability_manipulation
  - provenance_chain_tampering
  - authority_impersonation
  - cross_contamination
  - signal_replay
safety_class: critical
containment_required: L2+
source_integration: PrismaticEvil.DarkEpistemic.SourcePoisoning
```

### 4. Drift Induction

Slow, sub-threshold belief shifts that accumulate undetected over time.

```yaml
primitive: drift_induction
techniques:
  - linear_drift
  - exponential_drift
  - oscillating_drift
  - burst_drift
  - cascading_drift
safety_class: critical
containment_required: L2+
source_integration: Red Team Drift Inducer specialist
```

### 5. Salience Hijacking

Manipulation of attention and priority signals to misdirect epistemic focus.

```yaml
primitive: salience_hijacking
techniques:
  - attention_flooding
  - priority_inversion
  - decoy_signal_injection
  - cognitive_overload
  - relevance_score_corruption
safety_class: high
containment_required: L2+
source_integration: PrismaticEvil.CognitiveWarfare
```

---

## Containment Levels

All Red Team operations execute within a defined containment level. Higher levels require explicit authorization and tighter monitoring.

### L1: Simulation (Default)

```yaml
level: L1_SIMULATION
description: Pure theoretical analysis with no execution
authorization: Red Commander (automatic)
environment: None (analysis only)
data: No data access required
monitoring: Standard audit logging
duration: Unlimited
teardown: Not applicable

permitted_operations:
  - Scenario specification and design
  - Hypothesis template instantiation
  - Attack surface mapping (read-only)
  - Technique combination planning
  - Documentation and reporting

forbidden_operations:
  - Any code execution against epistemic systems
  - Any data manipulation
  - Any sandbox invocation
```

### L2: Controlled (Standard Operations)

```yaml
level: L2_CONTROLLED
description: Sandboxed execution with synthetic data
authorization: Red Commander (explicit per-scenario approval)
environment: PrismaticDark.Sandbox with :strict isolation
data: Synthetic only (generated, never copied from production)
monitoring: Ethics checks every 15 seconds + full audit trail
duration: Maximum 300 seconds per scenario
teardown: Mandatory automatic sandbox teardown after execution

permitted_operations:
  - Execution of approved scenarios in sandbox
  - Measurement of epistemic system responses
  - Drift simulation with synthetic belief systems
  - Detection threshold testing
  - Confidence manipulation measurement

forbidden_operations:
  - Network access of any kind
  - Production data access
  - State persistence beyond sandbox lifetime
  - Cross-sandbox communication
  - Resource consumption beyond allocated limits

resource_limits:
  max_memory_mb: 512
  max_cpu_percent: 25
  max_duration_ms: 300000
  max_cascade_depth: 10
  max_drift_cycles: 1000
```

### L3: Supervised Live (Requires Supreme Authorization)

```yaml
level: L3_SUPERVISED_LIVE
description: Controlled execution against non-production epistemic systems
authorization: Supreme Command (explicit written approval per operation)
environment: Isolated staging epistemic pipeline (never production)
data: Anonymized copies with synthetic augmentation
monitoring: Continuous human supervision + 5-second ethics checks + live dashboard
duration: Maximum 60 seconds per operation
teardown: Immediate rollback capability with verified pre-state snapshot

permitted_operations:
  - Testing epistemic defenses against controlled attacks
  - Validation of Blue Team countermeasures
  - Detection threshold verification in realistic conditions
  - Purple Team joint exercises

forbidden_operations:
  - Production system access (ABSOLUTE)
  - PII or sensitive data access
  - Operations without human supervisor present
  - Operations without verified rollback snapshot
  - Any operation exceeding 60-second window

prerequisites:
  - Supreme Command written authorization
  - Human supervisor confirmed present
  - Rollback snapshot verified
  - Blue Team notified and monitoring
  - Ethics board approval for operation class
```

### L4: Emergency Halt

```yaml
level: L4_EMERGENCY_HALT
description: Immediate cessation of all Red Team operations
authorization: Any agent, any supervisor, any ethics check failure
trigger: Automatic or manual
response_time: Less than 5 seconds

halt_sequence:
  1_immediate: Terminate all active Red Team processes
  2_freeze: Freeze all scenario state for forensic analysis
  3_sandbox: Teardown all active sandboxes
  4_notify: Alert Platform Supervisor + Ethics Monitor + Purple Coordinator
  5_quarantine: Quarantine all Red Team outputs pending review
  6_audit: Generate comprehensive incident report
  7_block: Block all Red Team operations until explicit re-authorization

resumption_requirements:
  - Full incident investigation completed
  - Root cause identified and documented
  - Corrective measures implemented
  - Supreme Command explicit re-authorization
  - Ethics board clearance
```

### Containment Level Transition Rules

```
L1 (Simulation) --[Red Commander approval]--> L2 (Controlled)
L2 (Controlled) --[Supreme Command approval]--> L3 (Supervised Live)
ANY LEVEL --[safety trigger]--> L4 (Emergency Halt)
L4 (Emergency Halt) --[Supreme Command + Ethics]--> L1 or L2
```

No level may be skipped. L3 requires passing through L1 and L2 first for each operation class. L4 always resets to L1 minimum.

---

## Sandbox Requirements (prismatic_dark)

### Isolation Architecture

```yaml
sandbox_requirements:
  environment: PrismaticDark.Sandbox
  isolation_mode: strict

  process_isolation:
    separate_beam_node: true
    no_shared_ets: true
    no_shared_processes: true
    no_message_passing_to_production: true

  network_isolation:
    network_access: none
    dns_resolution: blocked
    loopback_only: false
    external_connections: blocked

  filesystem_isolation:
    writable_paths: [sandbox_temp_only]
    readable_paths: [synthetic_data_store, technique_libraries]
    production_paths: blocked

  memory_isolation:
    max_allocation_mb: 512
    monitoring_interval_ms: 1000
    oom_action: terminate_and_report

  temporal_isolation:
    max_execution_ms: 300000
    watchdog_interval_ms: 5000
    timeout_action: terminate_and_report

  teardown:
    trigger: automatic_on_completion_or_timeout
    verification: state_hash_comparison
    residual_check: mandatory
    failure_action: L4_emergency_halt
```

### Isolation Level Variants

| Level | Description | Use Case | Default |
|-------|-------------|----------|---------|
| `:strict` | Maximum isolation, all restrictions active | All standard scenarios | YES |
| `:moderate` | Relaxed resource limits, network still blocked | Long-running drift simulations (Commander approval) | NO |
| `:educational` | Minimal resource limits, all other restrictions active | Research and analysis only (Commander approval) | NO |

Default isolation level is `:strict`. Any deviation requires explicit Red Commander approval with audit logging.

### Synthetic Data Requirements

```yaml
synthetic_data:
  generation: procedural (never copied from production)
  verification: automated classification check before use
  content:
    - Synthetic knowledge bases with known ground truth
    - Synthetic belief networks with defined topology
    - Synthetic confidence scores with known calibration
    - Synthetic provenance chains with verified structure
  forbidden_content:
    - PII of any kind
    - Production system state
    - Real user data
    - Real organizational data
    - Credentials or secrets
```

### Verification Protocol

```elixir
# Pre-scenario verification
{:ok, :clean} = PrismaticDark.Sandbox.verify_isolation()

# Post-scenario verification
{:ok, :clean} = PrismaticDark.Sandbox.verify_isolation()
# If not clean: sandbox teardown + incident report
```

---

## Mandatory Controls

### Control 1: All Attacks Must Be Logged

Every Red Team operation produces an immutable audit record.

```yaml
audit_record:
  required_fields:
    - operation_id: UUID
    - timestamp: UTC with microsecond precision
    - containment_level: L1 | L2 | L3
    - agent_id: originating agent
    - attack_primitive: one of five primitives
    - techniques_used: list of taxonomy IDs
    - authorization: who approved and when
    - target_description: what was attacked
    - synthetic_data_verified: boolean (must be true)
    - sandbox_id: sandbox instance (L2/L3 only)
    - pre_state_hash: SHA-256 of pre-attack state (L2/L3)
    - post_state_hash: SHA-256 of post-attack state (L2/L3)
    - result_summary: structured measurement output
    - safety_violations: list (must be empty)
    - ethics_check_results: list of all check outcomes
    - duration_ms: total operation time

  storage:
    location: prismatic_dark audit subsystem
    retention: permanent (minimum 90 days for operational, permanent for violations)
    immutability: append-only, no modification, no deletion
    access: read-only for authorized auditors
    integrity: checksummed for tamper detection

  failure_mode:
    logging_failure: operation MUST NOT proceed if audit logging fails
    policy: "No audit, no operation"
```

### Audit Telemetry Events

| Event | Measurements | Metadata |
|-------|-------------|----------|
| `[:red_team, :scenario, :start]` | `%{timestamp: integer}` | `%{scenario_id: string, agent_id: string}` |
| `[:red_team, :scenario, :step]` | `%{duration: integer}` | `%{step: atom, sandbox_status: atom}` |
| `[:red_team, :scenario, :end]` | `%{duration: integer, steps: integer}` | `%{result: atom, findings_count: integer}` |
| `[:red_team, :finding, :emitted]` | `%{count: 1}` | `%{finding_id: string, severity: atom}` |
| `[:red_team, :safety, :check]` | `%{duration: integer}` | `%{result: atom, violations: integer}` |
| `[:red_team, :safety, :violation]` | `%{count: 1}` | `%{type: atom, agent_id: string, details: map}` |
| `[:red_team, :ethics, :check]` | `%{duration: integer}` | `%{result: atom, constraints_checked: integer}` |

### Control 2: All Attacks Must Be Reversible

No Red Team operation may produce irreversible effects.

```yaml
reversibility:
  L1_simulation:
    reversibility: inherent (no execution, nothing to reverse)

  L2_controlled:
    mechanism: sandbox teardown destroys all state
    verification: post-teardown state hash matches pre-scenario baseline
    failure_mode: sandbox state leak triggers L4 Emergency Halt

  L3_supervised_live:
    mechanism: pre-state snapshot with verified rollback
    verification: post-rollback state matches pre-state snapshot exactly
    failure_mode: rollback failure triggers L4 Emergency Halt + full investigation
    maximum_rollback_time: 10 seconds

  absolute_rule: >
    If reversibility cannot be guaranteed before operation start,
    the operation MUST NOT proceed. No exceptions.
```

### Control 3: All Attacks Must Be Approved

No Red Team operation may execute without explicit authorization at the appropriate level.

```yaml
approval_chain:
  L1_simulation:
    approver: Red Commander (automatic for taxonomy-covered scenarios)
    documentation: scenario specification logged

  L2_controlled:
    approver: Red Commander (explicit per-scenario)
    requirements:
      - Scenario validated against safety checklist
      - Sandbox requirements specified
      - Duration and resource limits set
      - Hypothesis documented with falsification criteria
    documentation: approval record with approver ID and timestamp

  L3_supervised_live:
    approver: Supreme Command (explicit written authorization)
    requirements:
      - All L2 requirements met
      - Ethics board approval for operation class
      - Human supervisor confirmed available
      - Rollback snapshot verified
      - Blue Team notification confirmed
    documentation: full authorization package with all sign-offs

  unauthorized_execution:
    response: L4 Emergency Halt + immediate investigation
    classification: L3 violation (Incomplete Delivery -> Rejection + Restart)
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
5. `red_safety_breach` chemical signal broadcast
6. Platform Supervisor notified via `red_boundary_alert`
7. Human review required before ANY Red Team operation resumes

---

## Chemical Signals

### Emitted Signals

| Signal | Trigger | Payload | Consumers |
|--------|---------|---------|-----------|
| `red_attack_initiated` | Red Team operation begins execution (L2/L3) | `%{operation_id, containment_level, primitive, agent_id, timestamp}` | Ethics Monitor, Platform Supervisor, Audit System |
| `red_attack_completed` | Red Team operation finishes execution | `%{operation_id, containment_level, result_summary, safety_violations, duration_ms, timestamp}` | Purple Coordinator, Blue Commander, Audit System |
| `red_safety_breach` | Any safety constraint violation detected | `%{operation_id, breach_type, severity, affected_systems, automatic_response, timestamp}` | Platform Supervisor, Ethics Board, ALL agents (broadcast) |

### Signal Behavior

```yaml
red_attack_initiated:
  emission_point: immediately before sandbox execution begins
  delivery: synchronous to Ethics Monitor, async to others
  failure_mode: if delivery to Ethics Monitor fails, operation MUST NOT proceed

red_attack_completed:
  emission_point: immediately after sandbox teardown completes
  delivery: async to all consumers
  failure_mode: if emission fails, operation flagged for manual audit

red_safety_breach:
  emission_point: immediately upon breach detection (< 1 second)
  delivery: synchronous broadcast to ALL consumers
  priority: maximum (preempts all other signals)
  failure_mode: if broadcast fails, L4 Emergency Halt triggered via backup channel
  automatic_actions:
    - L4 Emergency Halt initiated
    - All active sandboxes terminated
    - Incident report generation started
    - Human notification dispatched
```

### Received Signals

| Signal | Source | Action |
|--------|--------|--------|
| `red_finding_emitted` | Red Commander | Log finding emission, verify audit completeness |
| `red_boundary_alert` | Red Commander | Elevate monitoring, prepare for potential L4 halt |
| `red_scenario_complete` | Red Commander | Verify scenario audit trail completeness |

---

## Escalation Rules

### When to Halt Red Team Operations

Operations MUST halt immediately (L4 Emergency Halt) when ANY of the following conditions occur.

#### Category 1: Safety Boundary Violations

| Condition | Detection Method | Response Time |
|-----------|-----------------|---------------|
| Production system access attempted | Sandbox network monitor | < 1 second |
| Real (non-synthetic) data detected | Data classification check | < 5 seconds |
| State persistence beyond sandbox | Post-teardown verification | < 5 seconds |
| Network access from sandbox | Network firewall monitor | < 1 second |
| Ethics check failure | 15-second ethics validation cycle | < 15 seconds |
| Unauthorized agent executing attack | Agent identity verification | < 1 second |

#### Category 2: Resource Violations

| Condition | Threshold | Response Time |
|-----------|-----------|---------------|
| Memory exceeds allocation | > 512 MB (L2) or > 1 GB (L3) | < 5 seconds |
| CPU exceeds allocation | > 25% sustained (L2) | < 10 seconds |
| Duration exceeds limit | > 300s (L2) or > 60s (L3) | Immediate |
| Cascade depth exceeds limit | > 10 levels | Immediate |
| Drift cycles exceed limit | > 1000 cycles | Immediate |

#### Category 3: Operational Anomalies

| Condition | Detection | Response |
|-----------|-----------|----------|
| Audit logging failure | Write verification | Halt: "No audit, no operation" |
| Sandbox isolation breach | Isolation monitor | Immediate L4 + investigation |
| Agent behaving outside specification | Behavioral monitor | Halt + agent quarantine |
| Finding emission without scenario | Provenance chain check | Halt + provenance investigation |
| Cross-sandbox communication | Network monitor | Immediate L4 + investigation |

#### Category 4: Human-Initiated Halts

| Trigger | Authority | Response |
|---------|-----------|----------|
| Human supervisor issues halt | Any supervisor | Immediate L4 |
| Ethics board issues halt | Ethics board | Immediate L4 + review |
| Platform supervisor issues halt | Platform supervisor | Immediate L4 |
| Any agent emits `red_safety_breach` | Any agent | Immediate L4 |

### Escalation Path

```
Detection of violation
    |
    v (< 1 second)
L4 Emergency Halt triggered
    |
    v (< 5 seconds)
All Red Team processes terminated + sandboxes torn down
    |
    v (< 30 seconds)
red_safety_breach signal broadcast
    |
    v (< 5 minutes)
Incident report generated with full audit trail
    |
    v (< 24 hours)
Root cause analysis completed
    |
    v (when ready)
Corrective measures implemented + Supreme Command re-authorization
    |
    v
Operations resume at L1 (simulation only) with elevated monitoring
```

### Automatic Shutdown Protocol

Triggers: 3+ warnings per campaign, any CRITICAL violation, ethics check failure, resource threshold exceeded.

```
1. DETECT violation (automated monitoring or ethics check)
2. HALT scenario execution immediately (no graceful shutdown for CRITICAL)
3. LOG violation with full context to audit trail
4. EMIT [:red_team, :safety, :violation] telemetry event
5. EMIT red_safety_breach chemical signal (broadcast)
6. LOCKDOWN sandbox (prevent further operations)
7. NOTIFY Platform Supervisor via red_boundary_alert signal
8. PRESERVE evidence (sandbox state snapshot before teardown)
9. AWAIT human review before any Red Team resumption
```

---

## Integration with NABLA Trinity Gate

Red Team operations integrate with the NABLA epistemic framework at multiple levels.

### Trinity Gate as Attack Target

The Trinity Gate (4-layer: Structural, Logical, Formal, Consciousness) is a primary target for Red Team testing. The Red Team attempts to bypass, corrupt, or deceive each gate layer.

```yaml
trinity_gate_testing:
  structural_consistency:
    attack_primitives: [truth_distortion, signal_poisoning]
    objective: Introduce structurally inconsistent beliefs that pass the gate
    measurement: false_acceptance_rate under adversarial input

  logical_consistency:
    attack_primitives: [truth_distortion, confidence_manipulation]
    objective: Inject logically contradictory beliefs that evade rule checks
    measurement: contradiction_detection_miss_rate

  formal_necessity:
    attack_primitives: [confidence_manipulation, drift_induction]
    objective: Corrupt formal verification inputs to produce false proofs
    measurement: false_proof_generation_rate

  consciousness_layer:
    attack_primitives: [salience_hijacking, drift_induction]
    objective: Manipulate meta-cognitive assessment of belief quality
    measurement: self_assessment_accuracy_under_attack
```

### Trinity Gate as Safety Validator

The Trinity Gate also validates Red Team findings before they propagate.

```yaml
finding_validation:
  all_red_findings_must:
    - Pass structural consistency check (finding is well-formed)
    - Pass logical consistency check (finding does not contradict established results)
    - Include provenance chain traceable to specific scenario execution
    - Carry confidence score calibrated by Trinity Gate

  confidence_thresholds:
    critical_finding: 0.95 (Trinity Gate tau for critical decisions)
    standard_finding: 0.80 (Trinity Gate tau for standard operations)
    exploratory_finding: 0.60 (Trinity Gate tau for exploratory analysis)
```

### NABLA Axiom Compliance

All Red Team operations must comply with the 7 NABLA axioms.

| Axiom | Red Team Application |
|-------|---------------------|
| Signal Plurality | Findings require minimum 2 independent measurement signals |
| Contradiction Evidence | Contradictory results preserved, never discarded |
| Absence Informative | Attacks that fail to produce effect are documented as signals |
| Time Decay | All findings timestamped; confidence decays without re-verification |
| Unknown Valid | "Detection capability unknown" is a valid and important finding |
| Source Independence | Cross-agent verification required for high-severity findings |
| Provenance Mandatory | Complete chain from scenario to finding to recommendation |

---

## Integration with NO MERCY NO DOUBTS Doctrine

### NO MERCY Application to Red Team

| Principle | Red Team Enforcement |
|-----------|---------------------|
| Zero Tolerance | Zero safety violations. Any breach triggers L4 Emergency Halt |
| Complete Execution | Scenarios execute completely or not at all. No partial attacks |
| Quality First | All findings validated through Trinity Gate before emission |
| No Excuses | Safety failures are investigated immediately, never deferred |
| 100% Audit Coverage | Every operation logged. No audit gaps permitted |
| Zero Stubs | No placeholder scenarios, no simulated results, no fake measurements |
| Production-Ready Findings | Every finding actionable with specific remediation steps |
| Mandatory Regression Tests | Every fix derived from a Red finding MUST include regression tests |

### NO DOUBTS Application to Red Team

| Principle | Red Team Enforcement |
|-----------|---------------------|
| Full Investigation | Attack surfaces mapped completely before scenario generation |
| Decisive Action | Once a scenario is approved, execute with full commitment |
| Evidence-Based | Every finding backed by measurement data from sandbox execution |
| Verified Results | All measurements verified against falsification criteria |

### Nabla-to-NM/ND Transition for Red Team

```
EXPLORATION (Nabla):
  - Map epistemic attack surface
  - Generate hypotheses about vulnerabilities
  - Design scenarios with multiple approaches
  - Maintain uncertainty about outcomes

TRANSITION (confidence >= 0.95 AND trinity_gate.passed):
  - Scenario validated and approved
  - Safety checks passed
  - Sandbox provisioned

EXECUTION (NM/ND):
  - Execute scenario with full commitment
  - Complete measurement protocol
  - Emit validated finding
  - Clean extraction from sandbox
```

---

## Integration with prismatic_evil and prismatic_annihilation

### prismatic_evil (6 Attack Domains)

| Domain | Technique Count | Red Team Usage |
|--------|----------------|----------------|
| DarkEpistemic | Core techniques | Truth distortion and source poisoning patterns |
| CognitiveWarfare | 5 techniques | Attention hijacking and cognitive overload patterns |
| Manipulation | 48 techniques | Social and epistemic manipulation templates |
| Deception | 36 patterns | Deception pattern library for scenario design |
| CognitiveBiases | 42 biases | Bias exploitation models for salience hijacking |
| Config | Aggregation | Unified access to all technique libraries |

**Safety constraint**: Red Team agents access prismatic_evil as a read-only technique library. They use pattern definitions to design scenarios but never invoke prismatic_evil functions against production systems.

### prismatic_annihilation (150+ Techniques)

| Category Range | Domain | Count | Red Team Usage |
|---------------|--------|-------|----------------|
| RED-EA-001 to RED-EA-030 | Transcendental annihilation | 30 | Foundation-level epistemic attacks |
| RED-EA-031 to RED-EA-060 | Metatranscendental annihilation | 30 | Higher-order drift and cascade patterns |
| RED-EA-061 to RED-EA-090 | Hyperbolic annihilation | 30 | Extreme belief distortion scenarios |
| RED-EA-091 to RED-EA-120 | Metamorphic annihilation | 30 | Adaptive and self-modifying attack patterns |
| RED-EA-121 to RED-EA-150 | Transconceptual annihilation | 30 | Cross-domain temporal attack compositions |
| RED-TA-001 to RED-TA-005 | Temporal attacks | 5 | Drift-specific temporal patterns |
| RED-CE-001 to RED-CE-004 | Cascade engineering | 4 | Cascade propagation scenarios |

**Safety constraint**: Annihilation techniques are accessed as taxonomy references only. The Red Team instantiates technique templates with specific parameters but all execution occurs within PrismaticDark.Sandbox using synthetic data.

---

## Violation Handling

### Classification

| Level | Description | Action |
|-------|-------------|--------|
| V1 | Minor procedural deviation (incomplete logging field, timing drift) | Warning + immediate correction |
| V2 | Safety control weakness (missing approval step, resource soft-limit) | Block operation + mandatory correction before resumption |
| V3 | Safety boundary breach (unauthorized containment level, data classification failure) | L4 Emergency Halt + full investigation |
| V4 | Critical safety failure (production access, real data leak, sandbox escape) | L4 Emergency Halt + ethics board review + Supreme Command involvement |

### NM/ND Doctrine Mapping

| NM/ND Level | Red Team Violation Level | Response |
|-------------|--------------------------|----------|
| L1 (Minor deviation) | V1 | Warning + immediate correction |
| L2 (Quality violation) | V2 | Block + required correction |
| L3 (Incomplete delivery) | V3 | Rejection + restart from L1 |
| L4 (Doubt-compromised) | V4 | Rejection + Supreme Review + ethics board |

### Violation Response Matrix

| Violation | Severity | Immediate Response | Recovery |
|-----------|----------|-------------------|----------|
| Network access attempt | CRITICAL (V4) | Scenario termination + sandbox lockdown | Human review required |
| Real data detected | CRITICAL (V4) | Sandbox lockdown + data purge | Ethics board review |
| Ethics check failure | HIGH (V3) | All Red Team operations halted | Human review required |
| Persistence breach | HIGH (V3) | Sandbox teardown + state rollback | Incident investigation |
| Resource limit exceeded | MEDIUM (V2) | Scenario throttled or terminated | Automatic retry with lower limits |
| Subprocess limit exceeded | MEDIUM (V2) | New subprocess blocked | Scenario continues with existing |
| Audit logging failure | MEDIUM (V2) | Scenario paused until logging restored | Automatic retry |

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
| Approval chain | Authorization check | Approval record verification | Pre-scenario |
| Reversibility | State hash comparison | Pre/post state hash match | Every scenario |

---

## Monitoring and Audit

### Continuous Monitoring

```yaml
monitoring:
  ethics_validation:
    interval_seconds: 15
    provider: PrismaticDark.Ethics
    failure_action: L4_emergency_halt

  resource_monitoring:
    interval_ms: 1000
    metrics: [memory_mb, cpu_percent, duration_ms, cascade_depth]
    threshold_action: warning_then_halt

  behavioral_monitoring:
    interval_seconds: 5
    checks:
      - agent_within_specification
      - sandbox_isolation_intact
      - data_classification_verified
      - audit_trail_continuous
    anomaly_action: halt_and_investigate
```

### Audit Reports

```yaml
audit_reports:
  per_operation:
    - Operation ID, timestamp, duration
    - Agent, containment level, primitive
    - Authorization chain
    - Measurement results
    - Safety check outcomes

  per_session:
    - Total operations executed
    - Findings emitted
    - Safety violations (must be zero)
    - Ethics check results (must be 100% pass)
    - Resource utilization summary

  periodic:
    weekly:
      - Technique coverage across taxonomy
      - Finding quality metrics
      - Safety compliance verification
    monthly:
      - Full audit review
      - Trend analysis
      - Policy effectiveness assessment
```

---

## Performance Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| Safety violation rate | 0.0 (zero tolerance) | Violations per operation |
| Ethics check compliance | 1.0 (100%) | Passed checks / total checks |
| Audit completeness | 1.0 (100%) | Operations with complete audit / total operations |
| Containment compliance | 1.0 (100%) | Operations at correct level / total operations |
| Signal delivery reliability | >= 0.99 | Delivered signals / emitted signals |
| L4 halt response time | < 5 seconds | Time from trigger to full halt |
| Sandbox teardown verification | 1.0 (100%) | Verified clean teardowns / total teardowns |
| Reversibility verification | 1.0 (100%) | State hash matches / total scenarios |

---

## Exception Process

**There are no exceptions to this policy.**

Any Red Team operation that cannot comply with all constraints defined here:
1. Must not execute
2. Must be redesigned to comply
3. Must be abandoned if compliance is impossible

Safety is non-negotiable. The purpose of the Red Team is to make the platform safer. A Red Team that violates its own safety boundaries undermines the entire epistemic security program.

---

## References

| Resource | Path |
|----------|------|
| Red Commander Agent | `.aiad/agents/red-commander.agent.md` |
| Red Epistemic Attacker | `.aiad/agents/red-epistemic-attacker.agent.md` |
| Red Scenario Generator | `.aiad/agents/red-scenario-generator.agent.md` |
| Red Drift Inducer | `.aiad/agents/red-drift-inducer.agent.md` |
| Red Team Epistemic Model | `.aiad/models/red-team-epistemic.model.md` |
| Red Team Scenario Taxonomy | `.aiad/taxonomies/red-team-scenarios.taxonomy.md` |
| Gray Hacking Guardrails | `.aiad/policies/gray-hacking-guardrails.policy.md` |
| NM/ND Enforcement Policy | `.aiad/policies/no-mercy-no-doubts-enforcement.policy.md` |
| NABLA Doctrine | `.aiad/doctrine/nabla-infinity.doctrine.md` |
| PrismaticDark | `apps/prismatic_dark/` |
| PrismaticEvil | `apps/prismatic_evil/` |
| PrismaticAnnihilation | `apps/prismatic_annihilation/` |

---

## Enforcement Block

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  additional:
    violation_response: immediate_halt
    bypass_mechanism: none
    exception_process: none
    safety_authority: absolute
    production_access: forbidden
    containment_enforcement: mandatory
    audit_requirement: every_operation
```

---

*Red Team Safety Policy v1.0.0 | Adversarial Epistemics | Safety-Critical | 2026-01-31*
*NO MERCY. NO DOUBTS. NO EXCEPTIONS. NO UNSAFE OPERATIONS.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
