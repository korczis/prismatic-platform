+++
title = "Prismatic 3NL"
weight = 22
[extra]
icon = "language"
color = "cyan"
description = "Three Natural Language framework for epistemic processing and semantic analysis"
category = "Intelligence"
files = "290"
status = "Production"
+++

## Overview

Prismatic 3NL (Three Natural Language) is the platform's epistemic processing framework. It provides multi-level natural language understanding that goes beyond simple NLP to incorporate epistemic reasoning, confidence assessment, and semantic verification. 3NL bridges the gap between raw text analysis and knowledge-verified intelligence.

## Key Features

### Three Processing Levels
- **Level 1 - Syntactic**: Tokenization, parsing, entity extraction
- **Level 2 - Semantic**: Meaning extraction, relationship identification, context resolution
- **Level 3 - Epistemic**: Truth assessment, confidence scoring, source verification

### Epistemic Integration
- NABLA axiom enforcement at processing level
- Trinity Gate verification for extracted claims
- Confidence propagation through processing pipeline
- Source provenance tracking for all extracted facts

### Language Support
- Czech language processing with diacritics handling
- English language full NLP pipeline
- Cross-language entity resolution
- Transliteration and normalization

## Architecture

```
Raw Text → L1 Syntactic → L2 Semantic → L3 Epistemic → Verified Intelligence
              ↓               ↓               ↓
           Tokens          Relations      Confidence
           Entities        Context        Provenance
           Structure       Meaning        Truth Value
```

## Usage

```elixir
# Full 3NL pipeline
{:ok, result} = Prismatic3NL.process("Company XYZ received a 10M CZK subsidy", level: 3)

# Entity extraction only (L1)
{:ok, entities} = Prismatic3NL.extract_entities(text)

# Semantic analysis (L2)
{:ok, relations} = Prismatic3NL.analyze_semantics(text)

# Epistemic verification (L3)
{:ok, verified} = Prismatic3NL.verify_claims(claims, sources: evidence)
```

## Integration Points

- OSINT source processing and intelligence extraction
- Report generation with epistemic confidence
- Knowledge graph population from unstructured text
- Cross-source claim verification and deduplication
