defmodule Prismatic.Performance.Benchmarks do
  @moduledoc """
  CHARLIE SQUAD: Performance benchmarking and regression testing.

  Provides standardized performance benchmarks for critical platform operations
  with automatic regression detection and performance budgets.

  ## Usage

      # Run all benchmarks
      Prismatic.Performance.Benchmarks.run_all()

      # Run specific benchmark
      Prismatic.Performance.Benchmarks.benchmark_investigation_list()

      # Check if within budget
      Prismatic.Performance.Benchmarks.check_budgets()

  ## Performance Budgets (10X Targets)

  - Investigation list: 10ms max
  - Investigation get: 2ms max
  - IR result create: 5ms max
  - Dashboard render: 100ms max
  - MCP operation: 5ms max
  """

  require Logger
  import Ecto.Query
  alias Prismatic.Investigations
  alias Prismatic.Repo

  @performance_budgets %{
    investigation_list: 10,
    investigation_get: 2,
    investigation_create: 20,
    case_list: 10,
    case_get_with_runs: 15,
    run_create: 10,
    ir_result_create: 5,
    ir_result_list: 8,
    report_create: 15,
    batch_insert_10: 20,
    batch_insert_100: 100
  }

  @doc """
  Run all performance benchmarks.

  Returns comprehensive performance report with budget compliance.
  """
  @spec run_all() :: map()
  def run_all do
    Logger.info("[Performance] Starting comprehensive benchmark suite...")

    results = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      budgets: @performance_budgets,
      benchmarks: %{
        investigation_list: benchmark_investigation_list(),
        investigation_get: benchmark_investigation_get(),
        investigation_create: benchmark_investigation_create(),
        case_operations: benchmark_case_operations(),
        run_operations: benchmark_run_operations(),
        ir_result_operations: benchmark_ir_result_operations(),
        batch_operations: benchmark_batch_operations()
      }
    }

    # Check budget compliance
    compliance = check_budget_compliance(results)

    results
    |> Map.put(:compliance, compliance)
    |> log_results()
  end

  @doc """
  Benchmark investigation listing with various filter combinations.

  Note: Using investigation_cases (Epistemic OSINT MVP) for performance testing.
  """
  @spec benchmark_investigation_list() :: map()
  def benchmark_investigation_list do
    Logger.info("[Performance] Benchmarking case list operations...")

    %{
      no_filters: measure(fn -> Investigations.list_cases() end),
      status_filter: measure(fn -> Investigations.list_cases(status: :active) end),
      priority_filter: measure(fn -> Investigations.list_cases(priority: :high) end),
      combined_filters:
        measure(fn ->
          Investigations.list_cases(status: :active, priority: :high)
        end)
    }
  end

  @doc """
  Benchmark single investigation retrieval.

  Note: Using investigation_cases (Epistemic OSINT MVP) for performance testing.
  """
  @spec benchmark_investigation_get() :: map()
  def benchmark_investigation_get do
    Logger.info("[Performance] Benchmarking case get operations...")

    # Create test case
    {:ok, test_case} = create_test_case()

    results = %{
      simple_get: measure(fn -> Investigations.get_case!(test_case.id) end),
      with_details: measure(fn -> Investigations.get_case_with_runs(test_case.id) end)
    }

    # Cleanup
    cleanup_test_case(test_case.id)

    results
  end

  @doc """
  Benchmark investigation creation.

  Note: Using investigation_cases (Epistemic OSINT MVP) for performance testing.
  """
  @spec benchmark_investigation_create() :: map()
  def benchmark_investigation_create do
    Logger.info("[Performance] Benchmarking case create operations...")

    result =
      measure(fn ->
        {:ok, test_case} = create_test_case()
        cleanup_test_case(test_case.id)
        test_case
      end)

    %{create: result}
  end

  @doc """
  Benchmark case operations (Epistemic OSINT MVP).
  """
  @spec benchmark_case_operations() :: map()
  def benchmark_case_operations do
    Logger.info("[Performance] Benchmarking case operations...")

    %{
      list_cases: measure(fn -> Investigations.list_cases() end),
      create_case:
        measure(fn ->
          {:ok, case_record} = create_test_case()
          cleanup_test_case(case_record.id)
          case_record
        end),
      get_with_runs:
        measure(fn ->
          {:ok, case_record} = create_test_case()
          result = Investigations.get_case_with_runs(case_record.id)
          cleanup_test_case(case_record.id)
          result
        end)
    }
  end

  @doc """
  Benchmark run operations.
  """
  @spec benchmark_run_operations() :: map()
  def benchmark_run_operations do
    Logger.info("[Performance] Benchmarking run operations...")

    {:ok, case_record} = create_test_case()

    results = %{
      start_run: measure(fn -> Investigations.start_epistemic_run(case_record) end),
      list_runs: measure(fn -> Investigations.list_runs_for_case(case_record.id) end),
      update_progress:
        measure(fn ->
          {:ok, run} = Investigations.start_epistemic_run(case_record)

          Investigations.update_run_progress(run, :osint_collection, 50, %{
            agents_active: ["test"]
          })
        end)
    }

    cleanup_test_case(case_record.id)

    results
  end

  @doc """
  Benchmark IR result operations.
  """
  @spec benchmark_ir_result_operations() :: map()
  def benchmark_ir_result_operations do
    Logger.info("[Performance] Benchmarking IR result operations...")

    {:ok, case_record} = create_test_case()
    {:ok, run} = Investigations.start_epistemic_run(case_record)

    results = %{
      create_result:
        measure(fn ->
          Investigations.create_ir_result(%{
            run_id: run.id,
            agent_id: "test-agent",
            result_type: :osint_data,
            osint_data: %{test: "data"},
            confidence_score: 0.85
          })
        end),
      list_results:
        measure(fn ->
          Investigations.list_ir_results(run.id)
        end),
      list_filtered:
        measure(fn ->
          Investigations.list_ir_results(run.id, result_type: :osint_data)
        end)
    }

    cleanup_test_case(case_record.id)

    results
  end

  @doc """
  Benchmark batch operations.
  """
  @spec benchmark_batch_operations() :: map()
  def benchmark_batch_operations do
    Logger.info("[Performance] Benchmarking batch operations...")

    {:ok, case_record} = create_test_case()
    {:ok, run} = Investigations.start_epistemic_run(case_record)

    # Batch insert 10 results
    batch_10 =
      measure(fn ->
        1..10
        |> Enum.map(fn i ->
          Investigations.create_ir_result(%{
            run_id: run.id,
            agent_id: "agent-#{i}",
            result_type: :osint_data,
            osint_data: %{index: i},
            confidence_score: 0.8
          })
        end)
      end)

    # Batch insert 100 results
    {:ok, case_record_100} = create_test_case()
    {:ok, run_100} = Investigations.start_epistemic_run(case_record_100)

    batch_100 =
      measure(fn ->
        1..100
        |> Enum.map(fn i ->
          Investigations.create_ir_result(%{
            run_id: run_100.id,
            agent_id: "agent-#{i}",
            result_type: :osint_data,
            osint_data: %{index: i},
            confidence_score: 0.8
          })
        end)
      end)

    cleanup_test_case(case_record.id)
    cleanup_test_case(case_record_100.id)

    %{
      batch_10: batch_10,
      batch_100: batch_100
    }
  end

  @doc """
  Check if all benchmarks meet performance budgets.
  """
  @spec check_budgets() :: {:ok, :within_budget} | {:error, :budget_exceeded, list()}
  def check_budgets do
    results = run_all()
    compliance = results.compliance

    violations =
      Enum.filter(compliance, fn {_key, status} ->
        status == :exceeded
      end)

    if Enum.empty?(violations) do
      Logger.info("[Performance] All operations within budget")
      {:ok, :within_budget}
    else
      Logger.warning("[Performance] Budget violations: #{inspect(violations)}")
      {:error, :budget_exceeded, violations}
    end
  end

  ## Private Functions

  @spec measure(function()) :: map()
  defp measure(fun) do
    # Warm up (run once to load caches)
    try do
      fun.()
    rescue
      _ -> :ok
    end

    # Run benchmark multiple times
    iterations = 10

    measurements =
      1..iterations
      |> Enum.map(fn _ ->
        {duration_us, _result} = :timer.tc(fun)
        duration_us / 1000
      end)

    %{
      min_ms: Enum.min(measurements) |> Float.round(2),
      max_ms: Enum.max(measurements) |> Float.round(2),
      avg_ms: (Enum.sum(measurements) / iterations) |> Float.round(2),
      median_ms: median(measurements) |> Float.round(2),
      p95_ms: percentile(measurements, 0.95) |> Float.round(2),
      p99_ms: percentile(measurements, 0.99) |> Float.round(2)
    }
  end

  @spec median(list(float())) :: float()
  defp median(list) do
    sorted = Enum.sort(list)
    len = length(sorted)
    mid = div(len, 2)

    if rem(len, 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  @spec percentile(list(float()), float()) :: float()
  defp percentile(list, p) when p >= 0 and p <= 1 do
    sorted = Enum.sort(list)
    index = (length(sorted) - 1) * p
    lower = trunc(index)
    upper = ceil(index)

    if lower == upper do
      Enum.at(sorted, lower)
    else
      lower_val = Enum.at(sorted, lower)
      upper_val = Enum.at(sorted, upper)
      lower_val + (upper_val - lower_val) * (index - lower)
    end
  end

  @spec check_budget_compliance(map()) :: map()
  defp check_budget_compliance(results) do
    benchmarks = results.benchmarks

    %{
      investigation_list:
        check_budget(:investigation_list, benchmarks.investigation_list.no_filters.avg_ms),
      investigation_get:
        check_budget(:investigation_get, benchmarks.investigation_get.simple_get.avg_ms),
      investigation_create:
        check_budget(:investigation_create, benchmarks.investigation_create.create.avg_ms),
      case_list: check_budget(:case_list, benchmarks.case_operations.list_cases.avg_ms),
      case_get_with_runs:
        check_budget(:case_get_with_runs, benchmarks.case_operations.get_with_runs.avg_ms),
      run_create: check_budget(:run_create, benchmarks.run_operations.start_run.avg_ms),
      ir_result_create:
        check_budget(:ir_result_create, benchmarks.ir_result_operations.create_result.avg_ms),
      ir_result_list:
        check_budget(:ir_result_list, benchmarks.ir_result_operations.list_results.avg_ms),
      batch_insert_10:
        check_budget(:batch_insert_10, benchmarks.batch_operations.batch_10.avg_ms),
      batch_insert_100:
        check_budget(:batch_insert_100, benchmarks.batch_operations.batch_100.avg_ms)
    }
  end

  @spec check_budget(atom(), float()) :: :ok | :exceeded
  defp check_budget(key, actual_ms) do
    budget_ms = Map.get(@performance_budgets, key)

    if actual_ms <= budget_ms do
      :ok
    else
      :exceeded
    end
  end

  @spec log_results(map()) :: map()
  defp log_results(results) do
    Logger.info("""
    [Performance] Benchmark Results
    ================================================================================
    Timestamp: #{results.timestamp}

    Investigation Operations:
      - List (no filters): #{results.benchmarks.investigation_list.no_filters.avg_ms}ms (budget: #{@performance_budgets.investigation_list}ms)
      - Get: #{results.benchmarks.investigation_get.simple_get.avg_ms}ms (budget: #{@performance_budgets.investigation_get}ms)
      - Create: #{results.benchmarks.investigation_create.create.avg_ms}ms (budget: #{@performance_budgets.investigation_create}ms)

    Case Operations:
      - List: #{results.benchmarks.case_operations.list_cases.avg_ms}ms (budget: #{@performance_budgets.case_list}ms)
      - Get with runs: #{results.benchmarks.case_operations.get_with_runs.avg_ms}ms (budget: #{@performance_budgets.case_get_with_runs}ms)

    Run Operations:
      - Start run: #{results.benchmarks.run_operations.start_run.avg_ms}ms (budget: #{@performance_budgets.run_create}ms)

    IR Result Operations:
      - Create: #{results.benchmarks.ir_result_operations.create_result.avg_ms}ms (budget: #{@performance_budgets.ir_result_create}ms)
      - List: #{results.benchmarks.ir_result_operations.list_results.avg_ms}ms (budget: #{@performance_budgets.ir_result_list}ms)

    Batch Operations:
      - 10 inserts: #{results.benchmarks.batch_operations.batch_10.avg_ms}ms (budget: #{@performance_budgets.batch_insert_10}ms)
      - 100 inserts: #{results.benchmarks.batch_operations.batch_100.avg_ms}ms (budget: #{@performance_budgets.batch_insert_100}ms)

    Budget Compliance:
    #{format_compliance(results.compliance)}
    ================================================================================
    """)

    results
  end

  @spec format_compliance(map()) :: String.t()
  defp format_compliance(compliance) do
    compliance
    |> Enum.map(fn {key, status} ->
      icon = if status == :ok, do: "✅", else: "❌"
      "  #{icon} #{key}: #{status}"
    end)
    |> Enum.join("\n")
  end

  # Test data helpers

  @spec create_test_case() :: {:ok, map()} | {:error, term()}
  defp create_test_case do
    Investigations.create_case(%{
      identifier: "benchmark-#{:rand.uniform(1_000_000)}@example.com",
      identifier_type: :email,
      priority: :normal
    })
  end

  @spec cleanup_test_case(binary()) :: :ok
  defp cleanup_test_case(id) do
    # Hard delete for benchmarks (avoid cluttering DB)
    # Delete IRResults first (references epistemic_runs)
    Repo.delete_all(
      from ir in Prismatic.Investigations.IRResult,
        join: r in Prismatic.Investigations.EpistemicRun,
        on: ir.run_id == r.id,
        where: r.case_id == ^id
    )

    # Delete EpistemicReports (references epistemic_runs)
    Repo.delete_all(
      from rep in Prismatic.Investigations.EpistemicReport,
        join: r in Prismatic.Investigations.EpistemicRun,
        on: rep.run_id == r.id,
        where: r.case_id == ^id
    )

    # Delete EpistemicRuns
    Repo.delete_all(
      from r in Prismatic.Investigations.EpistemicRun,
        where: r.case_id == ^id
    )

    # Delete Case
    Repo.delete_all(
      from c in Prismatic.Investigations.Case,
        where: c.id == ^id
    )

    :ok
  end
end
