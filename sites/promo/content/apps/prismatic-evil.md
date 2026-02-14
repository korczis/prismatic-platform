+++
title = "Prismatic Evil"
weight = 42
[extra]
category = "Security"
files = 30
description = "Adversarial red-team simulation and malicious pattern analysis"
status = "Active"
+++

## Overview

Prismatic Evil implements adversarial red-team simulation capabilities within the Prismatic Platform, modeling malicious actor behaviors and attack patterns in a strictly sandboxed environment to identify system vulnerabilities before they can be exploited. The application operates under the platform's [Color Teams](@/capabilities/color-teams.md) security architecture, serving as the computational engine for Red Team scenario execution with comprehensive [audit trail](@/glossary/audit-trail.md) logging and evidence-based [threat intelligence](@/glossary/threat-intelligence.md) assessment.

All adversarial simulations execute within the Prismatic Dark sandbox, ensuring complete [process isolation](@/glossary/process-isolation.md) from production systems. The [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) enforces strict resource boundaries, preventing any simulation from accessing network resources, production databases, or real user data. Every attack scenario produces structured findings that feed into the Purple Team synthesis loop, where adversarial discoveries are matched against Blue Team defensive capabilities to identify coverage gaps.

Prismatic Evil implements the five epistemic attack primitives defined by the platform's security taxonomy: truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking. Each primitive is modeled as a composable [behaviour](@/glossary/behaviour.md) that scenario generators combine into multi-step attack chains, enabling simulation of sophisticated adversary tactics while maintaining full auditability through the [NABLA epistemic framework](@/glossary/nabla-infinity.md).

## Architecture

```
Scenario Generator ──> Attack Composer ──> Sandbox Executor ──> Finding Collector
       │                     │                    │                    │
  Taxonomy (329)        Primitive Chain       Dark Sandbox        Evidence Store
  Complexity Config     Multi-Step Plan      Process Isolation    MITRE Mapping
       │                     │                    │                    │
       └─────────────────────┴────────────────────┴────────────────────┘
                                     │
                              Audit Logger ──> Immutable Trail
                                     │
                              Purple Team ──> Red-Blue Loop Closure
```

All simulation logic follows [pure function](@/glossary/pure-function.md) principles. Attack primitives are deterministic transformations that produce structured output artifacts without modifying any external state. Side effects (sandbox provisioning, audit emission) occur only at the supervision boundary.

## Key Features

### Attack Pattern Library
- Comprehensive catalog of 329 adversarial patterns including social engineering vectors, privilege escalation chains, and data exfiltration simulations
- MITRE ATT&CK framework mapping for every pattern, enabling standardized classification and reporting
- Pattern versioning with effectiveness tracking across simulation iterations

### Red-Team Scenario Execution
- Multi-step attack scenario composition from atomic primitives with configurable complexity and persistence levels
- Temporal attack modeling simulating slow-and-low adversary tactics that evade threshold-based detection
- Automated scenario generation from [vulnerability assessment](@/glossary/vulnerability-assessment.md) findings and [OSINT](@/glossary/osint.md) intelligence

### Vulnerability Discovery
- Automated mapping of discovered weaknesses to standardized vulnerability taxonomies
- [Confidence scoring](@/glossary/confidence-scoring.md) on findings with [Trinity Gate](@/glossary/trinity-gate.md) validation before reporting
- False positive reduction through multi-primitive confirmation and [property-based testing](@/glossary/property-based-testing.md)

### Sandbox Enforcement
- Strict [process isolation](@/glossary/process-isolation.md) ensuring all adversarial simulations operate within controlled boundaries
- Resource consumption limits with [circuit breaker](@/glossary/circuit-breaker.md) patterns preventing runaway simulations
- Zero network access policy enforced at the [BEAM](@/glossary/beam.md) runtime level

## Usage

```elixir
# Execute a red-team scenario
{:ok, result} = PrismaticEvil.run_scenario(:privilege_escalation,
  target: :auth_boundary,
  complexity: :advanced,
  persistence: :multi_step
)
# => %{findings: [...], mitre_mapping: ["T1548", "T1068"], confidence: 0.91}

# Generate scenarios from vulnerability data
{:ok, scenarios} = PrismaticEvil.generate_scenarios(vulnerability_report)

# List available attack primitives
{:ok, primitives} = PrismaticEvil.list_primitives(category: :epistemic)
```

## Integration Points

- **[Prismatic Dark](@/apps/prismatic-dark.md)** -- Adversarial testing sandbox providing isolated execution environment
- **[Prismatic Annihilation](@/apps/prismatic-annihilation.md)** -- Destructive testing patterns for system hardening validation
- **[Prismatic Auth](@/apps/prismatic-auth.md)** -- Authentication boundary testing and privilege escalation simulation targets
- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Detection rule validation against simulated attack patterns

## Related Components

- [Prismatic Safety](@/apps/prismatic-safety.md) -- Safety guardrails constraining adversarial simulation boundaries
- [Prismatic Compliance](@/apps/prismatic-compliance.md) -- [Compliance framework](@/glossary/compliance-framework.md) validation of security posture
- [Prismatic Web](@/apps/prismatic-web.md) -- [LiveView](@/glossary/liveview.md) dashboards for simulation result visualization

## Related Agents

- [Red Commander](@/agents/red-commander.md) -- Orchestrates adversarial simulation campaigns and routes findings
- [Penetration Testing Specialist](@/agents/penetration-testing-specialist.md) -- Specialized [penetration testing](@/glossary/penetration-testing.md) methodology coordination
- [Incident Response Specialist](@/agents/incident-response-specialist.md) -- Validates defensive response to simulated attacks

## Related Capabilities

- [Color Teams](@/capabilities/color-teams.md) -- Red-Blue-Purple adversarial-defensive security synthesis
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source evidence fusion for attack pattern analysis
- [Quality Gates](@/capabilities/quality-gates.md) -- Simulation quality enforcement and finding validation
