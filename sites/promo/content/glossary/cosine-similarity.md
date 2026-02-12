+++
title = "Cosine Similarity"
weight = 21
[extra]
category = "technology"
description = "Vector distance metric measuring angular proximity for semantic comparison"
related_terms = ["vector-database", "meilisearch", "knowledge-graph", "entity-resolution", "ollama", "osint"]
+++

## Definition

Cosine similarity is a metric that measures the cosine of the angle between two vectors in a multi-dimensional space, producing a value between -1 (opposite) and 1 (identical direction). Unlike Euclidean distance, cosine similarity is magnitude-invariant, comparing only the direction of vectors. This makes it the standard metric for comparing embeddings, where semantic similarity corresponds to angular proximity. A cosine similarity of 0.95 indicates highly related content, while values below 0.5 typically indicate unrelated items.

## Context in Prismatic

The Prismatic Platform uses cosine similarity as the primary metric for semantic comparison across its AI and intelligence capabilities. Vector search in Meilisearch ranks document relevance using cosine similarity between query and document embeddings. The OSINT entity resolution pipeline computes cosine similarity between entity embeddings to identify potential matches across data sources. Knowledge graph enrichment in KuzuDB uses cosine similarity thresholds to suggest new relationships between nodes. The AIAD agent system uses similarity scoring to match user queries to the most relevant agent among the 434 available agents.

## Key Characteristics

- **Magnitude Invariance**: Compares vector direction only, making it robust to embedding scale differences
- **Bounded Range**: Output range [-1, 1] provides intuitive interpretation of similarity degree
- **Computational Efficiency**: Reduces to dot product of normalized vectors, enabling fast batch computation
- **Threshold Tunable**: Configurable similarity thresholds control precision-recall tradeoff for matching

## Related Terms

- [Vector Database](@/glossary/vector-database.md) - Storage system using cosine similarity for nearest-neighbor search
- [Meilisearch](@/glossary/meilisearch.md) - Search engine applying cosine similarity for semantic ranking
- [Entity Resolution](@/glossary/entity-resolution.md) - Identity matching using cosine similarity between embeddings
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Graph enrichment driven by cosine similarity between node vectors
- [Ollama](@/glossary/ollama.md) - AI runtime producing embeddings compared via cosine similarity

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
