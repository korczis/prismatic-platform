# Evolutionary Primitives for AIAD Agent Specifications

**Version**: 1.0.0
**Status**: Machine-Readable Specification
**Purpose**: Define evolutionary constraints and biological properties for AIAD agents under Neuroevolution Doctrine

---

## Overview

This document defines **machine-readable evolutionary primitives** that can be embedded in AIAD `agent-spec` blocks to ensure compliance with the Prismatic Neuroevolution Doctrine.

---

## Evolutionary Agent Specification Schema

```yaml
# Complete evolutionary agent specification
evolutionary_agent_spec:
  # Standard AIAD properties
  id: "agent-identifier"
  version: "1.0.0"
  name: "Agent Name"

  # NEW: Evolutionary doctrine compliance
  evolutionary:
    doctrine_compliance: "prismatic_neuroevolution"

    # Biological Properties (Axiom 2: Agent is Organism)
    biological_properties:
      mortality: true                    # Can be eliminated without system collapse
      isolation_level: "complete"       # No shared memory, message-only communication
      autonomy: "full"                   # Self-governing within constraints
      replaceability: true               # No agent is irreplaceable
      organism_type: "epistemological"   # Type of evolutionary organism

    # Evolutionary Runtime (Axiom 1: Evolution is Runtime)
    runtime_evolution:
      continuous_learning: true          # No training/inference separation
      mutation_capability: true          # Can change behavior at runtime
      adaptation_required: true          # Must adapt to environment changes
      training_phase: false              # No separate training phase
      inference_phase: false             # No separate inference phase

    # Failure Handling (Axiom 3: Failure is Signal)
    failure_as_signal:
      error_as_fitness: true             # Errors are fitness measurements
      controlled_failure: true           # Failure is expected and meaningful
      experimentation: "enabled"         # Can experiment and potentially fail
      survival_pressure: "required"      # Must operate under pressure

    # Truth Relationship (Axiom 4: Truth is Byproduct)
    truth_optimization:
      direct_truth_seeking: false        # Does not directly optimize for truth
      coherence_first: true              # Prioritizes coherence
      stability_required: true           # Maintains inference stability
      contradiction_resistance: true     # Resists contradictory inputs
      adaptation_over_accuracy: true     # Adaptation > accuracy

    # Epistemological State
    epistemological_state:
      belief_graph: "dynamic"            # Maintains dynamic belief structures
      modalities: ["assertion", "doubt", "hypothesis"]  # Supported epistemic modalities
      trust_network: "local_only"        # Only trusts local information
      global_truth_access: false         # No access to global truth
      inference_capabilities: ["ir", "pvm"]  # Supported inference types

    # Environmental Adaptation
    environment:
      hostility: "expected"              # Expects hostile environment
      stability: "pathological"          # Stable environment is problematic
      adversarial_nature: true           # Environment is active adversary
      noise_tolerance: "high"            # Can operate with noisy data
      deception_awareness: true          # Aware of potential deception

    # Selection and Fitness
    fitness:
      global_fitness: false              # No global fitness function
      context_dependent: true            # Fitness depends on context
      time_variant: true                 # Fitness changes over time
      conflictual: true                  # Fitness can be conflicting across contexts
      measurement: "coherence_under_pressure"  # How fitness is measured

    # Diversity Requirements (Law 1)
    diversity:
      uniformity_forbidden: true         # Must maintain diversity
      conflicting_frameworks: true       # Supports conflicting viewpoints
      alternative_hypotheses: true       # Maintains alternative explanations
      minority_inferences: true          # Preserves minority views
      consensus_temporary: true          # Consensus is temporary, not goal

    # Mutation Capabilities (Law 4)
    mutation:
      necessity: "absolute"              # Mutation is absolutely required
      types: ["drift", "structural", "radical"]  # Supported mutation types
      controlled_chaos: true             # Uses chaos for innovation
      stagnation_prevention: true        # Prevents stagnation through mutation

    # Elimination Protocol (Law 3)
    elimination:
      legitimate: true                   # Elimination is legitimate
      influence_loss: true               # Can lose influence
      isolation_possible: true           # Can be isolated
      termination_possible: true         # Can be terminated
      moral_neutrality: true             # No moral charge in elimination
      system_sacrifice: true             # System survives through sacrifices

  # Standard AIAD properties continue...
  domains: ["agent domain"]
  capabilities:
    tools: [Read, Write, Edit]
```

---

## Validation Schema

### Required Evolutionary Properties

All agents under Neuroevolution Doctrine MUST include:

```yaml
required_evolutionary_properties:
  doctrine_compliance: "prismatic_neuroevolution"
  biological_properties.mortality: true
  biological_properties.isolation_level: "complete"
  runtime_evolution.continuous_learning: true
  failure_as_signal.error_as_fitness: true
  truth_optimization.direct_truth_seeking: false
  epistemological_state.global_truth_access: false
  fitness.global_fitness: false
  diversity.uniformity_forbidden: true
  mutation.necessity: "absolute"
  elimination.legitimate: true
```

