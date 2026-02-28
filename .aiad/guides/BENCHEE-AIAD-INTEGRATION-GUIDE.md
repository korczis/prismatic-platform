# Benchee AIAD Integration Guide

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-12-28
**Doctrine**: **NO MERCY, NO DOUBTS** - Zero tolerance for performance regressions

---

## Table of Contents

1. [Overview](#overview)
2. [Prerequisites](#prerequisites)
3. [Quick Start](#quick-start)
4. [Architecture](#architecture)
5. [Configuration](#configuration)
6. [Benchmark Implementation](#benchmark-implementation)
7. [Quality Gates](#quality-gates)
8. [CI/CD Integration](#cicd-integration)
9. [Baseline Management](#baseline-management)
10. [Report Generation](#report-generation)
11. [Best Practices](#best-practices)
12. [Troubleshooting](#troubleshooting)
13. [Reference](#reference)

---

## Overview

This guide provides comprehensive documentation for integrating Benchee into the AIAD (AI-Assisted Development) ecosystem. The integration transforms performance benchmarking from an optional activity into a **first-class quality gate** with NO MERCY enforcement.

### Key Features

- **Benchee 1.5.0** - Industry-leading Elixir benchmarking library
- **AIAD Standard Integration** - Policy, fragment, agent, command, pipeline
- **NO MERCY Enforcement** - Zero tolerance for budget violations
- **Automated Quality Gates** - CI/CD pipeline integration
- **Regression Detection** - Baseline comparison with statistical analysis
- **Multi-Format Reports** - HTML, Markdown, JSON output

### Integration Components

| Component | File | Purpose |
|-----------|------|---------|
| **Policy** | `policies/benchee-performance-gates.policy.md` | Performance budget rules |
| **Fragment** | `fragments/benchee-integration.frag.md` | Reusable patterns |
| **Agent** | `agents/performance-benchmarking-agent.agent.md` | Autonomous benchmarking |
| **Command** | `commands/benchmark.cmd.md` | `/benchmark` command |
| **Pipeline** | `pipelines/performance-validation.pipeline.md` | CI/CD workflow |
| **Guide** | `guides/BENCHEE-AIAD-INTEGRATION-GUIDE.md` | This document |

---

## Prerequisites

### Required Dependencies

Add to your `mix.exs`:

```elixir
defp deps do
  [
    {:benchee, "~> 1.5", only: [:dev, :test]},
    {:benchee_html, "~> 1.0", only: [:dev, :test]},
    {:benchee_markdown, "~> 0.3", only: [:dev, :test]},
    {:benchee_json, "~> 1.0", only: [:dev, :test]}
  ]
end
```

### Directory Structure

```
your_project/
├── benchmarks/
│   ├── baselines/           # Baseline measurements
│   │   ├── 2025-12-28.benchee
│   │   └── latest.benchee -> 2025-12-28.benchee
│   ├── output/              # Generated reports
│   │   ├── index.html
│   │   └── results.md
│   ├── results/             # JSON results for CI/CD
│   │   └── latest.json
│   └── scenarios/           # Benchmark scenario files
│       ├── api_benchmarks.exs
│       ├── database_benchmarks.exs
│       └── storage_benchmarks.exs
├── lib/
│   ├── mix/
│   │   └── tasks/
│   │       ├── benchmark.ex
│   │       ├── benchmark.gate.ex
│   │       ├── benchmark.compare.ex
│   │       └── benchmark.baseline.ex
│   └── your_app/
│       └── aiad/
│           └── benchee_integration.ex
└── .aiad/
    ├── policies/benchee-performance-gates.policy.md
    ├── fragments/benchee-integration.frag.md
    ├── agents/performance-benchmarking-agent.agent.md
    ├── commands/benchmark.cmd.md
    └── pipelines/performance-validation.pipeline.md
```

---

## Quick Start

### 1. Install Dependencies

```bash
mix deps.get
```

### 2. Create Benchmark Directory

```bash
mkdir -p benchmarks/{baselines,output,results,scenarios}
```

### 3. Run Your First Benchmark

```bash
mix benchmark.run --category critical
```

### 4. Validate Quality Gate

```bash
mix benchmark.gate --strict
```

### 5. Generate Reports

```bash
mix benchmark.report --format all
```

---

## Architecture

### Integration Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                    BENCHEE AIAD INTEGRATION                     │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌─────────────┐     ┌─────────────┐     ┌─────────────┐       │
│  │ AIAD Policy │────▶│ AIAD Agent  │────▶│ Mix Tasks   │       │
│  │ (Budgets)   │     │ (Execution) │     │ (CLI)       │       │
│  └─────────────┘     └─────────────┘     └──────┬──────┘       │
│                                                  │              │
│  ┌─────────────┐     ┌─────────────┐     ┌──────▼──────┐       │
│  │ AIAD Frag   │────▶│ Benchee Lib │◀────│ Scenarios   │       │
│  │ (Patterns)  │     │ (Engine)    │     │ (Tests)     │       │
│  └─────────────┘     └──────┬──────┘     └─────────────┘       │
│                             │                                   │
│         ┌───────────────────┼───────────────────┐               │
│         ▼                   ▼                   ▼               │
│  ┌─────────────┐     ┌─────────────┐     ┌─────────────┐       │
│  │ Console     │     │ HTML Report │     │ JSON Data   │       │
│  │ Output      │     │ (Charts)    │     │ (CI/CD)     │       │
│  └─────────────┘     └─────────────┘     └──────┬──────┘       │
│                                                  │              │
│                      ┌───────────────────────────▼─────────┐    │
│                      │ Quality Gate Decision               │    │
│                      │ PASS / WARN / FAIL                  │    │
│                      └─────────────────────────────────────┘    │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### Component Responsibilities

| Component | Responsibility |
|-----------|----------------|
| **Policy** | Define performance budgets and enforcement rules |
| **Fragment** | Provide reusable configuration patterns |
| **Agent** | Execute benchmarks autonomously |
| **Command** | Provide CLI interface |
| **Pipeline** | Orchestrate multi-stage validation |
| **Mix Tasks** | Implement Elixir tooling |

---

## Configuration

### Standard Benchee Configuration

```elixir
# lib/your_app/aiad/benchee_integration.ex
defmodule YourApp.AIAD.BencheeIntegration do
  @moduledoc """
  AIAD-compliant Benchee integration with NO MERCY enforcement.
  """

  @benchee_config [
    # Timing
    time: 10,                    # 10 seconds per scenario
    memory_time: 2,              # 2 seconds for memory
    warmup: 2,                   # 2 second warmup

    # Parallelism
    parallel: System.schedulers_online(),

    # Validation
    pre_check: true,

    # Formatters
    formatters: [
      Benchee.Formatters.Console,
      {Benchee.Formatters.HTML,
        file: Path.join([File.cwd!(), "benchmarks", "output", "index.html"]),
        auto_open: false},
      {Benchee.Formatters.Markdown,
        file: Path.join([File.cwd!(), "benchmarks", "output", "results.md"])}
    ],

    # Baseline Management
    save: [
      path: Path.join([File.cwd!(), "benchmarks", "baselines", "#{Date.utc_today()}.benchee"]),
      tag: Mix.env()
    ]
  ]

  def config, do: @benchee_config

  def run(scenarios, opts \\ []) do
    Benchee.run(scenarios, Keyword.merge(@benchee_config, opts))
  end
end
```

### Performance Budgets Configuration

```elixir
# config/config.exs
config :your_app, :performance_budgets,
  # API Endpoints (P95 in ms)
  api_get: 50.0,
  api_post: 100.0,
  api_put: 75.0,
  api_delete: 50.0,

  # Database Operations (P95 in ms)
  db_simple_query: 10.0,
  db_join_query: 25.0,
  db_aggregate: 50.0,

  # Storage Operations (P95 in ms)
  storage_read: 5.0,
  storage_write: 10.0,
  storage_batch: 50.0,

  # Memory (bytes)
  max_memory_per_request: 1_048_576,  # 1MB
  max_peak_memory: 2_147_483_648       # 2GB
```

---

## Benchmark Implementation

### Basic Benchmark

```elixir
# benchmarks/scenarios/api_benchmarks.exs
defmodule YourApp.Benchmarks.API do
  use YourApp.AIAD.BencheeIntegration

  @performance_budgets Application.compile_env(:your_app, :performance_budgets)

  def run do
    Benchee.run(
      %{
        "GET /api/users" => fn ->
          YourApp.API.list_users()
        end,

        "POST /api/users" => fn ->
          YourApp.API.create_user(%{name: "Test", email: "test@example.com"})
        end,

        "GET /api/users/:id" => fn ->
          YourApp.API.get_user("user-123")
        end
      },
      config() ++ [
        after_each: &validate_budget/1
      ]
    )
  end

  defp validate_budget(scenario) do
    budget = Map.get(@performance_budgets, scenario_to_budget_key(scenario.name))
    median_ms = scenario.run_time_data.statistics.median / 1_000_000

    if median_ms > budget do
      raise "[NO MERCY] Budget exceeded: #{scenario.name} (#{median_ms}ms > #{budget}ms)"
    end
  end
end
```

### Benchmark with Inputs

```elixir
# benchmarks/scenarios/database_benchmarks.exs
defmodule YourApp.Benchmarks.Database do
  use YourApp.AIAD.BencheeIntegration

  def run do
    Benchee.run(
      %{
        "simple_select" => fn size ->
          Repo.all(from u in User, limit: ^size)
        end,

        "join_query" => fn size ->
          Repo.all(
            from u in User,
              join: p in assoc(u, :posts),
              preload: [posts: p],
              limit: ^size
          )
        end
      },
      config() ++ [
        inputs: %{
          "10 records" => 10,
          "100 records" => 100,
          "1000 records" => 1000
        }
      ]
    )
  end
end
```

### Memory-Focused Benchmark

```elixir
# benchmarks/scenarios/memory_benchmarks.exs
defmodule YourApp.Benchmarks.Memory do
  use YourApp.AIAD.BencheeIntegration

  def run do
    Benchee.run(
      %{
        "list_processing" => fn ->
          1..10_000
          |> Enum.map(&(&1 * 2))
          |> Enum.filter(&(rem(&1, 3) == 0))
          |> Enum.sum()
        end,

        "stream_processing" => fn ->
          1..10_000
          |> Stream.map(&(&1 * 2))
          |> Stream.filter(&(rem(&1, 3) == 0))
          |> Enum.sum()
        end
      },
      config() ++ [
        memory_time: 5,  # More time for memory analysis
        reduction_time: 0
      ]
    )
  end
end
```

---

## Quality Gates

### Mix Task: benchmark.gate

```elixir
# lib/mix/tasks/benchmark.gate.ex
defmodule Mix.Tasks.Benchmark.Gate do
  @moduledoc """
  Runs performance benchmarks as quality gate.

  ## Usage

      mix benchmark.gate                    # Run all gates
      mix benchmark.gate --strict           # Strict enforcement
      mix benchmark.gate --category critical # Specific category
      mix benchmark.gate --fail-on-regression # Block on regression
  """

  use Mix.Task

  @shortdoc "Run performance quality gate"

  @switches [
    strict: :boolean,
    category: :string,
    fail_on_regression: :boolean,
    threshold: :float
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    # Start application
    Mix.Task.run("app.start", ["--no-start"])

    IO.puts("\n[NO MERCY | NO DOUBTS] Performance Quality Gate")
    IO.puts("=" |> String.duplicate(60))

    # Run benchmarks
    results = execute_benchmarks(opts)

    # Validate budgets
    budget_status = validate_budgets(results, opts)

    # Check regressions
    regression_status = if opts[:fail_on_regression] do
      check_regressions(results, opts)
    else
      :ok
    end

    # Final decision
    case {budget_status, regression_status} do
      {:ok, :ok} ->
        IO.puts("\n[PASS] All performance gates passed.")
        System.halt(0)

      {:error, _} ->
        IO.puts("\n[FAIL] Budget violation detected. Merge blocked.")
        System.halt(1)

      {_, :regression} ->
        IO.puts("\n[FAIL] Regression detected. Merge blocked.")
        System.halt(1)
    end
  end

  defp execute_benchmarks(opts) do
    # Implementation
  end

  defp validate_budgets(results, opts) do
    # Implementation
  end

  defp check_regressions(results, opts) do
    # Implementation
  end
end
```

### Pre-Commit Hook Integration

```bash
#!/bin/bash
# .githooks/pre-commit

echo "[BENCHMARK] Running performance quality gate..."

# Run critical benchmarks only for fast feedback
mix benchmark.gate --category critical --strict

if [ $? -ne 0 ]; then
  echo ""
  echo "[NO MERCY] Performance gate FAILED"
  echo "Commit blocked due to performance budget violation."
  echo ""
  echo "To investigate:"
  echo "  mix benchmark.run --category critical --verbose"
  echo ""
  echo "To update baseline (if intentional):"
  echo "  mix benchmark.baseline --save"
  echo ""
  exit 1
fi

echo "[NO DOUBTS] Performance gate passed."
```

---

## CI/CD Integration

### GitLab CI Configuration

```yaml
# .gitlab-ci.yml
stages:
  - build
  - test
  - performance
  - deploy

performance_gate:
  stage: performance
  script:
    - mix deps.get
    - mix compile
    - mix benchmark.run --category critical --output json
    - mix benchmark.gate --strict --fail-on-regression
    - mix benchmark.report --format all
  artifacts:
    paths:
      - benchmarks/output/
      - benchmarks/results/
    reports:
      performance: benchmarks/results/latest.json
    when: always
    expire_in: 30 days
  rules:
    - changes:
        - lib/**/*.ex
        - test/**/*.exs
  allow_failure: false

performance_full:
  stage: performance
  script:
    - mix deps.get
    - mix compile
    - mix benchmark.run --all --iterations 1000
    - mix benchmark.report --format all
  artifacts:
    paths:
      - benchmarks/output/
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
  when: manual
```

### GitHub Actions Configuration

```yaml
# .github/workflows/performance.yml
name: Performance Validation

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  benchmark:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v4

      - name: Setup Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.19'
          otp-version: '27'

      - name: Cache deps
        uses: actions/cache@v3
        with:
          path: deps
          key: ${{ runner.os }}-mix-${{ hashFiles('**/mix.lock') }}

      - name: Install dependencies
        run: mix deps.get

      - name: Run Performance Gate
        run: mix benchmark.gate --strict

      - name: Generate Reports
        run: mix benchmark.report --format all
        if: always()

      - name: Upload Reports
        uses: actions/upload-artifact@v3
        with:
          name: performance-reports
          path: benchmarks/output/
        if: always()
```

---

## Baseline Management

### Creating Baselines

```bash
# Save current results as baseline
mix benchmark.baseline --save

# Save with custom tag
mix benchmark.baseline --save --tag production

# Update latest symlink
mix benchmark.baseline --update-latest
```

### Comparing Against Baseline

```bash
# Compare against latest baseline
mix benchmark.compare

# Compare against specific baseline
mix benchmark.compare --baseline 2025-12-28.benchee

# Compare with custom threshold
mix benchmark.compare --threshold 0.10
```

### Baseline Rotation

```elixir
# lib/mix/tasks/benchmark.baseline.ex
defmodule Mix.Tasks.Benchmark.Baseline do
  @moduledoc """
  Manages performance baselines.
  """

  use Mix.Task

  @shortdoc "Manage performance baselines"

  @switches [
    save: :boolean,
    load: :string,
    list: :boolean,
    clean: :integer,
    update_latest: :boolean,
    tag: :string
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    cond do
      opts[:save] -> save_baseline(opts)
      opts[:load] -> load_baseline(opts[:load])
      opts[:list] -> list_baselines()
      opts[:clean] -> clean_old_baselines(opts[:clean])
      opts[:update_latest] -> update_latest_symlink()
      true -> IO.puts("Usage: mix benchmark.baseline [--save|--load|--list|--clean]")
    end
  end

  defp save_baseline(opts) do
    date = Date.utc_today() |> Date.to_iso8601()
    tag = opts[:tag] || Mix.env()
    filename = "#{date}-#{tag}.benchee"
    path = Path.join(baselines_dir(), filename)

    # Run benchmarks and save
    IO.puts("Saving baseline to: #{path}")
    # Implementation...

    if opts[:update_latest] do
      update_latest_symlink(path)
    end
  end

  defp baselines_dir do
    Path.join([File.cwd!(), "benchmarks", "baselines"])
  end
end
```

---

## Report Generation

### HTML Report

The HTML report includes:
- Interactive charts for visual comparison
- Detailed statistics tables
- Memory usage graphs
- Comparison with baseline

### Markdown Report

```markdown
# Performance Benchmark Report

**Generated**: 2025-12-28 10:30:00 UTC
**Environment**: Production
**Baseline**: 2025-12-27.benchee

## Summary

| Scenario | Mean | P95 | Memory | Status |
|----------|------|-----|--------|--------|
| GET /api/users | 23.45ms | 45.12ms | 256KB | PASS |
| POST /api/users | 87.23ms | 112.45ms | 512KB | PASS |
| Database Query | 12.34ms | 18.67ms | 128KB | PASS |

## Regression Analysis

No significant regressions detected.

## Recommendations

1. Consider caching for `/api/users` endpoint
2. Optimize database query with index on `created_at`
```

### JSON Report (CI/CD)

```json
{
  "timestamp": "2025-12-28T10:30:00Z",
  "environment": "production",
  "baseline": "2025-12-27.benchee",
  "scenarios": [
    {
      "name": "GET /api/users",
      "statistics": {
        "mean_ns": 23450000,
        "median_ns": 22100000,
        "std_dev_ns": 5200000,
        "p95_ns": 45120000,
        "p99_ns": 67890000,
        "ips": 42.5
      },
      "memory": {
        "average_bytes": 262144,
        "peak_bytes": 524288
      },
      "budget_status": "PASS",
      "regression_pct": -2.3
    }
  ],
  "gate_decision": "PASS"
}
```

---

## Best Practices

### 1. Benchmark Isolation

```elixir
# Always isolate benchmark environment
def run do
  # Setup
  on_exit(fn -> cleanup_test_data() end)
  seed_test_data(1000)

  Benchee.run(%{
    "scenario" => fn -> operation() end
  }, config())
end
```

### 2. Realistic Data Volumes

```elixir
# Use production-like data volumes
inputs: %{
  "small (dev)" => 100,
  "medium (staging)" => 10_000,
  "large (production)" => 100_000
}
```

### 3. Statistical Validity

```elixir
# Ensure sufficient iterations
config ++ [
  time: 10,          # 10 seconds minimum
  warmup: 2,         # Always warmup
  pre_check: true    # Validate scenarios
]
```

### 4. Memory Profiling

```elixir
# Always include memory profiling
config ++ [
  memory_time: 2,
  reduction_time: 0
]
```

### 5. Budget Enforcement

```elixir
# Always validate budgets
after_each: fn scenario ->
  if over_budget?(scenario) do
    raise "[NO MERCY] Budget violation: #{scenario.name}"
  end
end
```

---

## Troubleshooting

### High Variance in Results

**Symptom**: `std_dev_ratio > 25%`

**Solutions**:
1. Increase warmup time
2. Isolate benchmark environment
3. Disable background processes
4. Use `:timer.tc/1` for micro-benchmarks

### Memory Measurement Issues

**Symptom**: Inconsistent memory readings

**Solutions**:
1. Force GC before measurement
2. Increase `memory_time`
3. Use `:erlang.memory/0` for baseline

### Baseline Comparison Failures

**Symptom**: Unexpected regressions

**Solutions**:
1. Verify environment consistency
2. Check for system load
3. Use statistical confidence intervals
4. Consider hardware differences

---

## Reference

### Mix Tasks

| Task | Description |
|------|-------------|
| `mix benchmark.run` | Run benchmarks |
| `mix benchmark.gate` | Run as quality gate |
| `mix benchmark.compare` | Compare against baseline |
| `mix benchmark.baseline` | Manage baselines |
| `mix benchmark.report` | Generate reports |

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `BENCHEE_TIME` | Seconds per scenario | 10 |
| `BENCHEE_WARMUP` | Warmup seconds | 2 |
| `BENCHEE_PARALLEL` | Parallel processes | CPU count |
| `BENCHEE_STRICT` | Strict enforcement | true |

### AIAD Components

| Component | Path |
|-----------|------|
| Policy | `.aiad/policies/benchee-performance-gates.policy.md` |
| Fragment | `.aiad/fragments/benchee-integration.frag.md` |
| Agent | `.aiad/agents/performance-benchmarking-agent.agent.md` |
| Command | `.aiad/commands/benchmark.cmd.md` |
| Pipeline | `.aiad/pipelines/performance-validation.pipeline.md` |

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2025-12-28 | Initial AIAD integration |

---

**[NO MERCY | NO DOUBTS] BENCHEE INTEGRATION CERTIFIED**
*Version 1.0.0*
*Execute fast. Measure precisely. Deliver with confidence.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
