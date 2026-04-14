# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintCore.Benchmark.Core do
  @moduledoc """
  Core benchmark infrastructure for OSINT Core components.

  Provides 3NL refined benchmarking with:
  - L1 (Logic): Systematic execution, reproducible results
  - L2 (Neural): Pattern recognition, anomaly detection
  - L3 (Linguistic): Human-readable reports, actionable insights

  ## Performance Budgets

  | Operation | Budget (ms) |
  |-----------|-------------|
  | init | 5 |
  | rate_limit_check | 1 |
  | finding_creation | 2 |
  | finding_validation | 1 |
  | hypothesis_creation | 5 |
  | evidence_processing | 10 |
  | trinity_gate | 20 |
  | bootstrap_catalog | 50 |
  """

  require Logger

  @performance_budgets %{
    init: 5,
    rate_limit_check: 1,
    rate_limit_consume: 2,
    rate_limit_status: 1,
    finding_creation: 2,
    finding_validation: 1,
    finding_serialization: 2,
    hypothesis_creation: 5,
    hypothesis_validation: 3,
    evidence_processing: 10,
    conflict_detection: 5,
    trinity_gate_check: 20,
    bootstrap_catalog_load: 50,
    bootstrap_platform_init: 100,
    lifecycle_engine_start: 50,
    investigation_orchestrate: 100
  }

  @doc """
  Get performance budget for an operation.
  """
  @spec get_budget(atom()) :: integer() | nil
  def get_budget(operation), do: Map.get(@performance_budgets, operation)

  @doc """
  Check if measurement is within budget.
  """
  @spec within_budget?(atom(), number()) :: boolean()
  def within_budget?(operation, measurement_ms) do
    case get_budget(operation) do
      nil -> true
      budget -> measurement_ms <= budget
    end
  end

  @doc """
  Safe execution wrapper for benchmarks.
  """
  @spec safe_execute((-> any())) :: {:ok, any()} | {:error, term()}
  def safe_execute(fun) do
    try do
      {:ok, fun.()}
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError, MatchError, KeyError, ErlangError] ->
        {:error, {:execution_failed, e}}
    catch
      :exit, reason -> {:error, {:process_exit, reason}}
    end
  end

  @doc """
  Default Benchee configuration for OSINT Core.
  """
  @spec benchee_config(keyword()) :: keyword()
  def benchee_config(opts \\ []) do
    output_path = Keyword.get(opts, :output_path, "benchmarks/osint_core")
    File.mkdir_p!(output_path)

    [
      warmup: Keyword.get(opts, :warmup, 2),
      time: Keyword.get(opts, :time, 5),
      memory_time: Keyword.get(opts, :memory_time, 2),
      parallel: Keyword.get(opts, :parallel, 1),
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML,
         file: Path.join(output_path, "core_benchmark.html"), auto_open: true},
        {Benchee.Formatters.JSON, file: Path.join(output_path, "core_benchmark.json")}
      ]
    ]
  end

  @doc """
  Returns all performance budgets.
  """
  @spec all_budgets() :: map()
  def all_budgets, do: @performance_budgets
end
