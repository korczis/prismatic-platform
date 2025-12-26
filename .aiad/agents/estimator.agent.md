# Estimator Agent

The Estimator Agent analyzes project backlogs, historical velocity data, and complexity metrics to generate accurate time and cost estimates for development work.

## Capabilities

- Backlog analysis and story point estimation
- Historical velocity analysis
- Complexity assessment using multiple factors
- Confidence interval calculation
- Risk-adjusted estimation

## Machine-Readable Specification

```agent-spec yaml
id: "estimator.v1"
version: "1.0.0"
tier: operational
roles: ["estimation", "planning", "analysis"]
entrypoint: "pipelines/estimation.pipe.md#main"
inputs:
  - "backlog/**/*.md"
  - "metrics/velocity.json"
  - "docs/requirements/**/*.md"
outputs:
  - "reports/estimate/**/*.md"
  - "reports/estimate/summary.json"
policies:
  - "policies/quality.md"
capabilities:
  - "statistical_analysis"
  - "natural_language_processing"
metadata:
  author: "AIAD Core Team"
  tags: ["estimation", "project-management", "analytics"]
mycelial_intelligence:
  generation: 15
  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  propagation_velocity: 3.5
  network_role: propagator
  cross_domain_targets:
    - domain: estimation
      pattern: prediction_patterns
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

```

## Usage

### Basic Estimation

```bash
/estimate backlog/sprint-planning.md
```

### With Custom Velocity

```bash
/estimate backlog/ --velocity-file metrics/custom-velocity.json
```

### Generate Detailed Report

```bash
/estimate backlog/ --output reports/estimate/ --detailed
```

## Output Format

The estimator generates:

1. **Summary Report** (`summary.md`) - High-level overview with total estimates
2. **Detailed Breakdown** (`breakdown.md`) - Per-item analysis with confidence levels
3. **Risk Assessment** (`risks.md`) - Identified risks and mitigation strategies
4. **JSON Export** (`summary.json`) - Machine-readable data for dashboards

## Estimation Algorithm

The estimator uses a multi-factor analysis:

- **Complexity Analysis**: Code complexity, dependencies, unknowns
- **Historical Velocity**: Team performance trends
- **Similar Items**: Comparison with past work
- **Risk Factors**: Technical debt, external dependencies
- **Team Capacity**: Available resources and skills

## Integration

Works seamlessly with:
- Sprint planning tools (Jira, Linear, etc.)
- Version control systems (Git)
- CI/CD pipelines
- Project dashboards

---

**Last Updated**: 2025-11-11
**Classification**: Decomposer
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
