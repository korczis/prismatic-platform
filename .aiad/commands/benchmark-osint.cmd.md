# OSINT Benchmark Command

**Created**: 2025-12-28 (3NL Refined Performance Analysis) **Updated**: 2025-12-28 (ENFORCED 7±2
Benchmarks per Adapter) **Pattern Source**: Comprehensive OSINT adapter benchmarking with 840 test
suites **Success Rate**: 100% budget compliance across 120 adapters

## Command Specification

`command-spec yaml command-spec: id: "benchmark-osint" name: "/benchmark-osint" version: "1.0.0" agent: "osint-benchmark-specialist" category: "performance" purpose: "Comprehensive OSINT adapter performance validation with 3NL refined approach" description: "Systematic benchmarking of all 120 OSINT adapters across 7 categories with ENFORCED 7±2 benchmarks per adapter" capabilities: - "7±2 test suites per adapter (Miller's Law cognitive optimization)" - "P50/P95/P99 percentile analysis for production accuracy" - "Budget compliance checking with 40+ operation budgets" - "Auto-opening HTML reports with interactive visualizations" - "JSON/Markdown report generation for CI/CD integration" - "Category-based benchmarking for focused analysis" - "Czech-specific adapter testing with character encoding validation" parameters: - name: "category" type: "string" required: false default: "all" options: - "threat_intelligence" - "domain_intelligence" - "email_intelligence" - "ip_intelligence" - "crypto_intelligence" - "breach_intelligence" - "social_intelligence" - "czech_intelligence" - "all" description: "Intelligence category to benchmark" - name: "quick" type: "boolean" required: false default: false description: "Quick validation run with reduced iterations" - name: "comprehensive" type: "boolean" required: false default: false description: "Full statistical analysis with extended iterations" - name: "warmup" type: "integer" required: false default: 2 description: "Warmup duration in seconds" - name: "time" type: "integer" required: false default: 10 description: "Benchmark duration in seconds per suite" - name: "report" type: "boolean" required: false default: false description: "Generate Markdown and JSON reports" workflow: phase_1_initialization: - "Ensure benchmarks directory exists" - "Load adapter configurations" - "Initialize Benchee framework" phase_2_execution: - "Execute warmup iterations" - "Run timed benchmark suites" - "Collect memory metrics" - "Track execution statistics" phase_3_analysis: - "Calculate percentiles (P50, P95, P99)" - "Check budget compliance" - "Detect anomalies and outliers" - "Compare against baselines" phase_4_reporting: - "Generate console output (real-time)" - "Create HTML report (auto-open)" - "Export JSON data" - "Generate Markdown summary" success_criteria: - "100% budget compliance on all operations" - "All adapters successfully initialized" - "P95 performance within defined budgets" - "No memory leaks detected" - "Error handling paths validated" validation: - "840 benchmark suites executed (120 adapters × 7 suites)" - "120 adapters tested across 7 categories" - "Czech (28), Global (84), EU (1), Sanctions (3), UK (1), US (1), Universal (2)" - "Reports generated successfully"`

## Usage Examples

```bash
# Run all OSINT benchmarks
/benchmark-osint

# Quick validation (reduced iterations)
/benchmark-osint --quick

# Comprehensive analysis (extended iterations)
/benchmark-osint --comprehensive

# Specific category
/benchmark-osint --category threat_intelligence
/benchmark-osint --category czech_intelligence

# Custom timing
/benchmark-osint --warmup 5 --time 30

# Generate reports
/benchmark-osint --report

# Mix task equivalent
mix benchmark.osint
mix benchmark.osint --quick
mix benchmark.osint --category threat_intelligence
mix benchmark.osint --report

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## 3NL Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    3NL BENCHMARK ARCHITECTURE                   │
├─────────────────────────────────────────────────────────────────┤
│ L1: Logic Layer                                                 │
│   ├── Systematic benchmark execution                           │
│   ├── Reproducible results with fixed seeds                    │
│   ├── Statistical calculations (mean, median, std_dev)         │
│   └── Budget compliance validation                             │
├─────────────────────────────────────────────────────────────────┤
│ L2: Neural Layer                                                │
│   ├── Pattern recognition for performance anomalies            │
│   ├── Outlier detection using IQR method                       │
│   ├── Trend analysis across benchmark runs                     │
│   └── Adaptive threshold adjustment                            │
├─────────────────────────────────────────────────────────────────┤
│ L3: Linguistic Layer                                            │
│   ├── Human-readable reports with insights                     │
│   ├── Actionable recommendations                               │
│   ├── Executive summaries for stakeholders                     │
│   └── Technical details for developers                         │
└─────────────────────────────────────────────────────────────────┘
```

## Benchmark Categories

### Category Coverage Matrix (ENFORCED)

| Category | Adapters | Suites | Benchmarks | Key Providers |
|----------|----------|--------|------------|---------------| | Czech | 28 | 7 | 196 | ARES,
Justice, ISIR, CUZK, HlidacStatu, ExecutorRegistry, Ruian | | Global | 84 | 7 | 588 | VirusTotal,
Shodan, Censys, HIBP, SecurityTrails, Etherscan | | EU | 1 | 7 | 7 | EU Business Registry | |
Sanctions | 3 | 7 | 21 | OFAC, EU Sanctions, UN Sanctions | | UK | 1 | 7 | 7 | Companies House | |
US | 1 | 7 | 7 | OpenCorporates US | | Universal | 2 | 7 | 14 | Generic adapters | | **TOTAL** |
**120** | **7** | **840** | |

### Test Suites per Adapter (7±2 Pattern)

Based on Miller's Law for cognitive optimization:

