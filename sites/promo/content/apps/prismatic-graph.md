+++
title = "Prismatic Graph"
weight = 12
[extra]
icon = "share-2"
color = "indigo"
description = "KuzuDB graph database integration for relationship queries and knowledge graphs"
category = "Storage"
files = "290"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Graph provides the graph database integration layer built on [KuzuDB](@/glossary/kuzudb.md), an embedded graph database optimized for analytical workloads. It enables relationship-centric queries across the platform's entity data, powering the [knowledge graph](@/glossary/knowledge-graph.md), entity relationship mapping, and graph-based intelligence analysis.

Graph databases excel where relational databases struggle: traversing deep relationship chains, finding shortest paths between entities, detecting communities, and uncovering hidden connections. For an intelligence platform like Prismatic, graph queries are essential for connecting the dots across [OSINT sources](/osint/), company registries, and [threat intelligence](@/glossary/threat-intelligence.md).

## Key Features

### Entity Relationship Modeling

```elixir
# Define graph schema
PrismaticGraph.Schema.define do
  node :company do
    property :ico, :string
    property :name, :string
    property :country, :string
  end

  node :person do
    property :name, :string
    property :role, :string
  end

  node :ip_address do
    property :address, :string
    property :asn, :integer
  end

  edge :owns, from: :person, to: :company
  edge :directs, from: :person, to: :company
  edge :hosts, from: :ip_address, to: :company
  edge :related_to, from: :company, to: :company
end
```

### Cypher Query Interface

```elixir
# Find all companies directed by a specific person
{:ok, companies} = PrismaticGraph.query("""
  MATCH (p:Person {name: 'Jan Novak'})-[:DIRECTS]->(c:Company)
  RETURN c.name, c.ico
""")

# Find connections between two entities (up to 4 hops)
{:ok, paths} = PrismaticGraph.query("""
  MATCH path = (a:Company {ico: '12345678'})-[*1..4]-(b:Company {ico: '87654321'})
  RETURN path
""")

# Community detection - find clusters of related companies
{:ok, clusters} = PrismaticGraph.query("""
  MATCH (c1:Company)-[:RELATED_TO]-(c2:Company)
  WHERE c1.country = 'CZ'
  RETURN c1.name, collect(c2.name) as related
  ORDER BY size(related) DESC
  LIMIT 20
""")

# Shortest path between entities
{:ok, shortest} = PrismaticGraph.shortest_path(
  from: {:company, ico: "12345678"},
  to: {:company, ico: "87654321"}
)
```

### Graph Analytics

```elixir
# Calculate centrality (most connected entities)
{:ok, central} = PrismaticGraph.Analytics.degree_centrality(:company)
# => [%{name: "Holding Corp", degree: 47}, %{name: "Bank A", degree: 38}, ...]

# Detect communities using label propagation
{:ok, communities} = PrismaticGraph.Analytics.detect_communities(:company, :related_to)

# Find bridge entities (connecting otherwise separate groups)
{:ok, bridges} = PrismaticGraph.Analytics.betweenness_centrality(:person)

# PageRank for entity importance
{:ok, ranked} = PrismaticGraph.Analytics.pagerank(:company)
```

## Architecture

```
PrismaticGraph
├── Schema          # Graph schema definitions
├── Query           # Cypher query interface
├── Analytics       # Graph algorithms (centrality, community detection)
├── Ingestion       # Data loading from OSINT and registry sources
├── KuzuAdapter     # Low-level KuzuDB driver
└── Visualization   # Graph data export for rendering
```

### Data Ingestion Pipeline

```
OSINT Sources → Entity Extraction → Graph Ingestion → KuzuDB
    |                                                      ↑
    ├── ARES companies ────────────────────────────────────┤
    ├── Justice.cz statutory bodies ───────────────────────┤
    ├── Shodan host-domain relationships ──────────────────┤
    ├── Censys certificate-domain links ───────────────────┤
    └── Sanctions entity connections ──────────────────────┘
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Storage](/apps/prismatic-storage/) | KuzuDB adapter via Graphable trait |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | Entity data ingestion |
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | [Attack surface](@/glossary/attack-surface.md) relationship mapping |
| [Prismatic Web](/apps/prismatic-web/) | Graph visualization in dashboards |

## Integration Points

### OSINT Intelligence Graph

Data from [ARES](/osint/ares/), [Justice.cz](/osint/justice-cz/), [Shodan](/osint/shodan/), [Censys](/osint/censys/), and other [OSINT sources](/osint/) flows into the graph, creating a unified intelligence knowledge base.

```elixir
# Ingest company data from Czech registries
PrismaticGraph.Ingestion.ingest_company(ares_data, justice_data)

# Ingest infrastructure relationships
PrismaticGraph.Ingestion.ingest_infrastructure(shodan_data, censys_data)

# Query across data sources
{:ok, result} = PrismaticGraph.query("""
  MATCH (c:Company {ico: '12345678'})-[:HOSTS]-(ip:IPAddress)-[:HOSTS]-(other:Company)
  RETURN other.name, ip.address
""")
```

## Related Agents

- [Consolidation Architect](@/agents/consolidation-architect.md) -- Entity deduplication and graph merge operations
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews graph schema design and query optimization strategies
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures KuzuDB integration follows the storage adapter pattern

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Graph traversal enables cross-domain entity relationship discovery
- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- Graph spans corporate, infrastructure, and social relationship domains
- [Quality Gates](@/capabilities/quality-gates.md) -- Graph schema and query correctness verified through contract testing

## Production Status

**Status**: Production Core
**Backend**: KuzuDB (embedded, high-performance)
**Entities**: 100K+ nodes across entity types
**Relationships**: 500K+ edges
**Query Performance**: Sub-100ms for 4-hop traversals
