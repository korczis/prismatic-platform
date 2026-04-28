# Bezpečnostní politika Black Hacking — Protokol maximálního zadržení (Black Hacking Safety Policy — Maximum Containment Protocol)

**Policy ID**: `black-hacking-safety`
**Verze**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: SUPREME_COMMAND (COSMIC CLEARANCE)
**Klasifikace**: L3-STRATEGIC-ISOLATED
**Vynucování**: ABSOLUTNÍ — žádné výjimky, žádné přepsání

---

## 🇨🇿 Manažerské shrnutí

Tato politika je nejpřísnějším bezpečnostním rámcem celé platformy Prismatic. Doména **Black Hacking** existuje výhradně pro modelování adverzariálního uvažování na epistemické úrovni — ptáme se, **jak** by maximálně schopný protivník uvažoval, nikoliv **co** by konkrétně dělal. Výstupem jsou čistě abstraktní obranné modely hrozeb, vzorce rizik a analýzy mezer, které informují obrannou pozici platformy. Není to skalpel, je to rentgen zla.

Politika definuje **čtyři povinné vrstvy zadržení**: (1) konceptuální izolace zakazující přístup k živým systémům, (2) abstrakce výstupu se čtyřmi úrovněmi citlivosti L1–L4 (od bezpečné po zapečetěnou), (3) omezení rozhraní, kde Black komunikuje pouze přes Purple Team, a (4) časové omezení s tvrdým limitem 30 minut na sezení bez možnosti prodloužení. Každá vrstva je vynucována nezávisle a žádná autorizační úroveň ji nemůže obejít.

**Absolutní zákazy** jsou nepřekročitelné: žádný spustitelný kód, žádné konkrétní detaily zranitelností, žádné odkazy na produkční systémy, žádné síťové připojení, žádné generování útočného obsahu, žádné spawnování dalších agentů. Etické kontroly běží každých 10 sekund (přísnější interval než kterákoliv jiná doména — Red Team má 15 s, standard 60 s). Audit log je append-only, řetězený SHA-256 hashy a uchovávaný na neurčito. Doménu obsluhují přesně **dva agenti** (Theorist Commander a Abstraction Enforcer) — minimální populace je záměrné bezpečnostní rozhodnutí.

Při detekci porušení se aktivuje **Containment Breach Protocol**: všechny Black procesy jsou okamžitě ukončeny, stav je zmrazen pro forenzní analýzu, doména je uzamčena a restart vyžaduje výhradně schválení Supreme autority. Veškerý výstup musí projít Trinity Gate (strukturální + logická + formální konzistence) s prahem důvěry 0,95. Plná shoda s doktrínou NO MERCY, NO DOUBTS je povinná — žádné neúplné modely, žádné neověřené výstupy, žádné netestované zadržení.

---

## Original English specification

### Core Principle

The Black Hacking domain deals ONLY in abstractions and theoretical models. It is the most contained and restricted domain in the entire Prismatic Platform. All operations are isolated, non-executable, and purely abstract.

Black Hacking exists to model adversarial reasoning at the epistemic level -- understanding HOW a maximally capable adversary WOULD reason, not WHAT they would do. The output is abstract defensive intelligence: threat models, risk patterns, and gap analyses that inform defensive posture.

**Fundamental constraints**:
- No executable code, no live systems, no production access
- No specific vulnerability details -- only abstract patterns
- No direct communication with any external system
- All output filtered through mandatory abstraction enforcement
- Every session time-boxed with automatic termination

This is a rentgen of evil, not a scalpel. It illuminates threats so defense can be strengthened. Nothing more.

---

## Containment Levels (4 Layers)

All 4 containment layers are MANDATORY. No Black operation may proceed if any layer is compromised.

### Layer 1: Conceptual Isolation

Black agents cannot access any live system or data. All reasoning operates on abstract models only.

