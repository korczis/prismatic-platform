# CI/CD Integration Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-17
**Target**: GitLab CI/CD

## Quick Reference

### Initial Setup (One-Time)

```bash
# 1. Run comprehensive benchmarks
cd apps/prismatic_detection_engine
mix bench.run --profile production_like

# 2. Save baseline
mix bench.run --save-baseline

# 3. Commit baseline to repository
git add benchmark/results/latest_baseline.json
git commit -m "chore(benchmark): establish performance baseline"
git push origin main
```

### Daily Usage

```bash
# Run benchmarks locally before pushing
mix bench.run --compare-baseline

# CI automatically runs on push to main/develop
git push origin feature/my-feature

# View results in GitLab CI artifacts
# Navigate to: CI/CD > Jobs > benchmark:performance > Browse
```

### After Optimization

```bash
# 1. Verify improvements locally
mix bench.run --compare-baseline

# 2. Check detailed comparison
mix bench.compare --detailed

# 3. Update baseline (manual job in GitLab CI)
# Navigate to: CI/CD > Jobs > benchmark:save_baseline > Play
```

## GitLab CI Pipeline Jobs

### 1. `benchmark:performance` (Automatic)

**Trigger**: Every push to `main` or `develop`
**Duration**: ~3-5 minutes
**Purpose**: Detect performance regressions

**What it does**:
- Runs all benchmarks in CI mode
- Compares with latest baseline
- Fails if regressions detected (>20% slower)
- Saves artifacts for 30 days

**Exit Codes**:
- `0`: No regressions (pipeline continues)
- `1`: Regressions detected (pipeline fails)
- `2`: Critical regressions (pipeline fails, alerts sent)

**Artifacts**:
- `benchmark/results/{timestamp}/` - Full results
- `performance_report.json` - GitLab performance report
- `SUMMARY.md` - Human-readable summary

**View Results**:
1. Go to GitLab CI job page
2. Click "Browse" under "Job Artifacts"
3. Open `detection_comprehensive.html` for interactive report

### 2. `benchmark:smoke` (Automatic)

**Trigger**: Merge requests
**Duration**: ~3-5 minutes
**Purpose**: Quick smoke test for PRs

