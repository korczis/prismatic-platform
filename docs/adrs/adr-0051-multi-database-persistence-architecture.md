# ADR-0051: Multi-Database Persistence Architecture

## Status

Accepted

## Context

The OSINT system needs to store, retrieve, and analyze large volumes of diverse data from 100+ Czech registry sources. This data has various access patterns including:

1. Relational data with complex entity relationships
2. Full-text search requirements with high query performance needs
3. Network analysis to discover relationships between entities
4. Persistence of historical data changes
5. High-volume write operations during data scraping
6. Concurrent read operations during user searches

A single database technology cannot efficiently satisfy all these requirements.

## Decision

We will implement a multi-database persistence architecture with:

1. **PostgreSQL** as the primary storage and source of truth
2. **MeiliSearch** for fast full-text search capabilities
3. **KuzuDB** for graph relationships and network analysis

Each technology will be responsible for what it does best, with synchronization mechanisms to maintain consistency.

### Data Flow

1. All data first enters PostgreSQL as the system of record
2. Relevant text data is indexed in MeiliSearch via a data sync process
3. Entity relationships are stored in KuzuDB via a separate sync process
4. Read operations are directed to the most appropriate database based on query type

### Data Consistency Approach

We will implement an event-driven synchronization system:

1. PostgreSQL triggers will emit events on data changes
2. Dedicated sync workers will consume these events and update secondary stores
3. Periodic full reconciliation processes will ensure consistency
4. Consistency status will be monitored and reported

### Backup and Recovery

1. Primary backup strategy focuses on PostgreSQL (source of truth)
2. MeiliSearch and KuzuDB can be rebuilt from PostgreSQL if needed
3. Point-in-time recovery capability for all systems
4. Regular backup verification processes

## Consequences

### Benefits

1. **Optimized Query Performance**: Each query type uses the most efficient database
2. **Scalability**: Each database can be scaled independently
3. **Resilience**: System can operate with degraded functionality if a database fails
4. **Specialized Capabilities**: Full utilization of each database's strengths

### Challenges

1. **Data Consistency**: Must ensure synchronization between databases
2. **Operational Complexity**: More systems to monitor and maintain
3. **Query Routing**: Application must determine which database to query
4. **Transaction Boundaries**: Cannot have ACID transactions across databases

## Implementation Strategy

1. Define clear ownership boundaries between databases
2. Implement data access layer with adapters for each database
3. Create synchronization services with retry mechanisms
4. Develop monitoring for consistency between stores
5. Implement graceful degradation when a database is unavailable

## Alternatives Considered

### Single PostgreSQL Database

* **Pro**: Simplicity of operations, ACID transactions
* **Con**: Limited full-text search capabilities, poor performance for graph queries

### Document Database (MongoDB)

* **Pro**: Schema flexibility, document-oriented storage
* **Con**: Limited join capabilities, no native graph support

### Triple-Store Graph Database

* **Pro**: Native RDF support for linked data
* **Con**: Complex query language (SPARQL), limited text search

## References

- PostgreSQL: https://www.postgresql.org/
- MeiliSearch: https://www.meilisearch.com/
- KuzuDB: https://kuzudb.com/