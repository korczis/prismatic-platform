# Changelog

All notable changes to Prismatic Mycelial NX will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Comprehensive documentation system
  - Master Architecture document
  - Integration Guide
  - Performance Guide
  - Quick Reference card
- Enhanced ExDoc configuration with module grouping
- Custom documentation styles

---

## [0.1.0] - 2026-01-26

### Added

#### Core Infrastructure
- **Dependency Graph (DAG)**
  - O(V+E) topological sort using Kahn's algorithm
  - Affected analysis for incremental processing
  - Cycle detection with validation
  - Node and edge data structures with metadata support
  - Git integration for change detection

- **Computational Cache**
  - Multi-level caching: L1 (ETS), L2 (Redis), L3 (Disk)
  - Content-based hashing (SHA-256, BLAKE2b, XXHash)
  - Dependency-based invalidation
  - LZ4/Zstd compression for large values
  - `@cacheable` decorator for automatic memoization
  - Cache warming and statistics

- **Streaming Sync**
  - Vector clocks for causality tracking
  - CRDT implementations: GCounter, PNCounter, GSet, ORSet, LWWRegister, MVRegister
  - Knowledge state management with conflict resolution
  - Raft-inspired consensus for critical decisions
  - Stream producer and consumer for GenStage

- **Flow Integration**
  - `map_cached` - Cached transformations in Flow pipelines
  - `filter_affected` - Incremental processing based on DAG
  - Partitioning support
  - Backpressure handling

- **Broadway Integration**
  - Graph-aware message processing
  - Domain-based batching
  - Circuit breaker integration
  - Rate limiting

- **Pipeline Infrastructure**
  - GenStage-based producer/processor/consumer
  - Event structure with metadata
  - Circuit breaker for fault isolation
  - Backpressure management

- **Evolution Engine**
  - Autonomous platform evolution orchestrator
  - 5 evolution strategies:
    - Performance optimization
    - Pattern refactoring
    - Architecture improvement
    - Dependency simplification
    - Quality restoration
  - Trinity Gate validation
  - Checkpoint and rollback support
  - Quality floor enforcement

- **Metaprogramming Framework**
  - `defstage` macro for stage definition
  - Pipeline DSL
  - Runtime component registry
  - Introspection support

#### Testing Framework
- Property-based tests with StreamData
- Benchmark suite with Benchee
- Contract tests
- Integration tests

#### Telemetry
- Event emission for all major operations
- Metrics collection
- Handler infrastructure

### Protocols
- `Graphable` - Graph node/edge operations
- `Cacheable` - Caching contract
- `Stageable` - Flow/Broadway stage
- `Affectable` - Change detection
- `Propagatable` - Signal propagation
- `Hashable` - Content hashing
- `Composable` - Functional composition
- `Inspectable` - Runtime introspection

### Behaviours
- `Node` - Graph node behaviour
- `Edge` - Graph edge behaviour
- `CacheBackend` - Cache storage backend
- `Stage` - Processing stage
- `Orchestrator` - Task orchestration
- `Propagator` - Signal propagation

### Performance
- O(1) cache operations (L1)
- O(V+E) graph operations
- ~150k/s Flow throughput
- ~80k/s Broadway throughput

---

## Version History

| Version | Date | Highlights |
|---------|------|------------|
| 0.1.0 | 2026-01-26 | Initial release with all 8 components |

---

## Migration Notes

### From 0.0.x to 0.1.0

This is the initial public release. No migration required.

---

## Roadmap

### 0.2.0 (Planned)
- [ ] Distributed cache synchronization
- [ ] Graph persistence layer
- [ ] WebSocket-based sync transport
- [ ] Visual graph editor integration

### 0.3.0 (Planned)
- [ ] Machine learning integration for evolution strategies
- [ ] Automatic performance tuning
- [ ] Cross-cluster synchronization
- [ ] GraphQL API for introspection

---

[Unreleased]: https://gitlab.com/korczis/prismatic-platform/compare/v0.1.0...HEAD
[0.1.0]: https://gitlab.com/korczis/prismatic-platform/releases/tag/v0.1.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
