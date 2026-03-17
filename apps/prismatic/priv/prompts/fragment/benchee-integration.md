+++
title = "Benchee Integration Fragment"
description = "**Fragment ID**: `benchee-integration.standard`"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "benchee-integration"]
source = "aiad/fragments"
source_file = ".aiad/fragments/benchee-integration.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 1794
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Benchee Integration Fragment

**Fragment ID**: `benchee-integration.standard`
**Version**: 1.0.0
**Type**: Performance Integration
**Sig Nihl Classification**: L3 (Publicly Shareable)
**Usage**: Include in all benchmark implementations and performance-critical modules
**Last Updated**: 2025-12-28
**Doctrine**: **NO MERCY, NO DOUBTS** - Zero tolerance for performance regressions

---

## Core Benchee Configuration

### Standard Configuration Template

```elixir
@moduledoc """
Standard Benchee configuration for AIAD-compliant benchmarking.
Includes all required formatters, statistical settings, and quality gates.
"""

# AIAD Standard Benchee Configuration
@benchee_config [
  # Timing Configuration
  time: 10,                         # 10 seconds per scenario
  memory_time: 2,                   # 2 seconds for memory profiling
  warmup: 2,                        # 2 second warmup phase

  # Parallelism Configuration
  parallel: System.schedulers_online(),  # Use all available schedulers

  # Statistical Configuration
  reduction_time: 0,                # Disable reduction time (not needed)
  pre_check: true,                  # Validate scenarios before running

  # Output Formatters
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.HTML,
      file: Path.join([File.cwd!(), "benchmarks", "output", "#{benchmark_name}.html"]),
      auto_open: false
    },
    {Benchee.Formatters.Markdown,
      file: Path.join([File.cwd!(), "benchmarks", "output", "#{benchmark_name}.md"])
    }
  ],

  # Baseline Management
  save: [
    path: Path.join([File.cwd!(), "benchmarks", "baselines", "#{Date.utc_today()}.benchee"]),
    tag: Mix.env()
  ],

  # Performance Budget Validation
  after_each: &__MODULE__.validate_performance_budget/1,
  after_scenario: &__MODULE__.check_regression/1
]
```

### Performance Budget Validation

```elixir
@doc """
Validates benchmark results against performance budgets.
Called after each benchmark iteration via Benchee's after_each hook.
"""
@spec validate_performance_budget(Benchee.Suite.t()) :: :ok | {:error, String.t()}
def validate_performance_budget(%Benchee.Suite{} = suite) do
  Enum.each(suite.scenarios, fn scenario ->
    run_time_ms = scenario.run_time_data.statistics.median / 1_000_000

    budget = get_performance_budget(scenario.name)

    if run_time_ms > budget do
      raise """
      [NO MERCY] Performance Budget Violation!

      Scenario: #{scenario.name}
      Measured: #{Float.round(run_time_ms, 2)}ms
      Budget:   #{budget}ms
      Excess:   #{Float.round(run_time_ms - budget, 2)}ms (#{Float.round((run_time_ms / budget - 1) * 100, 1)}%)

      This benchmark exceeds the defined performance budget.
      Optimize the code or request a budget review.
      """
    end
  end)

  :ok
end

@spec get_performance_budget(String.t()) :: number()
defp get_performance_budget(scenario_name) do
  @performance_budgets[scenario_name] || @default_budget_ms
end
```

### Regression Detection

```elixir
@doc """
Checks for performance regressions against baseline.
Called after each scenario completes via Benchee's after_scenario hook.
"""
@spec check_regression(Benchee.Scenario.t()) :: :ok | {:error, String.t()}
def check_regression(%Benchee.Scenario{} = scenario) do
  baseline = load_baseline(scenario.name)

  case baseline do
    nil ->
      :ok  # No baseline, first run

    baseline_stats ->
      current_median = scenario.run_time_data.statistics.median
      baseline_median = baseline_stats.median

      regression_pct = (current_median / baseline_median - 1) * 100

      cond do
        regression_pct > 25.0 ->
          raise "[NO MERCY] Critical regression detected: #{Float.round(regression_pct, 1)}%"

        regression_pct > 10.0 ->
          Logger.warning("[NO DOUBTS] Significant regression: #{Float.round(regression_pct, 1)}%")
          {:warning, regression_pct}

        regression_pct > 5.0 ->
          Logger.info("[Performance] Minor regression: #{Float.round(regression_pct, 1)}%")
          :ok

        true ->
          :ok
      end
  end
end
```

---

## Benchmark Patterns

### Pattern 1: API Endpoint Benchmark

