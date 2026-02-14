+++
title = "estimator"
weight = 153
[extra]
domain = "decomposer"
level = "L3"
description = "The Estimator Agent analyzes project backlogs, historical velocity data, and complexity metrics to"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "telemetry"]
domain_normalized = "general"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The Estimator Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Decomposer domain of the Prismatic Platform. This agent analyzes project backlogs, historical velocity data, and complexity [metrics](@/glossary/metrics.md) to produce evidence-based effort estimates for development tasks. By combining quantitative analysis of past performance with structural complexity assessment of proposed work, the Estimator delivers calibrated predictions that account for uncertainty and risk factors.

Estimation in a platform of this scale -- 90 [umbrella application](@/glossary/umbrella-application.md)s, 6,600+ source files, 430+ autonomous agents -- requires more than naive story-point assignment. The Estimator Agent examines task structure, identifies analogous historical tasks, measures the complexity of affected code regions through cyclomatic complexity and coupling metrics, and produces estimates with explicit confidence intervals. This approach eliminates the optimism bias that plagues manual estimation and provides planning decisions with quantified uncertainty.

## Operational Domain

The Decomposer domain handles the systematic breakdown of large objectives into estimable work units. The Estimator Agent operates at the estimation stage of this pipeline, receiving decomposed tasks and producing calibrated effort predictions. These estimates feed into the platform's planning and scheduling systems, enabling resource allocation decisions grounded in evidence rather than intuition.

## Key Capabilities

- **Historical velocity analysis** examining past task completion rates, adjusted for complexity and team composition, to calibrate baseline estimation models
- **Complexity-driven estimation** measuring cyclomatic complexity, coupling metrics, and dependency depth of affected code regions to quantify technical difficulty
- **Confidence interval generation** producing estimates with explicit uncertainty ranges rather than single-point predictions, enabling risk-aware planning decisions
- **Analogous task matching** identifying historically completed tasks with similar characteristics to the current estimate target, using their actual durations as reference points
- **Risk factor identification** flagging estimation-relevant risks including unfamiliar technology, cross-application dependencies, and quality gate complexity

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [compressor](@/agents/compressor.md) | Task Input | Provides compressed task descriptions for estimation processing |
| [explain-specialist](@/agents/explain-specialist.md) | Complexity Analysis | Clarifies technical complexity factors that influence estimation |

## Enforcement

All estimation operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Estimates without confidence intervals are rejected as incomplete. No estimate is treated as a commitment -- estimates are predictions with quantified uncertainty. The NABLA [Time Decay](@/glossary/time-decay.md) axiom ensures that historical velocity data is weighted by recency, preventing outdated performance data from skewing current estimates. Over-optimistic estimates that consistently miss targets trigger recalibration and investigation.
