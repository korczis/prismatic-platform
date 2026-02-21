+++
title = "Knowledge Graph"
weight = 46
[extra]
category = "intelligence"
description = "Graph-structured knowledge representation connecting entities through typed relationships"
related_terms = ["ontology", "entity-resolution", "belief-graph", "vector-database", "domain-driven-design", "confidence-scoring", "signal-plurality", "provenance-mandatory"]
+++

## Definition

A knowledge graph is a structured representation of real-world entities and their relationships, stored as a directed, labeled graph where nodes represent entities (people, organizations, domains, IP addresses, certificates, concepts) and edges represent typed, semantically meaningful relationships between them. Unlike tabular databases where relationships are implicit in foreign keys and reconstructed through joins, knowledge graphs make relationships first-class citizens -- queryable, traversable, and reasoned over directly. This representation enables capabilities that are impractical with relational data alone: multi-hop relationship discovery ("which organizations share certificate authorities with the target?"), path analysis ("what is the shortest chain of relationships connecting entity A to entity B?"), and pattern detection ("find all entities matching a known attack infrastructure pattern").

The concept has roots in artificial intelligence research dating to the 1960s (semantic networks) and was popularized in its modern form by Google's 2012 Knowledge Graph, which structured factual knowledge to enhance search results. In the security and intelligence domain, knowledge graphs serve a different purpose: they represent observed relationships between infrastructure elements, organizational connections, and threat indicators, enabling analysts to discover indirect exposure paths and hidden connections that no single data source reveals.

The Prismatic Platform uses KuzuDB as its graph database for building intelligence knowledge graphs. OSINT data from multiple providers -- [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), [GreyNoise](@/glossary/greynoise.md), DNS records, certificate transparency logs, WHOIS data -- is fused into a unified knowledge graph where entities are connected through discovered relationships. The Prismatic Perimeter maps [attack surfaces](@/glossary/attack-surface.md) as knowledge graphs, enabling relationship traversal to discover indirect exposure paths and supply chain risks that are invisible in isolated data views.

## Graph Data Model

### Nodes, Edges, and Properties

The knowledge graph uses a property graph model where both nodes and edges carry typed attributes:

| Component | Description | Example |
|-----------|-------------|---------|
| **Node** | Entity with a type and properties | `Domain{name: "example.com", registered: 2020-01-15}` |
| **Edge** | Typed, directed relationship between nodes | `Domain --[RESOLVES_TO]--> IPAddress` |
| **Property** | Key-value attribute on node or edge | `confidence: 0.95, source: "censys"` |
| **Label** | Type classification for nodes | `:Domain`, `:IPAddress`, `:Certificate`, `:Organization` |

```
                    +----------------+
                    |  Organization  |
                    |  "Acme Corp"   |
                    +-------+--------+
                            |
                    [OPERATES]
                            |
                    +-------v--------+         +------------------+
                    |    Domain      |---[ISSUED_FOR]-->| Certificate    |
                    | "example.com"  |         | Let's Encrypt    |
                    +-------+--------+         +------------------+
                            |
                    [RESOLVES_TO]
                            |
                    +-------v--------+
                    |   IPAddress    |
                    | "93.184.216.34"|
                    +-------+--------+
                            |
                    [EXPOSES]
                            |
                    +-------v--------+
                    |    Service     |
                    |  "HTTPS:443"   |
                    +----------------+
```

### Node Types in the EASM Ontology

| Node Type | Properties | Relationships |
|-----------|-----------|---------------|
| `Domain` | name, registered, registrar, status | RESOLVES_TO, HAS_SUBDOMAIN, OPERATED_BY |
| `IPAddress` | address, version, asn, geolocation | HOSTS, EXPOSES, BELONGS_TO_RANGE |
| `Certificate` | serial, issuer, not_before, not_after | ISSUED_FOR, SIGNED_BY, SUPERSEDES |
| `Service` | port, protocol, product, version | RUNS_ON, DEPENDS_ON, VULNERABLE_TO |
| `Organization` | name, industry, country, size | OPERATES, OWNS, SUBSIDIARY_OF |
| `Vulnerability` | cve_id, cvss, description | AFFECTS, EXPLOITED_BY |

