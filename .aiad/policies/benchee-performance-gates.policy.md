# Benchmarkové výkonové brány — Benchee Performance Gates (Benchee Performance Gates Policy)

**Policy ID**: `benchee-performance-gates-v1`
**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Status**: MANDATORY
**Authority**: SUPREME COMMAND
**Last Updated**: 2026-04-28
**Sig Nihl Classification**: L3 (Publicly Shareable)
**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

---

## 🇨🇿 Manažerské shrnutí

Pilíř Benchee Performance Gates ustanovuje knihovnu **Benchee** jako autoritativní nástroj pro statisticky podloženou výkonovou validaci. Veškerý produkční kód musí projít benchmarkovými branami před mergem; pilíř kompletuje Performance Budget tím, že přidává **statistickou důvěryhodnost** (95% confidence interval, kontrolovaná reprodukovatelnost, minimální iterace). Tam, kde Performance Budget definuje cíle, Benchee Gates poskytují aparát pro jejich měření a kontinuální regresní detekci.

Platforma tento pilíř vynucuje proto, že bez statisticky podloženého měření jsou výkonové cíle pouhé přání. Pomalý kód v produkci se projeví jako ztráta zákazníků — proto platforma vyžaduje 100 % pokrytí pro performance-critical cesty (API endpointy, databázové operace, storage adaptéry). Každý commit prochází `mix benchmark.gate --critical` (BLOCKING, 300 s timeout), `mix benchmark.compare --baseline` (regresní detekce) a `mix benchmark.gate --check-budgets` (kontrola rozpočtů). CI/CD pipeline navíc spouští load testing s 1000+ iteracemi a regression analysis proti production baseline před deployem.

V praxi pilíř definuje tři kategorie pokrytí: **critical** (100 % coverage, regrese ≥ 5 % = block), **standard** (80 % coverage, regrese ≥ 10 % = block), **exploratory** (50 % coverage, regrese ≥ 20 % = block). Standardní Benchee konfigurace: 10 s běh, 2 s memory measurement, 2 s warmup, 4 paralelní procesy, formátování Console + HTML + Markdown, povinný `after_each: &validate_performance_budget/1`. Klasifikace porušení: V1 (< 10 % over) → WARNING, V2 (10–25 %) → BLOCK, V3 (25–50 %) → REJECTION + architecture review, V4 (> 50 %) → REJECTION + Supreme Command review.

Baselines jsou udržovány s 30denní retencí, weekly archived 1 rok, production baseline samostatně. Statistické požadavky: micro-benchmarks min 10 000 iterací (StdDev < 10 %), unit min 1000 iterací (StdDev < 15 %), integration min 100 (StdDev < 20 %). Každý benchmark musí zachytit time metrics (mean, median, P50/P95/P99, min/max, stddev), memory metrics (allocation, peak, GC pressure) a throughput (ops/s, IPS, concurrent capacity). Pro non-critical cesty existují výjimky pouze přes ADR + tech lead approval + timeline.

## Original English specification

## Philosophical Foundation

> *"Performance is not negotiable. Code that cannot meet its budgets has no place in production."*

Performance gates exist because slow code is **broken code**. A system that meets functional requirements but fails performance requirements is still a failed system.

- **Speed belongs to users**
- **Systems demand efficiency**
- **Efficiency has no mercy**

---

## Policy Statement

ALL production code MUST pass performance gates before merge. This policy establishes **Benchee** as the authoritative performance validation tool with mandatory integration into quality gates.

This policy is:
- **MANDATORY**: No exceptions permitted
- **ABSOLUTE**: No override mechanism exists
- **UNIVERSAL**: Applies to all performance-critical code paths
- **PERPETUAL**: Applies to all past, present, and future performance tests

---

## Scope

### Affected Components

| Component Type | Enforcement Level | Benchmark Coverage |
|----------------|-------------------|-------------------|
| API Endpoints | CRITICAL | 100% coverage required |
| Database Operations | CRITICAL | All queries benchmarked |
| Storage Adapters | HIGH | All CRUD operations |
| Background Jobs | HIGH | Throughput validation |
| LiveView Components | MEDIUM | Render time validation |
| Utility Functions | LOW | Hot path validation |

### Affected Operations

- All API endpoint requests
- Database query operations
- Storage adapter operations
- Background job processing
- LiveView render cycles
- Critical path computations

---

## Performance Budget Requirements

### Response Time Budgets (P95)

