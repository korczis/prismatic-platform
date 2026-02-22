# ADR-0039: Nebulex Caching Optimization for Markdown Documentation

**Date:** 2025-09-12
**Status:** Accepted
**Commit Hash:** [Updated automatically]

## Metadata

**Tags:** [performance, caching, optimization, documentation]
**Related Versions:** [0.2.3-dev]
**Changelog Impact:** high
**User Groups Affected:** [developers, end-users]
**Authors:** Claude Code, Prismatic Core Team
**Reviewers:** Prismatic Core Team

## Summary

Implement Nebulex-based caching system to dramatically improve loading performance of ADRs, Ideas, and other markdown documentation. Current loading times are unacceptably slow, negatively impacting user experience and development workflow.

## Context

### Problem Statement

The documentation browser interfaces (ADRs, Ideas, Requirements) suffer from severe performance issues:
- **Slow initial load times** - markdown parsing on every request
- **No caching layer** - filesystem reads for every navigation
- **Poor user experience** - loading delays interrupt development flow
- **Scalability concerns** - performance degrades with document count
- **Resource waste** - repeated parsing of unchanged content

### Current State

Documentation loading architecture:
- Direct filesystem reads on every request
- Real-time markdown parsing and rendering  
- No intelligent caching mechanisms
- LiveView mounts are blocked by I/O operations
- Large document sets cause noticeable delays

### Requirements

**Performance Requirements:**
- Sub-100ms load times for cached documents
- Intelligent cache invalidation based on file modification
- Memory-efficient caching with TTL and LRU eviction
- Background cache warming for frequently accessed documents

**Functional Requirements:**
- Transparent caching layer for all markdown documents
- Cache invalidation on file system changes
- Development mode cache bypass for real-time editing
- Production-optimized caching strategies

## Decision

### Chosen Solution

Implement **Nebulex** as the primary caching solution with multi-tier caching strategy:

1. **L1 Cache (Local)** - In-memory ETS-based cache for hot documents
2. **L2 Cache (Near)** - Process-local cache for frequently accessed content  
3. **Cache Warming** - Background preloading of critical documents
4. **Smart Invalidation** - File system monitoring for cache refresh

### Implementation Approach

**Architecture Components:**
- `Sig.Cache` - Main cache supervisor and configuration
- `Sig.Cache.Documents` - Document-specific caching layer
- `Sig.Cache.InvalidationManager` - File system monitoring and cache refresh
- `Sig.Cache.WarmingAgent` - Background cache population

**Caching Strategy:**
- **Cache Key Pattern**: `{document_type, document_id, version_hash}`
- **TTL Strategy**: 1 hour default, configurable per document type
- **Eviction Policy**: LRU with size and memory limits
- **Invalidation**: File modification time + content hash validation

## Implementation Plan

### Phase 1: Core Infrastructure (Day 1)

1. **Add Nebulex Dependencies**
   ```elixir
   # mix.exs
   {:nebulex, "~> 2.6"},
   {:decorator, "~> 1.4"},
   {:telemetry, "~> 1.0"}
   ```

2. **Cache Configuration**
   ```elixir
   # config/config.exs
   config :sig, Sig.Cache,
     gc_interval: :timer.hours(1),
     max_size: 1000,
     allocated_memory: 2_000_000_000  # 2GB
   ```

3. **Core Cache Module**
   ```elixir
   defmodule Sig.Cache do
     use Nebulex.Cache,
       otp_app: :sig,
       adapter: Nebulex.Adapters.Local
   end
   ```

### Phase 2: Document Caching Layer (Day 1-2)

4. **Document Cache Implementation**
   ```elixir
   defmodule Sig.Cache.Documents do
     @moduledoc """
     High-performance caching layer for markdown documents.
     
     Implements intelligent caching with automatic invalidation,
     cache warming, and performance monitoring.
     """
     
     def get_cached_adr(adr_id)
     def get_cached_idea(idea_id)  
     def get_cached_requirement(req_id)
     def invalidate_document(type, id)
     def warm_cache(document_types)
   end
   ```

### Phase 3: LiveView Integration (Day 2)

5. **Optimize LiveView Mounting**
   ```elixir
   # AdrsLive, IdeasLive, RequirementsLive
   def mount(_params, _session, socket) do
     # Use cached data instead of filesystem reads
     documents = Sig.Cache.Documents.get_cached_documents(:adr)
     {:ok, assign(socket, :documents, documents)}
   end
   ```