## KuzuDB Integration

The platform uses KuzuDB, an embedded graph database optimized for analytical queries on property graphs. KuzuDB provides:

- **Cypher-compatible query language**: Familiar graph query syntax for relationship traversal
- **Columnar storage**: Efficient analytical queries over large graphs
- **Embedded deployment**: No separate database server; runs within the BEAM process
- **ACID transactions**: Consistent graph mutations

```elixir
defmodule PrismaticStorage.KuzuDB.KnowledgeGraph do
  @moduledoc "Knowledge graph operations using KuzuDB."

  def discover_attack_path(source_domain, target_entity) do
    query = """
    MATCH path = shortestPath(
      (source:Domain {name: $source})-[*1..5]-(target {id: $target})
    )
    RETURN path, length(path) as distance
    """
    execute_query(query, %{source: source_domain, target: target_entity})
  end

  def find_shared_infrastructure(domain_a, domain_b) do
    query = """
    MATCH (a:Domain {name: $domain_a})-[:RESOLVES_TO]->(ip:IPAddress)
          <-[:RESOLVES_TO]-(b:Domain {name: $domain_b})
    RETURN ip.address, a.name, b.name
    """
    execute_query(query, %{domain_a: domain_a, domain_b: domain_b})
  end

  def enumerate_attack_surface(organization) do
    query = """
    MATCH (org:Organization {name: $org})-[:OPERATES]->(d:Domain)
          -[:RESOLVES_TO]->(ip:IPAddress)-[:EXPOSES]->(s:Service)
    OPTIONAL MATCH (s)-[:VULNERABLE_TO]->(v:Vulnerability)
    RETURN d.name, ip.address, s.port, s.protocol,
           collect(v.cve_id) as vulnerabilities
    ORDER BY size(vulnerabilities) DESC
    """
    execute_query(query, %{org: organization})
  end
end
```

## Multi-Source Intelligence Fusion

The knowledge graph's primary value lies in fusing intelligence from heterogeneous sources into a unified representation. Each OSINT source provides a partial view; the knowledge graph assembles the complete picture.

### Source Integration Pipeline

```
Shodan --------+
               |
Censys --------+----> Entity Extraction ----> Entity Resolution ----> Graph Merge
               |           |                        |                      |
GreyNoise -----+     Extract nodes/edges    Deduplicate across     Merge into unified
               |     from raw responses     sources using          knowledge graph
DNS Records ---+                            matching rules         with provenance
               |
CT Logs -------+
```

### Entity Resolution

[Entity resolution](@/glossary/entity-resolution.md) is the process of determining when entities from different sources refer to the same real-world thing. An IP address appearing in Shodan, Censys, and DNS records should be merged into a single node with properties from all sources.

| Resolution Strategy | Description | Confidence |
|--------------------|-------------|------------|
| **Exact match** | Identical identifier (IP, domain name) | 1.0 |
| **Certificate fingerprint** | Same certificate serial/fingerprint | 0.95 |
| **Behavioral correlation** | Similar services, timing, configuration | 0.70-0.85 |
| **Organizational linkage** | WHOIS, ASN, hosting provider match | 0.60-0.80 |

Each resolved entity carries a [confidence score](@/glossary/confidence-scoring.md) reflecting the certainty of the resolution, satisfying [NABLA Infinity](@/glossary/nabla-infinity.md)'s [signal plurality](@/glossary/signal-plurality.md) axiom -- entities confirmed by multiple independent sources receive higher confidence.

## Relationship to Belief Graphs

The [belief graph](@/glossary/belief-graph.md) is a specialized knowledge graph within the Prismatic Platform's epistemic infrastructure. While the EASM knowledge graph models factual observations (domains, IPs, certificates), the belief graph models epistemic states -- what the platform believes to be true, with what confidence, based on what evidence.

| Dimension | Knowledge Graph (EASM) | Belief Graph (Epistemic) |
|-----------|----------------------|------------------------|
| **Content** | Observed infrastructure facts | Beliefs with confidence levels |
| **Edges** | Infrastructure relationships | Evidential support relationships |
| **Mutation** | Updated on new observations | Updated through [epistemic pipeline](@/glossary/epistemic-pipeline.md) |
| **Confidence** | Source-level confidence per edge | System-level confidence per belief |
| **Verification** | Cross-source corroboration | [Trinity Gate](@/glossary/trinity-gate.md) passage |
| **Provenance** | Source attribution per node/edge | Full inference chain per belief |

