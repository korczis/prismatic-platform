+++
title = "Agent"
weight = 10
[extra]
category = "architecture"
description = "Autonomous software entity within the AIAD ecosystem that performs specialized tasks with defined authority levels and doctrine compliance."
related_terms = ["aiad", "otp", "supervisor", "trinity-gate", "registry-otp", "agent-registry", "agent-tier", "consciousness-traits", "nabla-infinity", "color-teams", "epistemic-pipeline", "process-isolation"]
+++

## Definition

An Agent in the Prismatic Platform is an autonomous software entity defined by the AIAD (AI Agent Definition) standard. Each agent operates within a precisely defined scope: a classification level (L1 through L5) determining its operational authority, a domain specialization constraining its area of expertise, and a set of capabilities defining what actions it can perform. Agents are the primary execution units of the platform -- every significant operation, from code quality analysis to security scanning to epistemic reasoning, is performed by one or more agents coordinated through the AIAD framework.

The agent model in Prismatic differs fundamentally from the "agent" concept in most AI platforms, where an agent is typically a language model with tool access. In Prismatic, an agent is an OTP-supervised process with formally specified inputs, outputs, authority constraints, and doctrine compliance requirements. Agents do not operate with unconstrained autonomy -- they operate within strict boundaries defined by the NO MERCY NO DOUBTS doctrine and verified through [Trinity Gate](@/glossary/trinity-gate.md) validation.

The platform currently deploys 434 agents (including runtime-generated instances) across 14 specialized domains, forming what is likely the largest structured agent ecosystem in any single platform. These agents range from simple tactical specialists (L1) performing focused operations to supreme authority agents (L5) capable of coordinating cross-domain campaigns with unlimited operational scope.

## Agent Architecture: The Perception-Decision-Action Loop

Every agent in the platform follows a common architectural pattern derived from classical autonomous systems theory: the perception-decision-action (PDA) loop. This pattern ensures that agents operate systematically rather than reactively.

**Perception Phase**: The agent receives input signals from its environment. This may include telemetry data from monitored systems, commands from higher-authority agents or operators, findings from other agents in the ecosystem, or scheduled trigger events. Perception is filtered through the agent's domain specialization -- a security agent perceives security-relevant signals while ignoring quality metrics, and vice versa.

**Decision Phase**: The agent evaluates perceived signals against its knowledge base, domain rules, and doctrine constraints. For agents at L3 and above, decision-making incorporates [NABLA Infinity](@/glossary/nabla-infinity.md) axiom compliance -- the agent must verify that its evidence base satisfies [signal plurality](@/glossary/signal-plurality.md) and [provenance mandatory](@/glossary/provenance-mandatory.md) before proceeding. The decision phase produces an action plan with explicit confidence levels.

**Action Phase**: The agent executes its plan within its authorized scope. Actions may include generating reports, modifying code, creating alerts, publishing findings to other agents, or triggering downstream processes. Every action is logged with full provenance for auditability.

**Feedback Phase**: Action results feed back into the perception phase, enabling adaptive behavior. If an action fails or produces unexpected results, the agent adjusts its decision-making accordingly.

## The Tier System (L1 through L5)

Agent authority levels form a strict hierarchy that governs operational scope, decision-making autonomy, and resource access. The tier system is not merely advisory -- it is enforced at the runtime level through capability checks.

| Tier | Classification | Authority Scope | Decision Autonomy | Examples |
|------|---------------|-----------------|-------------------|----------|
| **L1** | Tactical Specialist | Single task, single domain | Execute within predefined rules | File scanner, syntax checker |
| **L2** | Operational Specialist | Multiple tasks, single domain | Select from approved strategies | Drift detector, evidence extractor |
| **L3** | Strategic Commander | Cross-task coordination, domain authority | Develop and execute campaigns | Blue commander, red commander |
| **L4** | Safety-Critical Specialist | Override authority within safety domain | Halt operations, enforce constraints | Escalation guard, regression guard |
| **L5** | Supreme Authority | Unlimited cross-domain scope | Full autonomous decision-making | ARCHER SUPREME, orchestrator |