| Category | Budget | Violation Action |
|----------|--------|-----------------|
| **API Endpoints** | < 200ms | BLOCK MERGE |
| **Database Queries** | < 50ms | BLOCK MERGE |
| **Storage Operations** | < 20ms | BLOCK MERGE |
| **Background Jobs** | < 5000ms | WARNING + REVIEW |
| **LiveView Renders** | < 100ms | WARNING + REVIEW |
| **Utility Functions** | < 1ms | DOCUMENTATION |

### Throughput Budgets

| Category | Minimum | Violation Action |
|----------|---------|-----------------|
| **API Requests** | > 1000 req/s | BLOCK MERGE |
| **Database Operations** | > 5000 ops/s | BLOCK MERGE |
| **Storage Operations** | > 10000 ops/s | WARNING + REVIEW |
| **Batch Processing** | > 100 items/s | WARNING + REVIEW |

### Memory Budgets

| Category | Maximum | Violation Action |
|----------|---------|-----------------|
| **Per-Request Allocation** | < 1MB | WARNING + REVIEW |
| **Baseline Memory** | < 500MB | DOCUMENTATION |
| **Peak Memory** | < 2GB | BLOCK DEPLOY |

---

## Enforcement Requirements

### 1. Pre-Commit Enforcement

```yaml
pre_commit_performance_gates:
  benchee_validation:
    - name: "Critical Path Performance"
      command: "mix benchmark.gate --critical"
      blocking: true
      timeout_ms: 300000

    - name: "Regression Detection"
      command: "mix benchmark.compare --baseline"
      blocking: true
      timeout_ms: 300000

    - name: "Budget Compliance"
      command: "mix benchmark.gate --check-budgets"
      blocking: true
      timeout_ms: 60000
```

### 2. CI/CD Pipeline Integration

```yaml
ci_cd_performance_gates:
  stages:
    - name: "Unit Benchmarks"
      stage: build
      command: "mix benchmark.run --category unit --quick"
      blocking: true

    - name: "Integration Benchmarks"
      stage: test
      command: "mix benchmark.run --category integration"
      blocking: true

    - name: "Load Testing"
      stage: staging
      command: "mix benchmark.run --category load --iterations 1000"
      blocking: true

    - name: "Regression Analysis"
      stage: pre-deploy
      command: "mix benchmark.compare --baseline production"
      blocking: true
```

### 3. Benchee Configuration Standards

```elixir
# Standard Benchee configuration for all benchmarks
@benchee_config [
  time: 10,                    # 10 seconds per benchmark
  memory_time: 2,              # 2 seconds for memory measurement
  warmup: 2,                   # 2 second warmup
  parallel: 4,                 # 4 parallel processes
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.HTML, file: "benchmarks/output/index.html"},
    {Benchee.Formatters.Markdown, file: "benchmarks/output/results.md"}
  ],
  save: [path: "benchmarks/baselines/#{Date.utc_today()}.benchee"],
  load: "benchmarks/baselines/latest.benchee",
  after_each: &validate_performance_budget/1
]
```

### 4. Benchmark Categories

```yaml
benchmark_categories:
  critical:
    description: "Performance-critical code paths"
    required_coverage: 100%
    budget_enforcement: STRICT
    regression_threshold: 5%

  standard:
    description: "Standard application operations"
    required_coverage: 80%
    budget_enforcement: NORMAL
    regression_threshold: 10%

  exploratory:
    description: "Experimental and research code"
    required_coverage: 50%
    budget_enforcement: RELAXED
    regression_threshold: 20%
```

---

## Violation Handling

### Classification

| Level | Description | Action |
|-------|-------------|--------|
| **V1** | Budget exceeded < 10% | WARNING + Documentation required |
| **V2** | Budget exceeded 10-25% | BLOCK + Optimization required |
| **V3** | Budget exceeded 25-50% | REJECTION + Architecture review |
| **V4** | Budget exceeded > 50% | REJECTION + Supreme Command review |

### Regression Classifications

| Level | Description | Action |
|-------|-------------|--------|
| **R1** | Regression < 5% | Acceptable with documentation |
| **R2** | Regression 5-10% | BLOCK + Optimization required |
| **R3** | Regression 10-25% | REJECTION + Root cause analysis |
| **R4** | Regression > 25% | REJECTION + Rollback consideration |

### Escalation Path

```yaml
escalation:
  v1_warning:
    handler: automated
    resolution: document_and_continue
    tracking: benchmark_log

  v2_blocking:
    handler: reviewer
    resolution: optimization_required
    tracking: issue_created

  v3_rejection:
    handler: tech_lead
    resolution: architecture_review
    tracking: incident_report

  v4_rejection:
    handler: supreme_command
    resolution: full_review
    tracking: architecture_decision_record
```

---

