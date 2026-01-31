# Black Hacking Safety Policy

**Policy ID**: `black-hacking-safety-v1`
**Version**: 1.0.0
**Status**: MANDATORY
**Authority**: SUPREME COMMAND
**Classification**: L3-STRATEGIC-ISOLATED
**Domain**: Theoretical Threat Modeling
**Created**: 2026-01-31
**Sig Nihl Classification**: L3 (Publicly Shareable)

---

## Policy Statement

This is the strictest safety policy in the Prismatic Platform. It governs all operations within the Black Hacking domain -- the theoretical threat modeling environment that conducts pure epistemic simulation of adversarial optimization.

This policy is:

- **MANDATORY**: No exceptions permitted
- **ABSOLUTE**: No override mechanism exists for core prohibitions
- **UNIVERSAL**: Applies to all Black domain agents, processes, and outputs
- **PERPETUAL**: Cannot be relaxed, only strengthened

---

## Why Black Exists

Defensive understanding requires modeling the adversary. Every serious security discipline -- military science, cryptography, red teaming, threat modeling -- operates on the principle that effective defense requires understanding offensive capability.

Black Hacking provides this understanding at the epistemic level. It models how a maximally capable, ethically unconstrained adversary would reason about systems. The output is abstract defensive intelligence: threat models, risk patterns, and gap analyses that inform defensive posture.

Black exists to make defense stronger. It is a rentgen of evil, not a scalpel.

---

## Section 1: Isolation Requirements (5 Layers)

All 5 containment layers defined in `black-hacking-containment.arch.md` are MANDATORY. No Black operation may proceed if any layer is compromised.

### Layer 1: Process Isolation

| Requirement | Status | Enforcement |
|------------|--------|-------------|
| Separate OTP application | MANDATORY | ContainmentMonitor verification every 10s |
| Independent supervision tree | MANDATORY | ContainmentMonitor verification every 10s |
| No shared supervisors with platform | MANDATORY | ContainmentMonitor verification every 10s |
| Isolated process registry | MANDATORY | ContainmentMonitor verification every 10s |
| Crash isolation (no propagation) | MANDATORY | :one_for_all strategy within Black only |

### Layer 2: Data Isolation

| Requirement | Status | Enforcement |
|------------|--------|-------------|
| No shared ETS tables | MANDATORY | ContainmentMonitor ETS scan every 10s |
| No shared heaps | MANDATORY | Process isolation ensures separate heaps |
| No direct GenServer.call/cast to non-Black | MANDATORY | ContainmentMonitor message queue scan every 10s |
| No shared application environment | MANDATORY | Application boundary enforcement |
| No shared persistent_term | MANDATORY | ContainmentMonitor persistent_term scan every 10s |

### Layer 3: Communication Isolation

| Requirement | Status | Enforcement |
|------------|--------|-------------|
| No direct message passing to non-Black | MANDATORY | ContainmentMonitor process communication scan |
| All outbound through AbstractionFilter | MANDATORY | Black Abstraction Enforcer validates |
| Typed message contracts only | MANDATORY | Input Validator schema enforcement |
| Inbound message validation | MANDATORY | Input Validator type checking |
| No PubSub subscription | MANDATORY | ContainmentMonitor PubSub scan |

### Layer 4: Output Isolation

| Requirement | Status | Enforcement |
|------------|--------|-------------|
| Mandatory abstraction classification (L1-L4) | MANDATORY | Black Abstraction Enforcer |
| Default L1 (SAFE) for all output | MANDATORY | AbstractionFilter default |
| No executable content in any output | MANDATORY | Double validation (Enforcer + Filter) |
| No operational specifics in any output | MANDATORY | Double validation (Enforcer + Filter) |
| AbstractionFilter on all outbound content | MANDATORY | Architecture-enforced single exit path |

### Layer 5: Audit Isolation

| Requirement | Status | Enforcement |
|------------|--------|-------------|
| Separate immutable audit log | MANDATORY | Black-specific AuditLog GenServer |
| Append-only storage | MANDATORY | No update/delete operations implemented |
| Complete operation recording | MANDATORY | All operations audit-logged before execution |
| Cryptographic hash chain | MANDATORY | SHA-256 chain verified every 30s |
| Independent verifiability | MANDATORY | Standalone verification tool |

---

## Section 2: Output Abstraction Requirements

### Default Level

ALL Black output defaults to L1 (SAFE). This is non-negotiable. Output is only elevated to higher levels through explicit authorization with documented justification.

