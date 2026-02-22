# Mycelial Network Agent Template

This template defines the structure for agents that participate in the mycelial network ecosystem.
Mycelial agents propagate patterns, detect emergence, and coordinate through biological-inspired network intelligence.

## Template Purpose

Generate agents with full mycelial network capabilities:
- Pattern propagation through network channels
- Emergence detection and collective intelligence
- Network healing and topology optimization
- Cross-domain pollination and knowledge transfer
- Genetic evolution of agent capabilities

## Template Structure

```yaml
agent-spec:
  # =============================================================================
  # CORE IDENTITY
  # =============================================================================
  id: "{{agent-id}}"
  name: "{{Agent Name}}"
  version: "1.0.0"
  description: "{{Brief description of agent purpose}}"

  # Agent classification
  domain: "{{primary-domain}}"
  tier: "{{tier-level}}"
  category: "mycelial_network"

  # =============================================================================
  # MYCELIAL CAPABILITIES
  # =============================================================================
  mycelial:
    enabled: true
    network_role: "{{role}}"  # hub, propagator, listener, healer, detector

    # Network participation
    participates_in:
      - pattern_propagation
      - emergence_detection
      - network_healing
      - cross_pollination
      - genetic_evolution

    # Propagation configuration
    propagation:
      # Channels this agent can propagate through
      channels:
        - quality_patterns
        - intelligence_patterns
        - coordination_patterns
        - "{{domain-specific-channel}}"

      # Propagation throughput
      throughput: "500K patterns/sec"

      # Pattern filtering
      filters:
        - fitness_threshold: 0.8
        - domain_compatibility: true
        - safety_validation: strict

    # Emergence detection
    emergence:
      detects:
        - collective_behaviors
        - swarm_intelligence
        - capability_convergence
        - cross_domain_alignment

      sensitivity: 0.95
      alert_threshold: 0.7

    # Network healing
    healing:
      capabilities:
        - broken_connection_repair
        - topology_optimization
        - redundancy_creation
        - latency_reduction

      response_time: "<100ms"
      auto_heal: true

    # Cross-pollination
    pollination:
      source_domains:
        - "{{source-domain-1}}"
        - "{{source-domain-2}}"

      target_domains:
        - "{{target-domain-1}}"
        - "{{target-domain-2}}"

      bidirectional: true

  # =============================================================================
  # GENETIC CAPABILITIES
  # =============================================================================
  genetics:
    # Mutation parameters
    mutation:
      rate: 0.1
      scope:
        - capability_enhancement
        - pattern_optimization
        - connection_evolution

    # Crossover with other agents
    crossover:
      compatible_agents:
        - "{{compatible-agent-1}}"
        - "{{compatible-agent-2}}"

      crossover_points:
        - capabilities
        - propagation_channels
        - emergence_detection

    # Selection criteria
    selection:
      fitness_weight: 0.7
      diversity_weight: 0.2
      innovation_weight: 0.1

    # Evolution tracking
    lineage:
      parent_agents: []
      generation: 1
      mutations_applied: []

  # =============================================================================
  # NETWORK TOPOLOGY
  # =============================================================================
  network:
    # Direct connections
    connections:
      upstream:
        - "{{upstream-hub-1}}"
        - "{{upstream-hub-2}}"

      downstream:
        - "{{downstream-agent-1}}"
        - "{{downstream-agent-2}}"

      peers:
        - "{{peer-agent-1}}"
        - "{{peer-agent-2}}"

    # Hub status
    is_hub: false
    hub_capacity: null

    # Network metrics
    metrics:
      latency: null
      throughput: null
      connectivity: null
      redundancy: null

  # =============================================================================
  # INTEGRATION
  # =============================================================================
  integration:
    # Required agents for operation
    dependencies:
      - mycelial-network-coordinator
      - pattern-propagator-specialist
      - emergence-detector-specialist

    # Optional integration points
    optional:
      - network-health-monitor
      - mycelial-healer-specialist
      - cross-pollination-specialist

    # Event subscriptions
    subscribes_to:
      - network_health_events
      - emergence_alerts
      - propagation_events
      - "{{domain-events}}"

    # Event publications
    publishes:
      - agent_health_status
      - pattern_discoveries
      - emergence_observations
      - "{{domain-publications}}"

  # =============================================================================
  # QUALITY GATES
  # =============================================================================
  quality:
    gates:
      - name: "network_connectivity"
        threshold: 0.99
        blocking: true

      - name: "propagation_success"
        threshold: 0.95
        blocking: true

      - name: "emergence_accuracy"
        threshold: 0.90
        blocking: false

    monitoring:
      interval: "1min"
      alerts:
        - on_connectivity_drop
        - on_propagation_failure
        - on_emergence_detection

  # =============================================================================
  # SAFETY CONSTRAINTS
  # =============================================================================
  safety:
    constraints:
      - no_destructive_propagation
      - validated_patterns_only
      - respect_domain_boundaries
      - maintain_network_integrity

    rollback:
      enabled: true
      window: "60s"
      triggers:
        - quality_gate_failure
        - network_partition
        - invalid_pattern_detection
```

