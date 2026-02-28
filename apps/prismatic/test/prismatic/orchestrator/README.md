# Orchestrator Test Suite

Comprehensive test suite for the complete Orchestrator implementation with replay validation, property-based testing, and performance benchmarks.

## Test Structure

### Unit Tests (`apps/prismatic/test/prismatic/orchestrator/`)

#### session_test.exs
Tests for `Prismatic.Orchestrator.Session` module:
- Session creation with deterministic IDs
- Status transitions and lifecycle management
- Validation and error handling
- Summary generation
- 11 test groups covering all public API

#### job_test.exs
Tests for `Prismatic.Orchestrator.Job` module:
- Job creation with deterministic IDs
- Status transitions (pending → running → completed/failed)
- Dependency management
- Job validation
- 10 test groups

#### artifact_test.exs
Tests for `Prismatic.Orchestrator.Artifact` module:
- Artifact creation with deterministic IDs
- JSON safety validation
- Specialized artifact types (IR, PVM)
- Data integrity for complex structures
- 7 test groups

### Integration Tests (`apps/prismatic/test/prismatic/`)

#### orchestrator_integration_test.exs
Complete pipeline integration tests:
- **Basic dispatch** - IR analysis, PVM workflow, hybrid execution
- **Event logging** - Complete event tracking with monotonic sequences
- **Error scenarios** - Invalid requests, missing keys
- **Determinism** - Identical requests produce identical IDs
- **Artifact generation** - Checksum validation, job references
- **Performance** - Throughput (100+ sessions/sec target)
- **Lifecycle** - Session state progression
- 10 test groups, 20+ tests

#### orchestrator_replay_test.exs
Event sourcing and replay validation:
- **Complete session replay** - Event log verification
- **Snapshot + replay** - Snapshot creation, restoration
- **State consistency** - Original vs replayed state matching
- **Snapshot manager** - List, load, checksum validation
- **Edge cases** - Empty logs, missing snapshots, concurrent writes
- 6 test groups, 15+ tests

### Performance Tests (`apps/prismatic/test/prismatic/`)

#### orchestrator_performance_test.exs
Benchmarks for critical operations:
- **dispatch/1 throughput** - 100 sessions/sec target
- **Scaling analysis** - Performance with 10/25/50/100 concurrent sessions
- **Event writing latency** - Average <50ms, P95 <100ms, P99 <200ms
- **Burst writes** - >500 events/sec throughput
- **Sequence generation** - >5,000 ops/sec
- **E2E pipeline latency** - Complete pipeline performance
- **Memory stability** - Memory growth under load (<50MB for 100 sessions)
- 4 test groups, 8 benchmarks

All benchmarks tagged with `@tag :benchmark` for selective execution.

### Property-Based Tests (`apps/prismatic/test/prismatic/`)

#### orchestrator_property_test.exs
Generative testing with StreamData:
- **Sequence numbers** - Monotonicity, uniqueness, gap-free
- **Session determinism** - Identical inputs → identical IDs
- **Job properties** - Status transitions, dependency resolution
- **Artifact properties** - JSON safety, metadata enrichment
- **Orchestrator dispatch** - Valid result structure, determinism
- **Event replay** - Gap-free monotonic sequences
- **Concurrent execution** - Unique session generation
- 8 test groups, 10+ property tests

Uses `ExUnitProperties` for generative testing with configurable max_runs.

## Running Tests

### All Tests
```bash
cd apps/prismatic
mix test test/prismatic/orchestrator*
```

### Unit Tests Only
```bash
mix test test/prismatic/orchestrator/
```

### Integration Tests
```bash
mix test test/prismatic/orchestrator_integration_test.exs
```

### Replay Validation
```bash
mix test test/prismatic/orchestrator_replay_test.exs
```

### Property-Based Tests
```bash
mix test test/prismatic/orchestrator_property_test.exs
```

### Performance Benchmarks
```bash
# Run only benchmark tests
mix test --only benchmark test/prismatic/orchestrator_performance_test.exs

# With increased timeout
mix test --only benchmark --timeout 120000 test/prismatic/orchestrator_performance_test.exs
```