## Benchmark Execution Standards

### Minimum Iterations

| Benchmark Type | Minimum Iterations | Statistical Requirement |
|----------------|-------------------|------------------------|
| Micro-benchmark | 10,000 | StdDev < 10% |
| Unit benchmark | 1,000 | StdDev < 15% |
| Integration benchmark | 100 | StdDev < 20% |
| Load benchmark | 50 | StdDev < 25% |

### Required Metrics

Every benchmark MUST capture:

1. **Time Metrics**
   - Mean execution time
   - Median execution time
   - P50, P95, P99 percentiles
   - Min/Max execution time
   - Standard deviation

2. **Memory Metrics**
   - Memory allocation per operation
   - Peak memory usage
   - GC pressure metrics

3. **Throughput Metrics**
   - Operations per second
   - Iterations per second (IPS)
   - Concurrent operation capacity

### Output Requirements

```yaml
benchmark_output_requirements:
  console:
    required: true
    format: table
    metrics: [mean, p95, ips]

  html:
    required: true
    destination: "benchmarks/output/"
    include_charts: true

  json:
    required: true
    destination: "benchmarks/results/"
    include_raw_data: false

  markdown:
    required: true
    destination: "benchmarks/reports/"
    include_comparison: true
```

---

## Integration with Quality Gates

### Quality Gate Sequence

```
┌─────────────────────────────────────────────────────────────────┐
│                    QUALITY GATE SEQUENCE                        │
├─────────────────────────────────────────────────────────────────┤
│ 1. Compilation Check (mix compile --warnings-as-errors)        │
│ 2. Static Analysis (mix dialyzer)                              │
│ 3. Code Quality (mix credo --strict)                           │
│ 4. Unit Tests (mix test)                                       │
│ 5. ▶ PERFORMANCE GATES (mix benchmark.gate) ◀                  │
│ 6. Integration Tests (mix test --include integration)          │
│ 7. Coverage Check (mix test --cover)                           │
└─────────────────────────────────────────────────────────────────┘
```

### NM/ND Integration

```yaml
no_mercy_performance_enforcement:
  budgets_mandatory: true
  regression_tolerance: 0%
  incomplete_benchmarks: BLOCK
  missing_baselines: BLOCK

no_doubts_performance_enforcement:
  statistical_confidence: 0.95
  minimum_iterations: required
  reproducibility: verified
  environment_controlled: true
```

---

## Baseline Management

### Baseline Requirements

1. **Establishment**
   - Run full benchmark suite on clean environment
   - Save results with timestamp and commit SHA
   - Store in `benchmarks/baselines/`
   - Update `latest.benchee` symlink

2. **Rotation**
   - Keep last 30 days of baselines
   - Archive weekly baselines for 1 year
   - Maintain production baseline separately

3. **Comparison**
   - Always compare against `latest.benchee`
   - Production comparison before deploy
   - Historical trend analysis monthly

### Baseline Commands

```bash
# Establish new baseline
mix benchmark.baseline --save

# Compare against baseline
mix benchmark.compare --baseline latest

# Update latest symlink
mix benchmark.baseline --update-latest

# Archive baseline
mix benchmark.baseline --archive weekly
```

---

## Audit Requirements

### Continuous Monitoring

```yaml
audit_requirements:
  frequency: every_commit
  scope: all_performance_tests
  verification:
    - Budget compliance
    - Regression detection
    - Statistical validity
    - Output generation
```

### Reporting

```yaml
benchmark_reports:
  per_commit:
    - Benchmark results summary
    - Budget compliance status
    - Regression detection results

  weekly:
    - Performance trend analysis
    - Budget compliance trends
    - Top 10 slowest operations

  monthly:
    - Full performance audit
    - Baseline rotation report
    - Optimization recommendations
```

---

## Exception Process

**There are no exceptions to performance budgets for critical paths.**

For non-critical paths, exceptions require:
1. Architecture Decision Record (ADR) documenting rationale
2. Approval from Tech Lead
3. Timeline for optimization
4. Monitoring plan for regression

---

## Policy Maintenance

This policy is:
- Reviewed quarterly
- Updated with new budget requirements
- Never weakened without Supreme Command approval
- Only strengthened based on production learnings

---

## Enforcement Block

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  policy_id: "benchee-performance-gates-v1"
  benchee_integration: true
```

---

**NO MERCY FOR SLOW CODE. NO DOUBTS IN MEASUREMENTS.**

---

*Policy Version: 1.0.0*
*Enforcement: ABSOLUTE*
*Authority: SUPREME COMMAND*
*Execute fast. Measure precisely. Deliver with confidence.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
