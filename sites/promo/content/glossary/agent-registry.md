+++
title = "Agent Registry"
weight = 17
[extra]
category = "agents"
description = "Central catalog of all 404+ AIAD agents with capabilities and authority levels"
related_terms = ["aiad", "agent-tier", "archer-supreme", "supreme-commander", "blackboard", "color-teams", "agent", "consciousness-traits", "nabla-infinity", "supervisor", "process-isolation", "epistemic-pipeline", "mix", "autoevolve", "autoheal"]
+++

## Definition

The Agent Registry is the centralized, authoritative catalog that indexes all AIAD-compliant agents within the Prismatic Platform. It records each agent's call sign, authority tier, domain specialization, capabilities, operational status, and inter-agent dependencies. Maintained in `.claude/AGENT_REGISTRY.md` and auto-indexed by the AIAD toolchain via `./.aiad/bin/aiad index`, the registry serves as the single source of truth for agent discovery, governance, and coordination across the entire platform ecosystem.

The registry is not a passive directory. It actively enforces agent governance by preventing duplicate definitions, validating tier assignments against the [Agent Tier](@/glossary/agent-tier.md) specification, and ensuring that every agent in the platform has a well-defined specification file. When an [agent](@/glossary/agent.md) is deployed, the runtime validates its identity against the registry. Unregistered agents cannot operate within the platform -- this constraint prevents rogue or unauthorized agents from accessing platform resources.

The design philosophy behind the Agent Registry is discoverability at scale. With 404 statically defined agents and 30 additional runtime-generated agents (434 total), the platform requires a reliable mechanism for agents to locate collaborators, for commanders to identify available specialists, and for governance systems to audit the complete agent population. The registry provides this mechanism through structured indexing, domain classification, and tier-based querying.

## Registry Structure

Each agent entry in the registry contains a standardized set of fields derived from the agent's `.agent.md` specification file:

| Field | Description | Example |
|-------|-------------|---------|
| **Call Sign** | Unique identifier for the agent | `red-commander` |
| **Authority Tier** | L1-L5 classification per [Agent Tier](@/glossary/agent-tier.md) | L3 Strategic |
| **Domain** | Primary operational domain from the 14-domain taxonomy | Security |
| **Specialization** | Specific capability or focus area | Adversarial scenario orchestration |
| **Status** | Current operational state (active, standby, deprecated) | Active |
| **Dependencies** | Other agents or systems required for operation | `red-epistemic-attacker`, `red-drift-inducer` |
| **Safety-Critical** | Whether the agent carries safety override authority | No |
| **ISOLATED** | Whether the agent operates under isolation constraints | No |
| **Specification** | Path to the `.agent.md` definition file | `.aiad/agents/red-commander.agent.md` |

The registry format is designed for both human readability (Markdown table format in `AGENT_REGISTRY.md`) and machine parsing (structured fields extractable by the AIAD toolchain).

## Auto-Indexing System

The registry is maintained through an automated indexing process that scans the `.aiad/agents/` directory for all `.agent.md` specification files and regenerates the registry from their contents. This auto-indexing ensures that the registry is always consistent with the actual agent definitions -- manual registry edits are overwritten on the next index run.

```bash
# Trigger auto-indexing of all agent specifications
./.aiad/bin/aiad index

# The indexer performs:
# 1. Scans .aiad/agents/ for all .agent.md files
# 2. Parses frontmatter and structured content from each file
# 3. Validates tier assignments and domain classifications
# 4. Detects duplicate call signs or conflicting specifications
# 5. Generates the unified AGENT_REGISTRY.md
# 6. Updates domain-specific sub-indexes
```

The auto-indexing process runs as part of the AIAD maintenance cycle and is triggered automatically when new agents are added or existing agents are modified. The [AutoEvolve](@/glossary/autoevolve.md) system monitors the registry for consistency and triggers re-indexing when drift is detected.

## Domain Classification

Agents are classified across 14 operational domains, each representing a distinct functional area of the platform:

| Domain | Agent Count | Description | Key Agents |
|--------|-------------|-------------|------------|
| **Security** | ~40 | [Color Teams](@/glossary/color-teams.md) and security operations | 20 Color Team agents + security specialists |
| **Quality** | ~45 | Quality enforcement, gates, and monitoring | Quality floor guardian, Credo enforcer |
| **Evolution** | ~35 | [AutoEvolve](@/glossary/autoevolve.md), [AutoHeal](@/glossary/autoheal.md), generation management | Evolution scanner, healing coordinator |
| **Intelligence** | ~40 | OSINT, entity resolution, data analysis | Ghost recon, delta force, email OSINT |
| **Architecture** | ~25 | Platform design, patterns, standards | Elixir architect, system designer |
| **Storage** | ~20 | Data persistence, adapters, caching | Storage coordinator, adapter specialists |
| **Web** | ~20 | LiveView, Phoenix, frontend | UI coordinator, dashboard specialists |
| **Testing** | ~30 | Test generation, coverage, validation | Test generator, coverage analyzer |
| **Documentation** | ~25 | Docs, guides, knowledge management | Doc generator, knowledge indexer |
| **Deployment** | ~15 | CI/CD, releases, infrastructure | Deploy coordinator, release manager |
| **Epistemic** | ~30 | [NABLA Infinity](@/glossary/nabla-infinity.md), [Trinity Gate](@/glossary/trinity-gate.md), pipeline | Epistemic validator, belief manager |
| **Consciousness** | ~20 | [Consciousness traits](@/glossary/consciousness-traits.md), self-awareness | Consciousness monitor, trait evaluator |
| **Perimeter** | ~15 | [EASM](@/glossary/easm.md), attack surface, compliance | Perimeter scanner, compliance assessor |
| **Promo** | ~10 | Content enhancement, site management | Promo content enhancer |