The two graphs are complementary: the knowledge graph provides the factual foundation from which beliefs are derived, and the belief graph provides the epistemic framework for reasoning about those facts.

## Graph Analytics for Security Assessment

The knowledge graph enables graph-theoretic analysis for security assessment:

### Centrality Analysis

Nodes with high centrality (many connections) represent critical infrastructure -- compromising them affects many other entities.

| Metric | Security Meaning | Use Case |
|--------|-----------------|----------|
| **Degree centrality** | Number of direct connections | Identify most-connected infrastructure |
| **Betweenness centrality** | Frequency on shortest paths | Identify critical routing infrastructure |
| **PageRank** | Importance based on incoming link quality | Rank assets by exposure significance |

### Community Detection

Graph clustering algorithms identify groups of tightly connected entities that may represent organizational boundaries, shared infrastructure, or common threat exposure.

### Path Analysis

Multi-hop path queries discover indirect relationships that reveal supply chain risks, shared hosting exposure, and lateral movement opportunities:

```elixir
# Find all paths from a domain to any known vulnerable service
def find_vulnerability_paths(domain, max_hops \\ 3) do
  query = """
  MATCH path = (d:Domain {name: $domain})-[*1..#{max_hops}]->
        (s:Service)-[:VULNERABLE_TO]->(v:Vulnerability)
  WHERE v.cvss >= 7.0
  RETURN path, v.cve_id, v.cvss
  ORDER BY v.cvss DESC
  """
  execute_query(query, %{domain: domain})
end
```

## Provenance and Time Decay

Every node and edge in the knowledge graph carries [provenance](@/glossary/provenance-mandatory.md) metadata -- the source that reported it, the time of observation, and the confidence level. This provenance enables [time decay](@/glossary/time-decay.md): observations that have not been confirmed recently receive decreasing confidence, reflecting the reality that internet infrastructure changes constantly.

```elixir
# Edge with provenance and temporal metadata
%GraphEdge{
  source: "domain:example.com",
  target: "ip:93.184.216.34",
  type: :resolves_to,
  properties: %{
    first_observed: ~U[2025-06-15T10:30:00Z],
    last_confirmed: ~U[2026-01-28T14:22:00Z],
    source: :censys,
    confidence: 0.98,
    observation_count: 47
  }
}
```

## Related Terms

- [Ontology](@/glossary/ontology.md) -- Formal schema defining entity types and relationship semantics for the graph
- [Entity Resolution](@/glossary/entity-resolution.md) -- Deduplication of entities across multiple data sources
- [Belief Graph](@/glossary/belief-graph.md) -- Epistemic specialized graph for reasoning under uncertainty
- [Vector Database](@/glossary/vector-database.md) -- Complementary storage for semantic similarity search
- [Domain-Driven Design](@/glossary/domain-driven-design.md) -- Design methodology informing graph ontology boundaries
- [Confidence Scoring](@/glossary/confidence-scoring.md) -- Numeric confidence attached to graph nodes and edges
- [Signal Plurality](@/glossary/signal-plurality.md) -- NABLA axiom requiring multiple sources for graph entity confirmation
- [Provenance Mandatory](@/glossary/provenance-mandatory.md) -- NABLA axiom requiring source tracking on every graph element
- [Time Decay](@/glossary/time-decay.md) -- Temporal confidence degradation for graph observations
- [Attack Surface](@/glossary/attack-surface.md) -- The security domain modeled by the EASM knowledge graph
- [Shodan](@/glossary/shodan.md) -- OSINT source feeding infrastructure observations into the graph
- [Censys](@/glossary/censys.md) -- OSINT source providing certificate and host intelligence

## See Also

- [Architecture](@/architecture/_index.md) -- Graph intelligence architecture and knowledge representation
- [Technologies](@/technologies/_index.md) -- Graph database technology stack (KuzuDB)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)