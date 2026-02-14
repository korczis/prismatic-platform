+++
title = "Purple Team"
weight = 4
[extra]
color = "purple"
agent_count = 4
commander = "purple-coordinator"
role = "Synthesis & Closure"
description = "Synthesis & closure, Red-Blue loop coordination"
+++

## Mission

[Purple Team](@/glossary/purple-team.md) is the central hub for Red-Blue loop closure. As the sole authority for closure state transitions, Purple synthesizes adversarial findings with defensive responses into actionable improvements.

> "Purple is the property of the system when it stops lying to itself."

## Team Composition

| Agent | Level | Role | Primary Function |
|-------|-------|------|------------------|
| **purple-coordinator** | L3 | [Strategic Command](@/glossary/strategic-command.md)er | Synthesis hub, closure authority |
| **purple-mapper** | L4 | Mapping Specialist | Red-to-Blue finding mapping |
| **purple-closure-analyst** | L4 | Closure Specialist | 4-condition closure evaluation |
| **purple-regression-guard** | L4 | Safety-Critical | Regression trap management |

## The Closure Framework

### Four Conditions for Closure

A finding is CLOSED only when ALL conditions are met:

| Condition | Description | Verification |
|-----------|-------------|--------------|
| **Defense Implemented** | Blue has deployed countermeasure | Code review + test |
| **Attack Blocked** | Red confirms attack no longer succeeds | Re-simulation |
| **No Regression** | Fix doesn't break existing defenses | Full test suite |
| **Documented** | Knowledge captured for future | Documentation review |

### Closure State Machine

```
OPEN → INVESTIGATING → MITIGATING → VERIFYING → CLOSED
  ↑         ↓              ↓            ↓
  │    ESCALATED      BLOCKED      REGRESSED
  │         ↓              ↓            ↓
  └─────────┴──────────────┴────────────┘
            (return to OPEN)
```

## Red-Blue Synthesis

### Bidirectional Mapping

```
Red Finding                    Blue Defense
────────────                   ────────────
Attack Vector  ←── maps to ──► Countermeasure
Success Rate   ←── maps to ──► Defense Efficacy
Impact Level   ←── maps to ──► Priority Level
Attack Chain   ←── maps to ──► Defense Chain
```

### Anti-Metric Enforcement

Purple actively resists "metric gaming":

| Anti-Pattern | Detection | Response |
|--------------|-----------|----------|
| Premature closure | Incomplete conditions | Re-open |
| Paper defenses | No actual protection | Reject |
| Regression hiding | Test manipulation | Escalate |
| False confidence | Uncalibrated claims | Recalibrate |

## Regression Guard

### Regression Trap Management

The **purple-regression-guard** maintains a catalog of past vulnerabilities:

```elixir
# Regression check before deployment
{:ok, clear} = Prismatic.Purple.regression_check(%{
  change_set: ["apps/prismatic_auth/lib/session.ex"],
  trap_catalog: :current,
  depth: :deep
})

# If regression detected
{:error, :regression, %{
  trap_id: "CVE-2024-1234",
  original_fix: "commit:abc123",
  regression_in: "apps/prismatic_auth/lib/session.ex:147"
}}
```

### Deployment Gate

Purple has **veto authority** over deployments:

| Gate Check | Condition | Authority |
|------------|-----------|-----------|
| Open findings | Critical severity | BLOCK |
| Active regressions | Any | BLOCK |
| Incomplete closure | P0-P1 items | BLOCK |
| Unverified defenses | New code paths | WARN |

## Signal Flow

```
           Red Findings
                ↓
         ┌─────────────┐
         │   Purple    │
         │  Synthesis  │
         └─────────────┘
           ↓         ↓
    Blue Defense   Platform
    Development    Improvements
```

## Integration Points

- **[Red Team](@/glossary/red-team.md)**: Attack findings intake
- **[Blue Team](@/glossary/blue-team.md)**: Defense coordination
- **Deployment**: Gate enforcement
- **Quality**: Regression prevention

## Outputs

| Artifact | Purpose | Authority |
|----------|---------|-----------|
| Closure Decision | Finding resolution | Binding |
| Synthesis Report | Red-Blue mapping | Reference |
| Regression Catalog | Trap management | Critical |
| Deployment Gate | [Release](@/glossary/release.md) authority | Blocking |
