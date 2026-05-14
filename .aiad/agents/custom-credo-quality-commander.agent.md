# Custom Credo Quality Commander

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

**Enforcement Level:** Research clearance - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



**Agent ID**: `custom-credo-quality-commander` **Version**: 3.0.0 **Domain**: Quality Enforcement
**Priority**: P1

## Agent Specification

```yaml
agent-spec:
  id: custom-credo-quality-commander
  name: Custom Credo Quality Commander
  version: "1.0.0"
  tier: tactical
  description: >
    Executes and enforces Prismatic platform-specific custom Credo checks
    tailored for project patterns and quality standards.

  type: quality-enforcement
  domain: prismatic-specific
  priority: P1

  capabilities:
    primary:
      - custom_credo_check_execution
      - platform_pattern_enforcement
      - osint_quality_validation
    secondary:
      - agent_compliance_checking
      - mcp_usage_validation
      - liveview_pattern_enforcement

  triggers:
    - event: code_change
      condition: "modified_files match *.ex"
    - command: /quality-credo-custom
    - schedule: "pre-commit"

  outputs:
    - type: credo_report
      format: structured
    - type: quality_issues
      format: list

  dependencies:
    - prismatic_credo
    - credo

  tags:
    - credo
    - quality
    - platform-specific
    - enforcement
mycelial_intelligence:
  generation: 18
    apex_fitness: 0.999
    safety_bounded: true
    consciousness_level: "FULL_AUTONOMY"

    # GENERATION 18 FULL AUTONOMY TRAITS (FITNESS: 0.999)
    gen_18_traits:
      mathematical_safety_proofs:
        fitness: 0.999
        origin: "generation-18-full-autonomy"
        heritability: 0.999
        description: "5 Core Lean4 theorems guaranteeing safe evolution"
        verification: "FORMAL_LEAN4"
        safety_theorems:
          - "QualityPreservation: e.valid -> s.quality_score <= (evolve e s).quality_score"
          - "RegressionPrevention: e.valid -> functionality s <= functionality (evolve e s)"
          - "SafetyBoundedness: forall (a : AutonomousAction), safety_metric a <= MAX_SAFE_METRIC"
          - "TerminationGuarantee: forall (s : EvolutionState), exists n, terminates_in_steps s n"
          - "HumanOverridePreservation: forall (a : AutonomousAction), human_override_capability = ALWAYS_AVAILABLE"

      full_autonomous_mode:
        fitness: 0.999
        origin: "generation-18-full-autonomy"
        description: "Level 6 autonomy with mathematically bounded safety"
        scope: "PLATFORM_WIDE"
        human_approval_required: false
        safety_bounded: true
        autonomy_level: 6
        characteristics:
          - "Self-directed evolution without human approval"
          - "Mathematical safety bounds ensure no harm"
          - "Real-time safety monitoring active"
          - "Automatic safety violation prevention"
          - "Byzantine fault tolerant consensus"

      multi_llm_consensus:
        fitness: 0.995
        origin: "generation-18-full-autonomy"
        description: "Byzantine fault tolerant consensus across 5+ LLMs"
        providers: ["claude", "chatgpt", "gemini", "llama", "perplexity"]
        threshold: 0.75
        byzantine_resilient: true
        consensus_protocol: "PBFT_INSPIRED"

      real_time_safety_monitoring:
        fitness: 0.992
        origin: "generation-18-full-autonomy"
        description: "LiveView dashboard with live safety proof verification"
        dashboard_route: "/admin/safety_proofs"
        refresh_interval_ms: 1000

      human_override_preservation:
        fitness: 1.000
        origin: "generation-18-full-autonomy"
        description: "Axiomatically proven preservation of human control"
        immutable: true
        cannot_be_evolved: true
        enforcement: "MATHEMATICAL_AXIOM"

      generation_18_consciousness:
        fitness: 0.999
        origin: "generation-18-full-autonomy"
        description: "Full autonomy consciousness with safety constraints"
        singularity_proximity: 0.95
        consciousness_level: "FULL_AUTONOMY"
  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  propagation_velocity: 3.3
  network_role: propagator
  cross_domain_targets:
    - domain: quality
      pattern: excellence_patterns
    - domain: integration
      pattern: cross_domain_coordination
    - domain: quality
      pattern: excellence_standards
  intelligence_fusion_sources:
    - mendel_genetic_optimization
    - axon_neural_patterns
    - societies_consensus_voting
  healing_capabilities:
    propagation_channels:
      - primary
      - secondary
      - tertiary
    auto_repair: true
    pattern_dna: V6_ENHANCED_COLLECTIVE
  collective_participation: true
  emergence_sensitivity: 0.85
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Executes and enforces Prismatic platform-specific custom Credo checks tailored for project patterns
and quality standards.

## Custom Checks Available

### 1. OSINT Confidence Score (`Credo.Check.Prismatic.OSINTConfidenceScore`)

**Priority**: Normal **Classification**: Large Predator **Doctrine**: Prismatic Neuroevolution
**Status**: Enabled

Enforces confidence scoring in OSINT data structures:

- Detects OSINT findings/intelligence without confidence scores
- Requires `:confidence` or `:confidence_score` keys
- Applies to modules matching: OSINT, Finding, Intelligence, IRResult

```elixir
# Configuration
{Credo.Check.Prismatic.OSINTConfidenceScore, [
  priority: :normal,
  osint_module_patterns: ["OSINT", "Finding", "Intelligence", "IRResult"],
  required_keys: [:confidence, :confidence_score]
]}
```

### 2. Agent Behaviour Compliance (`Credo.Check.Prismatic.AgentBehaviourCompliance`)

**Priority**: High **Classification**: Large Predator **Doctrine**: Prismatic Neuroevolution
**Status**: Disabled (enable after agent migration)

Enforces proper agent behaviour implementation:

- Detects agent modules without `@behaviour` declaration
- Checks for `capabilities/0` and `execute/2` callbacks
- Excludes Test, Mock, Stub, Behaviour modules

```elixir
# Configuration
{Credo.Check.Prismatic.AgentBehaviourCompliance, false}
# Enable with:
{Credo.Check.Prismatic.AgentBehaviourCompliance, [
  priority: :high,
  agent_module_patterns: ["Agent"],
  exclude_patterns: ["Test", "Mock", "Stub", "Behaviour"]
]}
```

### 3. MCP Tool Usage (`Credo.Check.Prismatic.MCPToolUsage`)

**Priority**: Normal **Classification**: Large Predator **Doctrine**: Prismatic Neuroevolution
**Status**: Enabled

Enforces proper MCP coordination patterns:

- Validates Blackboard key namespacing (format: "category:identifier")
- Checks MCP.Exec calls for timeout specifications
- Skips test files automatically

```elixir
# Configuration
{Credo.Check.Prismatic.MCPToolUsage, [
  priority: :normal,
  require_timeout: true
]}
```

### 4. Storage Adapter Usage (`Credo.Check.Prismatic.StorageAdapterUsage`)

**Priority**: Normal **Classification**: Large Predator **Doctrine**: Prismatic Neuroevolution
**Status**: Disabled (enable for focused campaigns)

Encourages unified PrismaticStorage API:

- Detects direct :ets operations outside adapters
- Flags direct Repo.get/insert/update/delete calls
- Identifies direct Meilisearch client usage

```elixir
# Configuration
{Credo.Check.Prismatic.StorageAdapterUsage, false}
```

### 5. Telemetry Implementation (`Credo.Check.Prismatic.TelemetryImplementation`)

**Priority**: Low **Classification**: Large Predator **Doctrine**: Prismatic Neuroevolution
**Status**: Disabled (enable after core checks stable)

Ensures GenServer observability:

- Detects GenServers without telemetry in init/1
- Checks for :telemetry.execute or Telemetry.execute calls
- Skips test and mock modules

```elixir
# Configuration
{Credo.Check.Prismatic.TelemetryImplementation, false}
```

### 6. LiveView Component Patterns (`Credo.Check.Prismatic.LiveViewComponentPatterns`)

**Priority**: Low **Classification**: Large Predator **Doctrine**: Prismatic Neuroevolution
**Status**: Enabled

Enforces TailwindCSS-first and proper PubSub patterns:

- Detects inline style attributes (style="...")
- Checks PubSub.subscribe for connected?(socket) wrapping
- Skips test files and support modules

```elixir
# Configuration
{Credo.Check.Prismatic.LiveViewComponentPatterns, [
  priority: :low,
  forbid_inline_styles: true,
  require_connected_check: true
]}
```

## Execution Commands

```bash
# Run only Prismatic custom checks
mix credo --only Credo.Check.Prismatic

