+++
title = "Prismatic Suppression"
weight = 60
[extra]
icon = "x-circle"
color = "gray"
description = "Alert suppression, noise reduction, and false positive management"
category = "Operations"
files = "95"
status = "Production"
+++

## Overview

Prismatic Suppression manages alert fatigue by providing intelligent noise reduction, false positive management, and alert suppression capabilities. It learns from analyst feedback to automatically tune detection sensitivity and filter out known benign patterns.

## Key Features

### Suppression Rules
- Pattern-based alert suppression
- Time-windowed suppression (maintenance windows)
- Source-specific noise filtering
- Entity-level suppression with expiry

### False Positive Management
- Analyst feedback collection and tracking
- Automatic rule generation from feedback patterns
- False positive rate monitoring per detection rule
- Rule tuning recommendations

### Noise Reduction
- Signal-to-noise ratio optimization
- Duplicate alert consolidation
- Low-confidence finding demotion
- Contextual relevance scoring

## Usage

```elixir
# Create suppression rule
PrismaticSuppression.suppress(%{
  pattern: %{source: :shodan, type: :open_port, port: 80},
  entity: "example.com",
  reason: "Known web server, expected",
  expires: ~U[2026-03-01 00:00:00Z]
})

# Report false positive
PrismaticSuppression.false_positive(finding_id, analyst: "user@example.com")

# Get suppression stats
{:ok, stats} = PrismaticSuppression.stats()
```
