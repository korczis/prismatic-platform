---
"name": "perf-gate"
"description": "Performance gate enforcement - verify page load <250ms, render <100ms, and event handling <50ms"
"argument-hint": "[PAGE-PATH] [--baseline] [--ci-mode] [--threshold=250ms]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write"
"version": "1.0.0"
"category": "performance-engineering"
"classification": "PERFORMANCE GATE ENFORCEMENT"
"operational-authority": "Performance Validation"
"mission-type": "Real-Time Performance Verification"
"auto-routing": "PERFORMANCE SPECIALIST"
"output": "PERFORMANCE METRICS + PASS/FAIL STATUS + OPTIMIZATION RECOMMENDATIONS"
"requires-user-input": "false"
"interactive": "optional"
"estimated-duration": "30s-2 minutes"
"success-metrics": "All pages <250ms, render <100ms, events <50ms, quality score updated"
"quality-gates": "Performance thresholds met, regression tests created, CI integration verified"
---

**Supreme Command Note**: PERF-GATE enforces the critical P0 performance requirements identified in platform analysis: ALL pages on prismatic-prod.fly.dev MUST load under 250ms. Currently this is specified but not enforced - causing performance regressions to slip into production.

## Critical Problem Solved

**Before**: 250ms requirement specified but not enforced - performance regressions slip through
**After**: Automated performance gate blocks merges that violate performance SLA

**Impact**: Prevents performance regressions, enforces user experience standards, enables performance-driven development

## Performance Requirements (P0 - ABSOLUTE)

### Hard Limits (BLOCKING)
| Metric | Hard Limit | Enforcement |
|--------|-----------|-------------|
| **Total page load** | < 250ms | BLOCKING - merge rejected |
| **Server-side render** | < 100ms | BLOCKING - merge rejected |
| **LiveView mount** | < 150ms | BLOCKING - merge rejected |
| **LiveView handle_event** | < 50ms | BLOCKING - merge rejected |
| **Health check** | < 10ms | BLOCKING - merge rejected |

### Quality Score Integration
Performance contributes up to 15 points to quality score:
- **15 points**: All benchmarks within target thresholds
- **10 points**: All benchmarks within warning thresholds (75% of target)
- **5 points**: Some benchmarks exceed warning but within critical (150% of target)
- **0 points**: Any benchmark exceeds critical threshold

## Core Performance Validation

### Single Page Performance Check
```bash
# Check specific page performance
/perf-gate /dashboard
```

**Performance Analysis Output**:
```markdown
# ⚡ Performance Gate: /dashboard

## Performance Metrics
- **Total Page Load**: 187ms ✅ (target: <250ms)
- **Server Render**: 78ms ✅ (target: <100ms)
- **LiveView Mount**: 89ms ✅ (target: <150ms)
- **Database Queries**: 34ms ✅ (3 queries, avg 11ms)
- **Asset Load**: 45ms ✅ (CSS: 12ms, JS: 33ms)

## Performance Breakdown
```
Timeline: 0ms -------- 78ms -------- 123ms -------- 187ms
          Start    Render Done    Mount Done    Page Ready
                   (server)      (LiveView)     (interactive)
```

## Component Performance
- **Navigation**: 12ms ✅
- **Dashboard Cards**: 45ms ✅ (8 cards, avg 5.6ms)
- **Charts**: 67ms ✅ (3 charts, avg 22ms)
- **Real-time Updates**: 8ms ✅ (WebSocket latency)

## Quality Score Impact: +12 points (within target thresholds)

## Recommendations
- 🎯 **Optimization Opportunity**: Chart rendering could be optimized (-20ms potential)
- 🎯 **Caching Opportunity**: Dashboard cards could use ETS cache (-15ms potential)

✅ **PERFORMANCE GATE: PASS** - All metrics within thresholds
```

### Bulk Performance Validation
```bash
# Check all LiveView pages
/perf-gate --scan=all-liveview
```

**Comprehensive Scan Results**:
```markdown
# ⚡ Performance Gate: Platform-Wide Scan (19 LiveView pages)

## Overall Results
- **Pages Tested**: 19/19
- **Pass Rate**: 89.5% (17 passed, 2 warnings)
- **Average Load Time**: 164ms (well within 250ms target)
- **Quality Score Impact**: +8.7 points (avg across all pages)

## Performance Distribution
```
Distribution of page load times:
<100ms  ████████████ 6 pages (32%)
100-150 ███████████████████ 9 pages (47%)
150-200 ████████ 3 pages (16%)
200-250 ██ 1 page (5%)
>250ms  0 pages (0%) ✅
```

## Pages Requiring Attention
1. **⚠️  /perimeter/easm** - 197ms (warning threshold: 188ms)
   - Server render: 134ms (exceeds 100ms target)
   - Recommendation: Optimize EASM data aggregation

2. **⚠️  /dd/investigations** - 203ms (warning threshold: 188ms)
   - Database queries: 89ms (6 complex queries)
   - Recommendation: Add database indexes, implement query caching

## Top Performers
1. **✅ /health** - 7ms (98.7% better than target)
2. **✅ /api/status** - 23ms (90.8% better than target)
3. **✅ /perimeter** - 78ms (68.8% better than target)

✅ **PLATFORM PERFORMANCE GATE: PASS** - No critical violations detected
```

