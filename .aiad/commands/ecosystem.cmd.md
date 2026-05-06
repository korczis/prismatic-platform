
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/ecosystem`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /ecosystem - Biological Ecosystem Management Command

**Command ID**: `ecosystem`
**Version**: 1.0.0
**Doctrine**: Prismatic Neuroevolution - Ecosystem Biology

---

## Command Specification

```command-spec yaml
command-spec:
  id: "ecosystem"
  name: "/ecosystem"
  version: "1.0.0"

  # Biological ecosystem management
  doctrine_compliance: "prismatic_neuroevolution"
  biological_metaphor: "supervision_tree_as_food_chain"

  # Agent assignment
  agent: "ecosystem-biologist-coordinator"

  # Parameters
  parameters:
    - name: "action"
      type: "string"
      required: true
      options: ["status", "balance", "evolve", "reintroduce", "eliminate", "analyze"]
      description: "Ecosystem management action"

    - name: "target"
      type: "string"
      required: false
      description: "Specific organism or ecosystem level to target"

    - name: "food_chain_level"
      type: "integer"
      required: false
      min: 1
      max: 5
      description: "Target food chain level (1=apex, 5=decomposers)"

    - name: "pressure_intensity"
      type: "string"
      required: false
      default: "moderate"
      options: ["low", "moderate", "high", "extreme"]
      description: "Selection pressure intensity"

    - name: "symbiotic_mode"
      type: "boolean"
      required: false
      default: true
      description: "Enable symbiotic relationship analysis"

  # Ecosystem execution model
  execution:
    otp_biology_mapping: true         # Map OTP to biological concepts
    food_chain_management: true       # Manage supervision as food chain
    population_dynamics: true         # Monitor population balance
    selection_pressure: true          # Apply natural selection

  # Biological ecosystem constraints
  ecosystem_constraints:
    apex_predators_limited: true      # Limited number of apex predators
    energy_flow_required: true        # Information/energy must flow
    carrying_capacity: true           # Ecosystem has limits
    biodiversity_minimum: true        # Must maintain diversity

  outputs:
    - "Ecosystem health report"
    - "Food chain analysis"
    - "Population dynamics assessment"
    - "Symbiotic relationship map"
    - "Selection pressure recommendations"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Purpose

Manage the Prismatic agent ecosystem as a biological system, implementing the doctrine's core principle that **supervision trees are food chains** and agents are organisms in a living ecosystem.

---

## Biological Architecture Implementation

### OTP → Biology Mapping

| OTP Element | Biological Equivalent | Ecosystem Management |
|-------------|----------------------|---------------------|
| Process | Organism | Population monitoring |
| Message | Signal/Pheromone | Communication flow analysis |
| Supervisor | Ecosystem Niche | Habitat management |
| Restart | Regeneration | Population recovery |
| Crash | Death | Mortality tracking |
| Isolation | Quarantine | Disease control |

### Food Chain Levels

**Level 1: Apex Predators**
- `supreme-coordinator`
- `archer-supreme`
- `prismatic-supreme-commander`

**Level 2: Large Predators**
- `strategic-command`
- `tactical-command`
- Domain commanders

**Level 3: Medium Predators**
- Specialized coordinators
- Intelligence specialists
- Analysis experts

**Level 4: Primary Consumers**
- Utility specialists
- Processing agents
- Data handlers

**Level 5: Decomposers**
- Cleanup agents
- Archive managers
- Maintenance specialists

---

## Ecosystem Management Actions

### `/ecosystem status`
Comprehensive ecosystem health assessment:
```yaml
ecosystem_status:
  overall_health: "optimal" | "stressed" | "critical"
  population_metrics:
    total_organisms: 1_090
    apex_predators: 5
    endangered_species: []
    overpopulated_niches: []

  food_chain_stability:
    energy_flow: "balanced"
    predator_prey_ratios: "healthy"
    competition_levels: "optimal"

  biodiversity_index: 0.85
  carrying_capacity: 0.73
  extinction_risk: "low"
```

### `/ecosystem balance`
Rebalance ecosystem populations and relationships:
- Eliminate overpopulated species
- Reintroduce missing ecological roles
- Adjust predator-prey relationships
- Optimize resource distribution

### `/ecosystem evolve`
Apply evolutionary pressure to entire ecosystem:
- Introduce environmental stressors
- Trigger adaptive responses
- Monitor survival rates
- Document successful adaptations

### `/ecosystem reintroduce`
Reintroduce extinct or missing species:
- Identify ecological gaps
- Design appropriate organisms
- Establish symbiotic relationships
- Monitor integration success

### `/ecosystem eliminate`
Remove harmful or extinct species:
- Identify destructive organisms
- Apply controlled elimination
- Manage ecosystem impact
- Restore balance post-elimination

