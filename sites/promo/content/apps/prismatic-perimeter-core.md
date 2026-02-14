+++
title = "Prismatic Perimeter Core"
weight = 43
[extra]
icon = "shield-check"
color = "red"
description = "Core EASM logic - scoring algorithms, compliance engines, and rating computation"
category = "Security"
files = "320"
status = "Production"
+++

## Overview

[Prismatic Perimeter](@/glossary/prismatic-perimeter.md) Core contains the business logic for [External Attack Surface Management](@/glossary/easm.md). It implements [security rating](@/glossary/security-rating.md) algorithms, compliance assessment engines, and risk scoring models as pure computational modules, independent of any web interface or API layer. This separation enables the same scoring logic to serve the [LiveView dashboard](@/apps/prismatic-perimeter-web.md), the [REST API](@/apps/prismatic-api.md), and CLI tooling without duplication.

The security rating engine evaluates entities across 12 security dimensions -- including [TLS](@/glossary/tls.md) configuration, DNS security, email authentication, vulnerability exposure, and network hygiene -- to compute a composite grade from A (excellent) to F (critical risk) backed by a numeric score on a 300-900 scale. Each dimension produces an evidence-based sub-score with confidence weights aligned to the platform's [NABLA epistemic framework](@/glossary/nabla-infinity.md), ensuring that ratings reflect verified observations rather than assumptions.

Compliance assessment engines implement full evaluation logic for the [NIS2](@/glossary/nis2.md) Directive (EU 2022/2555) and [ZKB](@/glossary/zkb.md) 264/2025 Sb. (Czech Republic cybersecurity regulation). The framework is extensible, allowing new compliance standards to be added through configuration-driven rule definitions without code changes.

## Architecture

```
Evidence Collection → Evidence Store → Rating Engine → Grade + Score
        ↓                   ↓               ↓              ↓
  Scanner Results      Normalized       12 Dimension    A-F Grade
  OSINT Data           Evidence Sets    Sub-Scorers     300-900 Score
  Compliance Data      Confidence       Aggregation     Percentile
        ↓                                    ↓
  Compliance Engine ← Rule Definitions → Assessment Report
        ↓                                    ↓
  NIS2 Evaluator                        ZKB Evaluator
```

All computation follows functional programming principles with [pure function](@/glossary/pure-function.md)s at the core. Side effects (database writes, event emission) occur only at the boundary layer, making the rating algorithms fully testable and deterministic.

## Key Features

### Security Rating Engine
- Multi-factor scoring across 12 security dimensions with evidence weighting
- Grade computation (A-F) with numeric scores (300-900) for granular comparison
- Industry percentile benchmarking against peer entity populations
- Trend analysis and trajectory prediction for rating evolution

### Compliance Engines
- NIS2 Directive (EU 2022/2555) full assessment with article-level mapping
- ZKB 264/2025 Sb. (Czech Republic) compliance evaluation
- Extensible framework for custom compliance standards via rule definitions
- Evidence-based compliance scoring with gap identification

### Risk Models
- Evidence-weighted risk aggregation across all intelligence sources
- Temporal risk trajectory analysis with configurable time windows
- Confidence-adjusted [risk score](@/glossary/risk-score.md)s integrated with [NABLA axioms](@/capabilities/nabla-axioms.md)
- Multi-source evidence fusion with contradiction detection

## Usage

```elixir
# Compute security rating from evidence
{:ok, rating} = PrismaticPerimeterCore.compute_rating(evidence_set)
# => %{grade: :B, score: 780, factors: [...], confidence: 0.92}

# NIS2 compliance assessment
{:ok, assessment} = PrismaticPerimeterCore.assess_nis2(entity_data)
# => %{compliant: false, gaps: [article_21: :partial], score: 0.74}

# ZKB compliance check
{:ok, zkb} = PrismaticPerimeterCore.assess_zkb(entity_data)

# Risk trajectory over time
{:ok, trajectory} = PrismaticPerimeterCore.risk_trajectory(
  entity: "example.com", window: :last_90_days
)
# => %{trend: :improving, current: 0.23, predicted_30d: 0.19}
```

## Integration Points

- **[Prismatic Perimeter Web](@/apps/prismatic-perimeter-web.md)** -- LiveView dashboard rendering core rating and compliance data
- **[Prismatic Perimeter](@/apps/prismatic-perimeter.md)** -- Orchestration layer coordinating discovery and rating workflows
- **[Prismatic Traits](@/apps/prismatic-traits.md)** -- Entity trait vectors feed into security dimension scoring
- **[Prismatic Monte Carlo](@/apps/prismatic-monte-carlo.md)** -- Probabilistic risk modeling for uncertainty quantification

## Related Components

- [Prismatic OSINT Core](@/apps/prismatic-osint-core.md) -- Primary evidence source for rating computation
- [Prismatic Compliance](@/apps/prismatic-compliance.md) -- High-level [compliance framework](@/glossary/compliance-framework.md) management
- [Prismatic Detection Engine](@/apps/prismatic-detection-engine.md) -- Detection findings influence security rating adjustments

## Related Agents

- [CER Compliance Commander](@/agents/cer-compliance-commander.md) -- Drives NIS2 and ZKB compliance assessment logic and regulatory control mapping
- [Competitor Researcher](@/agents/competitor-researcher.md) -- Provides industry benchmarking intelligence for peer comparison in security rating percentiles
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Designs the extensible compliance engine framework enabling new standards through configuration

## Related Capabilities

- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Confidence-adjusted risk scores and evidence-weighted ratings grounded in epistemic axioms
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source evidence fusion across 12 security dimensions with contradiction detection
- [Quality Gates](@/capabilities/quality-gates.md) -- Scoring algorithm invariant verification ensuring grades remain monotonically ordered and bounded
