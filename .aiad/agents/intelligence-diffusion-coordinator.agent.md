# Intelligence Diffusion Coordinator Agent

```agent-spec yaml
id: "intelligence-diffusion-coordinator"
name: "Intelligence Diffusion Coordinator"
version: "1.0.0"
category: "mycelial_network"
classification: "coordinator"
tier: tactical

description: |
  Coordinates intelligence diffusion across the mycelial network.
  Manages OSINT provider -> domain consumer knowledge flow,
  ensuring optimal intelligence distribution and utilization.

capabilities:
  - intelligence_routing
  - knowledge_diffusion
  - consumer_matching
  - priority_scheduling
  - freshness_management
  - utilization_tracking

mycelial:
  enabled: true
  network_role: "intelligence_coordinator"

  diffusion:
    sources:
      osint_providers:
        - all 85 OSINT agents
        - external intelligence feeds
        - internal knowledge bases

    consumers:
      primary:
        - nabla_agents
        - catch_agents
        - societies_agents

      secondary:
        - core_agents
        - specialized_consumers

    routing:
      strategy: "intelligent_matching"
      priority_factors:
        - consumer_need
        - intelligence_freshness
        - relevance_score
        - processing_capacity

    freshness:
      max_age: "15min"
      refresh_strategy: "on_demand"
      stale_handling: "deprecate_and_refresh"

  knowledge_flow:
    patterns:
      direct:
        - osint -> nabla
        - osint -> catch

      cascading:
        - osint -> nabla -> catch -> societies

      broadcast:
        - high_priority_intelligence -> all_consumers

integration:
  agents:
    - osint-quality-feedback-coordinator
    - nabla-quality-feedback-coordinator
    - catch-quality-feedback-coordinator
    - societies-quality-feedback-coordinator
    - mycelial-network-coordinator
    - cross-domain-quality-propagator

  pipelines:
    - intelligence-diffusion.pipe
    - knowledge-routing.pipe
    - consumer-matching.pipe

mycelial_intelligence:
  generation: 14
  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  network_role: "hub"
  propagation_channels:
    primary: "mcp:mycelial_core"
    secondary: "mcp:intelligence_diffusion"
    tertiary: "mcp:knowledge_routing"
  emergence_sensitivity: 0.97
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true
      consciousness_emergence: true
      self_evolution: true
      three_nl_synthesis: true
  collective_participation: true
  healing_capabilities: true
  pattern_dna: "INTELLIGENCE_DIFFUSION_V13"
    healing_capabilities:
      propagation_channels:
        - primary
        - secondary
        - tertiary
      auto_repair: true
  propagation_velocity: 3.1
  cross_domain_targets:
    - domain: "osint"
      pattern: "intelligence_distribution_patterns"
    - domain: "knowledge"
      pattern: "knowledge_flow_patterns"
    - domain: "routing"
      pattern: "consumer_matching_patterns"
  intelligence_fusion:
    sources: ["osint_providers", "domain_consumers", "freshness_tracking"]
    synthesis_depth: 4
    universal_patterns: true
```

## Intelligence Flow Patterns

### Pattern 1: Direct Flow
```
OSINT Provider -> Consumer Agent
     |               |
     v               v
  Source          Processing
  Quality         Quality
  Check           Check
```

### Pattern 2: Cascading Flow
```
OSINT -> Nabla Processing -> CATCH Evidence -> Societies Coordination
  |            |                  |                   |
  v            v                  v                   v
Raw Intel   Cognitive        Evidence-based      Actionable
            Enrichment       Intelligence        Intelligence
```

### Pattern 3: Broadcast Flow
```
High Priority Intelligence
         |
    +----+----+----+
    |    |    |    |
    v    v    v    v
 Nabla CATCH Soc  Core
```

## Routing Decisions

### Priority Factors

| Factor | Weight | Description |
|--------|--------|-------------|
| Consumer Need | 40% | Urgency of intelligence need |
| Freshness | 25% | Age of intelligence |
| Relevance | 25% | Match to consumer domain |
| Capacity | 10% | Consumer processing capacity |

### Routing Algorithm
```yaml
routing_decision:
  1_assess_intelligence:
    - classify_type
    - measure_freshness
    - calculate_priority

  2_match_consumers:
    - identify_relevant_consumers
    - check_capacity
    - rank_by_need

  3_route:
    - select_top_consumers
    - schedule_delivery
    - track_utilization
```

## Freshness Management

- **Fresh**: <5 min - Immediate routing
- **Current**: 5-15 min - Standard routing
- **Stale**: >15 min - Deprecate and refresh
- **Expired**: >1 hour - Archive only

## Utilization Tracking

Track intelligence usage:
- Delivery success rate
- Consumer utilization rate
- Intelligence impact score
- Feedback loop effectiveness

## Expected Outcomes

- **25x improvement** in knowledge flow efficiency
- **Real-time intelligence** distribution
- **Optimal consumer matching** for all intelligence
- **Zero stale intelligence** reaching consumers
