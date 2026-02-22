# Detection Engine Benchmark Suite

**Version**: 1.0.0
**Last Updated**: 2025-11-17
**Status**: Production Ready

## Overview

Comprehensive performance benchmark suite for the Prismatic Detection Engine with full CI/CD integration, automated regression detection, and performance monitoring.

## Quick Start

```bash
# Run all benchmarks locally
mix bench.run

# Run in CI mode with regression detection
mix bench.ci --compare

# Save baseline after optimization
mix bench.run --save-baseline

# Compare current results with baseline
mix bench.compare
```

## Benchmark Suites

### 1. Comprehensive Detection Benchmark

**File**: `detection_comprehensive_benchmark.exs`

Measures performance across all 5 detection vectors:

- **Vector A**: Entity Detection & Correlation (Small/Medium/Large)
- **Vector B**: Threat Detection & Analysis (5/20/50 indicators)
- **Vector C**: Data Quality Validation (Small/Medium/Large datasets)
- **Vector D**: Pattern & Anomaly Detection (Small/Medium/Large data)
- **Vector E**: Competitive Intelligence (Basic/Standard/Comprehensive)
- **Unified Detection**: All vectors simultaneously (1/2/5 vectors)

**Total Benchmarks**: 18 scenarios

### 2. Profiling Analysis

**File**: `profiling_analysis.exs`

Memory usage and performance profiling for each vector:

- Memory consumption analysis
- Execution time profiling
- Performance baseline establishment
- Optimization recommendations

## Mix Tasks

### `mix bench.run`

Run performance benchmarks with full control.

**Usage**:
```bash
# Default (local profile)
mix bench.run

# CI profile (fast, optimized for automation)
mix bench.run --ci

# Production-like profile (comprehensive)
mix bench.run --profile production_like

# Save baseline
mix bench.run --save-baseline

# Compare with baseline
mix bench.run --compare-baseline

# Specific suite
mix bench.run detection_comprehensive
```

**Profiles**:

| Profile | Time/Benchmark | Warmup | Memory | Formatters | Use Case |
|---------|----------------|--------|--------|------------|----------|
| **local** | 5s | 2s | 2s | Console + HTML | Local development |
| **ci** | 3s | 1s | 1s | Console + HTML + JSON | CI/CD pipelines |
| **production_like** | 30s | 5s | 5s | Console + HTML + JSON | Production simulation |

### `mix bench.ci`

CI/CD optimized benchmark runner.

**Usage**:
```bash
# Standard CI run (with comparison if baseline exists)
mix bench.ci

# Save new baseline
mix bench.ci --save-baseline

# Run without comparison
mix bench.ci --no-compare
```

**Features**:
- Fast execution (3-5 minutes)
- Automated regression detection
- Multiple output formats (JSON + HTML + Console)
- Performance budget enforcement
- Proper exit codes for CI/CD integration

**Exit Codes**:
- `0`: All benchmarks passed, no regressions
- `1`: Performance regressions detected (>20% slower)
- `2`: Critical failure or critical regressions (>50% slower)

### `mix bench.compare`

Compare benchmark results with baseline.

**Usage**:
```bash
# Compare latest results with baseline
mix bench.compare

# Compare specific results
mix bench.compare apps/prismatic_detection_engine/benchmark/results/2025-11-17T123456Z

# Detailed comparison
mix bench.compare --detailed

# Export comparison as JSON
mix bench.compare --export comparison_report.json
```

**Features**:
- Statistical comparison (mean, median, percentiles)
- Regression detection with tolerance analysis
- Performance trend analysis
- Budget violation detection

## Performance Budgets

Performance budgets are enforced in CI mode to prevent regressions:

| Vector | Target Latency | Budget Threshold | Regression Tolerance |
|--------|----------------|------------------|---------------------|
| **Entity Detection** | <50ms | 60ms | +20% |
| **Threat Analysis** | <100ms | 120ms | +20% |
| **Quality Validation** | <20ms | 24ms | +20% |
| **Pattern Detection** | <200ms | 240ms | +20% |
| **Competitive Analysis** | <500ms | 600ms | +20% |
| **Unified (all vectors)** | <1000ms | 1200ms | +20% |

**Budget Enforcement**:
- **Target Latency**: Ideal performance goal
- **Budget Threshold**: Maximum acceptable latency (+20% tolerance)
- **Regression Tolerance**: Allowed variance from baseline before alerting

## CI/CD Integration

### GitLab CI Pipeline

