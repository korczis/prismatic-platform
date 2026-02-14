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

Prismatic Suppression manages alert fatigue by providing intelligent noise reduction, false positive management, and alert suppression capabilities. In a platform that continuously monitors [attack surface](@/glossary/attack-surface.md)s, analyzes influence operations, scans communications for manipulation, and processes IoT sensor data, the raw volume of findings can overwhelm even experienced analysts. Without intelligent filtering, critical findings drown in a sea of expected, benign, or duplicate alerts. Suppression ensures that analyst attention is directed to findings that actually matter.

The module learns from analyst feedback to automatically tune detection sensitivity and filter out known benign patterns. When an analyst marks a finding as a false positive, Suppression records the decision with context and generates a candidate suppression rule. After enough consistent feedback on similar findings, the rule is automatically promoted from candidate to active, reducing future noise without manual rule authoring. This feedback loop means the platform becomes more precise over time as analysts interact with it.

Suppression also provides maintenance window support. During planned infrastructure changes -- certificate rotations, DNS migrations, server maintenance -- the module temporarily suppresses findings that would be expected consequences of the change, preventing a flood of known-benign alerts from distracting analysts from genuine issues.

## Architecture

Suppression is implemented as a [GenServer](@/glossary/genserver.md) maintaining a rule set in [ETS](@/glossary/ets.md) for fast [pattern matching](@/glossary/pattern-matching.md) on every incoming finding. The **Rule Engine** evaluates findings against active suppression rules using pattern matching on finding attributes (source, type, entity, severity). The **Feedback Processor** collects analyst decisions, identifies patterns in false positive reports, and generates candidate rules. The **Maintenance Scheduler** manages time-windowed suppression rules that automatically activate and deactivate based on scheduled maintenance events.

All suppression decisions are logged to [PostgreSQL](@/glossary/postgresql.md) for auditability, and [Telemetry](@/glossary/telemetry.md) events track suppression rates, false positive rates, and analyst feedback [metrics](@/glossary/metrics.md).

## Key Features

### Suppression Rules
- Pattern-based alert suppression matching on any combination of finding attributes
- Time-windowed suppression for maintenance windows with automatic activation and expiry
- Source-specific noise filtering targeting known-noisy data sources with adjusted thresholds
- Entity-level suppression with mandatory expiry preventing permanent blind spots

### False Positive Management
- Analyst feedback collection with structured reason codes and context
- Automatic rule generation from consistent feedback patterns across multiple analysts
- False positive rate monitoring per detection rule for continuous tuning effectiveness measurement
- Rule tuning recommendations surfacing detection rules with highest false positive rates

### Noise Reduction
- Signal-to-noise ratio optimization using adaptive scoring based on entity context
- Duplicate alert consolidation grouping related findings into single enriched alerts
- Low-confidence finding demotion moving uncertain results to a secondary review queue
- Contextual relevance scoring adjusting finding priority based on the target entity's profile

## Usage

```elixir
# Create a suppression rule for expected findings
PrismaticSuppression.suppress(%{
  pattern: %{source: :shodan, type: :open_port, port: 80},
  entity: "example.com",
  reason: "Known web server, expected open port",
  expires: ~U[2026-03-01 00:00:00Z]
})

# Create a maintenance window suppression
PrismaticSuppression.maintenance_window(%{
  entity: "example.com",
  description: "Certificate rotation",
  suppress_types: [:certificate_expiry, :tls_change],
  starts: ~U[2026-02-15 02:00:00Z],
  ends: ~U[2026-02-15 06:00:00Z]
})

# Report a false positive with context
PrismaticSuppression.false_positive(finding_id,
  analyst: "analyst@prismatic.io",
  reason: :known_infrastructure,
  context: "Internal monitoring endpoint, not externally accessible")

# Get suppression effectiveness statistics
{:ok, stats} = PrismaticSuppression.stats()
# => %{active_rules: 47, findings_suppressed_24h: 1_230,
#      false_positive_rate: 0.03, analyst_feedback_pending: 5}
```

## Integration Points

Suppression sits in the finding delivery path for every detection module. [Prismatic Perimeter](@/apps/prismatic-perimeter.md) routes [EASM](@/glossary/easm.md) findings through Suppression before dashboard display. [Prismatic Influence](@/apps/prismatic-influence.md) and [Prismatic Manipulation](@/apps/prismatic-manipulation.md) filter alerts through Suppression to prevent analyst fatigue. [Prismatic Embodiment](@/apps/prismatic-embodiment.md) sensor alerts pass through Suppression's noise reduction before triggering responses via [Prismatic Override](@/apps/prismatic-override.md).

## Related Components

- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) -- EASM findings filtered through suppression rules
- [Prismatic Override](@/apps/prismatic-override.md) -- Emergency suppression during [incident response](@/glossary/incident-response.md)
- [Prismatic Influence](@/apps/prismatic-influence.md) -- Influence campaign alerts filtered for noise reduction
- [Prismatic CER](@/apps/prismatic-cer.md) -- Suppression audit logs stored for compliance review

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages alert lifecycle and noise reduction strategies
- [Evolution Analyzer Specialist](@/agents/evolution-analyzer-specialist.md) -- Analyzes suppression rule effectiveness and recommends tuning
- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures suppression decisions are backed by documented rationale

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous signal-to-noise ratio monitoring across all detection modules
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Cross-source alert correlation for intelligent deduplication
- [Quality Gates](@/capabilities/quality-gates.md) -- Validates suppression rules do not inadvertently mask genuine threats
