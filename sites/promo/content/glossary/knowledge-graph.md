+++
title = "Knowledge Graph"
weight = 46
[extra]
category = "intelligence"
description = "Graph-structured knowledge representation connecting entities through typed relationships"
related_terms = ["kuzudb", "ontology", "entity-resolution", "intelligence-fusion", "osint"]
+++

## Definition

A knowledge graph is a structured representation of real-world entities and their relationships, stored as a directed graph where nodes represent entities (people, organizations, assets, concepts) and edges represent typed relationships between them. Knowledge graphs enable semantic querying, relationship discovery, pattern detection, and inference that is impossible with tabular data alone.

## Context in Prismatic

The Prismatic Platform uses KuzuDB as its graph database for building intelligence knowledge graphs. OSINT data from multiple providers is fused into a unified knowledge graph where entities (domains, IP addresses, organizations, certificates) are connected through discovered relationships. The Prismatic Perimeter maps attack surfaces as knowledge graphs, enabling relationship traversal to discover indirect exposure paths and supply chain risks.

## Key Characteristics

- **Entity-Relationship Model**: Entities and their typed relationships form a queryable graph structure
- **Multi-Source Fusion**: Intelligence from disparate OSINT sources is integrated into a unified graph
- **Path Discovery**: Graph traversal reveals indirect connections and hidden relationships between entities

## Related Terms

- [KuzuDB](@/glossary/kuzudb.md) - Graph database storing the platform's knowledge graphs
- [Ontology](@/glossary/ontology.md) - Formal schema defining entity types and relationship semantics
- [Entity Resolution](@/glossary/entity-resolution.md) - Deduplication of entities across multiple data sources
- [Intelligence Fusion](@/glossary/intelligence-fusion.md) - Multi-source integration feeding the knowledge graph

## See Also

- [Architecture](@/architecture/_index.md) - Graph intelligence architecture
- [Technologies](@/technologies/_index.md) - Graph database technology
