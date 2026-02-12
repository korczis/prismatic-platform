+++
title = "Tokenization"
weight = 55
[extra]
category = "technology"
description = "Converting text into discrete token units for AI model processing"
related_terms = ["ollama", "vector-database", "meilisearch", "data-pipeline", "stream-processing", "etl"]
+++

## Definition

Tokenization is the process of converting raw text into a sequence of discrete tokens (subword units, words, or characters) that serve as input to language models. Tokenizers use algorithms like Byte Pair Encoding (BPE), WordPiece, or SentencePiece to split text into vocabulary-mapped integer IDs. Token count determines context window usage, computational cost, and API pricing. A tokenizer's vocabulary size and splitting strategy directly affect model quality, with domain-specific text often requiring more tokens than English prose.

## Context in Prismatic

The Prismatic Platform encounters tokenization across all AI interactions through Ollama local models and cloud API calls. Elixir source code tokenization is particularly relevant since code tokens differ significantly from natural language tokens, affecting context window budgets when processing the platform's 6,652 `.ex` files. The AIAD agent system manages token budgets for the 434 runtime agents to optimize context utilization. Meilisearch applies its own tokenization for full-text search indexing across the 11,308 documentation files, with language-aware splitting for multilingual content.

## Key Characteristics

- **Subword Splitting**: BPE and WordPiece algorithms balance vocabulary size with token granularity
- **Context Window Budget**: Token count directly limits how much content fits in a model's input window
- **Code Sensitivity**: Programming language tokens split differently than natural language, often requiring more tokens
- **Vocabulary Mapping**: Each token maps to an integer ID in the model's learned vocabulary table

## Related Terms

- [Ollama](@/glossary/ollama.md) - Local AI runtime applying tokenization to model inputs
- [Meilisearch](@/glossary/meilisearch.md) - Search engine using tokenization for full-text indexing
- [Vector Database](@/glossary/vector-database.md) - Storage consuming tokenized embeddings for similarity search
- [Data Pipeline](@/glossary/data-pipeline.md) - Processing infrastructure where tokenization is a preprocessing stage
- [Stream Processing](@/glossary/stream-processing.md) - Real-time processing where incremental tokenization enables streaming

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