### Phase 4: Smart Invalidation (Day 2-3)

6. **File System Monitoring**
   ```elixir
   defmodule Sig.Cache.InvalidationManager do
     use GenServer
     
     # Monitor docs/adrs/, docs/ideas/, docs/requirements/
     # Invalidate cache on file modification
     # Support development mode real-time updates
   end
   ```

### Phase 5: Performance Monitoring (Day 3)

7. **Telemetry Integration**
   ```elixir
   # Cache hit/miss metrics
   # Loading time improvements  
   # Memory usage monitoring
   # Cache efficiency reports
   ```

## Technical Specifications

### Cache Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Nebulex Cache Layer                  │
├─────────────────────────────────────────────────────────┤
│  L1: Local ETS Cache (Hot Documents)                   │
│  - ADRs, Ideas, Requirements                            │
│  - Parsed markdown + metadata                           │
│  - TTL: 1 hour, LRU eviction                          │
├─────────────────────────────────────────────────────────┤
│  L2: Process Cache (Frequently Accessed)               │
│  - Document listings and indexes                        │
│  - Search indexes and cross-references                 │
│  - TTL: 30 minutes                                     │
├─────────────────────────────────────────────────────────┤
│  Invalidation Layer (File System Monitoring)           │
│  - FileSystem watcher on docs/ directories             │
│  - Content hash validation                             │
│  - Selective cache refresh                             │
└─────────────────────────────────────────────────────────┘
```

### Performance Targets

| Metric | Current | Target | Improvement |
|--------|---------|--------|-------------|
| ADR Load Time | ~500ms | <100ms | 5x faster |
| Ideas Load Time | ~400ms | <80ms | 5x faster |
| Memory Usage | N/A | <500MB | Controlled |
| Cache Hit Rate | 0% | >90% | Massive gain |

### Cache Key Strategy

```elixir
# Cache Keys
"adr:#{id}:#{version_hash}"
"idea:#{id}:#{version_hash}"  
"requirement:#{id}:#{version_hash}"
"document_list:#{type}:#{directory_hash}"

# Version Hash = MD5(file_mtime + file_size + content_hash)
```

## Consequences

### Positive Consequences

- **Dramatic Performance Improvement**: 5x faster loading times
- **Better User Experience**: Instant navigation between documents
- **Reduced Resource Usage**: Less filesystem I/O and CPU for parsing
- **Scalability**: Performance remains constant as document count grows
- **Development Efficiency**: Faster feedback loops during documentation work

### Negative Consequences

- **Memory Usage**: Additional memory overhead for cached documents
- **Complexity**: More moving parts in the system
- **Cache Invalidation**: Potential for stale data if invalidation fails
- **Development Overhead**: Cache management and monitoring requirements

### Risk Mitigation

- **Memory Limits**: Configure appropriate cache size limits and eviction
- **Fallback Strategy**: Graceful degradation to filesystem reads on cache failure
- **Development Mode**: Bypass cache in development for real-time editing
- **Monitoring**: Comprehensive telemetry for cache health and performance

## Testing Strategy

### Unit Tests

```elixir
defmodule Sig.Cache.DocumentsTest do
  test "caches and retrieves ADR documents"
  test "invalidates cache on file modification"
  test "handles cache misses gracefully"
  test "respects TTL and eviction policies"
  test "warm cache preloads frequently accessed documents"
end
```

### Integration Tests

```elixir  
defmodule SigWeb.AdrsLiveIntegrationTest do
  test "loads ADRs with sub-100ms performance"
  test "cache invalidation updates LiveView in real-time"
  test "handles large document sets efficiently"
end
```

### Performance Tests

```elixir
defmodule Sig.Cache.PerformanceTest do
  test "loading 1000 ADRs completes within 5 seconds"
  test "cache hit rate exceeds 90% after warm-up"
  test "memory usage stays within configured limits"
end
```

## Configuration

### Production Configuration

```elixir
# config/prod.exs
config :sig, Sig.Cache,
  # 2GB memory limit
  allocated_memory: 2_000_000_000,
  # 5000 documents max
  max_size: 5000,
  # GC every hour
  gc_interval: :timer.hours(1),
  # 1 hour default TTL
  default_ttl: :timer.hours(1)

config :sig, Sig.Cache.Documents,
  # Cache warming on startup
  warm_on_startup: true,
  # Monitor filesystem changes
  auto_invalidate: true,
  # Preload these document types
  warm_types: [:adr, :idea, :requirement]
