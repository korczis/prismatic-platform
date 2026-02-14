+++
title = "Gray Team"
weight = 1
[extra]
color = "gray"
agent_count = 3
commander = "gray-explorer-commander"
role = "Boundary Exploration"
description = "Boundary exploration, edge case discovery, affordance drift detection"
+++

## Mission

[Gray Team](@/glossary/gray-team.md) operates at the boundary between defined and undefined system behavior. Through systematic exploration of specification gaps, edge cases, and affordance drift, Gray surfaces ambiguity without resolving it - providing raw material for Red/Blue/Purple synthesis.

## Team Composition

| Agent | Level | Role | Primary Function |
|-------|-------|------|------------------|
| **gray-explorer-commander** | L3 | [Strategic Command](@/glossary/strategic-command.md)er | Orchestrates Gray campaigns, routes findings |
| **gray-edge-finder** | L4 | Boundary Specialist | Boundary value analysis, spec gap identification |
| **gray-escalation-guard** | L4 | Safety-Critical | Prevents Gray-to-Black escalation |

## Operational Principles

### Read-Only Exploration

All Gray operations enforce **zero state changes**:

- No writes to production systems
- No configuration modifications
- No resource allocations
- Pure observation and documentation

### Exploration Domains

| Domain | Focus | Output |
|--------|-------|--------|
| **Specification Gaps** | Undefined behavior in docs | Gap inventory |
| **Edge Cases** | Boundary conditions, limits | Test candidates |
| **Affordance Drift** | Unintended use patterns | Risk assessment |
| **Implicit Assumptions** | Undocumented dependencies | Assumption log |

## Methodology

### Boundary Value Analysis

```
Input Space → Boundary ID → Test Generation → Anomaly Detection
     ↓            ↓              ↓                 ↓
  Domain      Min/Max        Property           Unexpected
  Definition  Transitions    Tests              Behaviors
              Null/Empty
              Type Limits
```

### Specification Gap Discovery

1. **Documentation Audit**: Compare stated vs actual behavior
2. **Interface Analysis**: Examine public API contracts
3. **State Machine Mapping**: Identify unstated transitions
4. **Error Condition Enumeration**: Catalog failure modes

## Signal Flow

```
Gray Findings
    ├──→ Red Team (adversarial scenarios)
    ├──→ Blue Team (defensive gaps)
    └──→ Purple Team (synthesis candidates)
```

## Safety Protocols

### Escalation Guard

The **gray-escalation-guard** agent has override authority to halt any Gray operation that:

- Approaches [Black Team](@/glossary/black-team.md) territory (theoretical weaponization)
- Risks state modification
- Exceeds exploration scope
- Touches production data

### Audit Requirements

Every Gray operation produces:

- Timestamped activity log
- Scope boundary certificate
- Escalation decision trace
- Handoff documentation

## Integration Points

- **[Red Team](@/glossary/red-team.md)**: Gray findings seed adversarial scenarios
- **[Blue Team](@/glossary/blue-team.md)**: Defensive gap analysis
- **[Purple Team](@/glossary/purple-team.md)**: Boundary definition refinement
- **[White Team](@/glossary/white-team.md)**: Edge case [formal verification](@/glossary/formal-verification.md)

## Outputs

| Artifact | Purpose | Consumers |
|----------|---------|-----------|
| Gap Inventory | Specification holes | Purple, White |
| Edge Case Catalog | Boundary conditions | Red, Test Generators |
| Drift Report | Affordance changes | Blue, Security |
| Assumption Log | Hidden dependencies | Architecture |