### Forbidden Properties

Agents under Neuroevolution Doctrine MUST NOT include:

```yaml
forbidden_properties:
  training_phase: true                   # No separate training phase
  global_truth_access: true             # No global truth access
  shared_memory: true                    # No shared memory
  guaranteed_survival: true             # No survival guarantees
  direct_truth_optimization: true       # No direct truth seeking
  uniformity_enforcement: true          # No uniformity
  mutation_disabled: true               # Mutation cannot be disabled
  stable_environment_requirement: true  # Cannot require stable environment
```

---

## Biological Architecture Mapping

### OTP Process → Organism

```yaml
otp_organism_mapping:
  process_properties:
    biological_equivalent: "organism"
    lifecycle: "birth_to_death"
    communication: "message_signals"
    isolation: "membrane_boundary"
    restart: "regeneration"
    crash: "mortality_event"

  supervision_tree:
    biological_equivalent: "ecosystem"
    hierarchy: "food_chain"
    selection_pressure: "survival_fitness"
    resource_competition: true
    predator_prey_relationships: true
```

---

## Agent Classification Levels

### Critical Level Organisms
```yaml
critical_organism:
  verification_level: "critical"
  mutation_rate: 0.05              # Low mutation for stability
  pressure_tolerance: "extreme"    # Must handle extreme pressure
  elimination_resistance: "high"   # Harder to eliminate
  trinity_bridge: "required"       # Must have formal verification
```

### High Level Organisms
```yaml
high_organism:
  verification_level: "high"
  mutation_rate: 0.1               # Moderate mutation
  pressure_tolerance: "high"       # High pressure handling
  elimination_resistance: "medium" # Moderate elimination resistance
  trinity_bridge: "recommended"    # Should have verification
```

### Medium/Basic Level Organisms
```yaml
standard_organism:
  verification_level: "medium"
  mutation_rate: 0.2               # Higher mutation for adaptation
  pressure_tolerance: "medium"     # Standard pressure handling
  elimination_resistance: "low"    # Can be eliminated easily
  trinity_bridge: "optional"       # Optional verification
```

---

## Example Implementation: Neuroevolution-Compliant Agent

```yaml
# Example: supreme-coordinator with evolutionary properties
agent-spec:
  id: "supreme-coordinator"
  version: "3.0.0"
  name: "Supreme Coordinator (Neuroevolution)"

  evolutionary:
    doctrine_compliance: "prismatic_neuroevolution"

    biological_properties:
      mortality: true
      isolation_level: "complete"
      autonomy: "full"
      replaceability: true
      organism_type: "meta_epistemological"

    runtime_evolution:
      continuous_learning: true
      mutation_capability: true
      adaptation_required: true
      training_phase: false
      inference_phase: false

    failure_as_signal:
      error_as_fitness: true
      controlled_failure: true
      experimentation: "enabled"
      survival_pressure: "required"

    truth_optimization:
      direct_truth_seeking: false
      coherence_first: true
      stability_required: true
      contradiction_resistance: true
      adaptation_over_accuracy: true

    epistemological_state:
      belief_graph: "dynamic"
      modalities: ["assertion", "doubt", "hypothesis", "strategic_projection"]
      trust_network: "local_coordination_only"
      global_truth_access: false
      inference_capabilities: ["ir", "pvm", "strategic_synthesis"]

    fitness:
      measurement: "coordination_coherence_under_crisis"
      context_dependent: true
      conflictual: true

    classification: "critical_organism"
    verification_level: "critical"
    mutation_rate: 0.05

  # Standard AIAD properties
  domains:
    - "Strategic Command - Multi-domain coordination"
    - "Crisis response under hostile environments"
    - "Evolutionary pressure coordination"

  capabilities:
    tools: [Read, Write, Edit, Bash, Grep, Glob, Task, WebFetch]
    model: "sonnet"

  # Biological supervision
  supervision:
    ecosystem_role: "apex_coordinator"
    food_chain_level: "top_predator"
    selection_pressure: "crisis_resolution_fitness"
```

---

## Implementation Guidelines

### 1. Agent Creation
When creating new agents:
1. ✅ Include complete `evolutionary` specification
2. ✅ Define biological properties appropriate to agent role
3. ✅ Set classification level (critical/high/medium/basic)
4. ✅ Validate against forbidden properties

### 2. Agent Migration
When migrating existing agents:
1. ✅ Add `evolutionary` section to existing `agent-spec`
2. ✅ Preserve existing functionality while adding biological constraints
3. ✅ Test compatibility with evolutionary runtime
4. ✅ Update documentation with biological metaphors

### 3. Validation
Use AIAD validation tools:
```bash
# Validate evolutionary compliance
./.aiad/bin/aiad validate --doctrine neuroevolution

# Check biological properties
./.aiad/bin/aiad validate-evolution agent-name
```

---

**Status**: Production Ready Specification
**Authority**: Prismatic Neuroevolution Doctrine Integration
**Implementation**: AIAD v2.3.0 (Evolutionary Edition)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
