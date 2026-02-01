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

Prismatic Perimeter Core contains the business logic for External Attack Surface Management. It implements security rating algorithms, compliance assessment engines, and risk scoring models independently of the web interface. The core module is designed for reuse across API, CLI, and dashboard frontends.

## Key Features

### Security Rating Engine
- Multi-factor scoring across 12 security dimensions
- Grade computation (A-F) with numeric scores (300-900)
- Industry percentile benchmarking
- Trend analysis and trajectory prediction

### Compliance Engines
- NIS2 Directive (EU 2022/2555) full assessment
- ZKB 264/2025 Sb. (Czech Republic) compliance
- Extensible framework for custom compliance standards
- Evidence-based compliance scoring

### Risk Models
- Evidence-weighted risk aggregation
- Temporal risk trajectory analysis
- Confidence-adjusted risk scores (NABLA integrated)
- Multi-source evidence fusion

## Usage

```elixir
# Compute security rating
{:ok, rating} = PrismaticPerimeterCore.compute_rating(evidence_set)
# => %{grade: :B, score: 780, factors: [...]}

# NIS2 compliance assessment
{:ok, assessment} = PrismaticPerimeterCore.assess_nis2(entity_data)

# Risk trajectory
{:ok, trajectory} = PrismaticPerimeterCore.risk_trajectory(
  entity: "example.com", window: :last_90_days)
```
