+++
title = "Prismatic Influence"
weight = 47
[extra]
icon = "megaphone"
color = "orange"
description = "Influence operation detection and information warfare analysis"
category = "Intelligence"
files = "175"
status = "Development"
+++

## Overview

Prismatic Influence provides tools for detecting and analyzing influence operations, disinformation campaigns, and information warfare tactics. It monitors information channels for coordinated inauthentic behavior, narrative manipulation, and sentiment engineering targeting organizations or public discourse. In an era where reputation attacks and disinformation campaigns can materially damage organizations, Influence provides the analytical foundation for understanding who is saying what, whether the behavior is coordinated, and what the likely objectives are. This module operates at the strategic level of [threat intelligence](@/glossary/threat-intelligence.md), analyzing campaigns as organized operations rather than individual messages.

The module models information flows as directed graphs where nodes represent accounts, publications, or platforms, and edges represent content propagation with temporal metadata. By analyzing the structural properties of these graphs -- clustering coefficients, propagation velocity, temporal synchronization -- Influence can distinguish organic information spread from coordinated campaigns with high confidence. The [NABLA](@/glossary/nabla-infinity.md) framework's [signal plurality](@/glossary/signal-plurality.md) axiom is enforced throughout: no single indicator is sufficient to classify behavior as inauthentic; multiple independent signals must converge. Graph analysis results are persisted in [KuzuDB](@/glossary/kuzudb.md) as a [knowledge graph](@/glossary/knowledge-graph.md), enabling relationship traversal across campaigns, actors, and narratives.

Influence also provides counter-narrative effectiveness measurement, allowing organizations to evaluate whether their communications are successfully addressing disinformation. This closed-loop capability transforms Influence from a passive monitoring tool into an active defense system for organizational reputation -- directly supporting the platform's [EASM](@/glossary/easm.md) mission by covering the informational dimension of the [attack surface](@/glossary/attack-surface.md).

## Architecture

```
Social APIs → Collection Layer → Normalization → Analysis Layer → Assessment
News Feeds →       ↓                  ↓               ↓               ↓
Forums     →   GenStage Pipeline   Event Stream   Graph Build     Confidence
Telegram   →   Rate Limiting       Dedup/Enrich   NLP Classify    Scoring
Custom     →   Backpressure        Entity Tag      Temporal Sync   KuzuDB Store
```

The module is organized around three processing layers. The **Collection Layer** aggregates content from configured channels (social media APIs, news feeds, forum scrapers) into a normalized event stream. The **Analysis Layer** applies graph construction, temporal pattern detection, and NLP-based content classification using a pipeline of [GenStage](@/glossary/genstage.md) producers and consumers with [backpressure](@/glossary/backpressure.md) management. The **Assessment Layer** combines analytical outputs into structured influence assessments with [confidence scoring](@/glossary/confidence-scoring.md), stored in KuzuDB for relationship traversal and in [PostgreSQL](@/glossary/postgresql.md) for time-series querying.

Each analysis function runs as a supervised Task under a `TaskSupervisor` within the [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md), enabling parallel processing of multiple channels and campaigns simultaneously. [Telemetry](@/glossary/telemetry.md) events report processing latencies, detection rates, and false positive ratios for continuous calibration.

## Key Features

### Detection Capabilities
- Coordinated inauthentic behavior identification through temporal synchronization analysis
- Bot network detection using account creation patterns, posting frequency, and content similarity
- Narrative tracking with semantic clustering to group related messaging across platforms using [embedding](@/glossary/embedding.md)s
- Astroturfing and fake grassroots identification through account provenance analysis

### Analysis Tools
- Narrative network mapping showing propagation paths from origin to amplification nodes
- Source credibility assessment using historical accuracy, editorial standards, and ownership data
- Information cascade analysis measuring reach, velocity, and amplification ratios
- Counter-narrative effectiveness measurement comparing sentiment shifts before and after response

### Monitoring and Alerting
- Real-time information [channel](@/glossary/channel.md) surveillance with configurable keyword and [entity resolution](@/glossary/entity-resolution.md) tracking
- Trend divergence detection comparing observed narrative volume against baseline models
- Cross-platform coordination identification linking accounts across social media services
- Early warning system for emerging campaigns based on velocity and coordination indicators

### Evidence and Reporting
- Campaign evidence packaging with full provenance chains for [audit trail](@/glossary/audit-trail.md) requirements
- [GDPR](@/glossary/gdpr.md)-compliant personal data handling in influence analysis outputs
- Structured evidence export for regulatory reporting on information security [incident response](@/glossary/incident-response.md)
- Visualization of influence networks for executive briefings via [Phoenix LiveView](@/glossary/phoenix-liveview.md)

## Usage

```elixir
# Analyze narrative spread across channels
{:ok, analysis} = PrismaticInfluence.analyze_narrative(
  topic: "brand_name",
  channels: [:twitter, :reddit, :news, :telegram],
  window: :last_7_days)
# => %{narratives: [...], coordination_score: 0.73, top_amplifiers: [...]}

# Detect coordinated inauthentic behavior
{:ok, clusters} = PrismaticInfluence.detect_coordination(
  accounts: account_list,
  threshold: 0.85,
  methods: [:temporal_sync, :content_similarity, :network_overlap])

# Assess source credibility with evidence
{:ok, assessment} = PrismaticInfluence.assess_credibility(source_url,
  factors: [:editorial_history, :ownership, :citation_patterns])

# Monitor for emerging influence campaigns
{:ok, monitor} = PrismaticInfluence.create_monitor(
  entity: "organization_name",
  channels: [:all],
  alert_threshold: :medium)
```

## Integration Points

- **[Prismatic Manipulation](@/apps/prismatic-manipulation.md)** -- Tactical-level social engineering analysis complementing strategic influence detection
- **[Prismatic Narrative](@/apps/prismatic-narrative.md)** -- Intelligence report generation from influence analysis findings with timeline construction
- **[Prismatic Deduction](@/apps/prismatic-deduction.md)** -- Rule-based [inference](@/glossary/inference.md) over influence indicators for classification
- **[Prismatic CER](@/apps/prismatic-cer.md)** -- Campaign evidence storage for regulatory reporting on information security incidents

## Related Components

- [Prismatic Manipulation](@/apps/prismatic-manipulation.md) -- Tactical social engineering detection complementing strategic influence analysis
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Report generation from influence analysis findings
- [Prismatic Deduction](@/apps/prismatic-deduction.md) -- Rule-based reasoning over influence indicators
- [Prismatic Suppression](@/apps/prismatic-suppression.md) -- Alert noise reduction for high-volume influence monitoring

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures influence claims meet evidentiary thresholds before reporting
- [Competitor Researcher](@/agents/competitor-researcher.md) -- Competitive intelligence analysis overlapping with influence monitoring
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Routes influence campaign alerts to appropriate response teams

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-channel information fusion for coordinated campaign detection
- [Nabla Axioms](@/capabilities/nabla-axioms.md) -- Signal plurality enforcement prevents single-indicator influence classification
- [Color Teams](@/capabilities/color-teams.md) -- Red team simulates influence attacks while Blue team validates detection capabilities