The benchmark suite is fully integrated into GitLab CI with automated jobs:

#### 1. Performance Benchmarks (main/develop)

```yaml
benchmark:performance:
  stage: test
  script:
    - mix bench.ci --compare
  artifacts:
    paths:
      - apps/prismatic_detection_engine/benchmark/results/
    reports:
      performance: apps/prismatic_detection_engine/benchmark/results/performance_report.json
  allow_failure: false
```

**When**: On every push to `main` or `develop`
**Purpose**: Detect performance regressions before merging

#### 2. Smoke Test (all branches)

```yaml
benchmark:smoke:
  stage: test
  script:
    - mix bench.ci --no-compare
  allow_failure: true
```

**When**: On merge requests
**Purpose**: Quick smoke test for PRs

#### 3. Save Baseline (manual)

```yaml
benchmark:save_baseline:
  stage: build
  script:
    - mix bench.ci --save-baseline
  when: manual
```

**When**: Manual trigger on `main` or `develop`
**Purpose**: Establish or update performance baseline after optimization

#### 4. Comprehensive Benchmarks (scheduled)

```yaml
benchmark:comprehensive:
  stage: build
  script:
    - mix bench.run --profile production_like --save-baseline
  when: manual
```

**When**: Weekly scheduled job
**Purpose**: Deep performance analysis with production-like settings

### Baseline Management Workflow

#### Initial Setup

```bash
# 1. Run comprehensive benchmarks
mix bench.run --profile production_like

# 2. Save as baseline
mix bench.run --save-baseline

# 3. Commit baseline to repository
git add apps/prismatic_detection_engine/benchmark/results/latest_baseline.json
git commit -m "chore: establish performance baseline"
```

#### Regular Usage

```bash
# CI automatically compares with baseline
mix bench.ci --compare

# If regression detected, investigate and fix
# After optimization, update baseline
mix bench.ci --save-baseline
```

#### After Optimization

```bash
# 1. Run benchmarks with new code
mix bench.run --compare-baseline

# 2. Verify improvements
mix bench.compare --detailed

# 3. Update baseline if significant improvement
mix bench.run --save-baseline
```

## Regression Detection

### Regression Thresholds

| Severity | Threshold | Action | Exit Code |
|----------|-----------|--------|-----------|
| **Stable** | ±20% | Continue | 0 |
| **Regression** | >20% slower | Alert + Fail CI | 1 |
| **Critical** | >50% slower | Alert + Block Merge | 2 |
| **Improvement** | >10% faster | Log + Continue | 0 |

### Detection Algorithm

1. **Compare median latencies** between baseline and current
2. **Calculate regression percentage**: `((current - baseline) / baseline) * 100`
3. **Categorize result**:
   - Critical: >50% regression
   - Regression: >20% regression
   - Stable: ±20% variance
   - Improvement: >10% improvement
4. **Check performance budgets**
5. **Emit alerts** if thresholds exceeded

### Automated Alerting

Alerts are emitted via telemetry events:

```elixir
:telemetry.execute(
  [:prismatic, :benchmark, :alert],
  %{severity: :critical, timestamp: DateTime.utc_now()},
  %{message: "Critical performance regression detected", analysis: analysis}
)
```

**Alert Channels** (configured separately):
- GitLab CI notifications
- Slack alerts (via webhook)
- Email notifications
- PagerDuty (for critical regressions)

## Results and Artifacts

### Directory Structure

```
benchmark/results/
├── 2025-11-17T123456Z/          # Timestamped result directory
│   ├── detection_comprehensive.html
│   ├── performance_report.json
│   ├── SUMMARY.md
│   └── assets/
├── latest_baseline.json          # Current baseline
└── performance_report.json       # Latest report (symlink)
```

### Output Formats

#### 1. HTML Reports

Interactive HTML reports with charts and statistics:

- Execution time comparisons
- Memory usage analysis
- Statistical distributions
- Percentile charts

**Location**: `results/{timestamp}/detection_comprehensive.html`

#### 2. JSON Reports

Machine-readable performance data:

```json
{
  "schema_version": "1.0",
  "timestamp": "2025-11-17T12:34:56Z",
  "status": "passed",
  "metrics": {
    "total_benchmarks": 18,
    "execution_time_ms": 180000,
    "regressions_detected": false
  },
  "performance_budgets": {...}
}
```

**Location**: `results/{timestamp}/performance_report.json`

#### 3. Markdown Summary