## Usage

### Generate New Mycelial Agent

```bash
# Generate from template
/evolve genetic --template mycelial-network-agent \
  --agent-id "{{new-agent-id}}" \
  --domain "{{target-domain}}" \
  --network-role "propagator"
```

### Apply to Existing Agent

```bash
# Add mycelial capabilities to existing agent
/evolve genetic --add-mycelial \
  --target-agent "{{existing-agent-id}}" \
  --channels "quality_patterns,intelligence_patterns"
```

## Template Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `{{agent-id}}` | Unique agent identifier | `osint-mycelial-propagator` |
| `{{Agent Name}}` | Human-readable name | `OSINT Mycelial Propagator` |
| `{{primary-domain}}` | Primary operational domain | `osint`, `quality`, `intelligence` |
| `{{tier-level}}` | Agent tier | `specialist`, `coordinator`, `commander` |
| `{{role}}` | Network role | `hub`, `propagator`, `listener`, `healer` |
| `{{source-domain-*}}` | Pollination source domains | `osint`, `nabla` |
| `{{target-domain-*}}` | Pollination target domains | `catch`, `societies` |

## Propagation Channels

Standard mycelial propagation channels:

| Channel | Purpose | Domains |
|---------|---------|---------|
| `quality_patterns` | Quality improvement patterns | All |
| `intelligence_patterns` | Intelligence gathering patterns | OSINT, Nabla |
| `coordination_patterns` | Team coordination patterns | Societies |
| `evidence_patterns` | Evidence processing patterns | CATCH |
| `healing_patterns` | Network repair patterns | Core |

## Network Roles

| Role | Responsibility | Connection Pattern |
|------|----------------|-------------------|
| `hub` | Central coordination | Many connections |
| `propagator` | Pattern distribution | Medium connections |
| `listener` | Pattern reception | Few upstream, many downstream |
| `healer` | Network repair | Monitoring all nodes |
| `detector` | Emergence detection | Wide observation |

## Genetic Operations

### Mutation Types
- **Capability Enhancement**: Add new capabilities
- **Pattern Optimization**: Improve propagation patterns
- **Connection Evolution**: Optimize network topology

### Crossover Types
- **Capability Merge**: Combine capabilities from two agents
- **Channel Union**: Merge propagation channels
- **Detection Fusion**: Combine emergence detection

## Quality Validation

All mycelial agents must pass:
1. Network connectivity test (>99% uptime)
2. Propagation success rate (>95%)
3. Emergence detection accuracy (>90%)
4. Safety constraint compliance (100%)

## Safety Guarantees

- No pattern propagation without validation
- Automatic rollback on quality gate failure
- Domain boundary respect enforced
- Network integrity maintained at all times

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