```elixir
defmodule MyApp.Benchmarks.APIEndpoint do
  @moduledoc """
  Benchmarks for API endpoint performance.
  AIAD-compliant with budget enforcement.
  """

  use Prismatic.AIAD.BencheeIntegration

  @performance_budgets %{
    "GET /api/users" => 50.0,      # 50ms budget
    "POST /api/users" => 100.0,    # 100ms budget
    "GET /api/users/:id" => 20.0   # 20ms budget
  }

  @default_budget_ms 200.0

  def run do
    Benchee.run(
      %{
        "GET /api/users" => fn ->
          # Setup
          conn = build_conn(:get, "/api/users")

          # Execute
          Phoenix.Router.call(conn, MyAppWeb.Router, [])
        end,

        "POST /api/users" => fn ->
          conn = build_conn(:post, "/api/users", %{user: valid_user_params()})
          Phoenix.Router.call(conn, MyAppWeb.Router, [])
        end,

        "GET /api/users/:id" => fn ->
          user = insert_user()
          conn = build_conn(:get, "/api/users/#{user.id}")

          result = Phoenix.Router.call(conn, MyAppWeb.Router, [])

          # Cleanup (inline for accurate timing)
          delete_user(user.id)

          result
        end
      },
      @benchee_config
    )
  end
end
```

### Pattern 2: Database Query Benchmark

```elixir
defmodule MyApp.Benchmarks.DatabaseQueries do
  @moduledoc """
  Benchmarks for database query performance.
  Critical path validation with strict budgets.
  """

  use Prismatic.AIAD.BencheeIntegration

  @performance_budgets %{
    "simple_select" => 5.0,         # 5ms
    "join_query" => 20.0,           # 20ms
    "aggregate_query" => 50.0,      # 50ms
    "complex_subquery" => 100.0     # 100ms
  }

  @default_budget_ms 50.0

  def run do
    # Setup test data
    seed_test_data(1000)

    Benchee.run(
      %{
        "simple_select" => fn ->
          Repo.all(from u in User, limit: 100)
        end,

        "join_query" => fn ->
          Repo.all(
            from u in User,
              join: p in assoc(u, :posts),
              preload: [posts: p],
              limit: 50
          )
        end,

        "aggregate_query" => fn ->
          Repo.one(
            from u in User,
              select: %{
                count: count(u.id),
                avg_age: avg(u.age),
                max_score: max(u.score)
              }
          )
        end,

        "complex_subquery" => fn ->
          subquery = from u in User, where: u.active == true, select: u.id

          Repo.all(
            from p in Post,
              where: p.user_id in subquery(subquery),
              preload: [:comments, :tags]
          )
        end
      },
      @benchee_config ++ [
        before_each: fn _ -> Ecto.Adapters.SQL.Sandbox.checkout(Repo) end,
        after_each: fn _ -> Ecto.Adapters.SQL.Sandbox.checkin(Repo) end
      ]
    )
  after
    cleanup_test_data()
  end
end
```

### Pattern 3: Storage Adapter Benchmark

```elixir
defmodule MyApp.Benchmarks.StorageAdapters do
  @moduledoc """
  Benchmarks for storage adapter operations.
  Multi-adapter comparison with budget validation.
  """

  use Prismatic.AIAD.BencheeIntegration

  @performance_budgets %{
    "ETS put" => 0.01,              # 10 microseconds
    "ETS get" => 0.005,             # 5 microseconds
    "Ecto put" => 5.0,              # 5ms
    "Ecto get" => 2.0,              # 2ms
    "Meilisearch put" => 50.0,      # 50ms
    "Meilisearch search" => 20.0    # 20ms
  }

  @default_budget_ms 10.0

  def run do
    # Setup adapters
    {:ok, _} = PrismaticStorageEts.start_link([])

    test_data = generate_test_data(100)

    Benchee.run(
      %{
        "ETS put" => fn ->
          PrismaticStorageEts.put(:benchmark, "key", %{data: "value"})
        end,

        "ETS get" => fn ->
          PrismaticStorageEts.get(:benchmark, "key")
        end,

        "Ecto put" => fn ->
          PrismaticStorageEcto.put(:benchmark, "key", %{data: "value"})
        end,

        "Ecto get" => fn ->
          PrismaticStorageEcto.get(:benchmark, "key")
        end
      },
      @benchee_config ++ [
        inputs: %{
          "small payload" => %{size: 100},
          "medium payload" => %{size: 1000},
          "large payload" => %{size: 10000}
        }
      ]
    )
  end
end
```

### Pattern 4: Batch Operation Benchmark

