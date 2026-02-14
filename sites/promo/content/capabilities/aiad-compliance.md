+++
title = "AIAD Compliance"
weight = 7
[extra]
icon = "shield"
color = "purple"
description = "Autonomous Intelligence Agent Design standard compliance and enforcement framework"
+++

## Overview

[AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) Compliance ensures every agent in the Prismatic Platform ecosystem adheres to the standardized agent specification format. All 422 agents must pass AIAD validation before deployment. The standard governs agent structure, capability declarations, doctrine enforcement, integration contracts, and quality requirements -- creating a uniform ecosystem where agents can interoperate, be audited, and evolve autonomously.

AIAD is not merely a documentation standard. It is an enforceable contract system that binds agents to behavioral guarantees. An agent that declares specific capabilities in its AIAD specification is tested against those capabilities. An agent that declares [NM/ND](@/glossary/nm-nd.md) compliance has its outputs verified against No Mercy and No Doubts requirements. This contract-based approach transforms the agent ecosystem from a collection of independent tools into a verifiable, composable, and self-auditing intelligence infrastructure.

## Standard Components

### Agent Specification Format

Every AIAD agent is defined in a `.agent.md` file following a strict YAML-frontmatter schema:

| Component | Requirement | Enforcement | Description |
|-----------|-------------|-------------|-------------|
| `agent-spec` header | Version, name, authority level | MANDATORY | Unique identifier and version tracking |
| `classification` | [Agent tier](@/glossary/agent-tier.md) (L1-L4) | MANDATORY | Determines authority and capability scope |
| Doctrine enforcement | [NM/ND](@/glossary/nm-nd.md) compliance block | MANDATORY | Binds agent to quality doctrine |
| Capability matrix | Defined capabilities with [metrics](@/glossary/metrics.md) | MANDATORY | Testable capability declarations |
| Integration points | Connection to other agents | REQUIRED | Interoperability contracts |
| [Quality gates](@/glossary/quality-gates.md) | Validation criteria | REQUIRED | Acceptance testing criteria |
| Security classification | Access and isolation level | REQUIRED | Data handling and sandbox requirements |
| Telemetry events | Emitted [telemetry](@/glossary/telemetry.md) events | RECOMMENDED | Observability integration |

### Specification Example

```yaml
agent-spec:
  name: "blue-drift-detector"
  version: "2.1.0"
  classification: L2-Operational-Specialist
  domain: epistemic-defense
  authority: blue-commander

capabilities:
  - name: behavioral-drift-detection
    confidence: 0.92
    latency_p95_ms: 200
    test_coverage: 100%
  - name: configuration-drift-detection
    confidence: 0.95
    latency_p95_ms: 150
    test_coverage: 100%

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

integration:
  reports_to: blue-commander
  receives_from: [telemetry-aggregator, config-monitor]
  emits_to: [blue-signal-aggregator, purple-coordinator]

quality_gates:
  - all_tests_pass
  - zero_compilation_warnings
  - dialyzer_clean
  - credo_strict_pass
```

### Compliance Levels

| Level | Description | Requirements | Agent Count |
|-------|-------------|--------------|-------------|
| **Full** | Complete AIAD compliance | All components present and validated | 380+ |
| **Partial** | Core components present | Spec header + doctrine + capabilities | 40+ |
| **Non-Compliant** | Missing required components | BLOCKED from deployment | 0 (enforced) |

## Agent Registry

The [Agent Registry](@/glossary/agent-registry.md) maintains a live index of all AIAD-compliant agents. The registry is rebuilt automatically by the AIAD indexer and serves as the authoritative source for agent discovery, capability lookup, and compliance verification.

### Registry Structure

| Registry Field | Purpose | Query Support |
|---------------|---------|---------------|
| **Agent Name** | Unique identifier | Exact match, prefix search |
| **Domain** | Functional domain (OSINT, security, epistemic, etc.) | Domain filter |
| **Tier** | [Authority level](@/glossary/agent-tier.md) (L1-L4) | Tier filter |
| **Capabilities** | Declared capability list | Capability search |
| **Status** | Active, deprecated, experimental | Status filter |
| **Compliance** | AIAD compliance level | Compliance filter |

### Registry Operations

```bash
# Rebuild the full agent index
./.aiad/bin/aiad index

# Query agents by domain
./.aiad/bin/aiad list --domain=osint

# Verify single agent compliance
./.aiad/bin/aiad verify .aiad/agents/blue-drift-detector.agent.md
```

