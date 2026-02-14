+++
title = "Red Team"
weight = 2
[extra]
color = "red"
agent_count = 4
commander = "red-commander"
role = "Adversarial Simulation"
description = "Adversarial simulation, epistemic attacks, threat modeling"
+++

## Mission

[Red Team](@/glossary/red-team.md) simulates adversarial attacks against Prismatic's epistemic framework. Through controlled adversarial simulation using five attack primitives, Red identifies vulnerabilities before real attackers can exploit them.

**IMPORTANT**: All Red Team operations are sandboxed simulations with synthetic data only. No real attacks, no production access, no malicious capability development.

## Team Composition

| Agent | Level | Role | Primary Function |
|-------|-------|------|------------------|
| **red-commander** | L3 | [Strategic Command](@/glossary/strategic-command.md)er | Orchestrates adversarial scenarios |
| **red-epistemic-attacker** | L2 | Attack Specialist | Truth distortion, source poisoning simulation |
| **red-drift-inducer** | L2 | Drift Specialist | Sub-threshold drift, cascade analysis |
| **red-scenario-generator** | L2 | Scenario Builder | Multi-technique composition |

## Attack Primitives

### The Five Epistemic Attack Types

| Primitive | Mechanism | Detection Method |
|-----------|-----------|------------------|
| **Truth Distortion** | Inject false information | Source correlation, [Trinity Gate](@/glossary/trinity-gate.md) |
| **Confidence Manipulation** | Inflate/deflate certainty | Calibration monitoring |
| **Signal Poisoning** | Corrupt input streams | [Signal plurality](@/glossary/signal-plurality.md) enforcement |
| **Drift Induction** | Gradual belief shift | Baseline comparison |
| **Salience Hijacking** | Attention misdirection | Coverage analysis |

### Simulation Framework

```
Scenario Design → Sandbox Setup → Attack Execution → Impact Analysis
       ↓              ↓                ↓                  ↓
  Threat Model    Synthetic Data    Controlled Run    Vulnerability
  Attack Plan     Isolated Env      Monitoring        Assessment
  Success Criteria No Prod Access   Logging          Defense Gaps
```

## Scenario Taxonomy

Red Team maintains a **329-entry attack scenario taxonomy**:

| Category | Scenarios | Risk Level |
|----------|-----------|------------|
| Information Manipulation | 78 | Medium-High |
| Confidence Attacks | 52 | High |
| Source Spoofing | 61 | High |
| Gradual Drift | 45 | Medium |
| Attention Manipulation | 38 | Medium |
| Multi-Vector Composite | 55 | Critical |

## Safety Protocols

### Sandbox Isolation

- **Network**: Zero external connectivity
- **Data**: Synthetic data only, no PII
- **State**: Ephemeral, destroyed after run
- **Logging**: Full [audit trail](@/glossary/audit-trail.md)

### Ethics Enforcement

Automated checks every 10-15 seconds:

- Scope boundary verification
- Data classification check
- Impact assessment
- Escalation trigger evaluation

### Forbidden Activities

| Activity | Status | Reason |
|----------|--------|--------|
| Real production attacks | FORBIDDEN | Unauthorized access |
| Actual data manipulation | FORBIDDEN | Data integrity |
| Capability development | FORBIDDEN | Weaponization risk |
| External network access | FORBIDDEN | Containment |
| Persistent state | FORBIDDEN | Evidence preservation |

## Signal Flow

```
Red Findings
    ├──→ Purple Team (synthesis)
    ├──→ Blue Team (defense development)
    └──→ White Team (formal verification)
```

## Integration Points

- **[Gray Team](@/glossary/gray-team.md)**: Receives boundary exploration findings
- **[Blue Team](@/glossary/blue-team.md)**: Attack scenarios drive defense
- **[Purple Team](@/glossary/purple-team.md)**: Red-Blue loop closure
- **[Black Team](@/glossary/black-team.md)**: Theoretical consultation (ISOLATED)

## Outputs

| Artifact | Purpose | Classification |
|----------|---------|----------------|
| Vulnerability Report | Security gaps | Internal Only |
| Attack Scenario Log | Simulation results | Internal Only |
| Defense Recommendations | Blue Team handoff | Internal Only |
| Risk Assessment | Impact analysis | Internal Only |
