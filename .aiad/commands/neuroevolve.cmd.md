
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

**MANDATORY FIRST ACTION** (binding for `/neuroevolve`):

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


# /neuroevolve - Evolutionary Organism Command

**Command ID**: `neuroevolve`
**Version**: 1.0.0
**Doctrine**: Prismatic Neuroevolution

---

## Command Specification

```command-spec yaml
command-spec:
  id: "neuroevolve"
  name: "/neuroevolve"
  version: "1.0.0"

  # Doctrine-specific properties
  doctrine_compliance: "prismatic_neuroevolution"
  biological_metaphor: "ecosystem_evolution"

  # Agent assignment
  agent: "neuroevolution-coordinator"

  # Parameters
  parameters:
    - name: "target"
      type: "string"
      required: true
      description: "Agent or system to evolve"

    - name: "pressure_type"
      type: "string"
      required: false
      default: "adaptive"
      options: ["crisis", "adaptive", "experimental", "elimination"]
      description: "Type of evolutionary pressure to apply"

    - name: "mutation_level"
      type: "float"
      required: false
      default: 0.1
      min: 0.01
      max: 0.5
      description: "Mutation rate for evolutionary changes"

    - name: "biological_mode"
      type: "boolean"
      required: false
      default: true
      description: "Apply biological metaphors and constraints"

  # Evolutionary execution model
  execution:
    runtime_evolution: true           # No separate training phase
    continuous_adaptation: true       # Always adapting
    failure_as_signal: true          # Failures are fitness measurements
    pressure_required: true          # Must operate under pressure

  # Biological constraints
  biological_constraints:
    mortality: true                   # Can eliminate entities
    isolation: "complete"             # No shared state
    message_only_communication: true  # Communication via messages only
    ecosystem_supervision: true       # Biological supervision tree

  outputs:
    - "Evolution report with fitness measurements"
    - "Mutation log with biological metaphors"
    - "Survival/elimination decisions"
    - "Ecosystem health assessment"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Purpose

Execute evolutionary pressure cycles on Prismatic agents or systems according to the Neuroevolution Doctrine. This command implements the core biological metaphors and evolutionary laws defined in the doctrine.

---

## Execution Model

### 1. Evolutionary Assessment
- Analyze current epistemological state
- Measure fitness in context
- Identify mutation opportunities
- Assess survival conditions

### 2. Pressure Application
- Apply selected pressure type
- Monitor organism response
- Measure adaptation capability
- Record failure signals as fitness data

### 3. Biological Evolution
- Execute controlled mutations
- Test survival under pressure
- Apply selection mechanisms
- Update ecosystem relationships

### 4. Ecosystem Rebalancing
- Assess ecosystem health
- Eliminate weak organisms if necessary
- Regenerate failed components
- Update food chain relationships

---

## Usage Examples

### Basic Evolution
```bash
/neuroevolve supreme-coordinator
```

### Crisis Evolution with High Mutation
```bash
/neuroevolve tactical-command --pressure_type crisis --mutation_level 0.3
```

### Experimental Evolution
```bash
/neuroevolve new-agent --pressure_type experimental --biological_mode true
```

### Elimination Pressure
```bash
/neuroevolve failing-agent --pressure_type elimination
```

---

## Biological Metaphor Implementation

### Ecosystem Roles
- **Apex Predators**: Critical agents (supreme-coordinator, archer-supreme)
- **Primary Producers**: Core knowledge agents (epistemic-graph-specialist)
- **Decomposers**: Cleanup and maintenance agents
- **Symbiotic Relationships**: Agent coordination patterns

### Evolutionary Pressures
- **Crisis**: Extreme environmental stress testing
- **Adaptive**: Normal evolutionary pressure
- **Experimental**: Controlled mutation environment
- **Elimination**: Survival fitness testing

### Fitness Measurements
- **Coherence Under Pressure**: Primary fitness metric
- **Adaptation Speed**: Response to environmental changes
- **Survival Rate**: Continued operation under stress
- **Ecosystem Integration**: Coordination with other organisms

---

## Doctrine Compliance

This command enforces all four fundamental axioms:

1. **Evolution is Runtime**: No separate training, continuous evolution during execution
2. **Agent is Organism**: Treats agents as biological entities with mortality
3. **Failure is Signal**: Uses failures as fitness measurements, not errors
4. **Truth is Byproduct**: Optimizes for survival and coherence, not accuracy

---

## Safety Constraints

### Controlled Evolution
- Maximum mutation rates to prevent system instability
- Gradual pressure application
- Rollback mechanisms for critical failures
- Ecosystem health monitoring

### Biological Ethics
- No elimination without proper fitness assessment
- Regeneration capabilities for essential organisms
- Quarantine protocols for dangerous mutations
- Ecosystem balance maintenance

---

## Integration with Existing Commands

### Coordination with Other Commands
- `/evolve` - Traditional improvement (non-biological)
- `/auto.cmd` - Autonomous improvement (can trigger `/neuroevolve`)
- `/emergency` - Crisis response (may apply crisis pressure)
- `/architect` - System design (may trigger ecosystem rebalancing)

### Command Precedence
When multiple evolution commands are available:
1. `/neuroevolve` for doctrine-compliant biological evolution
2. `/evolve` for traditional AIAD evolution
3. `/auto.cmd` for autonomous general improvement

---

## Output Specification

### Evolution Report
```yaml
evolution_report:
  target: "agent-name"
  pressure_applied: "crisis"
  duration: "30 minutes"
  mutations_attempted: 15
  successful_adaptations: 12
  failed_experiments: 3

  fitness_measurements:
    before_evolution: 0.65
    after_evolution: 0.78
    improvement: 0.13

  biological_metrics:
    survival_rate: 0.95
    adaptation_speed: "high"
    ecosystem_integration: "improved"

  decisions:
    eliminations: []
    regenerations: ["minor-subsystem"]
    promotions: ["enhanced-inference-capability"]
```

### Ecosystem Status
```yaml
ecosystem_status:
  health: "optimal"
  apex_predators: ["supreme-coordinator", "archer-supreme"]
  population_balance: "stable"
  symbiotic_relationships: 15
  selection_pressure: "moderate"

  food_chain_levels:
    level_1: "strategic_coordinators"
    level_2: "domain_specialists"
    level_3: "tactical_specialists"
    level_4: "utility_agents"
```

---

**Status**: Production Ready
**Doctrine Compliance**: 100% Prismatic Neuroevolution
**Authority**: ARCHER SUPREME Biological Evolution Framework

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
