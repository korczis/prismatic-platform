# Why Does Prismatic Use KuzuDB for Graphs?

KuzuDB is a property graph database built for OLAP (analytical) workloads on structured networks, which is precisely Prismatic's use case: ingest complex ownership networks, regulatory relationships, and transaction flows; then run topology analysis queries (reachability, cycle detection, pattern matching) that traditional SQL struggles with.

**Key advantages for Prismatic**:

1. **Typed edges**: KuzuDB models relationships with explicit types ("owns", "controls", "benefits", "finances") and properties (percentage stake, date, jurisdiction). This semantic richness is lost if you flatten relationships to relational tables.

2. **Path queries**: Finding all ownership paths from Shareholder A to Company B is one line in Cypher (KuzuDB's query language). In SQL, it requires recursive CTEs or application-level graph traversal — both slow for deep networks.

3. **Analytical performance**: KuzuDB is optimized for the query patterns Prismatic runs: "Show me all entities reachable from X through ownership relationships" (milliseconds), not transactional point lookups.

4. **Memory efficiency**: Compressed graph representation uses 5-10x less memory than relational normalization for network-scale data.

5. **Embedded deployment**: KuzuDB embeds directly in Elixir applications (via FFI); no separate database service required for smaller investigations.

**Contrast with alternatives**:
- **Neo4j** (property graphs): Excellent but designed for transactional workloads and real-time traversal; heavier operational footprint
- **SQL databases**: Relational normalization of ownership networks produces 15+ tables and recursive queries that are slow and hard to reason about
- **Vector databases**: Useful for semantic search, but cannot express topological constraints ("no cycles in legitimate ownership") or enforce cardinality rules

**Prismatic pattern**: Ingest OSINT data from 128 sources into KuzuDB, apply topology intelligence queries (cycle detection, beneficial owner resolution, sanctions propagation), export results to REST API and visualizations.

**Further reading**: [Architecture Deep-Dive](/architecture/postgresql-kuzudb/)