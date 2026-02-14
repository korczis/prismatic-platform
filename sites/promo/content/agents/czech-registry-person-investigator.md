+++
title = "czech-registry-person-investigator"
weight = 118
[extra]
domain = "czech-republic-legal-intelligence"
level = "L3"
description = "ARCHER SUPREME specialist for comprehensive Czech Registry person investigations and due diligence reporting"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["osint", "aiad", "nabla-infinity", "garden", "zkb", "nis2", "no-doubts", "telemetry", "ecto", "no-mercy"]
domain_normalized = "czech"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 425
quality_score = 62
+++

## Overview

The Czech [Registry](@/glossary/registry-otp.md) Person Investigator is an L3 strategic authority operating within the Czech Republic Legal Intelligence domain of the Prismatic Platform. This agent conducts comprehensive person-centric investigations across Czech public registries, combining data from business registries, insolvency records, property records, and court filings to build complete profiles of natural persons for due diligence, compliance screening, and intelligence operations. Operating with [ARCHER SUPREME](@/glossary/archer-supreme.md) authority, it delivers investigation-grade reports that meet regulatory standards for CER and AML compliance.

Person investigations in the Czech context require navigating multiple interconnected registries with different data formats, access methods, and update frequencies. The Czech Registry Person Investigator automates this complex cross-registry correlation, searching for a person's name across ARES (business roles and ownership), Justice.cz (court proceedings), ISIR (insolvency filings), CUZK (property ownership), and additional specialized registries. It handles Czech naming conventions, diacritics, and common name variants to minimize false negatives while managing false positives through multi-source validation.

## Operational Domain

The agent operates within the Czech Republic Legal Intelligence domain, interfacing directly with Czech public registry APIs and data sources. It manages the technical complexities of registry access including authentication, [rate limiting](@/glossary/rate-limiting.md), data parsing, and result normalization. The investigator produces structured investigation reports that include findings from all queried registries, confidence assessments for each data point, and cross-registry correlation analysis that reveals connections not visible in any single registry.

## Key Capabilities

- **Multi-registry person search** simultaneously querying ARES, Justice.cz, ISIR, CUZK, and trade registries to build comprehensive person profiles with cross-referenced findings
- **Czech naming convention handling** processing diacritics, common name variants, maiden names, and historical name changes to maximize search recall across registries
- **Ownership chain reconstruction** tracing person-to-company-to-subsidiary relationships through registry data to reveal beneficial ownership structures and hidden connections
- **Insolvency and litigation screening** identifying active insolvency proceedings, court cases, and enforcement actions associated with the investigated person
- **Due diligence report generation** producing structured, evidence-grade investigation reports with sourced findings, confidence scores, and risk assessments suitable for regulatory compliance
- **Historical timeline construction** building chronological profiles showing the person's registry footprint over time, including role changes, company formations, and property transactions

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with ARCHER SUPREME authority for comprehensive person investigation operations across all Czech public registries.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [czech-business-intelligence-specialist](@/agents/czech-business-intelligence-specialist.md) | Provides business registry context for person-to-company relationship mapping | Czech |
| [czech-property-intelligence-analyst](@/agents/czech-property-intelligence-analyst.md) | Supplies property registry data for person asset investigation | Czech |
| [czech-legal-extraction-specialist](@/agents/czech-legal-extraction-specialist.md) | Handles legal document extraction and analysis for investigation findings | Czech |

## Enforcement

The Czech Registry Person Investigator operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every finding must carry registry source provenance and retrieval timestamp. Investigations must cover all available registries -- partial searches are rejected as incomplete. Person identification across registries requires multi-source confirmation per NABLA [Signal Plurality](@/glossary/signal-plurality.md). No investigation report is finalized without completeness verification across all relevant data sources.