### Performance Regression Detection
```bash
# Compare against baseline performance
/perf-gate --regression-check --baseline=last-release
```

**Regression Analysis**:
```markdown
# 🔍 Performance Regression Check

## Baseline Comparison (vs v2.4.1 - 2026-02-10)
- **Baseline Date**: 2026-02-10 (7 days ago)
- **Pages Compared**: 19 common pages
- **Overall Trend**: +12ms average (regression detected)

## Performance Changes
### Regressions (3 pages)
1. **❌ /dd/investigations**: 203ms (+47ms) - SIGNIFICANT REGRESSION
   - Root Cause: New PostgreSQL joins in investigation query
   - Impact: 30% slower than baseline
   - Action Required: Query optimization

2. **⚠️  /perimeter/compliance**: 171ms (+23ms) - MINOR REGRESSION
   - Root Cause: Additional NIS2 compliance checks
   - Impact: 15% slower than baseline
   - Action Required: Consider async processing

3. **⚠️  /dashboard**: 187ms (+15ms) - MINOR REGRESSION
   - Root Cause: Additional telemetry collection
   - Impact: 8.7% slower than baseline
   - Action Required: Review telemetry overhead

### Improvements (2 pages)
1. **✅ /perimeter/easm**: 197ms (-34ms) - IMPROVEMENT
   - Optimization: ETS caching implementation
   - Impact: 14.7% faster than baseline

2. **✅ /api/endpoints**: 45ms (-12ms) - IMPROVEMENT
   - Optimization: Response caching added
   - Impact: 21% faster than baseline

## Regression Severity
- **Critical**: 0 pages (>250ms)
- **Significant**: 1 page (>25% slower)
- **Minor**: 2 pages (>10% slower)
- **Acceptable**: 16 pages (<10% change)

🚨 **REGRESSION GATE: WARNING** - 1 significant regression requires attention
```

## CI/CD Integration

### Pre-Commit Hook Integration
```bash
# Automatic performance validation on commit
/perf-gate --hook=pre-commit --changed-files
```

**Git Hook Integration**:
```bash
#!/bin/bash
# .git/hooks/pre-commit-performance

# Get changed LiveView files
CHANGED_LIVE_FILES=$(git diff --cached --name-only | grep -E "live/.*\.ex$|\.html\.heex$")

if [ ! -z "$CHANGED_LIVE_FILES" ]; then
    echo "🔍 Running performance validation for changed LiveView files..."

    # Run performance gate for affected pages
    /perf-gate --hook=pre-commit --files="$CHANGED_LIVE_FILES"

    if [ $? -ne 0 ]; then
        echo "❌ Performance gate failed - commit blocked"
        echo "Run 'perf-gate --files=\"$CHANGED_LIVE_FILES\" --fix' to optimize"
        exit 1
    fi

    echo "✅ Performance gate passed"
fi
```

### GitLab CI Pipeline Integration
```yaml
# .gitlab-ci.yml
performance_gate:
  stage: quality
  script:
    - mix compile
    - mix perf_gate.ci --format=junit --baseline=main
  artifacts:
    reports:
      junit: performance-report.xml
  only:
    changes:
      - "apps/*/lib/**/live/**/*"
      - "apps/prismatic_web/**/*"
```

### Automatic Performance Monitoring
```bash
# Background performance monitoring
/perf-gate --monitor --interval=5min --alert-threshold=200ms
```

**Continuous Monitoring**:
- Run performance checks every 5 minutes in background
- Alert when any page exceeds warning threshold (75% of limit)
- Store performance history for trend analysis
- Integration with Trinity system for self-healing

## Performance Optimization Engine

### Automatic Performance Fixes
```bash
# AI-powered performance optimization suggestions
/perf-gate --optimize --page=/dd/investigations
```

**Optimization Analysis**:
```markdown
# 🚀 Performance Optimization: /dd/investigations

## Current Performance
- **Load Time**: 203ms (target: <250ms, warning: >188ms)
- **Bottleneck**: Database queries (89ms, 6 queries)

## Optimization Opportunities

### High-Impact Fixes (Est. -60ms total)
1. **Database Index Optimization** (-35ms estimated)
   ```sql
   -- Add composite index for investigation queries
   CREATE INDEX CONCURRENTLY idx_investigations_status_created
   ON investigations(status, created_at) WHERE status IN ('active', 'pending');
   ```

2. **Query Consolidation** (-25ms estimated)
   ```elixir
   # Replace 6 separate queries with 2 optimized queries
   # Current: N+1 query pattern detected
   # Optimized: Preload associations in single query
   ```

### Medium-Impact Fixes (Est. -25ms total)
3. **ETS Caching Layer** (-15ms estimated)
   ```elixir
   # Cache investigation status counts (refreshed every 30s)
   def get_investigation_counts() do
     case :ets.lookup(:investigation_cache, :counts) do
       [{:counts, counts, timestamp}] when timestamp > stale_threshold() -> counts
       _ -> refresh_investigation_cache()
     end
   end
   ```

4. **Async Data Loading** (-10ms estimated)
   ```elixir
   # Load non-critical data asynchronously after initial render
   def mount(_, _, socket) do
     # Load critical data synchronously
     socket = load_critical_investigation_data(socket)

     # Load secondary data asynchronously
     send(self(), :load_secondary_data)
     {:ok, socket}
   end
   ```

## Predicted Performance After Optimization
- **Current**: 203ms
- **After High-Impact**: 143ms (-60ms, 29.5% improvement)
- **After All Fixes**: 118ms (-85ms, 41.9% improvement)
- **Quality Score Impact**: +5 points (target threshold achieved)

🔄 **Apply Optimizations**: [H] High-impact only | [A] All fixes | [C] Custom selection
```

