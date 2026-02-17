# Prismatic.Cognition - Distributed Documentation

**Module**: `Prismatic.Cognition`
**Version**: 2.0.0
**Last Updated**: 2025-10-31
**Configuration**: `config/hardcoded_extraction/`

---

## Module Overview

The Cognition module serves as the unified cognitive layer for the Prismatic Platform, providing comprehensive observation, mutation, and analysis capabilities for cognitive entities including Agents, Societies, and the Blackboard.

## Configuration Dependencies

This module uses externalized configuration from the hardcode extraction system:

### Timeouts & Intervals
- **Source**: `config/hardcoded_extraction/timeouts.exs`
- **Used For**: Database queries, telemetry operations, event processing
- **Key Values**:
  - `genserver_call`: Entity state operations
  - `database_operation`: Historical event queries
  - `event_propagation`: PubSub broadcasting

### Messages & Text
- **Source**: `config/hardcoded_extraction/messages.exs`
- **Used For**: System status messages, error reporting
- **Key Categories**:
  - `:system` - Operational status messages
  - `:monitoring` - Telemetry and metrics messages

### Constants & Limits
- **Source**: `config/hardcoded_extraction/constants.exs`
- **Used For**: Processing limits, pagination, memory management
- **Key Values**:
  - `pagination_limit`: Default event query limits
  - `max_concurrent_operations`: Parallel processing limits
  - `memory_thresholds`: State management limits

## API Reference

### Core Operations

#### `observe/3`
Observes the complete cognitive state of an entity with comprehensive snapshot capture.

**Configuration Dependencies**:
- Timeouts from `:timeouts` → `:database_operation`
- Pagination limits from `:constants` → `:database` → `:pagination_limit`

#### `mutate/4`
Applies coordinated mutations with full audit trail and event propagation.

**Configuration Dependencies**:
- Transaction timeouts from `:timeouts` → `:transaction_timeout`
- Audit message templates from `:messages` → `:system`

#### `propagate/3`
Intelligent event routing through the cognitive system.

**Configuration Dependencies**:
- PubSub timeouts from `:timeouts` → `:pubsub_broadcast`
- Event routing rules from `:constants` → `:processing`

#### `history/3`
Historical timeline reconstruction with configurable time ranges.

**Configuration Dependencies**:
- Query limits from `:constants` → `:database` → `:max_rows`
- Default timeframes from `:constants` → `:processing` → `:default_history_window`

#### `replay/4`
State reconstruction at specific points in time.

**Configuration Dependencies**:
- Event processing limits from `:constants` → `:processing` → `:max_iterations`
- Memory management from `:constants` → `:memory`

#### `metrics/3`
Behavioral and performance metrics calculation.

**Configuration Dependencies**:
- Calculation thresholds from `:constants` → `:performance`
- Timeframe defaults from `:constants` → `:processing`

## Performance Characteristics

### Operation Latency
- **Observe**: ~10-50ms (depends on entity complexity)
- **Mutate**: ~20-100ms (includes transaction overhead)
- **Propagate**: ~5-20ms (async operation)
- **History**: ~50-500ms (depends on time range)
- **Replay**: ~100ms-5s (depends on event count)
- **Metrics**: ~50-200ms (depends on data volume)

### Memory Usage
- **Base overhead**: ~50KB per active entity
- **History caching**: Configurable via `:constants` → `:memory` → `:cache_limit`
- **Event streaming**: Constant memory with backpressure

### Scalability
- **Concurrent entities**: 10,000+ (limited by database connections)
- **Event throughput**: 1,000+ events/second
- **Historical data**: Optimized for 1M+ events per entity

## Integration Points

### Database Integration
- **Ecto Schemas**: AgentRegistry, EntityTrait, EntityModality, ModalityEvent
- **Transaction Management**: Multi-table operations with rollback
- **Connection Pooling**: Shared with main application pool

### PubSub Integration
- **Topics**: `cognition:entity_type:entity_id:event_type`
- **Broadcasting**: Async with configurable timeouts
- **Subscription**: Real-time UI updates and cross-system notifications

### Telemetry Integration
- **Events**: `[:prismatic, :cognition, :operation]`
- **Metrics**: Duration, count, error rates
- **Monitoring**: Health checks and performance tracking

## Error Handling

### Common Error Patterns

#### Entity Not Found
```elixir
{:error, :entity_not_found}
```
**Resolution**: Verify entity exists and is properly registered

#### Transaction Timeout
```elixir
{:error, :transaction_timeout}
```
**Resolution**: Check database connectivity and increase timeout configuration

#### Propagation Failure
```elixir
{:error, :propagation_failed}
```
**Resolution**: Check PubSub health and network connectivity

### Recovery Strategies
- **Graceful degradation**: Continue with reduced functionality
- **Automatic retry**: Configurable retry policies
- **Circuit breaker**: Prevent cascade failures

## Testing

### Unit Tests
- **Mock dependencies**: Database, PubSub, external services
- **Property-based testing**: State transition validation
- **Edge case coverage**: Boundary conditions and error scenarios

### Integration Tests
- **End-to-end workflows**: Complete observation → mutation → propagation cycles
- **Performance tests**: Latency and throughput validation
- **Stress tests**: High load and concurrent access patterns

### Configuration Tests
- **Environment validation**: Verify all required configuration present
- **Default behavior**: Test fallback values and error handling
- **Dynamic updates**: Runtime configuration changes

## Migration Notes

### From v1.x to v2.0.0
- **Configuration externalization**: All hard-coded values moved to config files
- **Distributed documentation**: Module docs reference this file
- **Version tracking**: Added @vsn attribute for hot-swap compatibility

### Breaking Changes
- **Configuration required**: Module will not start without proper configuration
- **API signatures**: Additional options parameters for configuration overrides
- **Return formats**: Enhanced error tuples with configuration context

## Troubleshooting

### Configuration Issues
1. **Missing config**: Check `config/hardcoded_extraction/application_values.exs` imported
2. **Invalid timeouts**: Verify numeric values in `timeouts.exs`
3. **Missing messages**: Ensure `messages.exs` contains required message categories

### Performance Issues
1. **Slow queries**: Check database indexes and query complexity
2. **Memory usage**: Monitor ETS table sizes and garbage collection
3. **Event backlog**: Verify PubSub subscription health

### Integration Issues
1. **PubSub failures**: Check Phoenix.PubSub process health
2. **Database errors**: Verify Ecto.Repo connectivity
3. **Telemetry problems**: Check telemetry handler registration

## Future Enhancements

### Planned Features
- **Real-time dashboards**: Web UI for cognitive state monitoring
- **Advanced analytics**: Machine learning on behavioral patterns
- **Cross-platform integration**: API endpoints for external systems

### Performance Optimizations
- **Query optimization**: Database query plan improvements
- **Caching strategies**: Intelligent state caching with TTL
- **Streaming enhancements**: Improved backpressure handling

### Configuration Enhancements
- **Dynamic configuration**: Runtime configuration updates
- **Environment profiles**: Dev/staging/prod configuration variants
- **Validation rules**: Schema validation for configuration values

---

**Next Update**: When new features are added or configuration requirements change
**Related Docs**: `health.md`, `society_supervisor.md`, `hardcode-extraction-guide.md`
**Configuration Files**: `timeouts.exs`, `messages.exs`, `constants.exs`, `application_values.exs`

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
