# Storage Domain Expertise - .claude/fragments/ Recommendations

## Fragment Structure for Storage Core Architect

Based on the comprehensive analysis of the Prismatic Storage architecture, here are specific recommendations for organizing storage domain expertise in the `.claude/fragments/` directory:

## 1. Core Architecture Fragments

### `/storage/architecture/`

#### `trait_system.md`
```markdown
# Prismatic Storage Trait System

## Core Concepts
- Rust-inspired trait composition using Elixir macros
- Compile-time verification of trait implementations
- Associated types and constants for type safety

## Trait Definitions
- Storable: Basic CRUD operations
- Identifiable: Key management and validation
- Queryable: Complex data retrieval
- Streamable: Large dataset processing
- Transactional: ACID transaction support
- Observable: Event emission and monitoring
- CanonicalStorable: Semantic business intelligence storage

## Implementation Patterns
```elixir
defmodule MyAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [Storable, Queryable, Streamable]

  # Required implementations auto-verified at compile time
end
```

## Best Practices
- Always implement required callbacks
- Use default implementations where appropriate
- Test trait composition thoroughly
```

#### `unified_api.md`
```markdown
# Unified Storage API Design

## Core Operations
```elixir
# Consistent interface across all backends
PrismaticStorage.put(:cache, "user:123", user_data)
PrismaticStorage.get(:database, "user:123")
PrismaticStorage.delete(:search_index, "user:123")

# Multi-adapter operations
PrismaticStorage.put_all([:cache, :database], "key", value)
PrismaticStorage.get_from_any([:cache, :database], "key")
```

## Router and Registry
- Dynamic adapter registration
- Health monitoring integration
- Load balancing and failover
- Telemetry integration points

## Error Handling Patterns
- Consistent error types across adapters
- Graceful degradation strategies
- Circuit breaker integration
```

## 2. Adapter Implementation Fragments

### `/storage/adapters/`

#### `implementation_guide.md`
```markdown
# Storage Adapter Implementation Guide

## Step-by-Step Implementation

### 1. Define Adapter Module
```elixir
defmodule MyStorageAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [Storable, Identifiable]

  defstruct [:connection, :config, :metrics]
end
```

### 2. Implement Required Traits
- Storable: get/3, put/4, delete/3
- Identifiable: validate_key/1, normalize_key/1
- Optional: batch operations, streaming, transactions

### 3. Add Configuration
- Connection parameters
- Performance tuning options
- Health check settings

### 4. Implement Health Checks
- Connection validation
- Performance metrics
- Error rate monitoring

### 5. Add Telemetry Events
- Operation start/stop/exception
- Performance metrics
- Health status changes
```

#### `adapter_patterns.md`
```markdown
# Common Adapter Implementation Patterns

## Connection Management
- Connection pooling strategies
- Reconnection logic
- Resource cleanup patterns

## Performance Optimization
- Batch operation implementations
- Connection reuse
- Query optimization
- Caching strategies

## Error Handling
- Connection failures
- Timeout management
- Retry strategies
- Circuit breaker integration

## Testing Patterns
- Contract test integration
- Mock adapters for testing
- Performance benchmarking
```

## 3. Performance and Optimization Fragments

### `/storage/performance/`

#### `streaming_architecture.md`
```markdown
# Streaming and Flow Integration

## GenStage/Flow Integration
```elixir
# Large dataset processing with backpressure
PrismaticStorage.stream(:database, {:users, active: true})
|> Flow.from_enumerable(stages: 4)
|> Flow.map(&process_user/1)
|> Flow.into(PrismaticStorage.stream_sink(:search_index))
```

## Performance Characteristics
- ETS: >100K ops/sec reads, >50K ops/sec writes
- PostgreSQL: Dependent on query complexity and indexing
- Meilisearch: Optimized for search operations
- Redis: High-throughput caching and pub/sub

## Optimization Strategies
- Batch operations for bulk data
- Connection pooling for databases
- Index optimization for queries
- Memory management for streams
```

#### `telemetry_integration.md`
```markdown
# Telemetry and Monitoring Integration

## Telemetry Events
- [:prismatic_storage, :operation, :start/:stop/:exception]
- [:prismatic_storage, :stream, :start/:stop/:item]
- [:prismatic_storage, :health, :overall/:dimension/:sla]
- [:prismatic_storage, :adapter, :metrics]

## Monitoring Setup
```elixir
# Attach telemetry handlers
PrismaticStorage.Telemetry.attach_default_handlers()

# Custom handlers for business metrics
:telemetry.attach("my-handler", [:prismatic_storage, :operation, :stop],
  &MyApp.MetricsHandler.handle_operation/4, %{})
```

## Dashboard Integration
- Real-time operations per second
- Latency tracking and trends
- Error rates and patterns
- System health monitoring
```

## 4. Testing and Quality Assurance Fragments

### `/storage/testing/`

