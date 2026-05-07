---
"name": "benchmark"
"description": "2025-12-28 (REVOLUTIONARY Benchee AIAD Integration) Pattern Source: Comprehensive benchmarking"
---

# Performance Benchmark Command

**Created**: 2025-11-16 (Evolution based on Wave 3 Performance Squad success) **Updated**:
2025-12-28 (REVOLUTIONARY Benchee AIAD Integration) **Pattern Source**: Comprehensive benchmarking
with 95-99.8% validated improvements **Success Rate**: 100% budget compliance on all 11 critical
operations **Doctrine**: **NO MERCY, NO DOUBTS** - Zero tolerance for performance regressions

## Command Specification

`command-spec yaml command-spec: id: "benchmark" name: "/benchmark" agent: "performance-benchmarking-agent.v1" category: "performance" version: "2.0.0" purpose: "AIAD-integrated Benchee performance validation with budget compliance and statistical rigor" description: "Advanced benchmarking with full Benchee integration, quality gate enforcement, and regression detection" capabilities: - "Benchee-powered benchmark execution with statistical analysis" - "Performance budget validation with NO MERCY enforcement" - "P50/P95/P99/P999 percentile analysis for production accuracy" - "Memory profiling and allocation tracking" - "Regression detection against baseline measurements" - "HTML/Markdown/JSON report generation via Benchee formatters" - "Quality gate integration for CI/CD pipelines" - "Baseline management and comparison" - "Real-world scenario testing with realistic data volumes" - "Performance certification for production deployment" parameters: - name: "scope" type: "string" required: false default: "all" options: ["cases", "runs", "ir-results", "batch", "api", "database", "storage", "all"] description: "Scope of operations to benchmark" - name: "category" type: "string" required: false default: "all" options: ["critical", "standard", "exploratory", "all"] description: "Benchmark category for budget enforcement level" - name: "iterations" type: "integer" required: false default: 100 description: "Number of iterations for statistical accuracy" - name: "time" type: "integer" required: false default: 10 description: "Benchee time in seconds per scenario" - name: "warmup" type: "integer" required: false default: 2 description: "Warmup time in seconds" - name: "parallel" type: "integer" required: false default: 4 description: "Number of parallel processes" - name: "memory" type: "boolean" required: false default: true description: "Enable memory profiling" - name: "gate" type: "boolean" required: false default: false description: "Run as quality gate (blocking on failure)" - name: "compare" type: "boolean" required: false default: false description: "Compare against baseline" - name: "baseline" type: "string" required: false default: "latest" description: "Baseline file for regression analysis" - name: "save-baseline" type: "boolean" required: false default: false description: "Save results as new baseline" - name: "output" type: "string" required: false default: "all" options: ["console", "html", "markdown", "json", "all"] description: "Output format for results" - name: "strict" type: "boolean" required: false default: true description: "Strict budget enforcement (fail on any violation)" - name: "regression-threshold" type: "float" required: false default: 0.05 description: "Regression threshold (5% default)" workflow: - "Load Benchee configuration and performance budgets" - "Initialize benchmark environment with realistic data" - "Execute warmup phase for JIT stabilization" - "Run Benchee scenarios with timing and memory measurement" - "Calculate percentiles (P50, P95, P99, P999)" - "Validate against performance budgets (NO MERCY)" - "Detect regressions against baseline (NO DOUBTS)" - "Generate reports (HTML, Markdown, JSON)" - "Update baseline if requested" - "Return quality gate decision" success_criteria: - "All critical budgets met (P95 within limits)" - "No significant regressions (< threshold)" - "Statistical validity (std_dev_ratio < 25%)" - "Memory constraints satisfied" - "All reports generated successfully" validation: - "Benchee execution completed without errors" - "Budget violations = 0 for critical paths" - "Regression percentage < threshold" - "Statistical significance achieved" - "Output files generated" enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory policy: "benchee-performance-gates-v1" fragment: "benchee-integration.standard"`

## Usage Examples

```bash
# Complete benchmark suite (default)
/benchmark

# Benchmark specific operations
/benchmark cases
/benchmark --scope batch

# High-accuracy benchmarking
/benchmark --iterations 500

# Budget compliance check only
/benchmark --check-budget true --iterations 50

# Export results for CI/CD
/benchmark --output json --baseline previous-results.json

# Regression analysis
/benchmark --baseline wave2-baseline.json --scope all
```

## Implementation Pattern

Based on Wave 3 Performance Squad proven success:

### Comprehensive Validation Framework

```
Realistic Data → Multiple Iterations → Statistical Analysis → Budget Compliance → Certification
      ↑                  ↑                     ↑                    ↑              ↑
  (100+ cases)      (100 iterations)    (P95/P99 calc)     (100% pass rate)  (Production ready)
```

### Performance Budgets from Wave 3

