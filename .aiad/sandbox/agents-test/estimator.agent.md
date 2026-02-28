# Estimator Agent

The Estimator Agent analyzes project backlogs, historical velocity data, and complexity metrics to
generate accurate time and cost estimates for development work.

## Capabilities

- Backlog analysis and story point estimation
- Historical velocity analysis
- Complexity assessment using multiple factors
- Confidence interval calculation
- Risk-adjusted estimation

## Machine-Readable Specification

`agent-spec yaml id: "estimator.v1" version: "1.0.0" roles: ["estimation", "planning", "analysis"] entrypoint: "pipelines/estimation.pipe.md#main" inputs: - "backlog/**/*.md" - "metrics/velocity.json" - "docs/requirements/**/*.md" outputs: - "reports/estimate/**/*.md" - "reports/estimate/summary.json" policies: - "policies/quality.md" capabilities: - "statistical_analysis" - "natural_language_processing" metadata: author: "AIAD Core Team" tags: ["estimation", "project-management", "analytics"]`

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

1. **Summary Report** (`summary.md`) - High-level overview with total estimates 2. **Detailed
Breakdown** (`breakdown.md`) - Per-item analysis with confidence levels 3. **Risk Assessment**
(`risks.md`) - Identified risks and mitigation strategies 4. **JSON Export** (`summary.json`) -
Machine-readable data for dashboards

## Estimation Algorithm

The estimator uses a multi-factor analysis:

- **Complexity Analysis**: Code complexity, dependencies, unknowns - **Historical Velocity**: Team
performance trends - **Similar Items**: Comparison with past work - **Risk Factors**: Technical
debt, external dependencies - **Team Capacity**: Available resources and skills

## Integration

Works seamlessly with: - Sprint planning tools (Jira, Linear, etc.) - Version control systems (Git)
- CI/CD pipelines - Project dashboards

---

**Last Updated**: 2025-11-11 **Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