```

### Development Configuration

```elixir
# config/dev.exs  
config :sig, Sig.Cache,
  # Smaller cache for development
  allocated_memory: 100_000_000,  # 100MB
  max_size: 500,
  # More frequent GC
  gc_interval: :timer.minutes(10),
  # Shorter TTL for faster updates
  default_ttl: :timer.minutes(5)

config :sig, Sig.Cache.Documents,
  # No cache warming in dev
  warm_on_startup: false,
  # Aggressive invalidation for dev
  auto_invalidate: true
```

## Migration Plan

### Backward Compatibility

- **Graceful Degradation**: Cache failures fall back to current filesystem approach
- **Feature Flags**: Enable/disable caching per document type  
- **A/B Testing**: Compare performance with and without caching

### Rollout Strategy

1. **Week 1**: Implement core caching infrastructure
2. **Week 2**: Integrate with ADRs LiveView (highest priority)
3. **Week 3**: Extend to Ideas and Requirements  
4. **Week 4**: Performance optimization and monitoring

### Monitoring and Alerting

```elixir
# Telemetry Events
[:sig, :cache, :hit]      # Cache hit with timing
[:sig, :cache, :miss]     # Cache miss with fallback timing  
[:sig, :cache, :eviction] # Cache eviction events
[:sig, :cache, :error]    # Cache operation errors
```

## Success Metrics

### Performance KPIs

- **Load Time**: ADR/Idea load time < 100ms (95th percentile)
- **Cache Hit Rate**: >90% hit rate after 1 hour of operation
- **Memory Efficiency**: <500MB total cache memory usage
- **Error Rate**: <0.1% cache operation errors

### User Experience KPIs

- **Navigation Speed**: Document-to-document navigation < 50ms
- **Search Performance**: Documentation search results < 200ms
- **Development Flow**: Zero noticeable delays during documentation work

### System Health KPIs

- **CPU Usage**: <5% CPU overhead for cache operations
- **GC Pressure**: Minimal impact on BEAM garbage collection
- **Memory Stability**: No memory leaks over 24-hour operation

## Related Decisions

### Supersedes

- None (new capability)

### Superseded By

- None (active)

### Related

- [ADR-0001](adr-0001-core-system-instructions.md) - Core System Instructions (Elixir-first requirement)
- [ADR-0018](adr-0018-system-dashboard-implementation.md) - System Dashboard Implementation
- [ADR-0020](adr-0020-exdocs-integration-documentation-browser.md) - ExDocs Integration Documentation Browser

### Influences

- All documentation browser LiveViews must use cached data
- Performance requirements for all markdown-based features
- Memory usage considerations for deployment environments

## References

### Internal Resources

- [Nebulex Documentation](https://hexdocs.pm/nebulex/)
- [ADR-0001 Core System Instructions](./adr-0001-core-system-instructions.md)
- [Sig.Documentation.Processor](../../lib/sig/documentation/processor.ex)

### External Resources

- [Nebulex GitHub Repository](https://github.com/cabol/nebulex)
- [Elixir Caching Strategies](https://elixir-lang.org/getting-started/processes.html)
- [BEAM Memory Management](https://www.erlang.org/doc/efficiency_guide/advanced.html)

---

## Appendices

### Appendix A: Cache Key Examples

```elixir
# ADR Document
"adr:0001:a1b2c3d4e5f6"

# Ideas Document  
"idea:feature-request:f6e5d4c3b2a1"

# Document List
"document_list:adr:2025-09-12T09:08:33"

# Search Index
"search_index:adr:content_hash_123"
```

### Appendix B: Performance Benchmarks

```elixir
# Before Caching
ADR Load: 500ms avg, 800ms 95th percentile
Ideas Load: 400ms avg, 600ms 95th percentile  

# After Caching (Target)
ADR Load: 50ms avg, 100ms 95th percentile
Ideas Load: 40ms avg, 80ms 95th percentile
```

### Appendix C: Memory Usage Projections

```
Document Count: 1000 ADRs, 500 Ideas, 200 Requirements
Average Size: 10KB per document  
Total Content: ~17MB
With Metadata: ~25MB
Cache Overhead: ~50MB
Total Memory: ~75MB (well within 500MB limit)
```

---

_This ADR establishes high-performance caching infrastructure to dramatically improve documentation loading performance and user experience._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