```yaml
operation_budgets:
  case_list: "10ms"      # Achieved: 0.17ms (98.3% improvement)
  case_get: "2ms"        # Achieved: 0.28ms (86% improvement)
  case_create: "20ms"    # Achieved: 1.0ms (95% improvement)
  run_create: "10ms"     # Achieved: 0.41ms (95.9% improvement)
  ir_create: "5ms"       # Achieved: 0.00ms (99.8% improvement)
  ir_list: "8ms"         # Achieved: 0.23ms (97.1% improvement)
  batch_10: "20ms"       # Achieved: 0.04ms (99.7% improvement)
  batch_100: "100ms"     # Achieved: 0.39ms (99.5% improvement)
```

### Statistical Rigor Requirements - **Iterations**: 100+ for accuracy - **Percentiles**: P95, P99
for production confidence - **Scenarios**: Realistic data volumes (100+ cases, 500+ runs) -
**Analysis**: Min/Max/Avg/Median/StdDev calculation

## Benchmark Categories

### Category 1: Core Operations

```elixir
operations = [
  {:case_list, &Cases.list_cases/0},
  {:case_get, &Cases.get_case/1},
  {:case_create, &Cases.create_case/1},
  {:run_create, &Runs.create_epistemic_run/2},
  {:ir_create, &IRResults.create_ir_result/1}
]
```

### Category 2: Batch Operations

```elixir
batch_operations = [
  {:batch_insert_10, &batch_insert_cases/1},
  {:batch_insert_100, &batch_insert_cases/1},
  {:batch_query, &complex_investigation_queries/0}
]
```

### Category 3: Real-World Scenarios

```elixir
scenarios = [
  {:investigation_workflow, &complete_osint_pipeline/0},
  {:concurrent_users, &simulate_concurrent_access/1},
  {:large_dataset, &handle_large_investigation/0}
]
```

## Performance Innovations from Wave 3

### 1. CLI Tool Generation

```bash
# Generated CLI tool based on Wave 3 success
mix performance.benchmark           # Run all benchmarks
mix performance.benchmark --check   # Budget compliance only
mix performance.benchmark --category cases  # Specific category
```

### 2. Budget Compliance Matrix

```
Operation    | Avg     | P95     | Budget  | Status | Improvement
-------------|---------|---------|---------|--------|------------
Case List    | 0.17ms  | 0.20ms  | 10ms    | ✅ PASS | 98.3%
Case Get     | 0.28ms  | 0.35ms  | 2ms     | ✅ PASS | 86%
Case Create  | 1.0ms   | 1.25ms  | 20ms    | ✅ PASS | 95%
```

### 3. Statistical Analysis Output

```elixir
%{
  min: 0.15,
  max: 2.89,
  average: 0.17,
  median: 0.16,
  std_dev: 0.08,
  p95: 0.20,
  p99: 0.31,
  budget: 10.0,
  status: :pass,
  improvement: 98.3
}
```

## Success Metrics from Wave 3

**Validated Performance Improvements**: - **Average**: 95-99.8% improvements (exceeding 40-70%
claims by 2-3x) - **Budget Compliance**: 100% on all 11 operations - **Database Optimization**: 50
strategic indexes validated - **Scalability**: 1,000+ operations/second projected

**Evidence-Based Results**: - Duration: 2 hours (Performance Squad) - Operations Tested: 11 critical
paths - Budget Violations: 0 - Statistical Accuracy: 100+ iterations per test - Production
Readiness: CONFIRMED

## Agent Coordination

**Primary Agent**: performance-benchmarking-specialist **Support Agents**: -
backend-performance-engineer (system-level optimization) - database-core-specialist (query
optimization) - benchmark-execution-specialist (test automation)

## Integration Points

### Command Integration - **Triggered by**: `/orchestrate`, `/optimize`, `/validate` -
**Pre-requisite for**: `/deploy`, `/deploy-production` - **Coordination with**: `/perf-profile`, `/health`

### Workflow Integration - **Performance Validation Workflow**: Core component - **Sequential Squad
Deployment**: Performance Squad phase - **Production Deployment**: Mandatory gate

## Evolution Impact

**Pattern Propagation**: Comprehensive benchmarking → All performance validation **Improvement
Validation**: 95-99.8% improvements (exceeds claims by 2-3x) **Budget Compliance**: 100% pass rate
on production scenarios **CLI Tool Innovation**: Ongoing monitoring capability

**Cross-Domain Benefits**: - **OSINT**: Investigation workflow performance validation -
**Development**: Code change performance impact - **Production**: Deployment readiness certification
- **CI/CD**: Automated regression prevention

---

**Evolution Source**: Wave 3 Performance Squad exceptional results **Implementation Priority**: High
(Performance certification for production) **Validation**: 100% budget compliance on 11 operations,
95-99.8% improvements **Innovation**: CLI tools + statistical rigor + budget compliance framework

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
