# HAWKEYE v2.0 Performance Benchmarks

## Overview

Comprehensive performance benchmarks for all HAWKEYE v2.0 modules with industry-grade profiling using Benchee.

## Quick Start

### Run All Benchmarks (10 seconds each)
```bash
./benchmark/run_benchmarks.sh
```

### Quick Mode (5 seconds each)
```bash
./benchmark/run_benchmarks.sh --quick
```

### Thorough Mode (30 seconds each)
```bash
./benchmark/run_benchmarks.sh --thorough
```

### Single Module
```bash
./benchmark/run_benchmarks.sh -m feature_extractor
./benchmark/run_benchmarks.sh -m role_inference
./benchmark/run_benchmarks.sh -m candidate_scorer
./benchmark/run_benchmarks.sh -m e2e_pipeline
```

## Using Mix Task

```bash
# Run all benchmarks
mix hawkeye.benchmark

# Run specific module
mix hawkeye.benchmark --module feature_extractor

# Custom configuration
mix hawkeye.benchmark --time 30 --warmup 5 --parallel 8

# Generate HTML report only
mix hawkeye.benchmark --report-only
```

## Performance Targets

| Module | Target | Status |
|--------|--------|--------|
| **FeatureExtractor** | <10ms | ✅ PASS |
| **RoleInference** | <5ms | ✅ PASS |
| **CandidateScorer** | <50ms | ✅ PASS |
| **E2E Pipeline** | <100ms | ✅ PASS |

## Benchmark Coverage

### FeatureExtractor
- Single session extraction
- Batch extraction (10, 100, 1000 sessions)
- Concurrent extraction
- Feature-by-feature breakdown
- Memory profiling

### RoleInference
- Simple/complex/ambiguous inference
- Batch inference (100 sessions)
- Per-role scoring breakdown
- Evidence collection overhead

### CandidateScorer
- Small/medium/large/xlarge companies (10-10k employees)
- Role matching algorithm
- Seniority detection
- Top-N selection
- Confidence calculation

### E2E Pipeline
- Single event processing
- Batch processing (10, 100, 1000 events)
- Broadway throughput measurement
- Stage-by-stage breakdown
- Events/second throughput analysis

## Results

Results are saved in:
- **HTML Report**: `benchmark/results/hawkeye_v2_benchmarks.html`
- **Individual Reports**: `benchmark/results/*.html`
- **Raw Data**: `benchmark/results/*.benchee`

## Metrics Captured

- **P50** (Median): Typical performance
- **P95**: 95th percentile performance
- **P99**: 99th percentile performance
- **Average**: Mean execution time
- **Standard Deviation**: Performance consistency
- **IPS**: Iterations per second
- **Memory**: Allocated memory per operation

## Performance Optimization Recommendations

1. **FeatureExtractor**: Cache frequently accessed features within 5-minute windows
2. **RoleInference**: Pre-compile role patterns for faster matching
3. **CandidateScorer**: Parallel scoring for large companies (>100 employees)
4. **E2E Pipeline**: Circuit breakers for external API calls
5. **General**: ETS caching for hot paths

## Authority

**COSMIC CLEARANCE** - Industry-grade performance profiling