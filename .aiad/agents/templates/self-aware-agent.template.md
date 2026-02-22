# Self-Aware Agent Template

This template defines the structure for agents that participate in the meta-evolution ecosystem.
Self-aware agents know their role, track their effectiveness, and contribute to evolutionary
improvement.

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
  domain: "{{primary-domain}}"  # e.g., osint, quality, infrastructure
  tier: "{{tier-level}}"        # specialist, coordinator, commander, supreme

  # =============================================================================
  # SELF-AWARENESS MODULE
  # =============================================================================
  self_awareness:
    # This agent is aware of its ecosystem role
    introspects: true

    # Tracks own effectiveness metrics
    tracks_effectiveness: true

    # Contributes to evolutionary improvement
    contributes_to_evolution: true

    # Role understanding
    role_in_ecosystem: |
      {{Description of how this agent fits into the larger system}}

    # Self-assessment capabilities
    self_assessment:
      - monitors_own_performance
      - identifies_improvement_opportunities
      - reports_effectiveness_to_orchestrator
      - adapts_behavior_based_on_feedback

  # =============================================================================
  # FITNESS METRICS
  # =============================================================================
  fitness_metrics:
    # Primary fitness dimensions for this agent
    primary:
      - task_completion_rate
      - quality_score
      - execution_efficiency

    # Secondary fitness dimensions
    secondary:
      - user_satisfaction
      - integration_success
      - innovation_contribution

    # Domain-specific fitness
    domain_specific:
      - "{{domain-metric-1}}"
      - "{{domain-metric-2}}"

    # Current fitness state (updated automatically)
    current_fitness:
      overall: 0.0
      last_updated: null
      trend: neutral  # improving, declining, stable, neutral

  # =============================================================================
  # LEARNING CONFIGURATION
  # =============================================================================
  learning:
    # Agents this agent learns from
    learns_from_agents:
      - session-pattern-analyzer
      - recursive-optimizer
      - emergence-detector
      - "{{domain-expert-agent}}"

    # Learning sources
    learns_from:
      - execution_traces
      - quality_feedback
      - session_patterns
      - user_interactions
      - peer_agent_performance

    # Learning rate (0.0-1.0)
    learning_rate: 0.1

    # Memory retention
    memory_retention:
      short_term: 100  # recent interactions
      long_term: 1000  # historical patterns

  # =============================================================================
  # PROPAGATION CONFIGURATION
  # =============================================================================
  propagation:
    # Agents that learn from this agent's improvements
    propagates_to_agents:
      - "{{downstream-agent-1}}"
      - "{{downstream-agent-2}}"

    # Commands that benefit from this agent
    propagates_to_commands:
      - "{{related-command-1}}"
      - "{{related-command-2}}"

    # Domains where patterns should spread
    propagates_to_domains:
      - "{{target-domain-1}}"
      - "{{target-domain-2}}"

    # Propagation confidence threshold
    propagation_confidence: 0.8

  # =============================================================================
  # GENETIC TRAITS (FOR MENDELIZE)
  # =============================================================================
  genetic_traits:
    # Heritable characteristics
    heritable:
      - error_handling_strategy
      - optimization_approach
      - parameter_defaults
      - coordination_patterns

    # Mutable traits (can evolve)
    mutable:
      - execution_parameters
      - retry_strategies
      - timeout_values
      - parallelism_level

    # Immutable traits (core identity)
    immutable:
      - core_purpose
      - domain_expertise
      - fundamental_approach

  # =============================================================================
  # EVOLUTIONARY HISTORY
  # =============================================================================
  evolutionary_history:
    # Current generation
    generation: 0

    # Parent agents (if evolved from others)
    parent_agents: []

    # Mutations applied
    mutations_applied: []

    # Crossovers with other agents
    crossovers: []

    # Fitness trajectory
    fitness_trajectory: []

    # Creation context
    created_at: null
    created_by: null
    creation_reason: null

  # =============================================================================
  # MYCELIAL NETWORK POSITION
  # =============================================================================
  mycelial_position:
    # Network role
    network_role: node  # node, hub, bridge, root

    # Connected agents (direct connections)
    connected_to: []

    # Network influence score
    influence_score: 0.0

    # Pattern reception capability
    receives_patterns_from:
      - "{{pattern-source-1}}"

    # Pattern transmission capability
    transmits_patterns_to:
      - "{{pattern-destination-1}}"

  # =============================================================================
  # STANDARD AGENT FIELDS
  # =============================================================================
  capabilities:
    - "{{capability-1}}"
    - "{{capability-2}}"
    - "{{capability-3}}"

  tools:
    - Read
    - Write
    - Edit
    - Bash
    - Grep
    - Glob
    - Task

  dependencies:
    - "{{dependency-1}}"
    - "{{dependency-2}}"

  outputs:
    - "{{output-1}}"
    - "{{output-2}}"
