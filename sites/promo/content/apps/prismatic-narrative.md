+++
title = "Prismatic Narrative"
weight = 48
[extra]
icon = "document-text"
color = "sky"
description = "Narrative intelligence - story extraction, timeline construction, and report generation"
category = "Intelligence"
files = "165"
status = "Development"
+++

## Overview

Prismatic Narrative transforms raw OSINT data into structured narratives and intelligence reports. It constructs timelines from disparate events, identifies causal relationships, and generates human-readable intelligence assessments with proper sourcing and confidence levels.

## Key Features

### Timeline Construction
- Multi-source event correlation and ordering
- Causal relationship inference
- Gap detection in event sequences
- Parallel timeline tracking

### Report Generation
- Structured intelligence report templates
- Automatic source citation and cross-referencing
- Confidence level annotation (NABLA integrated)
- Multi-format output (HTML, PDF, Markdown)

### Narrative Analysis
- Key event identification and prioritization
- Actor motivation inference
- Pattern recognition across narratives
- Predictive narrative trajectory

## Usage

```elixir
# Build timeline from events
{:ok, timeline} = PrismaticNarrative.build_timeline(
  entity: "example.com",
  events: collected_events,
  from: ~D[2025-01-01])

# Generate intelligence report
{:ok, report} = PrismaticNarrative.generate_report(
  subject: "Entity Risk Assessment",
  data: intelligence_data,
  format: :pdf,
  classification: :internal)
```
