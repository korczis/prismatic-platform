defmodule Mix.Tasks.Performance.Benchmark do
  @moduledoc """
  CHARLIE SQUAD: Performance benchmark CLI tool.

  Run performance benchmarks and check compliance with 10X performance budgets.

  ## Usage

      # Run all benchmarks
      mix performance.benchmark

      # Run and check budgets
      mix performance.benchmark --check

      # Run with detailed output
      mix performance.benchmark --verbose

      # Save results to file
      mix performance.benchmark --output results.json

      # Run specific benchmark category
      mix performance.benchmark --category investigations
      mix performance.benchmark --category cases
      mix performance.benchmark --category runs

  ## Performance Budgets

  All operations must meet 10X performance targets:
  - Investigation list: <10ms
  - Investigation get: <2ms
  - IR result create: <5ms
  - Dashboard render: <100ms
  - MCP operation: <5ms

  ## Exit Codes

  - 0: All benchmarks within budget
  - 1: Budget violations detected
  - 2: Benchmark execution error
  """

  use Mix.Task

  @shortdoc "Run performance benchmarks"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          check: :boolean,
          verbose: :boolean,
          output: :string,
          category: :string
        ],
        aliases: [
          c: :check,
          v: :verbose,
          o: :output
        ]
      )

    IO.puts("""
    ╔════════════════════════════════════════════════════════════════════════════╗
    ║                                                                            ║
    ║  CHARLIE SQUAD: 10X PERFORMANCE BENCHMARKS                                 ║
    ║                                                                            ║
    ╚════════════════════════════════════════════════════════════════════════════╝
    """)

    # Run benchmarks
    results =
      case Keyword.get(opts, :category) do
        nil ->
          IO.puts("Running comprehensive benchmark suite...\n")
          Prismatic.Performance.Benchmarks.run_all()

        category ->
          IO.puts("Running #{category} benchmarks...\n")
          run_category(category)
      end

    # Display results
    if Keyword.get(opts, :verbose, false) do
      display_verbose_results(results)
    else
      display_summary_results(results)
    end

    # Save to file if requested
    if output_path = Keyword.get(opts, :output) do
      save_results(results, output_path)
      IO.puts("\n✅ Results saved to: #{output_path}")
    end

    # Check budgets if requested
    if Keyword.get(opts, :check, false) do
      case check_compliance(results) do
        :ok ->
          IO.puts("\n✅ All operations within budget - 10X targets achieved!")
          System.halt(0)

        {:error, violations} ->
          IO.puts("\n❌ Budget violations detected:")

          Enum.each(violations, fn {key, actual_ms, budget_ms} ->
            IO.puts("   - #{key}: #{actual_ms}ms (budget: #{budget_ms}ms)")
          end)

          System.halt(1)
      end
    end

    IO.puts("\n✅ Benchmarks complete")
  end

  ## Private Functions

  defp run_category("investigations") do
    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      category: :investigations,
      benchmarks: %{
        investigation_list: Prismatic.Performance.Benchmarks.benchmark_investigation_list(),
        investigation_get: Prismatic.Performance.Benchmarks.benchmark_investigation_get(),
        investigation_create: Prismatic.Performance.Benchmarks.benchmark_investigation_create()
      }
    }
  end

  defp run_category("cases") do
    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      category: :cases,
      benchmarks: %{
        case_operations: Prismatic.Performance.Benchmarks.benchmark_case_operations()
      }
    }
  end

  defp run_category("runs") do
    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      category: :runs,
      benchmarks: %{
        run_operations: Prismatic.Performance.Benchmarks.benchmark_run_operations(),
        ir_result_operations: Prismatic.Performance.Benchmarks.benchmark_ir_result_operations()
      }
    }
  end

  defp run_category(unknown) do
    IO.puts("❌ Unknown category: #{unknown}")
    IO.puts("   Valid categories: investigations, cases, runs")
    System.halt(2)
  end

  defp display_summary_results(results) do
    IO.puts("""
    ╔════════════════════════════════════════════════════════════════════════════╗
    ║  BENCHMARK SUMMARY                                                         ║
    ╚════════════════════════════════════════════════════════════════════════════╝
    """)

    if get_in(results, [:benchmarks, :investigation_list]) do
      display_operation(
        "Investigation List",
        results.benchmarks.investigation_list.no_filters,
        10
      )
    end

    if get_in(results, [:benchmarks, :investigation_get]) do
      display_operation(
        "Investigation Get",
        results.benchmarks.investigation_get.simple_get,
        2
      )
    end

    if get_in(results, [:benchmarks, :investigation_create]) do
      display_operation(
        "Investigation Create",
        results.benchmarks.investigation_create.create,
        20
      )
    end

    if get_in(results, [:benchmarks, :case_operations]) do
      display_operation(
        "Case List",
        results.benchmarks.case_operations.list_cases,
        10
      )

      display_operation(
        "Case Get (with runs)",
        results.benchmarks.case_operations.get_with_runs,
        15
      )
    end

    if get_in(results, [:benchmarks, :run_operations]) do
      display_operation(
        "Start Run",
        results.benchmarks.run_operations.start_run,
        10
      )
    end

    if get_in(results, [:benchmarks, :ir_result_operations]) do
      display_operation(
        "IR Result Create",
        results.benchmarks.ir_result_operations.create_result,
        5
      )

      display_operation(
        "IR Result List",
        results.benchmarks.ir_result_operations.list_results,
        8
      )
    end

    if get_in(results, [:benchmarks, :batch_operations]) do
      display_operation(
        "Batch Insert (10)",
        results.benchmarks.batch_operations.batch_10,
        20
      )

      display_operation(
        "Batch Insert (100)",
        results.benchmarks.batch_operations.batch_100,
        100
      )
    end
  end

  defp display_operation(name, metrics, budget_ms) do
    avg_ms = metrics.avg_ms
    p95_ms = metrics.p95_ms

    status =
      cond do
        avg_ms <= budget_ms -> "✅"
        avg_ms <= budget_ms * 1.5 -> "⚠️"
        true -> "❌"
      end

    IO.puts("""
      #{status} #{String.pad_trailing(name, 30)} Avg: #{String.pad_leading("#{avg_ms}", 6)}ms  P95: #{String.pad_leading("#{p95_ms}", 6)}ms  Budget: #{String.pad_leading("#{budget_ms}", 6)}ms
    """)
  end

  defp display_verbose_results(results) do
    require Logger
    Logger.debug(fn -> inspect(results, pretty: true, limit: :infinity, width: 120) end)
  end

  defp save_results(results, path) do
    json = Jason.encode!(results, pretty: true)
    File.write!(path, json)
  end

  defp check_compliance(results) do
    budgets = %{
      investigation_list: 10,
      investigation_get: 2,
      investigation_create: 20,
      case_list: 10,
      case_get_with_runs: 15,
      run_create: 10,
      ir_result_create: 5,
      ir_result_list: 8,
      batch_insert_10: 20,
      batch_insert_100: 100
    }

    violations =
      budgets
      |> Enum.flat_map(fn {key, budget_ms} ->
        actual_ms = extract_metric(results, key)

        if actual_ms && actual_ms > budget_ms do
          [{key, actual_ms, budget_ms}]
        else
          []
        end
      end)

    if Enum.empty?(violations) do
      :ok
    else
      {:error, violations}
    end
  end

  defp extract_metric(results, :investigation_list) do
    get_in(results, [:benchmarks, :investigation_list, :no_filters, :avg_ms])
  end

  defp extract_metric(results, :investigation_get) do
    get_in(results, [:benchmarks, :investigation_get, :simple_get, :avg_ms])
  end

  defp extract_metric(results, :investigation_create) do
    get_in(results, [:benchmarks, :investigation_create, :create, :avg_ms])
  end

  defp extract_metric(results, :case_list) do
    get_in(results, [:benchmarks, :case_operations, :list_cases, :avg_ms])
  end

  defp extract_metric(results, :case_get_with_runs) do
    get_in(results, [:benchmarks, :case_operations, :get_with_runs, :avg_ms])
  end

  defp extract_metric(results, :run_create) do
    get_in(results, [:benchmarks, :run_operations, :start_run, :avg_ms])
  end

  defp extract_metric(results, :ir_result_create) do
    get_in(results, [:benchmarks, :ir_result_operations, :create_result, :avg_ms])
  end

  defp extract_metric(results, :ir_result_list) do
    get_in(results, [:benchmarks, :ir_result_operations, :list_results, :avg_ms])
  end

  defp extract_metric(results, :batch_insert_10) do
    get_in(results, [:benchmarks, :batch_operations, :batch_10, :avg_ms])
  end

  defp extract_metric(results, :batch_insert_100) do
    get_in(results, [:benchmarks, :batch_operations, :batch_100, :avg_ms])
  end

  defp extract_metric(_results, _key), do: nil
end
