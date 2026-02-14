+++
title = "documentation-validation-commander"
weight = 141
[extra]
domain = "documentation-quality"
level = "L3"
description = "5 Core Lean4 theorems guaranteeing safe evolution"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "seadf", "no-mercy", "meilisearch", "no-doubts", "genstage", "ets", "telemetry", "lean4"]
domain_normalized = "documentation"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The Documentation Validation Commander operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Documentation Quality domain of the Prismatic Platform. This agent ensures that all platform documentation -- from inline code comments to CLAUDE.md files to promo site content -- maintains accuracy, completeness, and consistency with the actual codebase. In a platform with over 11,300 documentation files, documentation drift is a constant threat that this agent systematically eliminates.

Documentation that diverges from implementation is worse than no documentation at all, because it actively misleads developers and operators. The Documentation Validation Commander cross-references documentation claims against code structure, API signatures, configuration values, and test results to detect and flag discrepancies. This validation is backed by five core [Lean4](@/glossary/lean4.md) theorems that formally guarantee the safety of documentation evolution alongside code evolution.

## Operational Domain

The Documentation Quality domain ensures that the platform's extensive documentation ecosystem remains a reliable knowledge resource rather than an accumulation of outdated artifacts. The commander validates documentation across multiple formats including Markdown, ExDoc annotations, [AIAD](@/glossary/aiad.md) agent specifications, and Zola promo site content. [Meilisearch](@/glossary/meilisearch.md) integration enables full-text search validation across the entire documentation corpus.

## Key Capabilities

- **Cross-reference validation** verifying that documentation links, file references, and code examples point to existing, current resources rather than deleted or renamed targets
- **API documentation accuracy** comparing documented function signatures, return types, and behavior descriptions against actual module typespecs and implementations
- **Content quality scoring** evaluating documentation files against configurable thresholds for word count, section structure, frontmatter completeness, and cross-references
- **Documentation drift detection** identifying files where documentation has not been updated to reflect recent code changes in the corresponding modules
- **AIAD specification validation** ensuring agent and command specification files conform to AIAD v2.0 schema requirements and contain all mandatory fields
- **Automated remediation** generating documentation update suggestions when validation failures are detected, reducing manual correction effort

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [documentation-verifier](@/agents/documentation-verifier.md) | Verification Partner | Performs detailed document-level verification under commander directives |
| [doc-specialist](@/agents/doc-specialist.md) | Content Authority | Handles documentation content creation and revision |
| [aiad-verification-engine](@/agents/aiad-verification-engine.md) | AIAD Validation | Validates AIAD agent specification documentation compliance |

## Enforcement

Documentation validation operates under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No documentation file is exempt from validation. Broken cross-references block builds in the promo site pipeline. Documentation drift beyond configurable thresholds triggers mandatory update campaigns. The NABLA [Provenance Mandatory](@/glossary/provenance-mandatory.md) axiom requires all documentation claims to be traceable to their source code or configuration origin.
