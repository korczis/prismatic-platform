+++
title = "Ontology"
weight = 47
[extra]
category = "intelligence"
description = "Formal specification of entity types, properties, and relationships within a domain"
related_terms = ["knowledge-graph", "kuzudb", "domain-driven-design", "entity-resolution", "osint"]
+++

## Definition

An ontology is a formal, explicit specification of a shared conceptualization -- it defines the types of entities that exist in a domain, their properties, and the relationships between them. In software systems, ontologies provide a schema for knowledge graphs, enabling consistent data integration, semantic validation, and automated reasoning. Unlike database schemas, ontologies capture rich semantic relationships including hierarchies, constraints, and inference rules.

## Context in Prismatic

The Prismatic Platform maintains domain ontologies for its intelligence and security assessment functions. The EASM ontology defines entity types (Domain, IPAddress, Certificate, Service, Organization) and their relationships (resolves_to, issued_for, operates, exposes). The OSINT ontology maps intelligence source types, confidence levels, and provenance chains. These ontologies are implemented as Elixir struct hierarchies with protocol implementations in KuzuDB.

## Key Characteristics

- **Domain Vocabulary**: Establishes consistent terminology for entity types across the platform
- **Relationship Semantics**: Defines valid relationship types with cardinality and directionality constraints
- **Integration Schema**: Provides a canonical model for fusing data from heterogeneous sources

## Related Terms

- [Knowledge Graph](@/glossary/knowledge-graph.md) - Graph database structured according to the ontology
- [Domain-Driven Design](@/glossary/domain-driven-design.md) - Design methodology informing ontology boundaries
- [Entity Resolution](@/glossary/entity-resolution.md) - Deduplication guided by ontology entity definitions
- [KuzuDB](@/glossary/kuzudb.md) - Graph database implementing the ontology schema

## See Also

- [Architecture](@/architecture/_index.md) - Knowledge representation architecture
- [Technologies](@/technologies/_index.md) - Ontology implementation
