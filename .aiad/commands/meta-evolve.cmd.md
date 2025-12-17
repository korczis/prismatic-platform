# /meta-evolve - Evolve the Evolution System

The `/meta-evolve` command enables the AIAD ecosystem to evolve its own evolutionary infrastructure.
This is true meta-evolution: the system improving its ability to improve itself.

```yaml
command-spec:
  id: "meta-evolve"
  name: "/meta-evolve"
  version: "1.0.0"
  description: "Evolve the evolution system itself - meta-recursive improvement"

  agent: "meta-evolution-orchestrator"

  # Command contributes to its own evolution
  evolution_loop:
    auto_genetic_encoding: true
    contributes_to_fitness: true

  actions:
    - introspect    # Self-analyze evolution effectiveness
    - feedback      # Report improvements back to system
    - genetic       # Extract improvements as genetic material
    - breed         # Create evolution variants
    - status        # Show meta-evolution state
    - heal          # Repair evolution infrastructure
    - amplify       # Amplify successful patterns
    - converge      # Force convergence of evolution branches

  parameters:
    action:
      type: string
      required: true
      enum: [introspect, feedback, genetic, breed, status, heal, amplify, converge]
      description: "Meta-evolution action to perform"

    scope:
      type: string
      required: false
      default: "ecosystem"
      enum: [ecosystem, agents, commands, workflows, patterns]
      description: "Scope of meta-evolution"

    depth:
      type: string
      required: false
      default: "standard"
      enum: [shallow, standard, deep, recursive]
      description: "Depth of analysis/operation"

    population_size:
      type: integer
      required: false
      default: 20
      description: "Population size for breeding operations"

    generations:
      type: integer
      required: false
      default: 5
      description: "Number of generations for evolution"

    fitness_threshold:
      type: float
      required: false
      default: 0.85
      description: "Minimum fitness for breeding selection"

    dry_run:
      type: boolean
      required: false
      default: false
      description: "Preview changes without applying"
```

## Actions

### introspect
Self-analyze the evolution system's effectiveness.

```bash
/meta-evolve introspect
/meta-evolve introspect --scope agents --depth deep
/meta-evolve introspect --scope ecosystem --depth recursive
```

**Output:**
- Evolution system health score
- Component effectiveness metrics
- Improvement opportunities
- Bottleneck identification
- Emergence detection status

### feedback
Report improvements and learnings back to the evolution system.

```bash
/meta-evolve feedback
/meta-evolve feedback --scope commands
/meta-evolve feedback --agent-improvements
```

**Output:**
- Feedback integration status
- Updated fitness scores
- Pattern propagation status
- Learning integration metrics

### genetic
Extract successful improvements as genetic material for future evolution.

```bash
/meta-evolve genetic
/meta-evolve genetic --from-emergent-patterns
/meta-evolve genetic --scope workflows
```

**Output:**
- Extracted genetic traits
- Fitness scores
- Inheritance candidates
- Mutation opportunities

### breed
Create evolution system variants through genetic operations.

```bash
/meta-evolve breed
/meta-evolve breed --population-size 50 --generations 10
/meta-evolve breed --fitness-threshold 0.9
```

**Output:**
- Generated variants
- Fitness evaluations
- Selection results
- Promoted improvements

### status
Show comprehensive meta-evolution status.

```bash
/meta-evolve status
/meta-evolve status --detailed
/meta-evolve status --scope agents
```

**Output:**
- Overall evolution health
- Component fitness scores
- Active evolution cycles
- Pending improvements
- Genealogy summary

### heal
Repair evolution infrastructure issues.

```bash
/meta-evolve heal
/meta-evolve heal --scope mycelial
/meta-evolve heal --aggressive
```

**Output:**
- Issues detected
- Repairs applied
- Health restoration status
- Prevention recommendations

### amplify
Amplify successful patterns across the ecosystem.

```bash
/meta-evolve amplify
/meta-evolve amplify --pattern "error-handling-v3"
/meta-evolve amplify --confidence 0.9
```

**Output:**
- Patterns amplified
- Propagation coverage
- Adoption metrics
- Impact assessment

### converge
Force convergence of divergent evolution branches.

```bash
/meta-evolve converge
/meta-evolve converge --strategy best-fitness
/meta-evolve converge --preserve-diversity
```

**Output:**
- Branches analyzed
- Convergence strategy
- Merged improvements
- Diversity metrics

## Examples

### Full Evolution Cycle

```bash
# 1. Analyze current state
/meta-evolve introspect --depth deep

# 2. Extract genetic material from successes
/meta-evolve genetic --from-emergent-patterns

# 3. Breed new variants
/meta-evolve breed --population-size 30 --generations 5

# 4. Report learnings back
/meta-evolve feedback

# 5. Check final status
/meta-evolve status --detailed
```

### Quick Health Check

```bash
/meta-evolve status
```

### Emergency Healing

```bash
/meta-evolve heal --aggressive
/meta-evolve converge --strategy best-fitness
```

### Pattern Amplification

```bash
# Identify high-fitness patterns
/meta-evolve introspect --scope patterns

# Amplify successful ones
/meta-evolve amplify --confidence 0.85
```

## Integration with Other Commands

| Command | Integration |
|---------|-------------|
| `/evolve` | Meta-evolve tracks /evolve effectiveness |
| `/mendelize` | Genetic operations feed into meta-evolution |
| `/mycelialize` | Pattern propagation informs meta-learning |
| `/orchestrate` | Coordination patterns become genetic material |

## Fitness Metrics

The meta-evolution system tracks:

```yaml
meta_evolution_fitness:
  evolution_effectiveness:
    description: "How well does evolution improve the system"
    weight: 0.3

  pattern_propagation_success:
    description: "Success rate of pattern spreading"
    weight: 0.2

  emergence_detection_rate:
    description: "How often new capabilities are detected"
    weight: 0.2

  feedback_loop_latency:
    description: "Speed of improvement integration"
    weight: 0.15

  diversity_maintenance:
    description: "Genetic diversity preservation"
    weight: 0.15
```

## Output Files

Meta-evolution generates:

- `.aiad/meta-evolution/effectiveness-scorecard.md`
- `.aiad/meta-evolution/fitness-landscape.json`
- `.aiad/meta-evolution/genetic-lineages.md`
- `.aiad/meta-evolution/emergence-log.md`
- `.aiad/meta-evolution/evolution-history.json`

## Related

- [Meta-Evolution Config](.aiad/meta-evolution/config.yaml)
- [Self-Aware Agent Template](.aiad/agents/templates/self-aware-agent.template.md)
- [Evolution Orchestrator](.aiad/agents/meta-evolution-orchestrator.agent.md)
- [/evolve Command](.aiad/commands/evolve.cmd.md)
- [/mendelize Command](.aiad/commands/mendelize.cmd.md)
- [/mycelialize Command](.aiad/commands/mycelialize.cmd.md)