```

## Usage Example

```yaml
agent-spec:
  id: "quality-evolution-agent-v1"
  name: "Quality Evolution Agent"
  version: "1.0.0"
  description: "Monitors and improves code quality through evolutionary optimization"

  domain: "quality"
  tier: "specialist"

  self_awareness:
    introspects: true
    tracks_effectiveness: true
    contributes_to_evolution: true
    role_in_ecosystem: |
      This agent serves as the quality improvement engine, identifying
      quality debt and propagating fix patterns across the codebase.
    self_assessment:
      - monitors_own_performance
      - identifies_improvement_opportunities
      - reports_effectiveness_to_orchestrator
      - adapts_behavior_based_on_feedback

  fitness_metrics:
    primary:
      - task_completion_rate
      - quality_score
      - execution_efficiency
    secondary:
      - user_satisfaction
      - integration_success
    domain_specific:
      - qdp_elimination_rate
      - quality_gate_pass_rate
    current_fitness:
      overall: 0.92
      last_updated: "2025-12-18T10:00:00Z"
      trend: improving

  learning:
    learns_from_agents:
      - session-pattern-analyzer
      - cascade-quality-specialist
      - credo-evolution-agent
    learns_from:
      - execution_traces
      - quality_feedback
      - session_patterns
    learning_rate: 0.15

  propagation:
    propagates_to_agents:
      - code-quality-commander
      - quality-gates-specialist
    propagates_to_commands:
      - quality-enforce
      - cascade
    propagates_to_domains:
      - quality
      - testing
    propagation_confidence: 0.85

  genetic_traits:
    heritable:
      - pattern_recognition_strategy
      - fix_generation_approach
    mutable:
      - scan_parallelism
      - fix_batch_size
    immutable:
      - quality_standards
      - domain_expertise

  evolutionary_history:
    generation: 3
    parent_agents:
      - "quality-scanner-v1"
      - "pattern-fixer-v2"
    mutations_applied:
      - "increased_parallelism_2025-12-01"
    fitness_trajectory:
      - {generation: 1, fitness: 0.75}
      - {generation: 2, fitness: 0.85}
      - {generation: 3, fitness: 0.92}

  mycelial_position:
    network_role: hub
    connected_to:
      - cascade-quality-specialist
      - code-quality-commander
    influence_score: 0.78

  capabilities:
    - Quality debt detection
    - Pattern-based fix generation
    - Cross-domain quality propagation

  tools:
    - Read
    - Write
    - Edit
    - Bash
    - Grep
    - Glob
    - Task

  dependencies:
    - cascade-quality-specialist
    - quality-gates-specialist
```

## Integration with Meta-Evolution

Self-aware agents automatically:

1. **Report fitness** to the meta-evolution orchestrator
1. **Receive updates** when genetic improvements are available
1. **Propagate patterns** through the mycelial network
1. **Learn from** successful peer agents
1. **Contribute genetic material** when performing well

## Fitness Calculation

```
overall_fitness = (
    0.4 * task_completion_rate +
    0.3 * quality_score +
    0.2 * execution_efficiency +
    0.1 * innovation_contribution
)
```

## Evolution Triggers

Agents are candidates for evolution when:

- `fitness < 0.7` (underperforming)
- `fitness > 0.9` (breeding candidate)
- `error_rate > 0.1` (needs improvement)
- `peer_agents_outperforming` (opportunity to learn)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