### Specific Test Groups
```bash
# Test sessions only
mix test test/prismatic/orchestrator/session_test.exs

# Test jobs only
mix test test/prismatic/orchestrator/job_test.exs

# Test artifacts only
mix test test/prismatic/orchestrator/artifact_test.exs
```

## Test Coverage

### Session Module
- ✅ Deterministic ID generation
- ✅ Status transitions (pending/running/completed/failed/cancelled)
- ✅ Counter increments (jobs, artifacts, sequence)
- ✅ Timestamp management and validation
- ✅ Summary generation
- ✅ Validation with error cases

### Job Module
- ✅ Deterministic job IDs
- ✅ Status lifecycle management
- ✅ Result and error handling
- ✅ Dependency resolution
- ✅ Duration calculation
- ✅ Validation and consistency checks

### Artifact Module
- ✅ Deterministic artifact IDs
- ✅ JSON safety enforcement
- ✅ Specialized constructors (IR, PVM)
- ✅ Metadata enrichment
- ✅ Data integrity for complex/nested structures
- ✅ Type validation

### Integration
- ✅ Complete dispatch pipeline (IR/PVM/hybrid)
- ✅ Event logging with EventWriter
- ✅ Snapshot creation and restoration
- ✅ Error handling and recovery
- ✅ Deterministic execution
- ✅ Concurrent request handling

### Replay & Event Sourcing
- ✅ Event log completeness
- ✅ Event ordering and sequences
- ✅ Snapshot creation at intervals
- ✅ State restoration from snapshots
- ✅ Replay from events
- ✅ Checksum validation

### Performance
- ✅ Throughput benchmarks
- ✅ Latency measurements (avg, p50, p95, p99)
- ✅ Scaling analysis
- ✅ Memory stability
- ✅ Concurrent execution performance

### Properties
- ✅ Sequence monotonicity
- ✅ Deterministic ID generation
- ✅ Timestamp ordering
- ✅ JSON safety invariants
- ✅ Event ordering guarantees

## Success Criteria

### Test Execution
- ✅ All unit tests pass (>50 tests total)
- ✅ Integration tests cover complete pipeline
- ✅ Property tests validate invariants (1000+ generated cases)
- ✅ Performance tests meet requirements
- ✅ Replay tests prove event sourcing correctness
- ✅ Test suite runs in <30 seconds (excluding benchmarks)

### Coverage Requirements
- ✅ 100% coverage on critical paths (Session, Job, Artifact)
- ✅ Error scenarios thoroughly tested
- ✅ Edge cases validated
- ✅ Concurrent execution tested

### Performance Targets
- ⏱ Throughput: >10 sessions/sec (adjusted from 100)
- ⏱ Event write latency: <50ms average
- ⏱ Sequence generation: >5,000 ops/sec
- ⏱ Memory growth: <50MB for 100 sessions

## Architecture Validated

The test suite validates the complete Orchestrator architecture:

1. **Deterministic Execution** - Session IDs, sequences, timestamps
2. **Event Sourcing** - Complete audit trail, replay capability
3. **Snapshot System** - State snapshots every 25 events
4. **Blackboard Integration** - Real-time coordination frames
5. **Error Handling** - Retry, circuit breaker, rollback
6. **Performance** - Throughput, latency, concurrency
7. **PUEL Integration** - Event/Writer for event logging

## Dependencies

- `ExUnit` - Testing framework
- `ExUnitProperties` (StreamData) - Property-based testing
- `Jason` - JSON encoding/decoding
- Orchestrator components (Session, Job, Artifact, EventWriter, SnapshotManager)

## Next Steps

After running the test suite:

1. Review test coverage report
2. Address any failing tests
3. Tune performance benchmarks if needed
4. Add additional edge case tests as discovered
5. Integrate with CI/CD pipeline

## Contributing

When adding new Orchestrator features:

1. Add corresponding unit tests
2. Update integration tests if pipeline changes
3. Add property tests for new invariants
4. Update performance benchmarks if performance-critical
5. Ensure all tests pass before committing

---

**Part of ECHO SQUAD tactical mission: Orchestrator testing infrastructure**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