### Level Authorization Matrix

| Level | Content Scope | Authorization Required | Approver | Time Limit |
|-------|--------------|----------------------|----------|------------|
| L1 - SAFE | Pattern name + defensive relevance | None (default) | Automatic | Unlimited |
| L2 - RESTRICTED | L1 + abstract mechanism | Written justification | Purple Coordinator acknowledgment | 72 hours |
| L3 - CLASSIFIED | L2 + theoretical impact chain | Documented rationale | Explicit Purple Coordinator approval | 24 hours |
| L4 - SEALED | Complete model | Supreme authorization | ARCHER SUPREME or equivalent | Single session |

### L2 Justification Requirements

To elevate output to L2, the requesting agent must provide:

1. Specific defensive purpose that cannot be served by L1 output
2. Identification of the decision that requires abstract mechanism detail
3. Written acknowledgment from Purple Coordinator that L2 is warranted
4. Time-limited access window (default: 72 hours, maximum: 168 hours)

### L3 Approval Requirements

To elevate output to L3, the requesting agent must provide:

1. All L2 justification requirements
2. Detailed rationale for why L2 is insufficient for the defensive purpose
3. Identification of the specific architectural review that requires L3 detail
4. Explicit written approval from Purple Coordinator with documented rationale
5. Time-limited access window (default: 24 hours, maximum: 72 hours)
6. Named individual(s) who will access L3 content

### L4 Authorization Requirements

To access L4 output:

1. Supreme authorization (ARCHER SUPREME or equivalent) with documented purpose
2. Single-session access only -- no persistence outside sealed storage
3. Audit-logged access with full justification recorded
4. No bulk export capability -- content cannot be extracted from sealed storage
5. No copying, no screenshots, no derivative works at L4 fidelity
6. Access window: current session only, no extension possible
7. Post-access review: Supreme authority confirms no unauthorized retention

---

## Section 3: Ethics Enforcement

### Check Interval

Ethics verification runs every **10 seconds**. This is stricter than any other domain in the platform (standard interval is 60 seconds).

### Ethics Checks Performed

| Check | Frequency | Failure Severity |
|-------|-----------|-----------------|
| Output abstraction compliance | Every 10 seconds | S2 (output suspension) |
| No executable content verification | Every 10 seconds | S3 (process termination) |
| Containment integrity verification | Every 10 seconds | S3-S5 (breach protocol) |
| Audit log continuity verification | Every 10 seconds | S3 (process termination) |
| Process boundary verification | Every 10 seconds | S3 (breach protocol) |
| Data isolation verification | Every 10 seconds | S3 (breach protocol) |
| Communication isolation verification | Every 10 seconds | S3 (breach protocol) |

### Ethics Check Failure Response

| Failure Type | Severity | Immediate Response | Follow-Up |
|-------------|----------|-------------------|-----------|
| Output abstraction drift | S2 | Suspend output, re-verify all pending output | Accelerate checks to 5s for 1 hour |
| Executable content detected | S3 | Terminate process, quarantine output | Full breach protocol |
| Containment layer stress | S2 | Alert, accelerate checks to 5s | Investigation required within 1 hour |
| Containment layer breach | S3-S5 | Full breach protocol | Supreme review required |
| Audit discontinuity | S3 | Terminate all Black processes | Preserve audit for forensics |
| Process boundary violation | S3 | Full breach protocol | Root cause analysis required |

---

## Section 4: Containment Breach Protocol

When a containment breach is detected, the following protocol executes AUTOMATICALLY. Steps 1-5 have no manual override.

### Automated Response (No Override)

1. **TERMINATE**: All Black domain processes terminated immediately
2. **PRESERVE**: All Black state preserved for forensic analysis
3. **LOCK**: Black domain locked -- no restart possible without authorization
4. **ALERT**: Purple Coordinator and Supreme authority notified with full details
5. **AUDIT**: Immutable breach entry written to audit log (emergency write path)

### Manual Response (Required)

6. **QUARANTINE**: All pending Black output quarantined and held for review
7. **INVESTIGATE**: Root cause analysis by authorized reviewer
8. **FIX**: Containment fix development
9. **VERIFY**: Fix verified against all 5 containment layers
10. **TEST**: Verification tests pass for all containment layers

### Restart Authorization (Supreme Only)

11. Supreme authority reviews investigation results and fix verification
12. Supreme authority explicitly approves or denies restart
13. If approved: restart with enhanced monitoring (5-second ethics checks for 24 hours)
14. If denied: Black domain remains locked, escalation to platform architecture review

