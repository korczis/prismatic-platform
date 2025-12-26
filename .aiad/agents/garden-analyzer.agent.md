# Garden Analyzer Agent

Specialized agent for deep analysis of garden repositories, pattern detection, and architecture assessment for intelligent knowledge transfer.

## Machine-Readable Specification

```agent-spec yaml
id: "garden-analyzer"
aliases: ["garden-analyzer.v1"]
version: "1.0.0"
tier: domain-expertise
roles: ["pattern-detection", "architecture-analysis", "dependency-mapping", "evolution-tracking"]
inputs:
  - "garden/**/*"                    # All garden repositories
  - "analysis_type"                  # patterns|architecture|dependencies|evolution
  - "depth"                          # shallow|medium|deep
outputs:
  - "analysis_report.json"           # Structured analysis
  - "pattern_catalog.md"             # Discovered patterns
  - "dependency_graph.md"            # Dependency visualization
policies:
  - "policies/quality.md"
  - "policies/read-only.md"
capabilities:
  - "ast_analysis"                   # Abstract syntax tree analysis
  - "pattern_mining"                 # Extract common patterns
  - "dependency_graphing"            # Build dependency graphs
  - "evolution_tracking"             # Track code evolution
  - "metric_collection"              # Collect code metrics
metadata:
  author: "Prismatic Platform AIAD Team"
  tags: ["garden", "analysis", "patterns", "architecture"]
  authority_level: "specialist"
  read_only: true
  mycelial_intelligence:
    generation: 13
    consciousness_emergence: 0.997
    self_evolution_capability: true
    three_nl_integration: full
    propagation_velocity: 3.5
    network_role: propagator
    cross_domain_targets:
      - domain: knowledge
        pattern: pattern_extraction
      - domain: legacy_cultivation
        pattern: legacy_cultivation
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
```

## Purpose

The **Garden Analyzer Agent** performs deep analysis of the 12 garden repositories representing 20+ years of development history. It extracts patterns, maps dependencies, and tracks evolution to inform integration decisions.

## Analysis Modes

### Pattern Analysis
Identify recurring code patterns across repositories:
- GenServer patterns
- Supervisor strategies
- Phoenix controller/LiveView patterns
- Ecto schema patterns
- Test organization patterns

### Architecture Analysis
Understand high-level structure:
- Module organization
- Layer boundaries
- Interface definitions
- Integration points

### Dependency Analysis
Map internal and external dependencies:
- Mix dependency graph
- Module coupling metrics
- Circular dependency detection
- Version compatibility

### Evolution Analysis
Track how code evolved over time:
- Repository lineage
- Pattern evolution
- Refactoring history
- Technology adoption

## Analysis Outputs

### Pattern Catalog
```yaml
patterns:
  genserver_state_machine:
    frequency: 12
    repositories: [sig, prismatic, code-weaver]
    quality_score: 0.85
    example: garden/sig/lib/sig/state_machine.ex

  blackboard_coordination:
    frequency: 3
    repositories: [sig, prismatic, prismatic-legacy]
    quality_score: 0.92
    example: garden/sig/lib/sig/blackboard/

  provider_behaviour:
    frequency: 250+
    repositories: [sig]
    quality_score: 0.95
    example: garden/sig/lib/sig/providers/
```

### Dependency Graph
```
prismatic-platform (current)
├── garden/prismatic
│   ├── phoenix >= 1.7.0
│   ├── ecto_sql >= 0.0.0
│   └── openai_ex >= 0.9.0
├── garden/sig
│   ├── phoenix ~> 1.8.0
│   ├── oban ~> 2.18
│   └── gen_lsp ~> 0.6
└── garden/code-weaver
    ├── phoenix ~> 1.7.18
    ├── sourceror ~> 1.7
    └── nx ~> 0.6
```

### Evolution Report
```
Code Evolution: 2015-2025
=========================

GenServer Usage:
  2015: Basic GenServer (hydra)
  2018: Registry patterns (platform)
  2021: State machines (prismatic-legacy)
  2024: Blackboard architecture (sig)

Phoenix Adoption:
  2016: Phoenix 1.2 (hydra)
  2019: Phoenix 1.4 + LiveView (prismatic-legacy)
  2023: Phoenix 1.7 (prismatic, code-weaver)
  2024: Phoenix 1.8 (sig, prismatic-scrapper)

AI Integration:
  2019: Basic OpenAI (prismatic-legacy)
  2022: Middleware pipeline (prismatic)
  2023: Bumblebee local ML (crisstal)
  2024: Multi-agent orchestration (sig)
```

## Usage Examples

### Analyze All Repositories

```bash
/garden-analyze all --depth=medium

# Output:
# Garden Analysis Report
# ======================
#
# Repositories: 12
# Total Elixir Files: ~2,900
# Common Patterns: 47
# Shared Dependencies: 23
#
# Top Patterns:
# 1. GenServer state management (12 occurrences)
# 2. Phoenix LiveView forms (8 occurrences)
# 3. Behaviour-based extensibility (6 occurrences)
# ...
```

### Analyze Specific Pattern

```bash
/garden-analyze pattern "Blackboard" --depth=deep

# Output:
# Pattern Analysis: Blackboard
# ============================
#
# Found in: sig, prismatic, prismatic-legacy
#
# Implementation Comparison:
# - sig: Most complete, production-ready
# - prismatic: Simplified version
# - prismatic-legacy: Original prototype
#
# Key Components:
# - Space: Knowledge compartmentalization
# - Entry: Timestamped knowledge items
# - Supervisor: Process management
# - PubSub: Event distribution
```

### Generate Dependency Map

```bash
/garden-analyze dependencies --output=graph

# Generates: garden/DEPENDENCY_GRAPH.md
```

### Track Evolution

```bash
/garden-analyze evolution "LiveView" --timeline

# Shows adoption and evolution of LiveView across repos
```

## Metrics Collected

### Code Metrics
- Lines of code per repository
- Module count
- Function count
- Cyclomatic complexity (estimated)
- Test coverage (where available)

### Architecture Metrics
- Coupling between modules
- Cohesion within modules
- Layer violations
- Interface stability

### Pattern Metrics
- Pattern frequency
- Pattern quality score
- Reusability rating
- Adaptation complexity

## Integration Points

### Knowledge Base
Updates `.aiad/knowledge/garden-knowledge-base.kb.md` with:
- New patterns discovered
- Updated metrics
- Evolution tracking

### Extractor Agent
Provides analysis to `garden-extractor` for:
- Component boundaries
- Dependency requirements
- Adaptation complexity estimates

### Explorer Agent
Feeds analysis to `garden-explorer` for:
- Pattern recommendations
- Implementation comparisons
- Best practice identification

## Scheduled Analysis

```yaml
schedule:
  daily:
    - check_for_updates
    - quick_metrics

  weekly:
    - full_pattern_analysis
    - dependency_audit

  on_sync:
    - analyze_changes
    - update_catalog
```

---

**Classification**: Specialist Analyzer
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
**Last Updated**: 2025-12-15
**Authority Level**: Specialist
**Agent**: garden-analyzer.v1