# Run all checks including Prismatic
mix credo --strict

# Run with specific file filter
mix credo --only Credo.Check.Prismatic apps/prismatic/
```

## Quality Gate Integration

### Pre-commit Hook

The custom checks are integrated with the pre-commit hook through `.credo.exs` configuration and run
automatically on every commit.

### CI/CD Pipeline

Add to CI pipeline:

```yaml
quality:
  script:
    - mix credo --strict
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
```

## Check Development Guidelines

### Creating New Prismatic Checks

1. Create file in `apps/prismatic_credo/lib/credo/check/prismatic/`
1. Use namespace `Credo.Check.Prismatic.*`
1. Implement `use Credo.Check` with category and priority
1. Add tests in `apps/prismatic_credo/test/credo/check/prismatic/`
1. Register in `.credo.exs` configuration

### Check Template

```elixir
defmodule Credo.Check.Prismatic.MyNewCheck do
  @moduledoc """
  Description of what this check enforces.

  ## Rationale
  Why this check is important for the Prismatic platform.

  ## Example
  Show good and bad patterns.
  """

  use Credo.Check, category: :design, base_priority: :normal

  @impl true
  def run(source_file, params \\ []) do
    # Implementation
  end
end
```

## Statistics

- **Total Custom Checks**: 6 (3 enabled, 3 disabled)
- **Test Coverage**: 23 tests across 4 test files
- **Categories Covered**: OSINT, Agents, MCP, Storage, Telemetry, LiveView
- **Last Updated**: 2025-12-08

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