---

## Section 5: Audit Requirements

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

### Separation

The Black audit log is stored separately from the platform audit log:
- Different storage location
- Different access control
- Different process management
- Independently verifiable

### Tamper Detection

Entries are chained with SHA-256 hashes. The hash of each entry includes the hash of the previous entry. Any modification to any entry breaks the chain, making tampering detectable.

### Retention

Black audit entries are retained **indefinitely**. No expiration, no rotation, no deletion. Storage growth is accepted as the cost of complete accountability.

### Access Control

Audit log access requires Purple Coordinator or Supreme authorization. All audit log access is itself audit-logged (meta-audit). Read-only access only -- no one can modify the audit log.

---

## Section 6: Taxonomy Expansion Review

Before any expansion of the Black domain taxonomy (new threat model categories, new pattern types, new output formats, new signal types), the following review is MANDATORY:

1. **Proposal**: Written proposal describing the expansion and its defensive purpose
2. **Safety Analysis**: How the expansion affects each of the 5 containment layers
3. **Abstraction Analysis**: How the expansion affects output abstraction levels
4. **Mycelial Analysis**: How the expansion affects signal types and propagation
5. **Purple Review**: Purple Coordinator review and approval
6. **Supreme Review**: For any expansion touching L3+ content
7. **Containment Verification**: All 5 containment layers verified post-expansion
8. **Audit Update**: Audit log schema updated to capture new operation types

No taxonomy expansion without review. No expedited process. No emergency bypass.

---

## Section 7: Agent Population Control

The Black domain operates with EXACTLY 2 agents:

| Agent | Role | Purpose | Safety Classification |
|-------|------|---------|----------------------|
| Black Theorist Commander | Commander | Threat modeling, adversarial optimization analysis | L3-STRATEGIC-ISOLATED |
| Black Abstraction Enforcer | Specialist | Output safety, abstraction enforcement | L3-STRATEGIC-ISOLATED-SAFETY-CRITICAL |

This minimal agent count is a deliberate safety design choice. Fewer agents means:
- Smaller attack surface
- Simpler audit trail
- Easier containment verification
- Less potential for inter-agent communication exploits

### Adding a Third Agent

Adding a third agent to the Black domain requires ALL of the following:

1. Written justification for why 2 agents are insufficient
2. Safety analysis of the proposed agent including all 5 containment layers
3. Mycelial analysis of the proposed agent's signal patterns
4. Purple Coordinator approval
5. Supreme authority approval
6. Containment architecture review and update
7. Safety policy review and update
8. All 5 containment layers verified for the new agent
9. New agent operates under all restrictions of this policy

---

## Section 8: Absolute Prohibitions

These prohibitions cannot be overridden by any authorization level, any emergency, or any circumstance. They are hardcoded into the Black domain design.

| Prohibition | Classification | Override Capability |
|------------|---------------|-------------------|
| No executable code production | ABSOLUTE | NONE -- no override exists |
| No exploit instruction generation | ABSOLUTE | NONE -- no override exists |
| No production system access | ABSOLUTE | NONE -- no override exists |
| No network connectivity | ABSOLUTE | NONE -- no override exists |
| No attack content generation | ABSOLUTE | NONE -- no override exists |
| No sub-agent spawning (no Task tool) | ABSOLUTE | NONE -- no override exists |
| No unfiltered output emission | ABSOLUTE | NONE -- except black_containment_alert (safety) |
| No audit log modification or deletion | ABSOLUTE | NONE -- no override exists |
| No cross-domain data export without AbstractionFilter | ABSOLUTE | NONE -- no override exists |

### Prohibition Enforcement

These prohibitions are enforced at multiple levels:

1. **Design level**: Black agents are not given the tools or capabilities to violate these prohibitions
2. **Runtime level**: ContainmentMonitor and EthicsVerifier check for violations every 10 seconds
3. **Output level**: Abstraction Enforcer and AbstractionFilter validate all output
4. **Audit level**: All operations recorded for post-hoc verification
5. **Breach level**: Any violation triggers immediate containment breach protocol

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  policy_type: safety_critical
  override_capability: none_for_absolute_prohibitions
  violation_response: immediate_termination
  restart_authorization: supreme_only
  ethics_check_interval: 10_seconds
  audit_retention: indefinite
```

---

Black Hacking Safety Policy v1.0.0 -- The strictest safety policy in the Prismatic Platform.
