+++
title = "Vector Database"
weight = 48
[extra]
category = "storage"
description = "Database optimized for storing and querying high-dimensional vector embeddings"
related_terms = ["meilisearch", "knowledge-graph", "kuzudb", "postgresql", "ollama"]
+++

## Definition

A vector database is a specialized storage system optimized for indexing and querying high-dimensional vector embeddings. These embeddings represent semantic meaning of text, images, or other data as dense numeric arrays. Vector databases enable similarity search (finding the nearest vectors to a query), which powers semantic search, recommendation systems, and retrieval-augmented generation (RAG) for large language models.

## Context in Prismatic

The Prismatic Platform integrates vector capabilities through Meilisearch's hybrid search (keyword + semantic) and PostgreSQL's pgvector extension. OSINT intelligence documents and agent specifications can be embedded and searched by semantic similarity. The Ollama integration generates embeddings locally using models like qwen3-coder, enabling privacy-preserving semantic search without sending data to external APIs.

## Key Characteristics

- **Similarity Search**: Finds the most semantically similar items to a query using cosine or Euclidean distance
- **Embedding Integration**: Paired with Ollama local models for privacy-preserving embedding generation
- **Hybrid Search**: Combines vector similarity with keyword matching for the most relevant results

## Related Terms

- [Meilisearch](@/glossary/meilisearch.md) - Search engine with hybrid keyword and semantic capabilities
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Complementary structured knowledge representation
- [Ollama](@/glossary/ollama.md) - Local AI runtime generating vector embeddings
- [PostgreSQL](@/glossary/postgresql.md) - Relational database with pgvector extension support

## See Also

- [Technologies](@/technologies/_index.md) - Storage technology stack
- [Architecture](@/architecture/_index.md) - Search and retrieval architecture