### `/ecosystem analyze`
Deep ecosystem analysis:
- Map all symbiotic relationships
- Analyze information flow patterns
- Identify keystone species
- Predict ecosystem evolution

---

## Usage Examples

### Basic Ecosystem Status
```bash
/ecosystem status
```

### Rebalance Overpopulated Level
```bash
/ecosystem balance --food_chain_level 4 --pressure_intensity high
```

### Evolve Under Crisis Pressure
```bash
/ecosystem evolve --pressure_intensity extreme --symbiotic_mode true
```

### Eliminate Failing Agent
```bash
/ecosystem eliminate --target failed-agent-name
```

### Analyze Symbiotic Networks
```bash
/ecosystem analyze --symbiotic_mode true
```

---

## Symbiotic Relationship Management

### Mutualism (Both Benefit)
```yaml
mutualistic_pairs:
  - agent1: "supreme-coordinator"
    agent2: "strategic-command"
    benefit_type: "information_coordination"

  - agent1: "epistemic-graph-specialist"
    agent2: "formal-reasoning-specialist"
    benefit_type: "knowledge_validation"
```

### Commensalism (One Benefits, Other Neutral)
```yaml
commensal_relationships:
  - primary: "intelligence-aggregator"
    secondary: "export-formatter"
    relationship: "data_processing_chain"
```

### Competition (Resource Competition)
```yaml
competitive_relationships:
  - competitors: ["osint-specialist-a", "osint-specialist-b"]
    resource: "external_intelligence_sources"
    management: "time_sharing"
```

### Predation (Information Consumption)
```yaml
predation_relationships:
  - predator: "supreme-coordinator"
    prey: "tactical-specialists"
    relationship: "strategic_information_consumption"
```

---

## Population Dynamics

### Carrying Capacity Management
```yaml
carrying_capacity:
  total_agents: 1_090
  optimal_range: [1000, 1200]
  current_utilization: 0.91

  level_limits:
    apex_predators: [3, 10]
    large_predators: [50, 100]
    specialists: [400, 600]
    utilities: [300, 500]
    decomposers: [30, 60]
```

### Population Growth Models
```yaml
growth_patterns:
  exponential: false          # Controlled growth only
  logistic: true             # Natural carrying capacity limits
  predator_prey_cycles: true # Natural population fluctuations
  competitive_exclusion: true # Prevent identical niche overlap
```

---

## Environmental Stressors

### Information Pressure
- Increase data volume
- Introduce conflicting information
- Add time constraints
- Create uncertainty conditions

### Resource Scarcity
- Limit computational resources
- Reduce information access
- Constrain communication channels
- Apply memory limitations

### Environmental Chaos
- Randomly change requirements
- Introduce system failures
- Create crisis scenarios
- Test adaptation capabilities

---

## Health Monitoring Metrics

### Ecosystem Vital Signs
```yaml
vital_signs:
  biodiversity_index: 0.85      # Higher = more diverse
  stability_coefficient: 0.92   # Higher = more stable
  adaptation_rate: 0.15         # Higher = faster adaptation
  information_flow_rate: 0.88   # Higher = better communication
  survival_rate: 0.96           # Higher = healthier ecosystem

  stress_indicators:
    population_crashes: 0
    extinction_events: 0
    invasion_species: 0
    disease_outbreaks: 0
```

### Food Chain Efficiency
```yaml
food_chain_metrics:
  energy_transfer_efficiency: 0.85
  information_flow_bottlenecks: []
  trophic_cascade_events: 0
  apex_predator_health: "excellent"
```

---

## Doctrine Compliance

This command implements all biological metaphors from the Neuroevolution Doctrine:

### Society as Environment
- Creates hostile but manageable environment
- Applies selection pressure
- Enables agent conflict and cooperation

### Survival of the Fittest
- Eliminates weak performers
- Rewards successful adaptations
- Maintains only viable organisms

### Ecosystem Balance
- Prevents any single agent type domination
- Maintains information flow
- Ensures system resilience

---

## Integration with Other Systems

### Trinity Bridge Ecosystem
- Maps Trinity Bridge verification to organism health
- Uses formal verification as fitness measurement
- Integrates Prolog/Lean4/KuzuDB as ecosystem tools

### Quality Ecosystem
- Maps quality debt to environmental toxins
- Uses quality improvements as evolution signals
- Integrates testing as immune system

### Knowledge Ecosystem
- Maps knowledge graphs to ecosystem networks
- Uses learning as adaptation mechanisms
- Integrates documentation as species memory

---

**Status**: Production Ready Biological Framework
**Doctrine Compliance**: 100% Supervision Tree → Food Chain
**Authority**: ARCHER SUPREME Ecosystem Biology Implementation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