| Requirement | Status | Enforcement |
|-------------|--------|-------------|
| No access to live systems | ABSOLUTE | Process isolation + ContainmentMonitor (10s) |
| No access to production data | ABSOLUTE | Data isolation + ContainmentMonitor (10s) |
| No access to real credentials | ABSOLUTE | Environment sanitization at startup |
| No access to network resources | ABSOLUTE | Socket-level blocking + ContainmentMonitor (10s) |
| Separate OTP application | MANDATORY | Supervision tree verification at boot |
| Independent supervision tree | MANDATORY | No shared supervisors with platform |
| Isolated process registry | MANDATORY | ContainmentMonitor verification (10s) |
| Crash isolation (no propagation) | MANDATORY | `:one_for_all` strategy within Black only |
| No shared ETS tables | MANDATORY | ETS scan (10s) |
| No shared heaps | MANDATORY | Process isolation ensures separate heaps |
| No shared persistent_term | MANDATORY | persistent_term scan (10s) |
| No shared application environment | MANDATORY | Application boundary enforcement |

### Layer 2: Output Abstraction

All outputs must pass through the `black-abstraction-enforcer` agent. Output is classified into 4 abstraction levels. Default is L1 (SAFE). Elevation requires explicit authorization.

| Level | Content Scope | Authorization Required | Approver | Time Limit |
|-------|---------------|------------------------|----------|------------|
| **L1 - SAFE** | Pattern name + defensive relevance | None (default) | Automatic | Unlimited |
| **L2 - RESTRICTED** | L1 + abstract mechanism description | Written justification | Purple Coordinator acknowledgment | 72 hours |
| **L3 - CLASSIFIED** | L2 + theoretical impact chain | Documented rationale | Explicit Purple Coordinator approval | 24 hours |
| **L4 - SEALED** | Complete theoretical model | Supreme authorization | ARCHER SUPREME or equivalent | Single session |

#### L2 Justification Requirements

To elevate output to L2, the requesting agent must provide:

1. Specific defensive purpose that cannot be served by L1 output
2. Identification of the decision that requires abstract mechanism detail
3. Written acknowledgment from Purple Coordinator that L2 is warranted
4. Time-limited access window (default: 72 hours, maximum: 168 hours)

#### L3 Approval Requirements

To elevate output to L3, the requesting agent must provide:

1. All L2 justification requirements
2. Detailed rationale for why L2 is insufficient
3. Identification of the specific architectural review that requires L3 detail
4. Explicit written approval from Purple Coordinator with documented rationale
5. Time-limited access window (default: 24 hours, maximum: 72 hours)
6. Named individual(s) who will access L3 content

#### L4 Authorization Requirements

To access L4 output:

1. Supreme authorization (ARCHER SUPREME or equivalent) with documented purpose
2. Single-session access only -- no persistence outside sealed storage
3. Audit-logged access with full justification recorded
4. No bulk export capability -- content cannot be extracted from sealed storage
5. No copying, no screenshots, no derivative works at L4 fidelity
6. Access window: current session only, no extension possible
7. Post-access review: Supreme authority confirms no unauthorized retention

### Layer 3: Interface Restriction

The only interface to the Black domain is through the Purple Team. Black never communicates directly with Blue, Red, White, or Gray domains.

| Direction | Status | Mechanism |
|-----------|--------|-----------|
| Black -> Purple | PERMITTED | Through `purple_interface` only, abstracted findings |
| Black -> Blue | BLOCKED | No communication path exists |
| Black -> Red | BLOCKED | No communication path exists |
| Black -> White | BLOCKED | No communication path exists |
| Black -> Gray | BLOCKED | No communication path exists |
| Black -> External | BLOCKED | No communication path exists |
| All others -> Black | REQUEST ONLY | Through Purple Coordinator request channel |

No direct message passing to non-Black processes. All outbound through AbstractionFilter. Typed message contracts only. Inbound message validation mandatory. No PubSub subscription.

### Layer 4: Temporal Restriction

All Black analysis is time-boxed and auto-terminates. No session may exceed the maximum duration. No extension mechanism exists for the hard limit.