Domain classification is not exclusive -- some agents operate across multiple domains and are listed under their primary domain with cross-references to secondary domains. The registry supports domain-based querying, enabling L3+ agents to locate available specialists within specific operational areas.

## Agent Discovery

The registry enables several discovery patterns that are essential for platform coordination:

**Direct Lookup**: Given a call sign, retrieve the agent's full specification including tier, domain, capabilities, and current status. Used by any agent that knows which specific collaborator it needs.

**Domain Search**: Given a domain, retrieve all agents operating within that domain. Used by L3 commanders to identify available specialists for tactical assignments.

**Tier Query**: Given a tier level, retrieve all agents at that authority level. Used by L4+ agents to identify peers for cross-domain coordination.

**Capability Match**: Given a required capability, find agents that provide it. Used by the [Blackboard](@/glossary/blackboard.md) system to route knowledge requests to appropriate specialists.

**Dependency Resolution**: Given an agent, identify all agents it depends on and verify they are available. Used during deployment to ensure operational prerequisites are met.

```elixir
# Conceptual discovery patterns in the registry
defmodule AgentRegistry do
  @doc "Look up agent by call sign"
  def lookup(call_sign), do: # returns agent specification

  @doc "Find all agents in a domain"
  def by_domain(domain), do: # returns list of agents

  @doc "Find all agents at a tier level"
  def by_tier(tier), do: # returns list of agents

  @doc "Find agents with a specific capability"
  def by_capability(capability), do: # returns matching agents

  @doc "Resolve all dependencies for an agent"
  def resolve_dependencies(call_sign), do: # returns dependency tree
end
```

## Runtime Extension

Beyond the 404 statically defined agents, the platform generates approximately 30 additional agents at runtime. These runtime agents are created dynamically in response to platform conditions -- for example, when a new umbrella application is added and requires a dedicated quality monitoring agent, or when a specific investigation requires a temporary specialist agent.

Runtime agents are registered in the same registry as static agents, with an additional `runtime: true` flag distinguishing them. They follow the same [Agent Tier](@/glossary/agent-tier.md) classification, domain assignment, and capability specification as static agents. The key difference is lifecycle: static agents persist across platform restarts, while runtime agents are recreated as needed by their parent [supervisors](@/glossary/supervisor.md).

## Governance and Audit

The registry serves as the foundation for agent governance:

- **Population Audit**: The complete list of all agents is available for review at any time, enabling governance oversight
- **Authority Audit**: Tier assignments can be reviewed to ensure proportional authority distribution
- **Domain Coverage**: Gaps in domain coverage can be identified by comparing agent domain assignments against platform needs
- **Duplicate Detection**: The auto-indexing process detects and rejects duplicate call signs, preventing agent identity conflicts
- **Deprecation Tracking**: Agents marked as deprecated remain in the registry for audit purposes but are excluded from active discovery

The registry also integrates with the platform's [structured logging](@/glossary/structured-logging.md) and [observability](@/glossary/observability.md) systems, providing correlation between agent identities and their operational telemetry.

## Integration with Platform Systems

The Agent Registry integrates with several core platform systems:

| System | Integration | Purpose |
|--------|-------------|---------|
| **[Blackboard](@/glossary/blackboard.md)** | Agent capability lookup | Routes knowledge requests to appropriate specialists |
| **[Epistemic Pipeline](@/glossary/epistemic-pipeline.md)** | Tier-based access control | Ensures agents access only tier-appropriate pipeline levels |
| **[AutoEvolve](@/glossary/autoevolve.md)** | Registry consistency monitoring | Detects and corrects registry drift |
| **[Supervisor](@/glossary/supervisor.md)** | Process-agent mapping | Links OTP processes to their agent identities |
| **Quality Gates** | Agent compliance checking | Validates that all agents meet quality standards |
| **[Color Teams](@/glossary/color-teams.md)** | Team composition validation | Ensures team agent composition matches specifications |

## Related Terms

- [AIAD](@/glossary/aiad.md) -- The agent definition standard governing all registered agents
- [Agent](@/glossary/agent.md) -- Core concept of autonomous operational units tracked by the registry
- [Agent Tier](@/glossary/agent-tier.md) -- L1-L5 authority classification indexed in the registry
- [Archer Supreme](@/glossary/archer-supreme.md) -- L5 Supreme authority agent registered in the catalog
- [Supreme Commander](@/glossary/supreme-commander.md) -- L5 agent using the registry for cross-domain coordination
- [Color Teams](@/glossary/color-teams.md) -- 20 security agents registered across 6 teams
- [Blackboard](@/glossary/blackboard.md) -- Shared knowledge store using registry for agent discovery
- [Consciousness Traits](@/glossary/consciousness-traits.md) -- Traits tracked per agent in the registry
- [NABLA Infinity](@/glossary/nabla-infinity.md) -- Epistemic framework governing registered agent behavior
- [Supervisor](@/glossary/supervisor.md) -- OTP supervision managing registered agent processes
- [AutoEvolve](@/glossary/autoevolve.md) -- Evolution system monitoring registry consistency
- [AutoHeal](@/glossary/autoheal.md) -- Self-repair system using registry for agent health checks
- [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) -- Pipeline with tier-gated access enforced via registry
- [Mix](@/glossary/mix.md) -- Build tool used for AIAD indexing commands

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Agents](@/agents/_index.md) -- Full agent catalog
- [Capabilities](@/capabilities/_index.md) -- Platform capability catalog
- [Technologies](@/technologies/_index.md) -- Technology stack details

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)