**What it does**:
- Runs benchmarks without baseline comparison
- Non-blocking (won't fail pipeline)
- Quick sanity check

**Use Case**: Fast feedback for contributors

### 3. `benchmark:save_baseline` (Manual)

**Trigger**: Manual button click in GitLab CI
**Duration**: ~3-5 minutes
**Purpose**: Update performance baseline

**When to use**:
- After confirmed performance improvements
- After major optimization work
- Quarterly baseline refresh

**How to trigger**:
1. Go to CI/CD > Pipelines
2. Find pipeline for main/develop
3. Click play button on `benchmark:save_baseline`
4. Wait for completion
5. Baseline is automatically updated

**Artifacts**:
- `latest_baseline.json` - New baseline (90 day retention)

### 4. `benchmark:comprehensive` (Manual/Scheduled)

**Trigger**: Manual or scheduled (weekly)
**Duration**: ~15-20 minutes
**Purpose**: Deep performance analysis

**What it does**:
- Runs with `production_like` profile (30s per benchmark)
- More accurate measurements
- Comprehensive statistics
- Saves baseline automatically

**When to use**:
- Monthly performance reviews
- Before major releases
- Detailed optimization work

### 5. `benchmark:report` (Automatic)

**Trigger**: After `benchmark:performance` on main/develop
**Duration**: <1 minute
**Purpose**: Generate comparison report

**What it does**:
- Creates detailed comparison with baseline
- Exports JSON for analysis
- Generates markdown summary

**Artifacts**:
- `benchmark_comparison.json` - Detailed comparison data

## Workflow Examples

### Scenario 1: Feature Development

```bash
# 1. Develop feature locally
git checkout -b feature/new-detection-vector

# 2. Run benchmarks locally
cd apps/prismatic_detection_engine
mix bench.run --compare-baseline

# 3. If no regressions, push
git push origin feature/new-detection-vector

# 4. Create merge request
# GitLab CI runs benchmark:smoke automatically

# 5. After merge to develop
# GitLab CI runs benchmark:performance with regression detection
```

### Scenario 2: Performance Optimization

```bash
# 1. Identify bottleneck
mix run benchmark/profiling_analysis.exs

# 2. Implement optimization
# ... code changes ...

# 3. Verify improvement locally
mix bench.run --compare-baseline

# 4. Check detailed metrics
mix bench.compare --detailed

# 5. Push to develop
git push origin develop

# 6. After CI passes, update baseline (manual job)
# Click "Play" on benchmark:save_baseline in GitLab CI

# 7. Verify baseline updated
git pull origin develop
cat benchmark/results/latest_baseline.json
```

### Scenario 3: Regression Investigation

```bash
# CI detected regression - investigate

# 1. Clone repository
git clone <repo-url>
cd prismatic-platform

# 2. Download CI artifacts
# Go to GitLab CI > Jobs > benchmark:performance > Download artifacts

# 3. Unzip and view results
unzip artifacts.zip
open apps/prismatic_detection_engine/benchmark/results/*/detection_comprehensive.html

# 4. Run locally to reproduce
cd apps/prismatic_detection_engine
mix bench.run --compare-baseline

# 5. Identify regression
mix bench.compare --detailed

# 6. Check specific benchmark
mix run benchmark/detection_comprehensive_benchmark.exs

# 7. Profile the regression
mix run benchmark/profiling_analysis.exs

# 8. Fix and verify
# ... fix code ...
mix bench.run --compare-baseline

# 9. Push fix
git push origin fix/performance-regression
```

## Performance Budget Violations

### Understanding Budget Violations

**Budget**: Maximum acceptable latency for a benchmark
**Violation**: Actual latency exceeds budget (even without regression)

Example:
```
Budget: 50ms
Baseline: 45ms
Current: 55ms

Result: BUDGET VIOLATION (55ms > 50ms budget)
        + REGRESSION (55ms vs 45ms baseline, +22%)
```

### Handling Violations

1. **Review CI output** for budget violations
2. **Check comparison report**:
   ```bash
   mix bench.compare --detailed
   ```
3. **Identify root cause**:
   - New feature added (expected slowdown)?
   - Unintended regression?
   - Environmental issue?
4. **Take action**:
   - Optimize code if regression
   - Update budget if new feature justifies it
   - Investigate infrastructure if environmental

### Updating Performance Budgets

If budgets need adjustment (e.g., new feature added):

1. Edit `benchmark/config/performance_budgets.exs`
2. Update relevant budget:
   ```elixir
   "Entity Detection (Large)" => 75,  # increased from 50ms
   ```
3. Document reason in commit message:
   ```bash
   git commit -m "chore(benchmark): update Entity Detection budget

   Increased from 50ms to 75ms due to addition of new
   correlation algorithm that provides better accuracy
   at cost of latency."
   ```
4. Get approval from team lead
5. Push and update baseline

## Interpreting Results

### HTML Report

**Location**: `benchmark/results/{timestamp}/detection_comprehensive.html`

**Sections**:
- **Comparison Table**: Side-by-side comparison of all benchmarks
- **IPS Charts**: Iterations per second (higher is better)
- **Run Time Charts**: Execution time distribution
- **Memory Charts**: Memory consumption analysis
- **Statistics**: Mean, median, standard deviation, percentiles

**Key Metrics**:
- **Median**: Most reliable metric (50th percentile)
- **99th Percentile (p99)**: Worst-case performance
- **Standard Deviation**: Consistency indicator
- **IPS**: Throughput measure

### JSON Report

**Location**: `benchmark/results/{timestamp}/performance_report.json`

**Structure**:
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

**Usage**:
- Programmatic analysis
- Trend tracking
- Dashboard integration
- Historical comparison

### Markdown Summary

**Location**: `benchmark/results/{timestamp}/SUMMARY.md`

**Contents**:
- High-level status
- Performance budget table
- Metrics summary
- Baseline comparison

**Usage**:
- Quick reference
- Team updates
- Commit messages

## Troubleshooting CI Issues

### Job Timeout

**Symptom**: CI job times out after 1 hour

**Solution**:
```yaml
# .gitlab-ci.yml
benchmark:performance:
  timeout: 2h  # Increase timeout
```

### Out of Memory

**Symptom**: Job fails with OOM error

**Solution**:
```yaml
# .gitlab-ci.yml
benchmark:performance:
  tags:
    - high-memory  # Use runner with more RAM
```

### Inconsistent Results

**Symptom**: High variance between runs

**Causes**:
- Shared CI runners (noisy neighbors)
- Background processes
- Network latency

**Solutions**:
1. Use dedicated runners
2. Increase benchmark time:
   ```bash
   mix bench.run --profile production_like
   ```
3. Run multiple times and average

### Missing Baseline

**Symptom**: `No baseline found` error

**Solution**:
```bash
# Create initial baseline
mix bench.run --save-baseline

# Commit to repository
git add benchmark/results/latest_baseline.json
git commit -m "chore(benchmark): add baseline"
git push
```

### Artifact Download Fails

**Symptom**: Cannot download CI artifacts

**Solution**:
1. Check artifact expiration (default: 30 days)
2. Increase retention:
   ```yaml
   artifacts:
     expire_in: 90 days
   ```
3. Use GitLab API to download:
   ```bash
   curl --header "PRIVATE-TOKEN: <token>" \
     "https://gitlab.com/api/v4/projects/:id/jobs/:job_id/artifacts"
   ```

## Best Practices

### Do's

✅ **Run benchmarks locally** before pushing
✅ **Review CI results** before merging
✅ **Update baseline** after confirmed improvements
✅ **Document budget changes** with reasoning
✅ **Investigate regressions** immediately
✅ **Use production_like profile** for accurate baselines
✅ **Keep baseline up-to-date** (monthly refresh)
✅ **Archive old results** for historical analysis

### Don'ts

❌ **Don't ignore regressions** ("it's just a few ms")
❌ **Don't update baseline** without verification
❌ **Don't skip local benchmarks** before pushing
❌ **Don't run benchmarks** on busy systems
❌ **Don't commit** without checking CI status
❌ **Don't change budgets** without team approval
❌ **Don't disable** regression checks
❌ **Don't use CI mode** for baseline creation

## GitLab CI Variables

Configure in GitLab CI/CD Settings > Variables:

| Variable | Description | Example |
|----------|-------------|---------|
| `BENCHMARK_PROFILE` | Override default profile | `production_like` |
| `BENCHMARK_SAVE_BASELINE` | Auto-save baseline | `true` |
| `BENCHMARK_COMPARE_BASELINE` | Auto-compare | `true` |
| `BENCHMARK_BUDGET_MULTIPLIER` | Adjust budgets | `1.2` (20% more lenient) |

Example:
```yaml
benchmark:performance:
  variables:
    BENCHMARK_PROFILE: "production_like"
    BENCHMARK_SAVE_BASELINE: "false"
```

## Monitoring and Alerts

### GitLab Performance Reports

GitLab automatically visualizes performance trends:

1. Go to merge request
2. Click "Performance" tab
3. View performance impact charts

### Custom Dashboards

Create custom dashboards using `performance_report.json`:

```javascript
// Grafana/Kibana query example
{
  "query": {
    "bool": {
      "must": [
        { "match": { "status": "passed" }},
        { "range": { "timestamp": { "gte": "now-30d" }}}
      ]
    }
  }
}
```

### Slack Integration

Configure Slack webhooks for alerts:

```elixir
# config/config.exs
config :prismatic_detection_engine,
  benchmark_alerts: %{
    slack_webhook: System.get_env("SLACK_WEBHOOK_URL"),
    enabled: true
  }
```

## Additional Resources

- **Benchee Documentation**: https://hexdocs.pm/benchee/
- **GitLab CI Documentation**: https://docs.gitlab.com/ee/ci/
- **Performance Testing Guide**: https://docs.gitlab.com/ee/ci/testing/code_quality.html
- **Platform Benchmark README**: `benchmark/README.md`

## Support

For issues or questions:

1. Check this guide
2. Review `benchmark/README.md`
3. Examine GitLab CI logs
4. Contact DevOps team
5. Create GitLab issue with `performance` label

---

**CI/CD Integration Complete - Automated Performance Monitoring Active**

*Prismatic Detection Engine - Built for Continuous Performance Excellence*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