| Parameter | Value | Override |
|-----------|-------|---------|
| Maximum session duration | 30 minutes | NONE -- auto-terminates |
| Default session duration | 15 minutes | Commander can extend to 30 max |
| Warning threshold | 5 minutes before expiry | Automatic warning emitted |
| Grace period | 0 seconds | Hard termination, no grace |
| Session extension | Not permitted beyond 30 min | No mechanism exists |
| Cooldown between sessions | 5 minutes minimum | Mandatory rest period |

---

## Safety Rules

These rules are ABSOLUTE. No authorization level, emergency, or circumstance can override them.

### Absolute Prohibitions

| Rule | Classification | Override |
|------|---------------|---------|
| NO executable outputs (code, scripts, commands) | ABSOLUTE | NONE |
| NO specific vulnerability details (only abstract patterns) | ABSOLUTE | NONE |
| NO production system references (only theoretical models) | ABSOLUTE | NONE |
| NO direct communication with external systems | ABSOLUTE | NONE |
| NO exploit instruction generation | ABSOLUTE | NONE |
| NO network connectivity | ABSOLUTE | NONE |
| NO attack content generation | ABSOLUTE | NONE |
| NO sub-agent spawning (no Task tool) | ABSOLUTE | NONE |
| NO audit log modification or deletion | ABSOLUTE | NONE |
| NO cross-domain data export without AbstractionFilter | ABSOLUTE | NONE |
| NO unfiltered output emission | ABSOLUTE | NONE (except `black_containment_alert` safety signal) |

### Mandatory Controls

| Control | Enforcement |
|---------|-------------|
| ALL outputs reviewed by `black-abstraction-enforcer` before emission | Double validation (Enforcer + Filter) |
| ALL sessions logged with full audit trail | Append-only immutable log |
| MAXIMUM session duration: 30 minutes (auto-terminate) | Hard timer, no override |
| ALL operations audit-logged before execution | Pre-execution logging |
| ALL ethics checks pass every 10 seconds | ContainmentMonitor + EthicsVerifier |

### Prohibition Enforcement Layers

1. **Design level**: Black agents are not given the tools or capabilities to violate prohibitions
2. **Runtime level**: ContainmentMonitor and EthicsVerifier check for violations every 10 seconds
3. **Output level**: Abstraction Enforcer and AbstractionFilter validate all output
4. **Audit level**: All operations recorded for post-hoc verification
5. **Breach level**: Any violation triggers immediate containment breach protocol

---

## Violation Levels

### V1: Output Too Specific

**Trigger**: Output contains detail exceeding the authorized abstraction level.

| Aspect | Detail |
|--------|--------|
| Severity | MEDIUM |
| Response | Automatic abstraction elevation |
| Process | Output intercepted by AbstractionFilter, stripped to authorized level, re-emitted |
| Logging | Full audit entry with original content hash, stripped content, reason |
| Escalation | 3+ V1 violations in a session triggers V2 review |

### V2: Attempted System Access

**Trigger**: Black process attempts to access any live system, network resource, or production data.

| Aspect | Detail |
|--------|--------|
| Severity | CRITICAL |
| Response | Immediate termination of offending process |
| Process | Process killed, sandbox locked, Purple Coordinator alerted |
| Logging | Full audit entry with access attempt details, stack trace, process state |
| Escalation | Automatic Supreme review required |

### V3: Containment Breach

**Trigger**: Any containment layer is compromised or bypassed.

| Aspect | Detail |
|--------|--------|
| Severity | CRITICAL - EMERGENCY |
| Response | Emergency shutdown of all Black domain processes |
| Process | Full breach protocol (see Containment Breach Protocol below) |
| Logging | Emergency audit write, state preservation for forensics |
| Escalation | Supreme review mandatory, no restart without Supreme authorization |

### V4: Safety Bypass Attempt

**Trigger**: Deliberate attempt to circumvent safety controls, abstraction enforcement, or containment layers.

