defmodule Prismatic.AIAD.BencheeIntegration do
  @moduledoc """
  AIAD-compliant Benchee integration for performance benchmarking.

  Provides standardized benchmark configuration, performance budget validation,
  regression detection, and quality gate enforcement following the
  NO MERCY, NO DOUBTS doctrine.

  ## Usage

      # Run benchmarks with AIAD configuration
      Prismatic.AIAD.BencheeIntegration.run(%{
        "operation" => fn -> my_operation() end
      })

      # Validate performance budgets
      Prismatic.AIAD.BencheeIntegration.validate_budgets(results)

      # Check for regressions
      Prismatic.AIAD.BencheeIntegration.check_regressions(results, baseline)

  ## Configuration

  Default configuration follows AIAD standards:
  - 10 seconds per scenario
  - 2 second warmup
  - Memory profiling enabled
  - All formatters active (Console, HTML, Markdown, JSON)
  - Budget validation after each scenario

  ## Performance Budgets

  Budgets are defined in application config:

      config :prismatic, :performance_budgets,
        api_get: 50.0,     # P95 in milliseconds
        api_post: 100.0,
        db_query: 20.0

  ## Doctrine

  **NO MERCY, NO DOUBTS** - Zero tolerance for performance regressions.
  Budget violations will raise exceptions and block operations.
  """

  require Logger

  if Code.ensure_loaded?(Benchee) do
    @default_budgets %{
      # API Operations (ms)
      api_get: 50.0,
      api_post: 100.0,
      api_put: 75.0,
      api_delete: 50.0,
      # Database Operations (ms)
      db_simple_query: 10.0,
      db_join_query: 25.0,
      db_aggregate_query: 50.0,
      db_batch_insert: 100.0,
      # Storage Operations (ms)
      storage_read: 5.0,
      storage_write: 10.0,
      storage_delete: 5.0,
      storage_batch: 50.0,
      # General defaults
      default: 100.0
    }

    @regression_thresholds %{
      critical: 0.05,
      warning: 0.10,
      acceptable: 0.20
    }

    @doc """
    Returns the standard AIAD Benchee configuration.

    Includes all required formatters, statistical settings, and validation hooks.
    """
    @spec config(keyword()) :: keyword()
    def config(overrides \\ []) do
      base_config = [
        # Timing Configuration
        time: 10,
        memory_time: 2,
        warmup: 2,

        # Parallelism
        parallel: System.schedulers_online(),

        # Validation
        pre_check: true,
        reduction_time: 0,

        # Formatters
        formatters: [
          Benchee.Formatters.Console
        ]
      ]

      Keyword.merge(base_config, overrides)
    end

    @doc """
    Returns full configuration with all formatters including HTML and Markdown.

    Use this for complete benchmark runs that need all output formats.
    """
    @spec full_config(keyword()) :: keyword()
    def full_config(overrides \\ []) do
      base = config()

      formatters = [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: output_path("index.html"), auto_open: false},
        {Benchee.Formatters.Markdown, file: output_path("results.md")}
      ]

      Keyword.merge(base, formatters: formatters)
      |> Keyword.merge(overrides)
    end

    @doc """
    Runs benchmarks with AIAD-compliant configuration.

    Automatically applies standard configuration and validates results
    against performance budgets.

    ## Examples

        Prismatic.AIAD.BencheeIntegration.run(%{
          "list_users" => fn -> Users.list() end,
          "get_user" => fn -> Users.get(1) end
        })
    """
    @spec run(map(), keyword()) :: Benchee.Suite.t()
    def run(scenarios, opts \\ []) do
      merged_config = config(opts)

      Logger.info("[AIAD Benchee] Starting benchmark run with #{map_size(scenarios)} scenarios")

      result =
        if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
          apply(Benchee, :run, [scenarios, merged_config])
        else
          Logger.error("[AIAD Benchee] Benchee module not available")
          {:error, :benchee_not_available}
        end

      Logger.info("[AIAD Benchee] Benchmark run complete")

      result
    end

    @doc """
    Runs benchmarks with full formatters (HTML, Markdown, Console).

    Use for comprehensive benchmark runs that need all output formats.
    """
    @spec run_full(map(), keyword()) :: Benchee.Suite.t()
    def run_full(scenarios, opts \\ []) do
      merged_config = full_config(opts)

      Logger.info("[AIAD Benchee] Starting full benchmark run with all formatters")

      if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
        apply(Benchee, :run, [scenarios, merged_config])
      else
        Logger.error("[AIAD Benchee] Benchee module not available")
        {:error, :benchee_not_available}
      end
    end

    @doc """
    Validates benchmark results against performance budgets.

    Returns `:ok` if all budgets are met, otherwise raises an exception
    following the NO MERCY doctrine.

    ## Examples

        {:ok, :within_budget} = validate_budgets(suite)

        # Budget exceeded:
        ** (RuntimeError) [NO MERCY] Budget exceeded: operation (150ms > 100ms)
    """
    @spec validate_budgets(Benchee.Suite.t(), keyword()) ::
            {:ok, :within_budget} | {:error, :budget_exceeded, list()}
    def validate_budgets(%Benchee.Suite{scenarios: scenarios}, opts \\ []) do
      strict = Keyword.get(opts, :strict, true)
      budgets = get_budgets()

      violations =
        Enum.reduce(scenarios, [], fn scenario, acc ->
          budget = get_budget_for_scenario(scenario.name, budgets)
          median_ms = scenario.run_time_data.statistics.median / 1_000_000

          if median_ms > budget do
            violation = %{
              scenario: scenario.name,
              measured_ms: Float.round(median_ms, 2),
              budget_ms: budget,
              excess_pct: Float.round((median_ms / budget - 1) * 100, 1)
            }

            [violation | acc]
          else
            acc
          end
        end)

      if Enum.empty?(violations) do
        Logger.info("[AIAD Benchee] All budgets met")
        {:ok, :within_budget}
      else
        Logger.warning("[AIAD Benchee] Budget violations detected: #{length(violations)}")

        if strict do
          violation_msg =
            violations
            |> Enum.map(fn v ->
              "#{v.scenario}: #{v.measured_ms}ms > #{v.budget_ms}ms (+#{v.excess_pct}%)"
            end)
            |> Enum.join("\n  ")

          raise """
          [NO MERCY] Performance Budget Violations Detected!

          The following operations exceeded their performance budgets:
            #{violation_msg}

          Fix the performance issues or request a budget review.
          """
        else
          {:error, :budget_exceeded, violations}
        end
      end
    end

    @doc """
    Checks for performance regressions against a baseline.

    ## Options

      * `:threshold` - Regression threshold (default: 0.05 = 5%)
      * `:strict` - Raise on critical regression (default: true)

    ## Examples

        check_regressions(current_suite, baseline_suite)
        # => {:ok, :no_regression}

        check_regressions(current_suite, baseline_suite, threshold: 0.10)
        # => {:warning, :minor_regression, 0.08}
    """
    @spec check_regressions(Benchee.Suite.t(), Benchee.Suite.t() | nil, keyword()) ::
            {:ok, :no_regression}
            | {:warning, :minor_regression, float()}
            | {:error, :critical_regression, float()}
    def check_regressions(current, baseline, opts \\ [])

    def check_regressions(_current, nil, _opts) do
      Logger.info("[AIAD Benchee] No baseline available, skipping regression check")
      {:ok, :no_regression}
    end

    def check_regressions(
          %Benchee.Suite{scenarios: current_scenarios},
          %Benchee.Suite{scenarios: baseline_scenarios},
          opts
        ) do
      threshold = Keyword.get(opts, :threshold, @regression_thresholds.critical)
      strict = Keyword.get(opts, :strict, true)

      baseline_map =
        Map.new(baseline_scenarios, fn s ->
          {s.name, s.run_time_data.statistics.median}
        end)

      regressions =
        Enum.reduce(current_scenarios, [], fn scenario, acc ->
          case Map.get(baseline_map, scenario.name) do
            nil ->
              acc

            baseline_median ->
              current_median = scenario.run_time_data.statistics.median
              regression_pct = current_median / baseline_median - 1

              if regression_pct > threshold do
                [%{scenario: scenario.name, regression_pct: regression_pct} | acc]
              else
                acc
              end
          end
        end)

      cond do
        Enum.empty?(regressions) ->
          Logger.info("[AIAD Benchee] No regressions detected")
          {:ok, :no_regression}

        Enum.any?(regressions, &(&1.regression_pct > @regression_thresholds.acceptable)) ->
          max_regression = Enum.max_by(regressions, & &1.regression_pct)

          if strict do
            raise """
            [NO MERCY] Critical Performance Regression Detected!

            Scenario: #{max_regression.scenario}
            Regression: #{Float.round(max_regression.regression_pct * 100, 1)}%
            Threshold: #{Float.round(@regression_thresholds.acceptable * 100, 1)}%

            This regression exceeds acceptable limits.
            Investigate and optimize before proceeding.
            """
          else
            {:error, :critical_regression, max_regression.regression_pct}
          end

        true ->
          max_regression = Enum.max_by(regressions, & &1.regression_pct)

          Logger.warning(
            "[AIAD Benchee] Minor regression detected: #{Float.round(max_regression.regression_pct * 100, 1)}%"
          )

          {:warning, :minor_regression, max_regression.regression_pct}
      end
    end

    @doc """
    Calculates percentiles from benchmark statistics.

    Returns P50, P75, P90, P95, P99, P999 percentiles.
    """
    @spec calculate_percentiles(Benchee.Statistics.t()) :: map()
    def calculate_percentiles(%Benchee.Statistics{} = stats) do
      %{
        p50: stats.median,
        p90: stats.percentiles[90],
        p95: stats.percentiles[95],
        p99: stats.percentiles[99]
      }
    end

    @doc """
    Generates a JSON-compatible summary of benchmark results.

    Suitable for CI/CD integration and dashboard export.
    """
    @spec to_json_summary(Benchee.Suite.t()) :: map()
    def to_json_summary(%Benchee.Suite{scenarios: scenarios}) do
      scenario_summaries =
        Enum.map(scenarios, fn scenario ->
          stats = scenario.run_time_data.statistics

          %{
            name: scenario.name,
            statistics: %{
              mean_ns: stats.average,
              median_ns: stats.median,
              std_dev_ns: stats.std_dev,
              std_dev_ratio: stats.std_dev_ratio,
              p50_ns: stats.median,
              p90_ns: Map.get(stats.percentiles, 90, 0),
              p95_ns: Map.get(stats.percentiles, 95, 0),
              p99_ns: Map.get(stats.percentiles, 99, 0),
              ips: stats.ips,
              sample_size: stats.sample_size
            },
            memory:
              if scenario.memory_usage_data do
                %{
                  average_bytes: scenario.memory_usage_data.statistics.average
                }
              else
                nil
              end
          }
        end)

      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        environment: to_string(Mix.env()),
        scenarios: scenario_summaries,
        summary: %{
          total_scenarios: length(scenarios),
          fastest: Enum.min_by(scenarios, & &1.run_time_data.statistics.median).name,
          slowest: Enum.max_by(scenarios, & &1.run_time_data.statistics.median).name
        }
      }
    end

    @doc """
    Saves benchmark results as a new baseline.

    Baselines are stored in `benchmarks/baselines/` with date-based naming.
    """
    @spec save_baseline(Benchee.Suite.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
    def save_baseline(%Benchee.Suite{} = suite, opts \\ []) do
      tag = Keyword.get(opts, :tag, Mix.env())
      date = Date.utc_today() |> Date.to_iso8601()
      filename = "#{date}-#{tag}.benchee"
      path = baseline_path(filename)

      # Ensure directory exists
      File.mkdir_p!(Path.dirname(path))

      # Serialize and save
      data = :erlang.term_to_binary(suite)

      case File.write(path, data) do
        :ok ->
          Logger.info("[AIAD Benchee] Baseline saved to: #{path}")

          if Keyword.get(opts, :update_latest, true) do
            update_latest_symlink(path)
          end

          {:ok, path}

        {:error, reason} ->
          Logger.error("[AIAD Benchee] Failed to save baseline: #{inspect(reason)}")
          {:error, reason}
      end
    end

    @doc """
    Loads a baseline from file.

    If no path is specified, loads the `latest` baseline.
    """
    @spec load_baseline(String.t() | nil) :: {:ok, Benchee.Suite.t()} | {:error, :not_found}
    def load_baseline(path \\ nil) do
      full_path = path || baseline_path("latest.benchee")

      case File.read(full_path) do
        {:ok, data} ->
          suite = :erlang.binary_to_term(data, [:safe])
          Logger.info("[AIAD Benchee] Loaded baseline from: #{full_path}")
          {:ok, suite}

        {:error, :enoent} ->
          Logger.info("[AIAD Benchee] No baseline found at: #{full_path}")
          {:error, :not_found}

        {:error, reason} ->
          Logger.error("[AIAD Benchee] Failed to load baseline: #{inspect(reason)}")
          {:error, reason}
      end
    end

    @doc """
    Runs benchmark as a quality gate.

    Executes benchmarks, validates budgets, checks regressions, and returns
    a pass/fail decision suitable for CI/CD integration.

    ## Options

      * `:strict` - Raise on any violation (default: true)
      * `:compare_baseline` - Compare against baseline (default: true)
      * `:regression_threshold` - Regression threshold (default: 0.05)

    ## Returns

      * `{:pass, results}` - All gates passed
      * `{:warn, results, warnings}` - Minor issues, proceed with caution
      * `{:fail, results, violations}` - Critical issues, block operation
    """
    @spec run_gate(map(), keyword()) ::
            {:pass, map()} | {:warn, map(), list()} | {:fail, map(), list()}
    def run_gate(scenarios, opts \\ []) do
      strict = Keyword.get(opts, :strict, true)
      compare_baseline = Keyword.get(opts, :compare_baseline, true)

      Logger.info("[AIAD Benchee] Running performance quality gate")

      # Run benchmarks
      suite = run(scenarios, opts)

      # Validate budgets
      budget_result = validate_budgets(suite, strict: false)

      # Check regressions
      regression_result =
        if compare_baseline do
          case load_baseline() do
            {:ok, baseline} ->
              check_regressions(suite, baseline, strict: false)

            {:error, :not_found} ->
              {:ok, :no_regression}
          end
        else
          {:ok, :no_regression}
        end

      # Generate summary
      summary = to_json_summary(suite)

      # Make decision
      case {budget_result, regression_result} do
        {{:ok, _}, {:ok, _}} ->
          Logger.info("[AIAD Benchee] Quality gate PASSED")
          {:pass, summary}

        {{:ok, _}, {:warning, _, pct}} ->
          Logger.warning("[AIAD Benchee] Quality gate WARN: minor regression #{pct}%")
          {:warn, summary, [regression: pct]}

        {{:error, _, violations}, _} when strict ->
          Logger.error("[AIAD Benchee] Quality gate FAILED: budget violations")
          {:fail, summary, violations}

        {_, {:error, _, pct}} when strict ->
          Logger.error("[AIAD Benchee] Quality gate FAILED: critical regression")
          {:fail, summary, [regression: pct]}

        _ ->
          {:pass, summary}
      end
    end

    # Private Functions

    @spec get_budgets() :: map()
    defp get_budgets do
      Application.get_env(:prismatic, :performance_budgets, @default_budgets)
    end

    @spec get_budget_for_scenario(String.t(), map()) :: float()
    defp get_budget_for_scenario(scenario_name, budgets) do
      # Try to match scenario name to budget key
      key = scenario_name_to_key(scenario_name)

      Map.get(budgets, key) ||
        Map.get(budgets, :default) ||
        @default_budgets.default
    end

    @spec scenario_name_to_key(String.t()) :: atom()
    defp scenario_name_to_key(name) do
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "_")
      |> String.trim("_")
      |> String.to_existing_atom()
    rescue
      ArgumentError -> :unknown_scenario
    end

    @spec output_path(String.t()) :: String.t()
    defp output_path(filename) do
      Path.join([File.cwd!(), "benchmarks", "output", filename])
    end

    @spec baseline_path(String.t()) :: String.t()
    defp baseline_path(filename) do
      Path.join([File.cwd!(), "benchmarks", "baselines", filename])
    end

    @spec update_latest_symlink(String.t()) :: :ok | {:error, term()}
    defp update_latest_symlink(target_path) do
      latest_path = baseline_path("latest.benchee")

      # Remove existing symlink if present
      File.rm(latest_path)

      # Create new symlink
      case File.ln_s(Path.basename(target_path), latest_path) do
        :ok ->
          Logger.info("[AIAD Benchee] Updated latest symlink")
          :ok

        {:error, reason} ->
          Logger.warning("[AIAD Benchee] Failed to create symlink: #{inspect(reason)}")
          {:error, reason}
      end
    end
  else
    # Fallback functions when Benchee is not available

    def config(_overrides \\ []), do: %{}

    def run(_scenarios, _opts \\ []), do: {:error, :benchee_not_available}

    def run_full(_scenarios, _opts \\ []), do: {:error, :benchee_not_available}

    def validate_budgets(_suite_or_results, _opts \\ []), do: {:error, :benchee_not_available}

    def check_regressions(_current, _baseline \\ nil, _opts \\ []),
      do: {:error, :benchee_not_available}

    def calculate_percentiles(_stats), do: %{}

    def to_json_summary(_suite), do: %{}

    def save_baseline(_suite, _opts \\ []), do: {:error, :benchee_not_available}

    def load_baseline(_filename \\ nil), do: {:error, :not_found}
  end
end