## Agent Tier System

The [AIAD tier system](@/glossary/agent-tier.md) defines escalating levels of authority and capability:

| Tier | Role | Authority | Example Agents |
|------|------|-----------|---------------|
| **L1 - Tactical** | Single-task execution | Limited to own domain | Data extractors, formatters |
| **L2 - Operational** | Multi-task coordination | Cross-agent communication | [Blue Team](@/glossary/blue-team.md) specialists, OSINT collectors |
| **L3 - Strategic** | Campaign orchestration | Command authority over L1-L2 | Team commanders, coordinators |
| **L4 - Specialist** | Deep domain expertise | Safety-critical override authority | Escalation guards, invariant provers |

### Tier Governance Rules

| Rule | Enforcement | Rationale |
|------|-------------|-----------|
| L1 cannot invoke L3 directly | HARD | Prevents authority bypass |
| L3 commands route through chain | HARD | Maintains command structure |
| L4 safety-critical overrides | HARD | Safety always takes precedence |
| Cross-domain requires L3+ | HARD | Domain isolation enforcement |

## Policy Enforcement

AIAD compliance is enforced through a hierarchy of [policies](@/glossary/compliance-framework.md):

### Doctrine Policies

| Policy | Scope | Enforcement |
|--------|-------|-------------|
| **No Mercy, No Doubts** | All agents | MANDATORY -- no exceptions |
| **Addiction Preservation** | Epistemic agents | MANDATORY for [NABLA](@/glossary/nabla-infinity.md)-integrated agents |
| **[Red Team](@/glossary/red-team.md) Safety** | Adversarial agents | MANDATORY -- sandbox isolation |
| **Elixir Best Practices** | All [Elixir](@/glossary/elixir.md) code | MANDATORY -- OTP-first patterns |

### Validation Pipeline

```
Agent Definition --> Schema Validation --> Doctrine Check --> Capability Verify --> Integration Test --> Deploy
       |                  |                    |                   |                    |
    .agent.md        YAML schema          NM/ND block        Metrics testable     Contract tests
                     validates             present             against spec         with peers
```

### Automated Compliance Checking

The platform performs continuous compliance verification:

| Check | Frequency | Failure Action |
|-------|-----------|----------------|
| **Schema validation** | On every agent file change | Block merge |
| **Doctrine block present** | Pre-commit hook | Block commit |
| **Capability metrics testable** | CI pipeline | Block deployment |
| **Integration contracts valid** | CI pipeline | Block deployment |
| **Cross-reference integrity** | Daily scan | Warning + auto-fix |

## Command Registry

Alongside agents, AIAD governs the platform's 210+ commands through the Command Registry:

| Command Component | Requirement | Description |
|-------------------|-------------|-------------|
| `command-spec` header | MANDATORY | Name, version, category |
| Input parameters | MANDATORY | Typed parameter definitions |
| Output specification | MANDATORY | Expected output format |
| Authority requirement | MANDATORY | Minimum agent tier required |
| Doctrine enforcement | MANDATORY | NM/ND compliance block |

```yaml
command-spec:
  name: "/investigate"
  version: "1.5.0"
  category: intelligence
  authority: L2-Operational
  input:
    - name: target
      type: string
      required: true
    - name: depth
      type: integer
      default: 3
  output:
    format: investigation-report
    schema: investigation-report-v2
```

## Coverage Statistics

| Metric | Count | Status |
|--------|-------|--------|
| **Total Agents** | 422 | All indexed |
| **Full AIAD Compliance** | 380+ | 90%+ |
| **Commands Registered** | 210+ | All documented |
| **Domains Covered** | 14 | Complete coverage |
| **Policies Active** | 25+ | All enforced |
| **Integration Tests** | 5,532 | Comprehensive |

## Integration

- [NO MERCY](@/capabilities/no-mercy.md) doctrine enforced on all agents
- [NO DOUBTS](@/capabilities/no-doubts.md) evidence requirements for all assessments
- [Trinity Gate](@/capabilities/trinity-gate.md) validation required for epistemic agents
- [NABLA Axioms](@/capabilities/nabla-axioms.md) compliance for all epistemic operations
- [Quality Gates](@/capabilities/quality-gates.md) validation in CI pipeline
- [Telemetry Integration](@/capabilities/telemetry-integration.md) for agent operation tracking
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) for compliance regression detection
- [Color Teams](@/capabilities/color-teams.md) organized under AIAD tier structure
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) for compliance dashboard
