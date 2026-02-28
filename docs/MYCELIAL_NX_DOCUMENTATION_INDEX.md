# Prismatic Mycelial NX - Documentation Index

**Complete Documentation Suite for the Mycelial NX Platform**

**Version**: 1.0.0 | **Date**: 2026-01-26 | **Status**: Complete

---

## Overview

This index provides navigation to all documentation resources for the Prismatic Mycelial NX platform - a next-generation infrastructure combining NX-inspired computational patterns with biological mycelial network principles.

---

## Documentation Map

### Getting Started

| Document | Location | Description |
|----------|----------|-------------|
| **README** | [`apps/prismatic_mycelial_nx/README.md`](../apps/prismatic_mycelial_nx/README.md) | Project overview and quick start |
| **Quick Reference** | [`apps/prismatic_mycelial_nx/QUICK_REFERENCE.md`](../apps/prismatic_mycelial_nx/QUICK_REFERENCE.md) | Cheat sheet for common operations |

### Architecture

| Document | Location | Description |
|----------|----------|-------------|
| **Master Architecture** | [`docs/architecture/MYCELIAL_NX_MASTER_ARCHITECTURE.md`](architecture/MYCELIAL_NX_MASTER_ARCHITECTURE.md) | Complete system architecture with all 8 components |
| **App Architecture** | [`apps/prismatic_mycelial_nx/ARCHITECTURE.md`](../apps/prismatic_mycelial_nx/ARCHITECTURE.md) | Detailed app-level architecture |
| **Mycelial Network Overview** | [`docs/architecture/MYCELIAL_NETWORK_ARCHITECTURE.md`](architecture/MYCELIAL_NETWORK_ARCHITECTURE.md) | High-level network concepts |

### Guides

| Document | Location | Description |
|----------|----------|-------------|
| **Integration Guide** | [`docs/guides/MYCELIAL_NX_INTEGRATION_GUIDE.md`](guides/MYCELIAL_NX_INTEGRATION_GUIDE.md) | How to integrate with existing apps |
| **Development Guide** | [`apps/prismatic_mycelial_nx/CLAUDE.md`](../apps/prismatic_mycelial_nx/CLAUDE.md) | Development and contribution guide |

### Performance

| Document | Location | Description |
|----------|----------|-------------|
| **Performance Guide** | [`docs/performance/MYCELIAL_NX_PERFORMANCE.md`](performance/MYCELIAL_NX_PERFORMANCE.md) | Benchmarks, tuning, scaling |

### Reference

| Document | Location | Description |
|----------|----------|-------------|
| **Changelog** | [`apps/prismatic_mycelial_nx/CHANGELOG.md`](../apps/prismatic_mycelial_nx/CHANGELOG.md) | Version history and changes |
| **API Documentation** | [`apps/prismatic_mycelial_nx/doc/index.html`](../apps/prismatic_mycelial_nx/doc/index.html) | Generated ExDoc API reference |

---

## Component Documentation

### 1. Dependency Graph (DAG)

**Module**: `PrismaticMycelialNx.Graph.DAG`

| Topic | Location |
|-------|----------|
| Data Structure | Master Architecture, Section 2.1 |
| Operations | Quick Reference, Graph Operations |
| Performance | Performance Guide, Section 2.2 |
| API | ExDoc: `PrismaticMycelialNx.Graph.DAG` |

Key features:
- O(V+E) topological sort
- Affected analysis
- Cycle detection
- Git integration

### 2. Computational Cache

**Module**: `PrismaticMycelialNx.Cache.ComputationalCache`

| Topic | Location |
|-------|----------|
| Multi-level Architecture | Master Architecture, Section 2.2 |
| Memoization | Integration Guide, Section 3.1 |
| Performance | Performance Guide, Section 2.3 |
| Tuning | Performance Guide, Section 3.1 |
| API | ExDoc: `PrismaticMycelialNx.Cache.*` |

Key features:
- L1/L2/L3 caching
- Content-based hashing
- Dependency invalidation
- Compression

### 3. Streaming Sync

**Module**: `PrismaticMycelialNx.Sync`

| Topic | Location |
|-------|----------|
| Architecture | Master Architecture, Section 2.3 |
| CRDTs | Quick Reference, Streaming Sync |
| Consensus | Integration Guide, Section 3.6 |
| Performance | Performance Guide, Section 2.6 |
| API | ExDoc: `PrismaticMycelialNx.Sync.*` |

Key features:
- Vector clocks
- 6 CRDT types
- Raft consensus
- Flow integration

### 4. Flow Integration

**Module**: `PrismaticMycelialNx.Flow.Stage`

| Topic | Location |
|-------|----------|
| Operators | Master Architecture, Section 2.4 |
| Cached Map | Integration Guide, Section 3.4 |
| Performance | Performance Guide, Section 2.4 |
| Tuning | Performance Guide, Section 3.2 |
| API | ExDoc: `PrismaticMycelialNx.Flow.*` |

Key features:
- `map_cached`
- `filter_affected`
- Backpressure handling

### 5. Broadway Pipeline

**Module**: `PrismaticMycelialNx.Broadway.Pipeline`

