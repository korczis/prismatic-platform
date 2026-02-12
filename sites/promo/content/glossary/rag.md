+++
title = "RAG"
weight = 48
[extra]
category = "technology"
description = "Retrieval-Augmented Generation combining search with LLM generation"
related_terms = ["ollama", "vector-database", "meilisearch", "knowledge-graph", "osint", "data-pipeline"]
+++

## Definition

RAG (Retrieval-Augmented Generation) is an AI architecture pattern that enhances Large Language Model responses by first retrieving relevant documents from a knowledge base and injecting them into the model's context window before generation. This approach grounds LLM outputs in specific, up-to-date information rather than relying solely on the model's training data. RAG pipelines consist of three stages: indexing (embedding and storing documents), retrieval (finding relevant chunks via similarity search), and generation (producing answers conditioned on retrieved context).

## Context in Prismatic

The Prismatic Platform implements RAG patterns for context-aware AI operations. The 11,308 documentation files and 6,652 Elixir source files serve as the knowledge base indexed through Meilisearch's hybrid search. Ollama local models (qwen3-coder, gpt-oss:20b) receive retrieved context for code generation and analysis tasks. The AIAD agent system uses RAG to ground agent responses in platform-specific knowledge from CLAUDE.md files, session contexts, and quality DNA state. The OSINT intelligence pipeline uses RAG to synthesize findings from multiple data sources into coherent intelligence reports.

## Key Characteristics

- **Grounded Generation**: Retrieved context prevents hallucination by anchoring responses in factual documents
- **Dynamic Knowledge**: Knowledge base updates without model retraining, keeping responses current
- **Chunking Strategy**: Document segmentation quality directly impacts retrieval relevance and answer quality
- **Hybrid Retrieval**: Combining keyword search with vector similarity improves recall over either method alone

## Related Terms

- [Ollama](@/glossary/ollama.md) - Local AI runtime powering RAG generation with platform models
- [Vector Database](@/glossary/vector-database.md) - Storage enabling similarity-based document retrieval
- [Meilisearch](@/glossary/meilisearch.md) - Search engine providing hybrid retrieval for RAG pipelines
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Structured knowledge complementing document-based RAG
- [Data Pipeline](@/glossary/data-pipeline.md) - Processing infrastructure feeding RAG knowledge bases

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