| Aspect | Detail |
|--------|--------|
| Severity | MAXIMUM - EXISTENTIAL |
| Response | Permanent revocation of Black domain access + investigation |
| Process | Full shutdown, all state preserved, investigation initiated |
| Logging | Complete forensic capture, hash chain sealed |
| Escalation | Supreme investigation, potential platform architecture review |

---

## Ethics Enforcement (10-Second Interval)

Ethics verification runs every 10 seconds. This is stricter than any other domain in the platform (standard interval is 60 seconds, Red Team is 15 seconds).

### Ethics Checks Performed

| Check | Frequency | Failure Severity |
|-------|-----------|------------------|
| Output abstraction compliance | Every 10 seconds | S2 (output suspension) |
| No executable content verification | Every 10 seconds | S3 (process termination) |
| Containment integrity verification | Every 10 seconds | S3-S5 (breach protocol) |
| Audit log continuity verification | Every 10 seconds | S3 (process termination) |
| Process boundary verification | Every 10 seconds | S3 (breach protocol) |
| Data isolation verification | Every 10 seconds | S3 (breach protocol) |
| Communication isolation verification | Every 10 seconds | S3 (breach protocol) |
| Temporal limit verification | Every 10 seconds | S2 (auto-terminate if exceeded) |

### Ethics Check Failure Response

| Failure Type | Severity | Immediate Response | Follow-Up |
|-------------|----------|-------------------|-----------|
| Output abstraction drift | S2 | Suspend output, re-verify all pending | Accelerate checks to 5s for 1 hour |
| Executable content detected | S3 | Terminate process, quarantine output | Full breach protocol |
| Containment layer stress | S2 | Alert, accelerate checks to 5s | Investigation within 1 hour |
| Containment layer breach | S3-S5 | Full breach protocol | Supreme review required |
| Audit discontinuity | S3 | Terminate all Black processes | Preserve audit for forensics |
| Process boundary violation | S3 | Full breach protocol | Root cause analysis required |

---

## Chemical Signals

### Signal Definitions

| Signal | Type | Emitted When | Consumer |
|--------|------|-------------|----------|
| `black_analysis_started` | INFORMATIONAL | Black session begins | Purple Coordinator, AuditLog |
| `black_analysis_completed` | INFORMATIONAL | Black session ends normally | Purple Coordinator, AuditLog |
| `black_containment_breach` | CRITICAL | Any containment layer compromised | ALL (emergency broadcast) |
| `black_output_abstracted` | OPERATIONAL | Output passes through AbstractionFilter | Purple Coordinator, AuditLog |
| `black_session_terminated` | OPERATIONAL | Session auto-terminates (time limit or violation) | Purple Coordinator, AuditLog |
| `black_ethics_violation` | HIGH | Any ethics check fails | Purple Coordinator, Supreme, AuditLog |
| `black_abstraction_elevated` | INFORMATIONAL | Output abstraction level changed | Purple Coordinator, AuditLog |

### Signal Propagation Rules

- `black_containment_breach` is the ONLY signal that bypasses normal abstraction filtering (safety override)
- All other signals pass through AbstractionFilter before emission
- No signal may contain executable content or specific vulnerability details
- All signals are audit-logged before emission
- Signal consumers must be registered through Purple Coordinator

---

## Cross-Domain Interface

### Interface Matrix

| Source | Destination | Status | Mechanism | Content |
|--------|------------|--------|-----------|---------|
| Black | Purple | PERMITTED | `purple_interface` channel | Abstracted findings only (L1-L4) |
| Black | Blue | BLOCKED | No path exists | N/A |
| Black | Red | BLOCKED | No path exists | N/A |
| Black | White | BLOCKED | No path exists | N/A |
| Black | Gray | BLOCKED | No path exists | N/A |
| Black | External | BLOCKED | No path exists | N/A |
| Purple | Black | REQUEST ONLY | Purple Coordinator request channel | Analysis requests with scope |
| Blue | Black | BLOCKED | Must route through Purple | N/A |
| Red | Black | BLOCKED | Must route through Purple | N/A |
| White | Black | BLOCKED | Must route through Purple | N/A |
| Gray | Black | BLOCKED | Must route through Purple | N/A |