#### `contract_testing.md`
```markdown
# Storage Contract Testing

## Contract Test Setup
```elixir
defmodule MyAdapterTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: MyAdapter,
    traits: [Storable, Queryable]

  # All standard behavior tests automatically included
end
```

## Property-Based Testing
```elixir
defmodule MyAdapterPropertyTest do
  use ExUnit.Case
  use PropCheck
  use PrismaticStorageCore.PropertyTest

  property "put then get returns same value" do
    forall {key, value} <- {key_generator(), value_generator()} do
      adapter = setup_adapter()
      :ok = MyAdapter.put(adapter, key, value)
      {:ok, ^value} = MyAdapter.get(adapter, key)
    end
  end
end
```

## Performance Testing
- Throughput benchmarks
- Latency measurements
- Memory usage profiling
- Concurrent operation testing
```

#### `debugging_guide.md`
```markdown
# Storage System Debugging

## Common Issues
1. Compilation errors in adapter tests
2. Trait implementation missing callbacks
3. Connection pool exhaustion
4. Memory leaks in streaming operations

## Debugging Tools
- :observer for process monitoring
- Telemetry events for operation tracing
- Health checks for adapter status
- Contract tests for behavior validation

## Performance Debugging
- Use telemetry for operation timing
- Monitor memory usage during streams
- Check connection pool utilization
- Profile database query performance
```

## 5. Migration and Data Management Fragments

### `/storage/migration/`

#### `cross_adapter_migration.md`
```markdown
# Cross-Adapter Data Migration

## Migration Configuration
```elixir
migration_config = PrismaticStorageCore.CanonicalMigration.new(
  :source_adapter, :target_adapter, :all,
  batch_size: 5000,
  validate: true,
  progress_callback: &handle_progress/1
)

{:ok, result} = PrismaticStorageCore.CanonicalMigration.execute(migration_config)
```

## Best Practices
- Always run validation before migration
- Use appropriate batch sizes for memory management
- Monitor progress with callbacks
- Test rollback procedures
- Verify data integrity after migration

## Canonical Data System
- Business intelligence entity structures
- Semantic tagging for classification
- Version tracking for data evolution
- Relationship mapping for connections
```

## 6. Integration and Web Interface Fragments

### `/storage/integration/`

#### `web_dashboard_integration.md`
```markdown
# Web Dashboard Integration

## LiveView Integration
```elixir
def mount(_params, _session, socket) do
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "storage_metrics")

  socket = socket
  |> assign(:metrics, %{})
  |> load_adapter_data()
  |> load_system_metrics()
end

def handle_info({:metrics_update, metrics}, socket) do
  {:noreply, assign(socket, :metrics, metrics)}
end
```

## Chart.js Hooks
- Real-time operations charts
- Latency trend visualization
- System health monitoring
- Adapter status displays

## Telemetry Broadcasting
- Phoenix PubSub for real-time updates
- Chart data API endpoints
- Performance analytics integration
```

## 7. Domain-Specific Knowledge Fragments

### `/storage/domain/`

#### `business_intelligence.md`
```markdown
# Business Intelligence Storage Patterns

## Canonical Entity Storage
- Business profiles with intelligence scoring
- Email intelligence with risk assessment
- Domain intelligence with threat analysis

## Semantic Storage Operations
```elixir
# Store with semantic tagging
PrismaticStorage.put_canonical(adapter, business_profile)

# Query by semantic criteria
{:ok, results} = PrismaticStorage.search_semantic(adapter, %{
  entity_type: "business_profile",
  risk_score: {:gte, 0.7},
  semantic_tags: ["high-risk", "financial"]
})
```

## Analytics Integration
- Real-time intelligence scoring
- Risk assessment workflows
- Relationship mapping and analysis
```

## Implementation Priority

### Phase 1: Core Architecture (Immediate)
1. `trait_system.md` - Fundamental concepts
2. `unified_api.md` - API usage patterns
3. `implementation_guide.md` - Adapter development

### Phase 2: Quality and Performance (Short-term)
4. `contract_testing.md` - Testing strategies
5. `streaming_architecture.md` - Performance patterns
6. `debugging_guide.md` - Issue resolution

### Phase 3: Advanced Features (Medium-term)
7. `cross_adapter_migration.md` - Data movement
8. `telemetry_integration.md` - Monitoring setup
9. `web_dashboard_integration.md` - UI integration

### Phase 4: Domain Expertise (Long-term)
10. `business_intelligence.md` - BI storage patterns
11. `adapter_patterns.md` - Advanced implementations
12. `performance_optimization.md` - Tuning strategies

## Fragment Maintenance Strategy

### Continuous Updates
- Sync with code changes
- Update performance benchmarks
- Refresh API examples
- Document new patterns

### Quality Assurance
- Test all code examples
- Validate architectural patterns
- Review for consistency
- Update based on user feedback

This fragment structure provides comprehensive domain expertise for storage architecture while maintaining practical, actionable guidance for development teams.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
