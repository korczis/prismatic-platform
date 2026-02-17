# Performance E2E Tests

**Created**: FOXTROT Squad Phase 3 Mission
**Date**: 2025-11-27
**Test Count**: 15 tests across 3 modules

## Overview

This directory contains comprehensive performance E2E tests that validate
platform behavior under various load conditions, validating response times,
resource utilization, throughput, and system stability.

## Test Modules

### 1. Concurrent User Load Testing (5 tests)
**File**: `concurrent_user_load_e2e_test.exs`

Tests platform behavior under concurrent user load:
- 10 concurrent users performing basic navigation
- 25 concurrent users executing investigation workflows
- 50 concurrent dashboard viewers with real-time updates
- User session isolation under load
- Graceful degradation under extreme load

### 2. High Volume Data Processing (5 tests)
**File**: `high_volume_data_processing_e2e_test.exs`

Tests platform behavior under high data throughput:
- Processing 1000 OSINT results in single investigation
- Batch investigation import (100 investigations)
- Large report generation (50+ pages)
- High-frequency event streaming
- Storage adapter throughput under load

### 3. Real-Time Dashboard Performance (5 tests)
**File**: `real_time_dashboard_performance_e2e_test.exs`

Tests LiveView dashboard performance:
- Dashboard initial render performance
- Real-time update latency validation
- Chart rendering with large datasets
- Dashboard memory footprint over time
- Concurrent dashboard sessions handling

## Running Tests

```bash
# Run all performance tests
mix test test/e2e/performance/ --include e2e --include performance

# Run specific module
mix test test/e2e/performance/concurrent_user_load_e2e_test.exs

# Run with tags
mix test --include performance --include load

# Skip slow tests
mix test test/e2e/performance/ --exclude slow
```

## Test Tags

| Tag | Description |
|-----|-------------|
| `:e2e` | All E2E tests |
| `:performance` | Performance-focused tests |
| `:load` | Load testing scenarios |
| `:stress` | Stress testing beyond normal limits |
| `:liveview` | LiveView performance tests |
| `:memory` | Memory footprint tests |
| `:perf` | General performance tests |

## Performance Baselines (SLAs)

### Response Time SLAs

| Metric | P50 | P95 | P99 |
|--------|-----|-----|-----|
| Dashboard load | <500ms | <1s | <2s |
| Investigation creation | <1s | <2s | <3s |
| LiveView patch | <50ms | <100ms | <200ms |
| Chart render (1000 pts) | <300ms | <500ms | <800ms |

### Throughput SLAs

| Metric | Target | Description |
|--------|--------|-------------|
| OSINT processing | >100/s | Results processed per second |
| Batch import | >10/s | Investigations imported per second |
| Event streaming | >1000/s | Events streamed per second |
| Storage ops | >5000/s | Storage operations per second |

### Resource SLAs

| Metric | Target | Description |
|--------|--------|-------------|
| Memory per session | <25MB | Browser memory per dashboard session |
| Memory growth | <25MB | Growth over extended usage |
| CPU under load | <80% | CPU usage with 50+ concurrent users |
| Session isolation | 100% | No data leakage between sessions |

## Test Architecture

```
Performance Test Suite
|
+-- Load Testing
|   |-- Concurrent Navigation (10 users)
|   |-- Concurrent Workflows (25 users)
|   |-- Concurrent LiveView (50 users)
|   +-- Extreme Load (100+ operations)
|
+-- Throughput Testing
|   |-- OSINT Processing (1000+ results)
|   |-- Batch Import (100 investigations)
|   |-- Event Streaming (1000+ events/s)
|   +-- Storage Benchmarks (5000+ ops/s)
|
+-- Latency Testing
|   |-- Initial Render (<1s)
|   |-- LiveView Updates (<100ms)
|   |-- Chart Rendering (<500ms)
|   +-- Real-time Propagation (<10ms)
|
+-- Resource Testing
    |-- Memory Footprint
    |-- Memory Leaks
    |-- CPU Utilization
    +-- Session Isolation
```

## Interpreting Results

### Sample Output

```
High Volume Processing Metrics:
- Total Results: 1000
- Processing Time: 8s
- Throughput: 125.00 results/s

Dashboard Memory Footprint:
- Initial: 45MB
- Final: 52MB
- Growth: 7.00MB
- Iterations: 30
```

### Performance Grading

| Grade | Criteria |
|-------|----------|
| A | All metrics within 50% of target |
| B | All metrics within target |
| C | Some metrics exceed target by <20% |
| D | Some metrics exceed target by >20% |
| F | Critical metrics fail |

## Troubleshooting

### Common Issues

1. **Test timeouts**: Increase `@moduletag timeout:` values
2. **Inconsistent results**: Run tests in isolation, not parallel
3. **Memory measurement**: Ensure Chrome DevTools Protocol is available
4. **False positives**: Account for system background load

### Environment Requirements

```bash
# Recommended test environment
- CPU: 4+ cores
- RAM: 16GB+
- Node.js: 18+
- Chrome: 120+
- No heavy background processes
```

### Debug Mode

```bash
# Run with verbose metrics
MIX_DEBUG=1 mix test test/e2e/performance/

# Generate performance report
mix test test/e2e/performance/ --formatter ExUnit.CLIFormatter --formatter PerfReporter
```

## CI/CD Integration

Performance tests are configured for CI with adjusted thresholds:

```yaml
# Example CI config
performance_tests:
  allow_failures: false
  timeout: 10m
  tags:
    - performance
    - e2e
  env:
    CI_PERF_THRESHOLD_MULTIPLIER: 1.5  # Allow 50% variance in CI
```

## Contributing

When adding new performance tests:

1. Use the `PrismaticPlatform.E2ECase` template
2. Document performance baselines in module doc
3. Include multiple percentile assertions (P50, P95, P99)
4. Add IO.puts for metrics logging
5. Use appropriate tags (`:performance`, `:load`, `:stress`)
6. Consider CI environment differences

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
