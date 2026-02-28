defmodule Prismatic.SessionContext.IRBridgeBench do
  @moduledoc """
  Performance benchmarks for IR/PVM bridge operations.

  Validates that round-trip serialization meets <50ms target for typical IR graphs.
  """

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.IRBridge

  def run do
    IO.puts("\n============================================================")
    IO.puts("IR/PVM BRIDGE PERFORMANCE BENCHMARKS")
    IO.puts("============================================================\n")

    # Create test session
    {:ok, ctx} = SessionContext.create(:email, "benchmark@example.com")

    # Benchmark 1: Small graph (10 nodes)
    small_graph = generate_graph(10, 15)
    small_context = create_ir_context(small_graph, 5)

    IO.puts("Benchmark 1: Small Graph (10 nodes, 15 edges)")
    bench_round_trip(ctx, small_context)

    # Benchmark 2: Medium graph (100 nodes)
    medium_graph = generate_graph(100, 200)
    medium_context = create_ir_context(medium_graph, 50)

    IO.puts("\nBenchmark 2: Medium Graph (100 nodes, 200 edges)")
    bench_round_trip(ctx, medium_context)

    # Benchmark 3: Large graph (1000 nodes)
    large_graph = generate_graph(1000, 2000)
    large_context = create_ir_context(large_graph, 500)

    IO.puts("\nBenchmark 3: Large Graph (1000 nodes, 2000 edges)")
    bench_round_trip(ctx, large_context)

    # Benchmark 4: Snapshot operations
    IO.puts("\nBenchmark 4: Graph Snapshot Operations")
    bench_snapshots(ctx, medium_graph)

    # Benchmark 5: Execution trace operations
    IO.puts("\nBenchmark 5: Execution Trace Operations")
    bench_traces(ctx)

    IO.puts("\n============================================================")
    IO.puts("BENCHMARK COMPLETE")
    IO.puts("============================================================\n")
  end

  defp bench_round_trip(ctx, ir_context) do
    # Benchmark save
    {save_time_us, {:ok, ctx_with_state}} =
      :timer.tc(fn ->
        IRBridge.save_reasoning_state(ctx, ir_context)
      end)

    save_ms = save_time_us / 1000

    # Benchmark restore
    {restore_time_us, {:ok, _restored}} =
      :timer.tc(fn ->
        IRBridge.restore_reasoning_state(ctx_with_state)
      end)

    restore_ms = restore_time_us / 1000

    round_trip_ms = save_ms + restore_ms

    # Memory size
    serialized_size = :erlang.term_to_binary(ctx_with_state.ir_state) |> byte_size()

    IO.puts("  Save:        #{Float.round(save_ms, 2)}ms")
    IO.puts("  Restore:     #{Float.round(restore_ms, 2)}ms")
    IO.puts("  Round-trip:  #{Float.round(round_trip_ms, 2)}ms")
    IO.puts("  Size:        #{format_bytes(serialized_size)}")

    # Validate performance target
    if round_trip_ms < 50 do
      IO.puts("  Status:      ✅ PASS (<50ms)")
    else
      IO.puts("  Status:      ❌ FAIL (>50ms)")
    end
  end

  defp bench_snapshots(ctx, graph) do
    # Benchmark creating 10 snapshots
    {snapshot_time_us, final_ctx} =
      :timer.tc(fn ->
        Enum.reduce(1..10, ctx, fn i, acc_ctx ->
          {:ok, updated_ctx} = IRBridge.snapshot_graph(acc_ctx, graph, "snapshot_#{i}")
          updated_ctx
        end)
      end)

    avg_snapshot_ms = snapshot_time_us / 1000 / 10

    # Benchmark listing snapshots
    {list_time_us, snapshots} =
      :timer.tc(fn ->
        IRBridge.list_snapshots(final_ctx)
      end)

    list_ms = list_time_us / 1000

    # Benchmark restoring snapshot
    snapshot_id = hd(snapshots)["id"]

    {restore_time_us, {:ok, _restored}} =
      :timer.tc(fn ->
        IRBridge.restore_snapshot(final_ctx, snapshot_id)
      end)

    restore_ms = restore_time_us / 1000

    IO.puts("  Create (avg): #{Float.round(avg_snapshot_ms, 2)}ms")
    IO.puts("  List (10):    #{Float.round(list_ms, 2)}ms")
    IO.puts("  Restore:      #{Float.round(restore_ms, 2)}ms")
  end

  defp bench_traces(ctx) do
    # Benchmark adding 100 traces
    {add_time_us, final_ctx} =
      :timer.tc(fn ->
        Enum.reduce(1..100, ctx, fn i, acc_ctx ->
          trace = %{
            "instruction_id" => "instr_#{i}",
            "duration_ms" => :rand.uniform(100),
            "status" => "completed"
          }

          {:ok, updated_ctx} = IRBridge.add_execution_trace(acc_ctx, trace)
          updated_ctx
        end)
      end)

    avg_add_ms = add_time_us / 1000 / 100

    # Benchmark getting timeline
    {timeline_time_us, timeline} =
      :timer.tc(fn ->
        IRBridge.get_execution_timeline(final_ctx)
      end)

    timeline_ms = timeline_time_us / 1000

    # Benchmark exporting audit
    {export_time_us, _audit} =
      :timer.tc(fn ->
        IRBridge.export_reasoning_audit(final_ctx)
      end)

    export_ms = export_time_us / 1000

    IO.puts("  Add (avg):       #{Float.round(avg_add_ms, 2)}ms")
    IO.puts("  Timeline (100):  #{Float.round(timeline_ms, 2)}ms")
    IO.puts("  Export audit:    #{Float.round(export_ms, 2)}ms")
  end

  defp generate_graph(node_count, edge_count) do
    nodes =
      Enum.map(1..node_count, fn i ->
        %{
          "id" => "node_#{i}",
          "type" => Enum.random(["osint_fetch", "ir_analysis", "synthesis"]),
          "metadata" => %{
            "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
            "priority" => Enum.random([:low, :medium, :high])
          }
        }
      end)

    edges =
      Enum.map(1..edge_count, fn i ->
        from_idx = rem(i, node_count) + 1
        to_idx = rem(i + 1, node_count) + 1

        %{
          "from" => "node_#{from_idx}",
          "to" => "node_#{to_idx}",
          "type" => "data_flow"
        }
      end)

    %{"nodes" => nodes, "edges" => edges}
  end

  defp create_ir_context(graph, execution_depth) do
    %{
      graph: graph,
      runtime: %{
        "registers" => Map.new(1..10, fn i -> {"r#{i}", "data_#{i}"} end),
        "instruction_pointer" => execution_depth,
        "audit_trail" =>
          Enum.map(1..execution_depth, fn i ->
            %{
              "instruction_id" => "instr_#{i}",
              "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
              "status" => "completed",
              "duration_ms" => :rand.uniform(100)
            }
          end),
        "errors" => []
      },
      execution_depth: execution_depth,
      metadata: %{
        "started_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "model" => "claude-3-5-sonnet-20241022",
        "phase" => "execution"
      }
    }
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 2)} KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / (1024 * 1024), 2)} MB"
end

# Run benchmarks if invoked directly
if __ENV__.file == Path.absname(__ENV__.file) do
  Prismatic.SessionContext.IRBridgeBench.run()
end