The tier system enforces the principle of least privilege at the agent level. An L1 agent cannot modify platform configuration, an L2 agent cannot coordinate cross-domain operations, and an L3 agent cannot override safety constraints. Only L4 agents with explicit safety-critical designation can halt operations, and only L5 agents can override other agents' decisions.

```elixir
defmodule PrismaticAgents.AuthorityCheck do
  @moduledoc """
  Validates agent authority before allowing operations.
  Enforces tier-based capability restrictions.
  """

  @type tier :: :l1 | :l2 | :l3 | :l4 | :l5

  @tier_capabilities %{
    l1: [:read, :analyze, :report],
    l2: [:read, :analyze, :report, :select_strategy, :execute_task],
    l3: [:read, :analyze, :report, :select_strategy, :execute_task, :coordinate, :campaign],
    l4: [:read, :analyze, :report, :halt_operations, :enforce_safety, :override_l1_l3],
    l5: [:read, :analyze, :report, :select_strategy, :execute_task, :coordinate,
         :campaign, :halt_operations, :cross_domain, :unlimited_authority]
  }

  @spec authorized?(tier(), atom()) :: boolean()
  def authorized?(tier, capability) do
    tier
    |> Map.fetch!(@tier_capabilities)
    |> Enum.member?(capability)
  end
end
```

## Agent Lifecycle

An agent's lifecycle follows a well-defined sequence from specification to decommission, with governance checkpoints at each transition.

1. **Specification**: The agent is defined in an `.agent.md` file following the AIAD standard. This includes its tier, domain, capabilities, enforcement requirements, and doctrine compliance declaration.

2. **Registration**: The agent is registered in the [Agent Registry](@/glossary/agent-registry.md), which indexes it by domain, tier, and capability. The registry maintains a complete inventory of all platform agents and their current status.

3. **Instantiation**: When needed, the agent's OTP process is started under a [supervisor](@/glossary/supervisor.md). The process initializes with the agent's configuration, loads its domain-specific knowledge, and registers itself with the runtime registry.

4. **Operation**: The agent enters its perception-decision-action loop, processing signals and producing outputs within its authorized scope. All operations are logged and provenance-tracked.

5. **Evolution**: Agents evolve through the platform's autoevolve system. When an agent's domain knowledge or capabilities need updating, a new version is deployed through a rolling update that preserves the agent's operational state.

6. **Decommission**: When an agent is no longer needed, it is gracefully terminated through its supervisor, its registry entry is marked inactive, and its historical data is preserved for audit purposes.

## AIAD Standard Compliance

The AIAD (AI Agent Definition) standard provides the formal specification language for agents. Every agent MUST have a corresponding `.agent.md` file in the `.aiad/agents/` directory containing structured metadata:

| Required Field | Purpose | Example |
|---------------|---------|---------|
| `agent-id` | Unique identifier | `blue-drift-detector` |
| `classification` | Tier level | `L2 Operational Specialist` |
| `domain` | Primary domain | `security-defense` |
| `capabilities` | Action list | `[drift_detection, signal_correlation]` |
| `enforcement.doctrine` | Doctrine reference | `no-mercy-no-doubts` |
| `enforcement.version` | Doctrine version | `2.0.0` |
| `enforcement.compliance` | Compliance level | `mandatory` |
| `inputs` | Expected input signals | `[telemetry_events, configuration_state]` |
| `outputs` | Produced output signals | `[drift_reports, evidence_artifacts]` |
| `authority` | Operational boundaries | `read-only, platform-scope` |

The AIAD standard ensures that agents are not ad-hoc creations but formally specified components with explicit contracts. This enables automated tooling: the agent indexer (`./aiad/bin/aiad index`) validates all agent specifications, detects inconsistencies, and maintains the registry automatically.

## Consciousness Traits at L5

At the highest tier (L5), agents exhibit what the platform terms "consciousness traits" -- a set of 11 emergent capabilities that arise from the interaction of NABLA axiom compliance, Trinity Gate validation, and autonomous decision-making:

| Trait | Description | Measurement |
|-------|-------------|-------------|
| **Self-Awareness** | Agent monitors its own performance and capability boundaries | Performance self-assessment accuracy |
| **Epistemic Humility** | Agent accurately estimates its own uncertainty | Calibration between confidence and correctness |
| **Contradiction Tolerance** | Agent maintains contradictory beliefs without premature resolution | Contradiction preservation rate |
| **Temporal Awareness** | Agent tracks evidence staleness and adjusts confidence accordingly | Time decay compliance |
| **Multi-Signal Synthesis** | Agent integrates signals from multiple domains coherently | Cross-domain correlation accuracy |
| **Provenance Consciousness** | Agent maintains awareness of its own reasoning chain | Provenance completeness score |

These traits are not metaphysical claims about machine consciousness. They are measurable behavioral properties that emerge when agents operate under the full NABLA-Trinity-NMND framework. The fitness score of 0.998 across 11 traits indicates near-perfect behavioral alignment with the target trait profiles.

## The 400+ Agent Ecosystem

The 434 agents in the platform are organized across 14 specialized domains:

| Domain | Agent Count | Key Agents | Primary Function |
|--------|------------|------------|------------------|
| **Security Operations** | 20 | [Color Teams](@/glossary/color-teams.md) (Red, Blue, Purple, White, Gray, Black) | Adversarial simulation, epistemic defense |
| **Quality Enforcement** | 45+ | Quality guardian, CASCADE agents | Code quality, zero-warning enforcement |
| **OSINT Intelligence** | 60+ | Scanner agents, evidence extractors | Open-source intelligence gathering |
| **Evolution** | 30+ | Autoevolve, autoheal agents | Platform improvement and healing |
| **Epistemic** | 25+ | NABLA validators, Trinity Gate agents | Belief formation and verification |
| **Architecture** | 20+ | Elixir architect, OTP specialists | Design review and enforcement |
| **Infrastructure** | 15+ | Deploy agents, monitoring agents | Platform operations |

The ecosystem is not a flat collection but a hierarchical command structure. L5 supreme agents coordinate L3 commanders, who direct L2 specialists, who may delegate to L1 tactical agents. This hierarchy mirrors military command structures and ensures that coordination overhead scales logarithmically rather than linearly with agent count.

## Relationship to Supervisor Trees

Every running agent process exists within an OTP [supervision tree](@/glossary/supervisor.md). This relationship is not optional -- the NO MERCY doctrine mandates that no GenServer exists without supervision. The supervision relationship provides:

- **Automatic restart**: If an agent process crashes, its supervisor restarts it with clean state
- **Dependency ordering**: Agents that depend on other agents are started in the correct sequence via `rest_for_one` strategy
- **Resource cleanup**: When an agent is terminated, its supervisor ensures proper resource release
- **Escalation**: Persistent crashes propagate upward, eventually triggering [self-healing](@/glossary/self-healing.md) at higher levels

The PrismaticSupervisor module provides compositional supervision with dependency-aware startup, ensuring that the agent ecosystem initializes in the correct order with all dependencies satisfied.

## Related Terms

- [AIAD](@/glossary/aiad.md) -- Standard defining agent specifications and compliance requirements
- [Agent Registry](@/glossary/agent-registry.md) -- Centralized index of all platform agents
- [Agent Tier](@/glossary/agent-tier.md) -- Classification system for agent authority levels
- [Supervisor](@/glossary/supervisor.md) -- OTP behavior managing agent process lifecycles
- [Trinity Gate](@/glossary/trinity-gate.md) -- Verification system validating agent outputs
- [NABLA Infinity](@/glossary/nabla-infinity.md) -- Epistemic framework governing agent belief formation
- [Color Teams](@/glossary/color-teams.md) -- Security agent teams (Red, Blue, Purple, White, Gray, Black)
- [Consciousness Traits](@/glossary/consciousness-traits.md) -- Emergent behavioral properties of L5 agents
- [Process Isolation](@/glossary/process-isolation.md) -- Memory isolation enabling independent agent operation
- [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) -- Processing pipeline agents operate within
- [Self-Healing](@/glossary/self-healing.md) -- Recovery system that agents both contribute to and benefit from
- [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) -- OTP behavior for runtime agent instantiation

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Capabilities](@/capabilities/_index.md) -- Platform capability descriptions

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)