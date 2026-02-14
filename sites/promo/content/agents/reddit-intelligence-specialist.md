+++
title = "reddit-intelligence-specialist"
weight = 343
[extra]
domain = "reddit"
level = "L3"
description = "Specialized intelligence gathering and analysis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["osint", "entity-resolution", "nabla-infinity", "trinity-gate", "aiad", "garden", "kuzudb", "no-doubts", "seadf", "telemetry"]
domain_normalized = "social"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 134
quality_score = 31
+++

## Overview

The reddit-intelligence-specialist operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's social intelligence domain, dedicated to extracting structured intelligence from Reddit community discussions, user behavior patterns, and discourse dynamics. Reddit's pseudonymous community structure and topic-organized subreddit architecture make it a uniquely valuable [OSINT](@/glossary/osint.md) source for sentiment analysis, emerging trend detection, technical community monitoring, and narrative tracking. This agent transforms unstructured Reddit data into actionable intelligence products.

Built on the [AIAD](@/glossary/aiad.md) standard and integrated with the platform's OSINT pipeline, this agent applies [entity resolution](@/glossary/entity-resolution.md) techniques to correlate Reddit identities with entities in the platform's [KuzuDB](@/glossary/kuzudb.md) graph database where sufficient evidence exists. The [NABLA Infinity](@/glossary/nabla-infinity.md) framework governs all Reddit-derived intelligence: pseudonymous data is treated with appropriate confidence discounting, and identity attribution from Reddit accounts requires corroboration from independent sources per the [signal plurality](@/glossary/signal-plurality.md) axiom.

## Operational Domain

The Reddit intelligence domain covers subreddit monitoring, discussion analysis, sentiment extraction, trend identification, and community network mapping. The agent monitors targeted subreddits for topics relevant to active intelligence operations, tracking discussion volume, sentiment trajectories, and narrative evolution. Community analysis extends to identifying influential users, moderator networks, and cross-subreddit activity patterns that reveal topical communities and information propagation pathways.

## Key Capabilities

- **Subreddit monitoring and analysis** -- Tracks targeted subreddits for relevant discussions, measuring discussion volume, sentiment polarity, and topic evolution over time
- **Sentiment and narrative tracking** -- Extracts sentiment signals and narrative themes from discussion threads, identifying opinion shifts, emerging narratives, and coordinated messaging patterns
- **Community network mapping** -- Maps user interaction patterns within and across subreddits, identifying influential contributors, topic communities, and information propagation pathways
- **Trend detection** -- Identifies emerging topics and discussion trends before they reach mainstream visibility, providing early intelligence on public sentiment shifts
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed monitoring cycles and adaptive subreddit prioritization
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for collection pipeline monitoring and intelligence freshness tracking

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to orchestrate Reddit intelligence collection operations and publish structured intelligence products.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/reddit monitor` | Configure monitoring for specified subreddits and topics | L3+ |
| `/reddit sentiment` | Generate sentiment analysis for a specified topic across monitored subreddits | L3+ |
| `/reddit trends` | Display emerging trend analysis with volume and sentiment indicators | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [reputation-risk-specialist](@/agents/reputation-risk-specialist.md) | Reddit sentiment data feeds reputation risk assessment models |
| [osint-quality-feedback-coordinator](@/agents/osint-quality-feedback-coordinator.md) | Reddit intelligence quality is monitored and scored for feedback |
| [manipulation-detection](@/agents/manipulation-detection.md) | Reddit activity patterns inform manipulation campaign detection |
| [linkedin-intelligence-specialist](@/agents/linkedin-intelligence-specialist.md) | Cross-platform entity correlation between Reddit and LinkedIn identities |

## Enforcement

All Reddit-derived intelligence complies with [NABLA Infinity](@/glossary/nabla-infinity.md) provenance requirements. Pseudonymous source data carries appropriately discounted confidence scores. The [NO MERCY](@/glossary/no-mercy.md) doctrine requires complete source attribution, and the [NO DOUBTS](@/glossary/no-doubts.md) principle prohibits identity claims from pseudonymous data without independent corroboration.
