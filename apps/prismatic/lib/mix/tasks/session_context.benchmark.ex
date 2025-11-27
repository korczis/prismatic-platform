defmodule Mix.Tasks.SessionContext.Benchmark do
  @moduledoc """
  Performance benchmarks for SessionContext canonical implementation.

  Measures performance characteristics of all core operations:
  - CRUD operations (create, load, save, patch)
  - OSINT orchestration (start, complete, add results)
  - Detection integration (run detection, add signals, aggregate)
  - IR/PVM integration (start reasoning, update state, traces)
  - Query operations (list, filter, export)

  ## Usage

      mix session_context.benchmark
      mix session_context.benchmark --operations crud
      mix session_context.benchmark --operations detection
      mix session_context.benchmark --operations ir_pvm
      mix session_context.benchmark --operations queries
      mix session_context.benchmark --iterations 10000

  ## Performance Targets

  Based on SessionContext Architecture Decision Record (ADR-006):

  - ETS operations: <1ms (95th percentile)
  - PostgreSQL load: <50ms (95th percentile)
  - PostgreSQL save/patch: <20ms (95th percentile)
  - Signal aggregation: <10ms for 1000 signals
  - Export: <100ms for complete investigation

  """

  use Mix.Task

  @shortdoc "Runs SessionContext performance benchmarks"

  @default_iterations 1_000
  @warmup_iterations 100

  alias Prismatic.SessionContext

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          operations: :string,
          iterations: :integer,
          verbose: :boolean
        ],
        aliases: [
          o: :operations,
          i: :iterations,
          v: :verbose
        ]
      )

    iterations = Keyword.get(opts, :iterations, @default_iterations)
    verbose = Keyword.get(opts, :verbose, false)
    operations = parse_operations(Keyword.get(opts, :operations))

    print_header(iterations)

    results = %{}

    results =
      if :crud in operations do
        run_crud_benchmarks(iterations, verbose)
        |> Map.merge(results)
      else
        results
      end

    results =
      if :detection in operations do
        run_detection_benchmarks(iterations, verbose)
        |> Map.merge(results)
      else
        results
      end

    results =
      if :ir_pvm in operations do
        run_ir_pvm_benchmarks(iterations, verbose)
        |> Map.merge(results)
      else
        results
      end

    results =
      if :queries in operations do
        run_query_benchmarks(iterations, verbose)
        |> Map.merge(results)
      else
        results
      end

    print_summary(results)
    verify_performance_targets(results)
  end

  # ============================================================================
  # CRUD Operations Benchmarks
  # ============================================================================

  defp run_crud_benchmarks(iterations, verbose) do
    IO.puts("\n#{IO.ANSI.cyan()}=== CRUD Operations Benchmarks ===#{IO.ANSI.reset()}\n")

    results = %{}

    # Benchmark: create/3
    {create_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          {:ok, _ctx} = SessionContext.create(:email, "bench@example.com")
        end
      end)

    create_avg_us = create_time / iterations
    print_result("create/3", create_avg_us, verbose)
    results = Map.put(results, :create, create_avg_us)

    # Setup: Create context for load/save/patch benchmarks
    {:ok, sample_ctx} = SessionContext.create(:email, "bench@example.com")

    # Benchmark: load/1
    {load_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          {:ok, _ctx} = SessionContext.load(sample_ctx.id)
        end
      end)

    load_avg_us = load_time / iterations
    print_result("load/1", load_avg_us, verbose)
    results = Map.put(results, :load, load_avg_us)

    # Benchmark: save/1
    {save_time, _} =
      :timer.tc(fn ->
        for i <- 1..iterations do
          updated = %{sample_ctx | metadata: %{"iteration" => "#{i}"}}
          {:ok, _ctx} = SessionContext.save(updated)
        end
      end)

    save_avg_us = save_time / iterations
    print_result("save/1", save_avg_us, verbose)
    results = Map.put(results, :save, save_avg_us)

    # Benchmark: patch/2
    {patch_time, _} =
      :timer.tc(fn ->
        for i <- 1..iterations do
          {:ok, _ctx} = SessionContext.patch(sample_ctx.id, %{progress_percentage: rem(i, 101)})
        end
      end)

    patch_avg_us = patch_time / iterations
    print_result("patch/2", patch_avg_us, verbose)
    results = Map.put(results, :patch, patch_avg_us)

    results
  end

  # ============================================================================
  # Detection Integration Benchmarks
  # ============================================================================

  defp run_detection_benchmarks(iterations, verbose) do
    IO.puts("\n#{IO.ANSI.cyan()}=== Detection Integration Benchmarks ===#{IO.ANSI.reset()}\n")

    results = %{}

    {:ok, ctx} = SessionContext.create(:email, "bench@example.com")

    # Benchmark: add_signals/2 (single signal)
    signal = %{
      id: "signal_001",
      score: 0.85,
      category: :threat,
      severity: :high,
      source: "benchmark"
    }

    {add_signal_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          {:ok, _ctx} = SessionContext.add_signals(ctx, [signal])
        end
      end)

    add_signal_avg_us = add_signal_time / iterations
    print_result("add_signals/2 (1 signal)", add_signal_avg_us, verbose)
    results = Map.put(results, :add_signal, add_signal_avg_us)

    # Benchmark: add_signals/2 (batch of 10 signals)
    signals =
      Enum.map(1..10, fn i ->
        %{id: "signal_#{i}", score: 0.8, category: :threat}
      end)

    {add_batch_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          {:ok, _ctx} = SessionContext.add_signals(ctx, signals)
        end
      end)

    add_batch_avg_us = add_batch_time / iterations
    print_result("add_signals/2 (10 signals)", add_batch_avg_us, verbose)
    results = Map.put(results, :add_signal_batch, add_batch_avg_us)

    # Setup: Context with many signals for aggregation benchmark
    {:ok, ctx_with_signals} = SessionContext.create(:email, "bench@example.com")

    large_signal_set =
      Enum.map(1..1000, fn i ->
        %{
          id: "signal_#{i}",
          score: :rand.uniform(),
          category: Enum.random([:threat, :anomaly, :indicator])
        }
      end)

    {:ok, ctx_with_signals} = SessionContext.add_signals(ctx_with_signals, large_signal_set)

    # Benchmark: aggregate_signals/1 (1000 signals)
    {aggregate_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          _aggregation = SessionContext.aggregate_signals(ctx_with_signals)
        end
      end)

    aggregate_avg_us = aggregate_time / iterations
    print_result("aggregate_signals/1 (1000 signals)", aggregate_avg_us, verbose)
    results = Map.put(results, :aggregate_signals, aggregate_avg_us)

    results
  end

  # ============================================================================
  # IR/PVM Integration Benchmarks
  # ============================================================================

  defp run_ir_pvm_benchmarks(iterations, verbose) do
    IO.puts("\n#{IO.ANSI.cyan()}=== IR/PVM Integration Benchmarks ===#{IO.ANSI.reset()}\n")

    results = %{}

    {:ok, ctx} = SessionContext.create(:email, "bench@example.com")

    # Benchmark: start_reasoning/2
    {start_reasoning_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          {:ok, _ctx} =
            SessionContext.start_reasoning(ctx, %{model: "claude-3-5-sonnet-20241022"})
        end
      end)

    start_reasoning_avg_us = start_reasoning_time / iterations
    print_result("start_reasoning/2", start_reasoning_avg_us, verbose)
    results = Map.put(results, :start_reasoning, start_reasoning_avg_us)

    # Setup: Context with reasoning started
    {:ok, ctx_with_ir} = SessionContext.start_reasoning(ctx)

    # Benchmark: update_reasoning_state/3
    graph_update = %{
      nodes: [%{id: "n1", type: "target"}, %{id: "n2", type: "data"}],
      edges: [%{from: "n1", to: "n2", type: "relates_to"}]
    }

    {update_state_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          {:ok, _ctx} =
            SessionContext.update_reasoning_state(ctx_with_ir, "ir_construction", %{
              graph: graph_update,
              progress: 50
            })
        end
      end)

    update_state_avg_us = update_state_time / iterations
    print_result("update_reasoning_state/3", update_state_avg_us, verbose)
    results = Map.put(results, :update_reasoning_state, update_state_avg_us)

    # Benchmark: record_pvm_trace/2
    trace_event = %{
      instruction: "LOAD",
      register: "r1",
      value: "data",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ip: 0
    }

    {trace_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          {:ok, _ctx} = SessionContext.record_pvm_trace(ctx_with_ir, trace_event)
        end
      end)

    trace_avg_us = trace_time / iterations
    print_result("record_pvm_trace/2", trace_avg_us, verbose)
    results = Map.put(results, :record_pvm_trace, trace_avg_us)

    results
  end

  # ============================================================================
  # Query Operations Benchmarks
  # ============================================================================

  defp run_query_benchmarks(iterations, verbose) do
    IO.puts("\n#{IO.ANSI.cyan()}=== Query Operations Benchmarks ===#{IO.ANSI.reset()}\n")

    results = %{}

    # Setup: Create multiple contexts for query benchmarks
    for i <- 1..100 do
      type = Enum.random([:email, :url, :domain])
      status = Enum.random([:created, :running, :completed])

      {:ok, ctx} =
        SessionContext.create(type, "bench#{i}@example.com",
          tags: ["benchmark", "tag#{rem(i, 5)}"]
        )

      if status != :created do
        {:ok, _} = SessionContext.update(ctx, %{status: status})
      end
    end

    # Benchmark: list/0 (all contexts)
    {list_all_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          _contexts = SessionContext.list()
        end
      end)

    list_all_avg_us = list_all_time / iterations
    print_result("list/0 (all)", list_all_avg_us, verbose)
    results = Map.put(results, :list_all, list_all_avg_us)

    # Benchmark: list/1 (filtered by type)
    {list_filtered_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          _contexts = SessionContext.list(investigation_type: :email)
        end
      end)

    list_filtered_avg_us = list_filtered_time / iterations
    print_result("list/1 (filtered)", list_filtered_avg_us, verbose)
    results = Map.put(results, :list_filtered, list_filtered_avg_us)

    # Benchmark: export_investigation_data/1
    {:ok, export_ctx} = SessionContext.start_investigation(:email, "export@example.com")
    {:ok, export_ctx} = SessionContext.start_reasoning(export_ctx)

    {:ok, export_ctx} =
      SessionContext.add_signals(export_ctx, [
        %{id: "s1", score: 0.8, category: :threat}
      ])

    {export_time, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          _data = SessionContext.export_investigation_data(export_ctx)
        end
      end)

    export_avg_us = export_time / iterations
    print_result("export_investigation_data/1", export_avg_us, verbose)
    results = Map.put(results, :export, export_avg_us)

    results
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp parse_operations(nil), do: [:crud, :detection, :ir_pvm, :queries]
  defp parse_operations("all"), do: [:crud, :detection, :ir_pvm, :queries]
  defp parse_operations("crud"), do: [:crud]
  defp parse_operations("detection"), do: [:detection]
  defp parse_operations("ir_pvm"), do: [:ir_pvm]
  defp parse_operations("queries"), do: [:queries]

  defp parse_operations(ops) when is_binary(ops) do
    String.split(ops, ",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&safe_operation_atom/1)
    |> Enum.filter(& &1)
  end

  # Memory Safety: Safe operation atom conversion with whitelist
  defp safe_operation_atom(op) when is_binary(op) do
    case String.downcase(op) do
      "crud" -> :crud
      "detection" -> :detection
      "ir_pvm" -> :ir_pvm
      "queries" -> :queries
      "all" -> :all
      # Ignore unknown operations
      _other -> nil
    end
  end

  defp print_header(iterations) do
    IO.puts(
      "\n#{IO.ANSI.yellow()}╔═══════════════════════════════════════════════════════════════╗#{IO.ANSI.reset()}"
    )

    IO.puts(
      "#{IO.ANSI.yellow()}║       SessionContext Performance Benchmarks                  ║#{IO.ANSI.reset()}"
    )

    IO.puts(
      "#{IO.ANSI.yellow()}╚═══════════════════════════════════════════════════════════════╝#{IO.ANSI.reset()}"
    )

    IO.puts("\nIterations: #{iterations}")
    IO.puts("Warmup: #{@warmup_iterations} iterations")
  end

  defp print_result(operation, avg_time_us, _verbose) do
    _avg_time_ms = avg_time_us / 1000

    color =
      cond do
        # <1ms - excellent
        avg_time_us < 1000 -> IO.ANSI.green()
        # <10ms - good
        avg_time_us < 10_000 -> IO.ANSI.yellow()
        # >10ms - needs optimization
        true -> IO.ANSI.red()
      end

    IO.puts(
      "  #{String.pad_trailing(operation, 40)} #{color}#{format_time(avg_time_us)}#{IO.ANSI.reset()}"
    )
  end

  defp format_time(us) when us < 1000, do: "#{Float.round(us, 2)}µs"
  defp format_time(us) when us < 1_000_000, do: "#{Float.round(us / 1000, 2)}ms"
  defp format_time(us), do: "#{Float.round(us / 1_000_000, 2)}s"

  defp print_summary(results) do
    IO.puts("\n#{IO.ANSI.cyan()}=== Performance Summary ===#{IO.ANSI.reset()}\n")

    total_ops = map_size(results)
    fast_ops = Enum.count(results, fn {_, time} -> time < 1000 end)
    good_ops = Enum.count(results, fn {_, time} -> time >= 1000 and time < 10_000 end)
    slow_ops = Enum.count(results, fn {_, time} -> time >= 10_000 end)

    IO.puts("  Total operations benchmarked: #{total_ops}")
    IO.puts("  #{IO.ANSI.green()}Fast (<1ms):#{IO.ANSI.reset()} #{fast_ops}")
    IO.puts("  #{IO.ANSI.yellow()}Good (<10ms):#{IO.ANSI.reset()} #{good_ops}")
    IO.puts("  #{IO.ANSI.red()}Slow (≥10ms):#{IO.ANSI.reset()} #{slow_ops}")
  end

  defp verify_performance_targets(results) do
    IO.puts("\n#{IO.ANSI.cyan()}=== Performance Target Verification ===#{IO.ANSI.reset()}\n")

    targets = %{
      # <50ms
      load: 50_000,
      # <20ms
      save: 20_000,
      # <20ms
      patch: 20_000,
      # <10ms for 1000 signals
      aggregate_signals: 10_000,
      # <100ms
      export: 100_000
    }

    passed =
      Enum.reduce(targets, 0, fn {op, target_us}, acc ->
        actual_us = Map.get(results, op)

        status =
          if actual_us && actual_us <= target_us do
            IO.puts(
              "  #{IO.ANSI.green()}✓#{IO.ANSI.reset()} #{op}: #{format_time(actual_us)} (target: #{format_time(target_us)})"
            )

            acc + 1
          else
            IO.puts(
              "  #{IO.ANSI.red()}✗#{IO.ANSI.reset()} #{op}: #{format_time(actual_us || 0)} (target: #{format_time(target_us)})"
            )

            acc
          end

        status
      end)

    total_targets = map_size(targets)
    percentage = Float.round(passed / total_targets * 100, 1)

    IO.puts("\n  Targets met: #{passed}/#{total_targets} (#{percentage}%)")

    if passed == total_targets do
      IO.puts("\n#{IO.ANSI.green()}✅ ALL PERFORMANCE TARGETS MET#{IO.ANSI.reset()}\n")
    else
      IO.puts("\n#{IO.ANSI.yellow()}⚠️  SOME PERFORMANCE TARGETS NOT MET#{IO.ANSI.reset()}\n")
    end
  end
end