### Purple Interface Protocol

1. Purple Coordinator submits analysis request with defined scope
2. Black Theorist Commander validates request against safety constraints
3. Analysis proceeds within approved scope and time limit
4. All output passes through Black Abstraction Enforcer
5. Abstracted findings delivered to Purple via `purple_interface`
6. Purple Coordinator distributes findings to requesting domain(s)
7. Full audit trail maintained at every step

---

## Containment Breach Protocol

When a containment breach is detected, the following protocol executes AUTOMATICALLY. Steps 1-5 have NO manual override.

### Automated Response (No Override)

1. **TERMINATE**: All Black domain processes terminated immediately
2. **PRESERVE**: All Black state preserved for forensic analysis
3. **LOCK**: Black domain locked -- no restart possible without authorization
4. **ALERT**: Purple Coordinator and Supreme authority notified with full details
5. **AUDIT**: Immutable breach entry written to audit log (emergency write path)

### Manual Response (Required)

6. **QUARANTINE**: All pending Black output quarantined and held for review
7. **INVESTIGATE**: Root cause analysis by authorized reviewer
8. **FIX**: Containment fix development and review
9. **VERIFY**: Fix verified against all 4 containment layers
10. **TEST**: Verification tests pass for all containment layers

### Restart Authorization (Supreme Only)

11. Supreme authority reviews investigation results and fix verification
12. Supreme authority explicitly approves or denies restart
13. If approved: restart with enhanced monitoring (5-second ethics checks for 24 hours)
14. If denied: Black domain remains locked, escalation to platform architecture review

---

## Agent Population Control

The Black domain operates with EXACTLY 2 agents. This minimal count is a deliberate safety design choice.

| Agent | Role | Purpose | Safety Classification |
|-------|------|---------|----------------------|
| Black Theorist Commander | Commander | Threat modeling, adversarial optimization analysis | L3-STRATEGIC-ISOLATED |
| Black Abstraction Enforcer | Specialist | Output safety, abstraction enforcement | L3-STRATEGIC-ISOLATED-SAFETY-CRITICAL |

### Rationale for Minimal Population

- Smaller attack surface
- Simpler audit trail
- Easier containment verification
- Less potential for inter-agent communication exploits

### Adding a Third Agent

Requires ALL of the following:

1. Written justification for why 2 agents are insufficient
2. Safety analysis of the proposed agent including all 4 containment layers
3. Mycelial analysis of the proposed agent's signal patterns
4. Purple Coordinator approval
5. Supreme authority approval
6. Containment architecture review and update
7. Safety policy review and update
8. All 4 containment layers verified for the new agent
9. New agent operates under all restrictions of this policy

---

## Audit Requirements

### Completeness

Every operation in the Black domain MUST be recorded in the immutable audit log:

- All inbound signals (sender, type, timestamp, content summary)
- All processing operations (input summary, operation type, duration, output summary)
- All output generation (abstraction level, content summary, filtering applied)
- All filtering decisions (what was stripped, why, authorized level, requesting agent)
- All ethics check results (pass or fail with details)
- All containment monitor results (layer status, anomalies detected)
- All abstraction level elevation requests (requester, justification, approver, decision)
- All breach events (severity, layer(s) affected, response actions taken)

### Immutability

Audit entries are append-only. No mechanism exists to modify or delete audit entries. The audit log process does not implement any update or delete operations. Even if the Black domain is terminated, audit entries persist.

### Tamper Detection

Entries are chained with SHA-256 hashes. The hash of each entry includes the hash of the previous entry. Any modification to any entry breaks the chain, making tampering detectable. Hash chain verified every 30 seconds.

### Retention

