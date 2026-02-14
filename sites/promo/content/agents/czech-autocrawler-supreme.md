+++
title = "czech-autocrawler-supreme"
weight = 111
[extra]
domain = "czech-business-intelligence"
level = "L3"
description = "5 Core Lean4 theorems guaranteeing safe evolution"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["osint", "aiad", "nabla-infinity", "garden", "zkb", "nis2", "no-doubts", "telemetry", "ecto", "no-mercy"]
domain_normalized = "czech"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 420
quality_score = 62
+++

## Overview

The Czech Autocrawler Supreme operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Czech Business Intelligence domain of the Prismatic Platform. This agent autonomously discovers, crawls, and ingests data from Czech public registries including the Commercial Register (ARES), Trade Register, Insolvency Register, Land [Registry](@/glossary/registry-otp.md) (CUZK), and other government data sources. It serves as the automated data acquisition backbone for all Czech-focused intelligence and compliance operations.

Czech public registries present unique challenges for automated crawling: varied data formats, inconsistent API availability, [rate limiting](@/glossary/rate-limiting.md), and periodic structural changes to web interfaces. The Czech Autocrawler Supreme handles these complexities through adaptive crawling strategies that adjust to each registry's specific constraints. The agent maintains registry-specific adapters that are continuously evolved through the [AIAD](@/glossary/aiad.md) ecosystem, ensuring resilience against registry format changes.

## Operational Domain

The Czech Business Intelligence domain encompasses all intelligence operations targeting Czech entities, organizations, and regulatory data. The Autocrawler Supreme serves as the foundational data collection layer, feeding raw registry data to downstream analysis agents that perform [entity resolution](@/glossary/entity-resolution.md), risk scoring, and compliance assessment. Its [GARDEN](@/glossary/garden.md) pattern library integration enables reuse of proven crawling patterns from the platform's 20+ years of accumulated [OSINT](@/glossary/osint.md) knowledge.

## Key Capabilities

- **Multi-registry autonomous crawling** systematically ingesting data from ARES, Trade Register, Insolvency Register, CUZK, and additional Czech government data sources
- **Adaptive rate limiting** adjusting crawling speed per registry to respect service constraints while maximizing data freshness across all monitored sources
- **Registry adapter management** maintaining registry-specific data extraction adapters that handle format variations, schema changes, and API version transitions
- **Incremental update detection** identifying changed records since last crawl to minimize bandwidth and processing overhead while maintaining data currency
- **Data normalization** transforming heterogeneous registry data formats into unified entity structures suitable for cross-registry correlation and analysis
- **GARDEN pattern integration** leveraging proven crawling patterns from the platform's legacy knowledge base for robust data extraction strategies

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [czech-business-intelligence-specialist](@/agents/czech-business-intelligence-specialist.md) | Intelligence Consumer | Receives crawled data for business intelligence analysis and entity profiling |
| [czech-registry-person-investigator](@/agents/czech-registry-person-investigator.md) | Person Intelligence | Uses crawled registry data for person-level investigations and screening |
| [czech-legal-extraction-specialist](@/agents/czech-legal-extraction-specialist.md) | Legal Data | Extracts legal document data from court registries alongside commercial data |

## Enforcement

All crawling operations execute under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No data is ingested without provenance tracking that records the source registry, extraction timestamp, and adapter version used. Data quality checks validate every ingested record against expected schema constraints. Failed crawl operations trigger automatic retry with exponential backoff, and persistent failures are escalated for registry adapter investigation.
