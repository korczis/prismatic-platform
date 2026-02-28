# Prismatic Web Documentation

**Reference Implementation for Platform Excellence**

---

## Overview

The `prismatic_web` application provides the web interface for the Prismatic Platform, featuring real-time dashboards, metrics collection, and intelligent analytics. This documentation serves as both a user guide and a reference implementation demonstrating platform best practices.

---

## Documentation Structure

### Quick Start Guides

Fast-track guides to get you productive immediately:

| Guide | Description | Time |
|-------|-------------|------|
| **[Metrics Integration](quick-start/metrics-integration.md)** | 5-minute setup for metrics collection | 5 min |

### Tutorials

Comprehensive learning journeys from beginner to expert:

| Tutorial | Description | Time |
|----------|-------------|------|
| **[Metrics System Complete Guide](tutorials/metrics-system-complete-guide.md)** | Master the metrics system from foundations to advanced | 90 min |

### Architecture Documentation

Deep dives into design decisions and system architecture:

| Document | Description |
|----------|-------------|
| **[Metrics History Architecture](architecture/metrics-history-architecture.md)** | Design decisions, trade-offs, extension points |

### Cookbook

Ready-to-use recipes for common patterns:

| Cookbook | Description |
|----------|-------------|
| **[Metrics Recipes](cookbook/metrics-recipes.md)** | 40+ patterns for metrics recording, alerting, dashboards |

### Examples

Runnable code demonstrating key concepts:

| Example | Description | Run Command |
|---------|-------------|-------------|
| **[Simple Web App](../examples/metrics/simple_web_app.exs)** | Basic metrics integration | `mix run apps/prismatic_web/examples/metrics/simple_web_app.exs` |
| **[Custom Analytics](../examples/metrics/custom_analytics.exs)** | Advanced analytics patterns | `mix run apps/prismatic_web/examples/metrics/custom_analytics.exs` |

---

## Metrics System

The metrics system is the flagship feature of `prismatic_web`, demonstrating:

### Core Components

1. **HistoryManager** - Persistent metric storage with ETS backend
2. **Collector** - Real-time telemetry event processing
3. **3NL Framework** - Intelligent trend and anomaly analysis
4. **NABLA Processing** - Uncertainty quantification

### Key Features

| Feature | Description |
|---------|-------------|
| **Persistent History** | Metrics survive application restarts via session context |
| **Trend Analysis** | Automatic detection of increasing/decreasing/stable patterns |
| **Anomaly Detection** | Statistical outlier identification with severity levels |
| **Uncertainty Quantification** | NABLA epistemic processing for confidence levels |
| **Natural Language Insights** | 3NL linguistic layer provides recommendations |

### Quick Example

```elixir
alias PrismaticWeb.Metrics.HistoryManager

# Record a metric
:ok = HistoryManager.record_metric(:api_latency, 150.5, %{endpoint: "/api/users"})

# Get history
{:ok, history} = HistoryManager.get_recent_history(:api_latency, limit: 100)

# Analyze trends
{:ok, analysis} = HistoryManager.analyze_trends(:api_latency)
# => %{
#   trend: %{direction: :stable, slope: 0.01, confidence: 0.72},
#   anomalies: [],
#   nabla_analysis: %{uncertainty: 0.15, ...},
#   recommendations: ["Metric shows stable behavior"]
# }
```

---

## Testing

The metrics system includes comprehensive test suites:

### Test Categories

| Category | Files | Description |
|----------|-------|-------------|
| **Unit Tests** | `history_manager_test.exs`, `collector_test.exs` | Core functionality |
| **Property Tests** | `property_based_test.exs` | Invariant verification with StreamData |
| **Edge Cases** | `edge_cases_test.exs` | Boundary conditions |
| **Integration** | `collector_integration_test.exs` | Component interaction |
| **Performance** | `load_test.exs`, `stress_test.exs` | Scalability verification |
| **Regression** | `performance_regression_test.exs` | Prevent degradation |
| **Failure Scenarios** | `failure_scenarios_test.exs` | Error handling |

### Running Tests

```bash
# Run all metrics tests
mix test test/prismatic_web/metrics/

# Run property-based tests
mix test test/prismatic_web/metrics/property_based_test.exs --include property

# Run performance tests
mix test test/prismatic_web/metrics/ --include performance
```

---

## Benchmarks

Performance benchmarks validate the NO MERCY / NO DOUBTS doctrine:

### Running Benchmarks

```bash
# Run all benchmarks
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs

# Run specific benchmark
mix run apps/prismatic_web/benchmarks/metrics_history_benchmark.exs
```

### Performance Targets

| Operation | Target | Typical Result |
|-----------|--------|----------------|
| Single record | >10,000/sec | 50,000+/sec |
| Retrieval (100 entries) | <10ms | 1-2ms |
| Trend analysis (100 points) | <50ms | 10-20ms |
| Full analysis | <200ms | 50-100ms |

---

## AIAD Integration

The metrics system is fully AIAD-compliant with:

| Component | Location |
|-----------|----------|
| Agent | `.aiad/agents/metrics-system-specialist.agent.md` |
| Commands | `.aiad/commands/metrics-record.cmd.md`, etc. |
| Pipeline | `.aiad/pipelines/metrics-analysis.pipeline.md` |
| Fragment | `.aiad/fragments/metrics-integration.frag.md` |

---

## Related Documentation

- **[Main Project CLAUDE.md](../../CLAUDE.md)** - Platform-level documentation
- **[Prismatic Web CLAUDE.md](../CLAUDE.md)** - App-level documentation
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development standard

---

## Contributing

To contribute documentation:

1. Follow the existing format and structure
2. Include runnable code examples
3. Explain the "why", not just the "how"
4. Add tests for any new functionality
5. Update this README if adding new documents

---

**Document Version**: 1.0.0
**Last Updated**: 2025-12-28
**Maintained by**: Prismatic Platform Team
**AIAD Compliant**: YES
**NO MERCY / NO DOUBTS**: ENFORCED

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