| Topic | Location |
|-------|----------|
| Architecture | Master Architecture, Section 2.5 |
| Usage | Integration Guide, Section 3.5 |
| Performance | Performance Guide, Section 2.5 |
| Tuning | Performance Guide, Section 3.3 |
| API | ExDoc: `PrismaticMycelialNx.Broadway.*` |

Key features:
- Graph-aware processing
- Domain batching
- Circuit breaker

### 6. Evolution Engine

**Module**: `PrismaticMycelialNx.Evolution.Orchestrator`

| Topic | Location |
|-------|----------|
| Architecture | Master Architecture, Section 2.6 |
| Strategies | Integration Guide, Section 3.7 |
| Performance | Performance Guide, Section 2.7 |
| API | ExDoc: `PrismaticMycelialNx.Evolution.*` |

Key features:
- 5 evolution strategies
- Trinity Gate validation
- Checkpoint/rollback

### 7. Pipeline Infrastructure

**Module**: `PrismaticMycelialNx.Pipeline.*`

| Topic | Location |
|-------|----------|
| Architecture | Master Architecture, Section 2.7 |
| API | ExDoc: `PrismaticMycelialNx.Pipeline.*` |

Key features:
- GenStage producer/processor/consumer
- Event structure
- Circuit breaker

### 8. Metaprogramming

**Module**: `PrismaticMycelialNx.Meta.*`

| Topic | Location |
|-------|----------|
| Architecture | Master Architecture, Section 2.8 |
| API | ExDoc: `PrismaticMycelialNx.Meta.*` |

Key features:
- `defstage` macro
- Pipeline DSL
- Runtime registry

---

## API Documentation

Generated with ExDoc, the API documentation includes:

- **105 HTML pages** covering all public modules
- **Module groupings** by functional area
- **Cross-references** between related modules
- **Code examples** from @moduledoc annotations

### Generate Documentation

```bash
cd apps/prismatic_mycelial_nx
mix docs
open doc/index.html
```

### Module Groups in ExDoc

1. Main API
2. Core Protocols (8)
3. Core Behaviours (6)
4. Graph Engine
5. Dependency Analysis
6. Cache System
7. Streaming Sync
8. Flow Integration
9. Broadway Integration
10. Pipeline Infrastructure
11. Evolution Engine
12. Metaprogramming
13. Testing Utilities
14. Benchmarking
15. Telemetry

---

## Test Documentation

### Test Files (33+)

| Category | Files | Coverage |
|----------|-------|----------|
| **Graph** | dag_test, dag_property_test | Unit + Property |
| **Cache** | store_test, hasher_test, computational_cache_test, hasher_property_test, computational_cache_property_test, computational_cache_benchmark_test | Unit + Property + Benchmark |
| **Pipeline** | producer_test, processor_test, pipeline_property_test, circuit_breaker_test, backpressure_test | Unit + Property |
| **Flow** | stage_test | Unit |
| **Broadway** | pipeline_test | Unit |
| **Meta** | pipeline_dsl_test, stage_builder_test | Unit |
| **Dependency Graph** | affected_engine_test, git_integration_test, affected_engine_property_test, dependency_graph_benchmark_test, analyzer_test, flow_integration_test | Unit + Property + Benchmark + Integration |
| **Sync** | vector_clock_test, vector_clock_property_test, crdt_test, crdt_property_test, stream_producer_test, sync_benchmark_test | Unit + Property + Benchmark |
| **Evolution** | orchestrator_test, strategy_property_test, evolution_benchmark_test | Unit + Property + Benchmark |
| **Affected** | detector_test | Unit |

### Run Tests

```bash
# All tests
mix test

# Property tests only
mix test.property

# Unit tests only
mix test.unit

# Integration tests
mix test.all

# With coverage
mix test --cover

# Benchmarks
mix benchmark
```

---

## Telemetry Events

All telemetry events are documented in:
- Master Architecture, Appendix B
- Performance Guide, Section 5

### Event Namespaces

```
[:prismatic_mycelial_nx, :cache, ...]
[:prismatic_mycelial_nx, :graph, ...]
[:prismatic_mycelial_nx, :sync, ...]
[:prismatic_mycelial_nx, :evolution, ...]
```

---

## Documentation Maintenance

### Update Checklist

When updating documentation:

1. [ ] Update relevant section in Master Architecture
2. [ ] Update Quick Reference if API changes
3. [ ] Update Performance Guide if benchmarks change
4. [ ] Update Integration Guide if usage patterns change
5. [ ] Update CHANGELOG.md
6. [ ] Run `mix docs` to regenerate ExDoc
7. [ ] Verify all links work

### Documentation Standards

- **Format**: Markdown with ASCII diagrams
- **Code Examples**: All examples must be runnable
- **Performance Data**: Include benchmark methodology
- **Cross-References**: Link to related documents

---

## Summary

| Metric | Value |
|--------|-------|
| **Documentation Files** | 10+ markdown files |
| **ExDoc Pages** | 105 HTML pages |
| **Total Coverage** | All 8 major components |
| **Code Examples** | 50+ runnable examples |
| **Performance Benchmarks** | 20+ metrics documented |

---

**Document Version**: 1.0.0
**Last Updated**: 2026-01-26
**Author**: Quebec Squad / Strategic Command

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