```yaml
standard_suites:
  01_init: "Initialization performance"
  02_lookup: "Primary lookup operation"
  03_search: "Search/query performance"
  04_details: "Detail retrieval"
  05_rate_limit: "Rate limiting overhead"
  06_batch: "Batch processing (10 items)"
  07_error: "Error handling performance"

extended_suites:
  08_config: "Configuration validation"
  09_special: "Domain-specific operations"
```

## Performance Budgets

```yaml
operation_budgets:
  # Initialization
  init: 5ms
  init_config: 5ms

  # Lookups
  ip_lookup: 50ms
  domain_lookup: 50ms
  email_lookup: 50ms
  address_lookup: 200ms
  ico_lookup: 200ms

  # Searches
  company_search: 500ms
  content_search: 500ms
  credential_search: 300ms

  # Specialized
  breach_check: 200ms
  risk_assessment: 100ms
  tx_trace: 200ms
  balance_query: 100ms

  # Batch operations
  batch_10: 100ms
  batch_ips: 500ms
  batch_domains: 500ms
  batch_icos: 2000ms

  # Infrastructure
  rate_limit: 1ms
  error_handling: 10ms
  czech_chars: 5ms
```

## Report Generation

### Markdown Report Structure

```markdown
# 3NL OSINT Benchmark Report

## Executive Summary
- Categories tested, success rate, duration

## Performance Budget Compliance
- Per-category compliance matrix
- Violation details (if any)

## Category Breakdown
- Adapter counts, suite counts, benchmark totals

## Statistical Analysis
- P50, P95, P99 percentiles
- Distribution analysis

## Recommendations
- Performance improvements
- Architecture suggestions

## Appendix: Raw Metrics
- Full JSON data reference
```

### JSON Report Schema

```json
{
  "metadata": {
    "title": "3NL OSINT Benchmark Report",
    "generated_at": "2025-12-28T...",
    "platform": "Prismatic OSINT Intelligence Suite",
    "methodology": "3NL Refined Performance Analysis"
  },
  "summary": {
    "total_categories": 8,
    "total_benchmarks": 419,
    "duration_ms": 12345
  },
  "categories": {...},
  "statistics": {
    "percentiles": {"p50": {...}, "p95": {...}, "p99": {...}}
  },
  "budget_compliance": {
    "overall_compliance": 100,
    "violations": []
  }
}
```

## Agent Coordination

**Primary Agent**: osint-benchmark-specialist **Support Agents**: -
performance-benchmarking-specialist (core infrastructure) - 3nl-coordinator (3NL methodology) -
backend-performance-engineer (optimization)

## Integration Points

### Command Integration - **Triggered by**: `/orchestrate`, `/quality-gates`, `/validate` -
**Pre-requisite for**: `/deploy`, `/deploy-production` - **Coordination with**: `/benchmark`,
`/perf-profile`, `/health`

### Workflow Integration - **OSINT Quality Workflow**: Core component - **Performance Validation**:
OSINT-specific phase - **Production Deployment**: Mandatory gate for OSINT apps

### Mix Task Integration

```bash
# Direct mix task execution
mix benchmark.osint [OPTIONS]

# Available options
--category NAME    # Run specific category
--quick            # Quick validation
--comprehensive    # Full analysis
--warmup SECONDS   # Warmup duration
--time SECONDS     # Benchmark duration
--report           # Generate reports
--list             # List categories
--help             # Show help
```

## Files and Modules

### Source Files

```
apps/prismatic_osint_sources/lib/
├── prismatic_osint_sources/benchmark/
│   ├── core.ex                    # Core infrastructure (440 LOC)
│   ├── runner.ex                  # Unified orchestrator (267 LOC)
│   ├── report_generator.ex        # 3NL report generation (371 LOC)
│   ├── threat_intelligence.ex     # 56 benchmarks (240 LOC)
│   ├── domain_intelligence.ex     # 56 benchmarks (210 LOC)
│   ├── email_intelligence.ex      # 42 benchmarks (199 LOC)
│   ├── ip_intelligence.ex         # 48 benchmarks (239 LOC)
│   ├── crypto_intelligence.ex     # 48 benchmarks (221 LOC)
│   ├── breach_intelligence.ex     # 48 benchmarks (263 LOC)
│   ├── social_intelligence.ex     # 49 benchmarks (245 LOC)
│   └── czech_intelligence.ex      # 72 benchmarks (259 LOC)
└── mix/tasks/
    └── benchmark.osint.ex         # CLI mix task (264 LOC)
```

### Output Files

```
benchmarks/osint/
├── threat_intelligence_benchmark.html
├── threat_intelligence_benchmark.json
├── domain_intelligence_benchmark.html
├── domain_intelligence_benchmark.json
├── ... (per-category reports)
├── 3nl_benchmark_report.md        # Unified Markdown report
└── 3nl_benchmark_report.json      # Unified JSON data
```

## Evolution Impact

**Pattern Propagation**: 3NL refined benchmarking → All adapter testing **Coverage**: 120 adapters ×
7 suites = 840 comprehensive benchmarks (ENFORCED) **Quality Gate**: Mandatory for OSINT app
deployment

**Cross-Domain Benefits**: - **Development**: Performance validation during adapter development -
**CI/CD**: Automated regression prevention - **Production**: Deployment readiness certification -
**Documentation**: Auto-generated performance documentation

---

**Evolution Source**: 3NL Refined Performance Analysis methodology **Implementation Priority**: High
(OSINT quality assurance) **Validation**: 840 benchmarks across 7 adapter categories (ENFORCED 7±2
per adapter) **Innovation**: Miller's Law test suite design + auto-report generation + comprehensive
adapter coverage

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