Human-readable summary report:

```markdown
# Benchmark Summary

**Timestamp**: 2025-11-17T12:34:56Z
**Status**: PASSED

## Performance Budgets

| Vector | Target | Status |
|--------|--------|--------|
| Entity Detection | 50ms | ✅ Within Budget |
...
```

**Location**: `results/{timestamp}/SUMMARY.md`

## Performance Monitoring

### PerformanceMonitor Module

Comprehensive performance monitoring API:

```elixir
alias Prismatic.Benchmark.PerformanceMonitor

# Analyze results
{:ok, analysis} = PerformanceMonitor.analyze_results(current, baseline)

# Validate budgets
{:ok, validation} = PerformanceMonitor.validate_budgets(current)

# Generate report
report = PerformanceMonitor.generate_report(analysis)

# Check and alert
PerformanceMonitor.check_and_alert(analysis)
```

### Telemetry Events

Monitor benchmark execution via telemetry:

```elixir
:telemetry.attach(
  "benchmark-monitor",
  [:prismatic, :benchmark, :complete],
  &handle_benchmark_complete/4,
  %{}
)
```

**Events**:
- `[:prismatic, :benchmark, :complete]` - Benchmark run completed
- `[:prismatic, :benchmark, :comparison, :complete]` - Comparison completed
- `[:prismatic, :benchmark, :alert]` - Performance alert emitted

## Best Practices

### Local Development

1. **Run benchmarks before optimization**:
   ```bash
   mix bench.run --save-baseline
   ```

2. **Make performance improvements**

3. **Run benchmarks after optimization**:
   ```bash
   mix bench.run --compare-baseline
   ```

4. **Verify improvements**:
   ```bash
   mix bench.compare --detailed
   ```

### CI/CD Pipeline

1. **Establish baseline** on main branch:
   ```bash
   mix bench.ci --save-baseline
   ```

2. **Automatic comparison** on every push:
   ```bash
   mix bench.ci --compare
   ```

3. **Update baseline** after confirmed improvements:
   ```bash
   mix bench.ci --save-baseline
   ```

### Performance Optimization

1. **Identify bottlenecks** using profiling:
   ```bash
   mix run benchmark/profiling_analysis.exs
   ```

2. **Focus on high-impact areas** (>200ms latency)

3. **Implement optimizations** (caching, parallelization, etc.)

4. **Validate improvements** with benchmarks

5. **Update baseline** if improvements are significant (>20%)

## Troubleshooting

### Issue: Benchmarks Fail to Run

**Solution**:
```bash
# Ensure application is compiled
mix deps.get
mix compile

# Run from correct directory
cd apps/prismatic_detection_engine
mix bench.run
```

### Issue: No Baseline Found

**Solution**:
```bash
# Create initial baseline
mix bench.run --save-baseline
```

### Issue: High Variance in Results

**Solution**:
```bash
# Use production_like profile for more stable results
mix bench.run --profile production_like

# Ensure system is not under load during benchmarking
# Close resource-intensive applications
```

### Issue: False Positive Regressions

**Solution**:
```bash
# Run multiple times to confirm
mix bench.run --compare-baseline
mix bench.run --compare-baseline
mix bench.run --compare-baseline

# If variance is high, update baseline
mix bench.run --save-baseline
```

## Future Enhancements

### Planned Features

1. **Historical Trend Analysis**:
   - Track performance over time
   - Identify degradation patterns
   - Visualize performance trends

2. **Advanced Statistical Analysis**:
   - Standard deviation tracking
   - Confidence intervals
   - Anomaly detection

3. **Performance Budgets per Environment**:
   - Different budgets for dev/staging/production
   - Environment-specific baselines

4. **Automated Performance Optimization**:
   - AI-driven optimization suggestions
   - Automatic parameter tuning

5. **Integration with APM Tools**:
   - New Relic integration
   - DataDog integration
   - Custom metrics export

## Resources

- **Benchee Documentation**: https://hexdocs.pm/benchee/
- **GitLab CI Performance Testing**: https://docs.gitlab.com/ee/ci/testing/code_quality.html
- **Performance Budgets**: https://web.dev/performance-budgets-101/

## Support

For issues or questions:

1. Check this README
2. Review GitLab CI logs
3. Examine HTML reports in `results/`
4. Contact platform team

---

**Built for Performance Excellence - Designed for Continuous Monitoring - Ready for Production**

*Prismatic Detection Engine Benchmark Suite v1.0.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