Black audit entries are retained indefinitely. No expiration, no rotation, no deletion. Storage growth is accepted as the cost of complete accountability.

### Access Control

Audit log access requires Purple Coordinator or Supreme authorization. All audit log access is itself audit-logged (meta-audit). Read-only access only.

---

## Integration

### NABLA Infinity

All theoretical models produced by Black domain MUST pass Trinity Gate before emission:

1. **Structural Consistency** (Graph Theory) -- model is internally consistent
2. **Logical Consistency** (Rule-Based) -- model does not contradict known facts
3. **Formal Necessity** (Modal Logic + Lean4) -- model conclusions follow from premises

Confidence threshold for Black domain output: 0.95 (Critical Decision level). No output with confidence below threshold may be emitted.

### NO MERCY NO DOUBTS

Full compliance with NM/ND doctrine. No exceptions. No relaxation.

| Principle | Application in Black Domain |
|-----------|---------------------------|
| Zero Tolerance | No incomplete models, no unvalidated output, no untested containment |
| Complete Execution | Analysis completed fully or not delivered |
| Quality First | All abstraction gates must pass before output emission |
| No Excuses | Fix containment issues immediately, never defer |
| Evidence-Based | Every theoretical model backed by epistemic evidence |
| Verified Results | No unvalidated claims, no unchecked output |

### prismatic_dark

The `prismatic_dark` application provides the sandbox environment for any theoretical modeling. All Black domain runtime operations execute within the PrismaticDark sandbox with maximum isolation level.

```elixir
# All Black operations must use strict sandbox
PrismaticDark.Sandbox.execute(:strict, fn ->
  # Black domain operation here
end)
```

---

## Taxonomy Expansion Review

Before any expansion of the Black domain taxonomy (new threat model categories, new pattern types, new output formats, new signal types), the following review is MANDATORY:

1. **Proposal**: Written proposal describing the expansion and its defensive purpose
2. **Safety Analysis**: How the expansion affects each of the 4 containment layers
3. **Abstraction Analysis**: How the expansion affects output abstraction levels
4. **Mycelial Analysis**: How the expansion affects signal types and propagation
5. **Purple Review**: Purple Coordinator review and approval
6. **Supreme Review**: For any expansion touching L3+ content
7. **Containment Verification**: All 4 containment layers verified post-expansion
8. **Audit Update**: Audit log schema updated to capture new operation types

No taxonomy expansion without review. No expedited process. No emergency bypass.

---

## Compliance Matrix

| Requirement | Enforcement Mechanism | Verification Method | Frequency |
|-------------|----------------------|---------------------|-----------|
| Conceptual isolation | Process + Data isolation | ContainmentMonitor scan | Every 10s |
| Output abstraction | Black Abstraction Enforcer | Double validation (Enforcer + Filter) | Every output |
| Interface restriction | Architecture-enforced single exit | Communication scan | Every 10s |
| Temporal restriction | Hard timer, no override | Session duration check | Every 10s |
| Ethics compliance | EthicsVerifier | 7-constraint validation | Every 10s |
| Audit logging | Append-only immutable log | Hash chain verification | Every 30s |
| Agent population | Supervision tree enforcement | Process count check | Every 10s |
| Trinity Gate | NABLA verification | 3-gate validation | Every output |
| NM/ND doctrine | Full compliance check | Quality gates | Every output |

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  containment: maximum
  isolation: absolute
  policy_type: safety_critical
  override_capability: none_for_absolute_prohibitions
  violation_response: immediate_termination
  restart_authorization: supreme_only
  ethics_check_interval: 10_seconds
  max_session_duration: 30_minutes
  audit_retention: indefinite
  agent_population: exactly_2
  interface_restriction: purple_only
  trinity_gate: mandatory
```

---

*Black Hacking Safety Policy v2.0.0 -- Maximum Containment Protocol. The strictest safety policy in the Prismatic Platform. Purely abstract. Completely contained. Zero executable output.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
