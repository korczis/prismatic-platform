# Estimation Pipeline

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

This pipeline orchestrates the end-to-end estimation process, from backlog analysis to report
generation.

## Machine-Readable Specification

`pipeline-spec yaml id: "estimation" version: "1.0.0" name: "Estimation Pipeline" description: "Comprehensive estimation workflow with quality gates" steps: - id: "parse_backlog" action: "Parse backlog items and extract requirements" agent: "estimator.v1" inputs: - "backlog/**/*.md" outputs: - ".aiad/tmp/parsed-backlog.json" - id: "load_velocity" action: "Load historical velocity metrics" agent: "estimator.v1" inputs: - "metrics/velocity.json" outputs: - ".aiad/tmp/velocity-data.json" - id: "analyze_complexity" action: "Analyze complexity of each backlog item" agent: "estimator.v1" inputs: - ".aiad/tmp/parsed-backlog.json" outputs: - ".aiad/tmp/complexity-analysis.json" condition: "parse_backlog.success" - id: "calculate_estimates" action: "Calculate time/cost estimates with confidence intervals" agent: "estimator.v1" inputs: - ".aiad/tmp/complexity-analysis.json" - ".aiad/tmp/velocity-data.json" outputs: - ".aiad/tmp/estimates.json" condition: "analyze_complexity.success && load_velocity.success" - id: "assess_risks" action: "Identify and quantify estimation risks" agent: "estimator.v1" inputs: - ".aiad/tmp/estimates.json" - ".aiad/tmp/complexity-analysis.json" outputs: - ".aiad/tmp/risks.json" condition: "calculate_estimates.success" - id: "generate_reports" action: "Generate human-readable and machine-readable reports" agent: "estimator.v1" inputs: - ".aiad/tmp/estimates.json" - ".aiad/tmp/risks.json" outputs: - "reports/estimate/summary.md" - "reports/estimate/breakdown.md" - "reports/estimate/risks.md" - "reports/estimate/summary.json" condition: "assess_risks.success" - id: "validate_quality" action: "Run quality gates on generated reports" agent: "estimator.v1" inputs: - "reports/estimate/**/*.md" outputs: - "reports/estimate/quality-check.log" condition: "generate_reports.success" policies: - "policies/quality.md" metadata: author: "AIAD Core Team" estimated_duration: "5-10 minutes" tags: ["estimation", "automation"]`

## Pipeline Flow

```mermaid
graph TD
    A[Parse Backlog] --> C[Analyze Complexity]
    B[Load Velocity] --> D[Calculate Estimates]
    C --> D
    D --> E[Assess Risks]
    E --> F[Generate Reports]
    F --> G[Validate Quality]
```

## Steps Description

### 1. Parse Backlog

Extracts structured data from markdown backlog files: - User stories and requirements - Acceptance
criteria - Dependencies and blockers - Priority and urgency markers

### 2. Load Velocity

Retrieves historical velocity metrics: - Team capacity over time - Completed story points per sprint
- Velocity trends and patterns

### 3. Analyze Complexity

Assesses complexity using multiple factors: - Technical complexity (algorithms, integrations) -
Domain complexity (business logic) - Uncertainty level (unknowns, research needed) - Dependency
count (external systems)

### 4. Calculate Estimates

Generates estimates using statistical methods: - Base estimate (most likely scenario) - Optimistic
estimate (best case) - Pessimistic estimate (worst case) - Confidence interval (statistical range)

### 5. Assess Risks

Identifies and quantifies risks: - Technical risks (complexity, unknowns) - Resource risks
(availability, skills) - External risks (dependencies, APIs) - Mitigation strategies

### 6. Generate Reports

Creates output artifacts: - Executive summary for stakeholders - Detailed breakdown for developers -
Risk assessment for project managers - JSON export for dashboards

### 7. Validate Quality

Ensures report quality: - All required sections present - Numbers add up correctly - Formatting is
consistent - No placeholder text remaining

## Error Handling

If any step fails: - Log error details - Skip dependent steps - Generate partial report if possible
- Emit telemetry event for monitoring

## Performance

Typical execution time: - Small backlog (<10 items): 1-2 minutes - Medium backlog (10-50 items): 3-5
minutes - Large backlog (50+ items): 5-10 minutes

---

**Status**: Production Ready **Last Updated**: 2025-11-11

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