```elixir
defmodule MyApp.Benchmarks.BatchOperations do
  @moduledoc """
  Benchmarks for batch operations with throughput focus.
  """

  use Prismatic.AIAD.BencheeIntegration

  @performance_budgets %{
    "batch_10" => 20.0,
    "batch_100" => 100.0,
    "batch_1000" => 500.0
  }

  @default_budget_ms 1000.0

  def run do
    Benchee.run(
      %{
        "batch_10" => fn input ->
          Enum.each(1..10, fn i ->
            Storage.put("key_#{i}", input)
          end)
        end,

        "batch_100" => fn input ->
          items = Enum.map(1..100, fn i -> {"key_#{i}", input} end)
          Storage.put_batch(items)
        end,

        "batch_1000" => fn input ->
          items = Enum.map(1..1000, fn i -> {"key_#{i}", input} end)
          Storage.put_batch(items)
        end
      },
      @benchee_config ++ [
        inputs: %{
          "small" => %{data: String.duplicate("x", 100)},
          "medium" => %{data: String.duplicate("x", 1000)},
          "large" => %{data: String.duplicate("x", 10000)}
        }
      ]
    )
  end
end
```

---

## Statistical Analysis Requirements

### Minimum Statistical Requirements

```elixir
@doc """
Validates statistical quality of benchmark results.
Ensures measurements are reliable and reproducible.
"""
@spec validate_statistics(Benchee.Statistics.t()) :: :ok | {:error, String.t()}
def validate_statistics(stats) do
  cond do
    stats.std_dev_ratio > 0.25 ->
      {:error, "High variability: std_dev_ratio = #{Float.round(stats.std_dev_ratio * 100, 1)}% (max 25%)"}

    stats.sample_size < @minimum_sample_size ->
      {:error, "Insufficient samples: #{stats.sample_size} (min #{@minimum_sample_size})"}

    true ->
      :ok
  end
end
```

### Required Percentile Calculations

```elixir
@doc """
Calculates all required percentiles for AIAD compliance.
"""
@spec calculate_percentiles([float()]) :: map()
def calculate_percentiles(measurements) do
  sorted = Enum.sort(measurements)
  len = length(sorted)

  %{
    p50: percentile_at(sorted, 0.50, len),
    p75: percentile_at(sorted, 0.75, len),
    p90: percentile_at(sorted, 0.90, len),
    p95: percentile_at(sorted, 0.95, len),
    p99: percentile_at(sorted, 0.99, len),
    p999: percentile_at(sorted, 0.999, len)
  }
end

defp percentile_at(sorted, percentile, len) do
  index = trunc(len * percentile)
  Enum.at(sorted, min(index, len - 1))
end
```

---

## Output Templates

### Console Output Format

```
============================================================
BENCHEE PERFORMANCE VALIDATION
============================================================

Scenario: GET /api/users
  Budget:     50.0ms
  Measured:   23.45ms (P50)
  P95:        45.12ms
  P99:        48.67ms
  Status:     [OK] Within budget

Scenario: POST /api/users
  Budget:     100.0ms
  Measured:   87.23ms (P50)
  P95:        112.45ms
  P99:        145.89ms
  Status:     [WARNING] P95 exceeds budget

============================================================
REGRESSION ANALYSIS
============================================================

Scenario: GET /api/users
  Baseline:   25.12ms
  Current:    23.45ms
  Change:     -6.6% (IMPROVEMENT)

============================================================
[NO MERCY | NO DOUBTS] CERTIFIED
All critical budgets met.
============================================================
```

### JSON Output Structure

```json
{
  "timestamp": "2025-12-28T10:30:00Z",
  "benchmark_suite": "api_endpoints",
  "scenarios": [
    {
      "name": "GET /api/users",
      "budget_ms": 50.0,
      "measured_ms": {
        "min": 18.23,
        "max": 89.45,
        "mean": 24.67,
        "median": 23.45,
        "p50": 23.45,
        "p95": 45.12,
        "p99": 48.67,
        "std_dev": 8.34
      },
      "memory_usage_bytes": 102400,
      "ips": 42500,
      "budget_status": "OK",
      "regression_pct": -6.6
    }
  ],
  "summary": {
    "total_scenarios": 5,
    "passed": 5,
    "warnings": 0,
    "failures": 0
  },
  "compliance": {
    "no_mercy_certified": true,
    "no_doubts_certified": true
  }
}
```

---

## Integration Commands

### Mix Task Integration

```bash
# Run all benchmarks
mix benchmark.run

# Run specific category
mix benchmark.run --category api

# Run with budget validation
mix benchmark.gate

# Compare against baseline
mix benchmark.compare

# Generate HTML report
mix benchmark.report --format html

# Save as new baseline
mix benchmark.baseline --save
```

---

## Certification Block

Components using this fragment receive:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  fragment: "benchee-integration.standard"
  benchee_version: "1.5.0"
  performance_gates: enabled
```

---

## Mantras for Inclusion

**Pre-Benchmark**:
> Measure accurately. Set budgets wisely.

**During Benchmark**:
> No variability tolerance. No statistical shortcuts.

**Post-Benchmark**:
> Within budget. Verified. Certified.

---

**[NO MERCY | NO DOUBTS] PERFORMANCE CERTIFIED**
*Version 1.0.0 - Benchee 1.5.0 Integration*
*Execute fast. Measure precisely. Deliver with confidence.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