### Performance Budgeting
```bash
# Set performance budgets for different page types
/perf-gate --set-budget --page-type=dashboard --budget=150ms
```

**Performance Budgets**:
- **Health/Status pages**: 25ms budget
- **Dashboard pages**: 150ms budget
- **Form pages**: 100ms budget
- **Complex visualizations**: 200ms budget
- **Data-heavy pages**: 250ms budget (absolute maximum)

## Advanced Performance Analysis

### Real-User Monitoring Integration
```bash
# Collect real-user performance metrics
/perf-gate --rum --collect=7days
```

**Real-User Performance Data**:
```markdown
# 📊 Real-User Performance (Last 7 Days)

## User Experience Metrics
- **Samples Collected**: 2,847 page loads
- **Median Load Time**: 156ms (✅ well within 250ms target)
- **95th Percentile**: 234ms (✅ within target)
- **99th Percentile**: 289ms (⚠️ exceeds target for 1% of users)

## Geographic Performance
- **EU West**: 142ms avg (fastest)
- **US East**: 167ms avg
- **US West**: 189ms avg
- **Other**: 234ms avg (CDN optimization opportunity)

## Device Performance
- **Desktop**: 134ms avg (✅ excellent)
- **Mobile**: 198ms avg (✅ within target)
- **Tablet**: 176ms avg (✅ good)

## Network Performance
- **Fast 3G+**: 145ms avg
- **3G**: 267ms avg (⚠️ exceeds target)
- **Slow 3G**: 398ms avg (❌ fails target)

🎯 **Optimization Priorities**: CDN optimization, mobile performance, slow connection handling
```

### Performance Correlation Analysis
```bash
# Analyze performance correlation with system load
/perf-gate --correlate --metrics=cpu,memory,db_connections
```

**Performance Correlations**:
- **CPU Load**: -0.73 correlation (higher CPU = slower response)
- **Memory Usage**: -0.45 correlation (moderate impact)
- **DB Connections**: -0.82 correlation (strong impact)
- **Concurrent Users**: -0.56 correlation (scaling impact)

## Integration with Platform Systems

### Quality DNA Integration
**Performance History Tracking**:
- Store performance baselines in quality DNA
- Track performance trends over time
- Correlate performance changes with code changes
- Performance regression attribution

### AIAD Agent Coordination
**Performance-Specific Agents**:
- `performance-analyst` - Deep performance profiling
- `database-optimization-specialist` - Query optimization
- `frontend-performance-engineer` - Asset optimization
- `cache-strategist` - Caching layer optimization

### Trinity System Integration
**Self-Healing Performance**:
- Automatic performance degradation detection
- Self-healing cache warming
- Automatic scaling triggers based on performance
- Performance-based agent deployment

## Error Handling & Edge Cases

### Performance Test Failures
```bash
# Handle and diagnose performance test failures
/perf-gate --diagnose --failure-id=last
```

**Failure Diagnosis Process**:
1. **Environment Check**: Server load, network conditions, database health
2. **Baseline Comparison**: Compare against historical performance
3. **Component Analysis**: Identify specific bottleneck (DB, render, network)
4. **Root Cause Identification**: Code changes, configuration changes, data volume
5. **Fix Recommendations**: Specific optimization suggestions with effort estimates

### Production Performance Monitoring
```bash
# Production performance health check
/perf-gate --production --health-check
```

**Production Monitoring**:
- Real-time performance dashboard
- Performance alert system (PagerDuty integration)
- Automatic performance incident creation
- Performance-based autoscaling triggers

## Tips for Maximum Efficiency

1. **Run on Every Change**: Integrate with pre-commit hooks for immediate feedback
2. **Set Realistic Budgets**: Use performance budgets appropriate for page complexity
3. **Monitor Trends**: Track performance over time, not just single measurements
4. **Optimize High-Traffic Pages First**: Focus on pages with most user impact
5. **Use Real-User Data**: Combine synthetic testing with real-user monitoring
6. **Consider Network Conditions**: Test on 3G connections, not just fast networks

**Performance Gate Status**: ✅ Active (NEW - Critical Priority)
**Version**: 1.0.0
**Last Updated**: 2026-02-17
**Integration**: GitLab CI/CD, Quality DNA, Trinity System, Real-User Monitoring

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
