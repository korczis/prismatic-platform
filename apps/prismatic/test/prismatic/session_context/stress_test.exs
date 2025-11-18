defmodule Prismatic.SessionContext.StressTest do
  @moduledoc """
  Stress testing for SessionContext foundation under extreme conditions.

  Tests the robustness, reliability, and graceful degradation of the complete
  SessionContext foundation (M1.1-M1.3) under extreme load scenarios.

  ## Test Categories

  - **Extreme Load**: 1000+ concurrent investigations, sustained high throughput
  - **Large Data**: Very large IR graphs (>100MB), massive signal buffers
  - **Rapid Updates**: >100 updates/second to single investigation
  - **Long-Running**: 24+ hour investigation simulation
  - **Edge Cases**: Malformed data, corrupted cache, schema evolution
  """

  # Stress tests must be sequential
  use Prismatic.DataCase, async: false

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.{Store, Cache, IRBridge}

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Store is running
    case GenServer.whereis(Store) do
      nil -> {:ok, _} = Store.start_link([])
      _ -> :ok
    end

    # Clear cache
    :ok = Cache.clear()

    :ok
  end

  # ============================================================================
  # Extreme Load Scenarios
  # ============================================================================

  describe "extreme load scenarios" do
    @tag :stress
    @tag timeout: :infinity
    test "1000 concurrent investigations without memory leaks" do
      # Force garbage collection to get baseline
      :erlang.garbage_collect()
      Process.sleep(100)
      memory_before = :erlang.memory(:total)

      # Create 1000 concurrent investigations
      tasks =
        Enum.map(1..1000, fn i ->
          Task.async(fn ->
            # Create investigation
            {:ok, ctx} =
              SessionContext.create(:email, "stress-#{i}@example.com", tags: ["stress_test"])

            # Add some state
            {:ok, ctx} = SessionContext.start_reasoning(ctx, %{})

            ir_ctx = %{
              graph: %{
                nodes: Enum.map(1..10, fn j -> %{id: "node_#{j}", type: "test"} end),
                edges: []
              },
              runtime: %{},
              execution_depth: 1,
              metadata: %{}
            }

            {:ok, ctx} = IRBridge.save_reasoning_state(ctx, ir_ctx)
            {:ok, ctx} = SessionContext.add_signal(ctx, %{type: "test", severity: :low})

            # Store
            {:ok, stored} = Store.save_session(ctx)

            # Update progress
            {:ok, updated} = SessionContext.update_progress(stored, 50, "processing")

            # Complete
            {:ok, completed} = SessionContext.complete(updated)

            completed
          end)
        end)

      # Wait for all investigations to complete
      # 60 second timeout per task
      results = Enum.map(tasks, &Task.await(&1, 60_000))

      # Verify all succeeded
      assert length(results) == 1000
      assert Enum.all?(results, fn ctx -> ctx.status == :completed end)

      # Force garbage collection and check memory
      :erlang.garbage_collect()
      Process.sleep(100)
      memory_after = :erlang.memory(:total)

      memory_increase_mb = (memory_after - memory_before) / (1024 * 1024)

      # Memory increase should be reasonable (allow up to 100MB for 1000 investigations)
      assert memory_increase_mb < 100.0,
             "Memory leak detected: #{Float.round(memory_increase_mb, 2)}MB increase for 1000 investigations"

      # Cleanup
      :ok = Cache.clear()
    end

    @tag :stress
    @tag timeout: :infinity
    test "sustained high throughput for 10 seconds" do
      # Create baseline data
      contexts =
        Enum.map(1..100, fn i ->
          {:ok, ctx} = SessionContext.create(:email, "throughput-#{i}@example.com")
          {:ok, stored} = Store.save_session(ctx)
          stored
        end)

      # Run for 10 seconds
      test_duration_ms = 10_000
      start_time = System.monotonic_time(:millisecond)
      end_time = start_time + test_duration_ms

      # Track operations
      operation_count = perform_operations_until(contexts, end_time, 0)

      # Calculate throughput
      throughput_per_sec = div(operation_count, div(test_duration_ms, 1000))

      assert throughput_per_sec > 1000,
             "Sustained throughput too low: #{throughput_per_sec} ops/sec (expected >1000 ops/sec)"

      IO.puts("""

      Sustained Throughput Test (10 seconds):
      Total Operations: #{operation_count}
      Average Ops/Sec:  #{throughput_per_sec}
      """)
    end

    defp perform_operations_until(contexts, end_time, count) do
      now = System.monotonic_time(:millisecond)

      if now >= end_time do
        count
      else
        # Perform mixed operations
        ctx = Enum.random(contexts)

        case rem(count, 4) do
          0 -> Store.load_session(ctx.id)
          1 -> Cache.get(ctx.id)
          2 -> Store.patch_session(ctx.id, %{progress_percentage: rem(count, 101)})
          3 -> SessionContext.get(ctx.id)
        end

        perform_operations_until(contexts, end_time, count + 1)
      end
    end

    @tag :stress
    test "concurrent updates to same investigation (isolation test)" do
      # Create single investigation
      {:ok, ctx} = SessionContext.create(:email, "concurrent-updates@example.com")
      {:ok, stored} = Store.save_session(ctx)

      # Spawn 50 concurrent update tasks
      tasks =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            # Each task performs unique update
            Store.patch_session(stored.id, %{
              metadata: %{update_id: i, timestamp: DateTime.utc_now()}
            })
          end)
        end)

      # Wait for all updates
      results = Enum.map(tasks, &Task.await/1)

      # All should succeed (some may conflict, but Store should handle gracefully)
      successful_updates =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      assert successful_updates >= 40,
             "Too many concurrent update failures: only #{successful_updates}/50 succeeded"

      # Verify final state is consistent
      {:ok, final_ctx} = Store.load_session(stored.id)
      assert is_map(final_ctx.metadata)
    end
  end

  # ============================================================================
  # Large Data Scenarios
  # ============================================================================

  describe "very large data scenarios" do
    @tag :stress
    @tag timeout: :infinity
    test "very large IR graph (>100MB serialized)" do
      {:ok, ctx} = SessionContext.create(:email, "large-graph@example.com")

      # Create very large graph (>100MB when serialized)
      large_graph = %{
        nodes:
          Enum.map(1..50_000, fn i ->
            %{
              id: "node_#{i}",
              type: "entity",
              data: %{
                index: i,
                # Each node has 1KB of data
                payload: String.duplicate("x", 1024),
                metadata: %{timestamp: DateTime.utc_now(), score: :rand.uniform()}
              }
            }
          end),
        edges:
          Enum.map(1..75_000, fn i ->
            %{
              from: "node_#{rem(i, 50_000)}",
              to: "node_#{rem(i + 1, 50_000)}",
              type: "related",
              weight: :rand.uniform()
            }
          end)
      }

      # Measure serialization size
      serialized_size_mb = (:erlang.term_to_binary(large_graph) |> byte_size()) / (1024 * 1024)

      assert serialized_size_mb > 100.0,
             "Graph not large enough: only #{Float.round(serialized_size_mb, 2)}MB"

      # Save to IR state
      ir_context = %{
        graph: large_graph,
        runtime: %{},
        execution_depth: 1,
        metadata: %{size_mb: serialized_size_mb}
      }

      # This should not crash or timeout
      {:ok, ctx_with_large_ir} = IRBridge.save_reasoning_state(ctx, ir_context)

      # Store (may be slow, but should succeed)
      {:ok, stored} = Store.save_session(ctx_with_large_ir)

      # Retrieve and verify integrity
      {:ok, retrieved} = Store.load_session(stored.id)
      {:ok, restored_ir} = IRBridge.restore_reasoning_state(retrieved)

      assert length(restored_ir.graph.nodes) == 50_000
      assert length(restored_ir.graph.edges) == 75_000
    end

    @tag :stress
    test "massive signal buffer (10K signals)" do
      {:ok, ctx} = SessionContext.create(:email, "massive-signals@example.com")

      # Add 10,000 signals
      ctx_with_signals =
        Enum.reduce(1..10_000, ctx, fn i, acc_ctx ->
          signal = %{
            id: "signal_#{i}",
            type: if(rem(i, 2) == 0, do: "breach", else: "anomaly"),
            severity: Enum.random([:low, :medium, :high, :critical]),
            confidence: :rand.uniform(),
            timestamp: DateTime.utc_now(),
            metadata: %{index: i}
          }

          {:ok, updated} = SessionContext.add_signal(acc_ctx, signal)
          updated
        end)

      # Verify signal count
      assert length(ctx_with_signals.detection_state["signals"]) == 10_000

      # Store and retrieve
      {:ok, stored} = Store.save_session(ctx_with_signals)
      {:ok, retrieved} = Store.load_session(stored.id)

      # Verify all signals preserved
      assert length(retrieved.detection_state["signals"]) == 10_000

      # Verify signal aggregation works with large dataset
      aggregation = SessionContext.aggregate_signals(retrieved)
      assert aggregation.total_signals == 10_000
    end

    @tag :stress
    test "deeply nested metadata (50 levels)" do
      # Create deeply nested metadata structure
      deep_metadata =
        Enum.reduce(1..50, %{value: "bottom"}, fn level, acc ->
          %{"level_#{level}" => acc}
        end)

      {:ok, ctx} =
        SessionContext.create(:email, "deep-metadata@example.com", metadata: deep_metadata)

      # Store and retrieve
      {:ok, stored} = Store.save_session(ctx)
      {:ok, retrieved} = Store.load_session(stored.id)

      # Verify deep structure preserved
      assert is_map(retrieved.metadata)

      # Navigate to bottom
      bottom_value =
        Enum.reduce(50..1, retrieved.metadata, fn level, acc ->
          acc["level_#{level}"]
        end)

      assert bottom_value == %{value: "bottom"}
    end
  end

  # ============================================================================
  # Rapid Update Scenarios
  # ============================================================================

  describe "rapid state updates" do
    @tag :stress
    test "rapid progress updates (>100 updates/second)" do
      {:ok, ctx} = SessionContext.create(:email, "rapid-updates@example.com")
      {:ok, stored} = Store.save_session(ctx)

      # Perform 200 updates as fast as possible
      start_time = System.monotonic_time(:millisecond)

      final_ctx =
        Enum.reduce(1..200, stored, fn i, acc_ctx ->
          {:ok, updated} =
            SessionContext.update_progress(acc_ctx, rem(i, 101), "phase_#{rem(i, 10)}")

          updated
        end)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      updates_per_sec = 200 / duration_ms * 1000

      assert updates_per_sec > 100,
             "Update rate too slow: #{Float.round(updates_per_sec, 2)} updates/sec (expected >100)"

      # Verify final state consistent
      assert final_ctx.progress_percentage in 0..100
    end

    @tag :stress
    test "rapid signal additions (burst of 1000 signals)" do
      {:ok, ctx} = SessionContext.create(:email, "signal-burst@example.com")

      # Add 1000 signals rapidly
      start_time = System.monotonic_time(:millisecond)

      ctx_with_signals =
        Enum.reduce(1..1000, ctx, fn i, acc_ctx ->
          signal = %{id: "sig_#{i}", type: "burst", severity: :low}
          {:ok, updated} = SessionContext.add_signal(acc_ctx, signal)
          updated
        end)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      signals_per_sec = 1000 / duration_ms * 1000

      assert signals_per_sec > 500,
             "Signal addition rate too slow: #{Float.round(signals_per_sec, 2)} signals/sec"

      # Verify all signals added
      assert length(ctx_with_signals.detection_state["signals"]) == 1000
    end
  end

  # ============================================================================
  # Long-Running Investigation Simulation
  # ============================================================================

  describe "long-running investigations" do
    @tag :stress
    test "24-hour investigation simulation (compressed time)" do
      {:ok, ctx} = SessionContext.create(:email, "long-running@example.com")

      # Simulate 24 hours in compressed time (24 phases, 1 per simulated hour)
      phases = [
        "initialization",
        "osint_discovery",
        "breach_analysis",
        "reputation_check",
        "dns_investigation",
        "ssl_analysis",
        "hosting_research",
        "social_media_scan",
        "dark_web_search",
        "leak_databases",
        "identity_correlation",
        "risk_scoring",
        "threat_assessment",
        "evidence_collection",
        "timeline_construction",
        "report_generation",
        "quality_review",
        "cross_validation",
        "final_analysis",
        "executive_summary",
        "technical_details",
        "recommendations",
        "archival",
        "completion"
      ]

      # Track progress through phases
      final_ctx =
        Enum.reduce(Enum.with_index(phases), ctx, fn {phase, index}, acc_ctx ->
          progress = div((index + 1) * 100, length(phases))

          # Update progress
          {:ok, ctx} = SessionContext.update_progress(acc_ctx, progress, phase)

          # Add IR snapshot every 4 hours (6 snapshots)
          ctx =
            if rem(index, 4) == 0 do
              graph = %{
                nodes: Enum.map(1..((index + 1) * 5), fn i -> %{id: "n#{i}"} end),
                edges: []
              }

              {:ok, updated} = IRBridge.snapshot_graph(ctx, graph, "hour_#{index + 1}")
              updated
            else
              ctx
            end

          # Add signals periodically
          ctx =
            if rem(index, 2) == 0 do
              signal = %{type: "phase_signal", phase: phase, timestamp: DateTime.utc_now()}
              {:ok, updated} = SessionContext.add_signal(ctx, signal)
              updated
            else
              ctx
            end

          # Store periodically (simulating periodic saves)
          if rem(index, 3) == 0 do
            {:ok, stored} = Store.save_session(ctx)
            stored
          else
            ctx
          end
        end)

      # Complete investigation
      {:ok, completed} = SessionContext.complete(final_ctx)

      # Verify investigation integrity
      assert completed.status == :completed
      assert completed.progress_percentage == 100
      assert completed.duration_ms != nil

      # Verify IR snapshots
      snapshots = IRBridge.list_snapshots(completed)
      # Every 4 hours
      assert length(snapshots) == 6

      # Verify signals
      signal_count = length(completed.detection_state["signals"])
      # Every 2 hours
      assert signal_count == 12
    end
  end

  # ============================================================================
  # Edge Case Scenarios
  # ============================================================================

  describe "edge case handling" do
    @tag :stress
    test "handles malformed IR state gracefully" do
      {:ok, ctx} = SessionContext.create(:email, "malformed-ir@example.com")

      # Attempt to save completely invalid IR context
      # (IRBridge should handle this gracefully)
      invalid_ir = %{
        graph: "not_a_map",
        runtime: ["invalid", "structure"],
        execution_depth: "not_an_integer",
        metadata: nil
      }

      # This may fail validation, but should not crash
      result = IRBridge.save_reasoning_state(ctx, invalid_ir)

      # Should either reject or sanitize
      case result do
        # Sanitized and accepted
        {:ok, _} -> :ok
        # Rejected gracefully
        {:error, _} -> :ok
      end
    end

    @tag :stress
    test "handles corrupted cache entries" do
      {:ok, ctx} = SessionContext.create(:email, "corrupted-cache@example.com")
      {:ok, stored} = Store.save_session(ctx)

      # Manually corrupt cache entry (simulate cache corruption)
      # Note: This is a theoretical test - in practice ETS protects against most corruption
      # We simulate by invalidating and testing recovery

      # Invalidate cache
      :ok = Cache.delete(stored.id)

      # Should fallback to PostgreSQL
      {:ok, recovered} = Store.load_session(stored.id)
      assert recovered.id == stored.id
    end

    @tag :stress
    test "handles unicode and special characters" do
      # Create investigation with unicode identifier
      unicode_email = "用户@例え.日本"

      {:ok, ctx} = SessionContext.create(:generic, unicode_email)
      assert ctx.identifier == unicode_email

      # Add unicode metadata
      unicode_metadata = %{
        description: "调查 über Beispiel с тестом",
        emoji: "🔍🚨💀",
        mixed: "Test™ Ⓜ️ ℠"
      }

      {:ok, updated} = SessionContext.update(ctx, %{metadata: unicode_metadata})

      # Store and retrieve
      {:ok, stored} = Store.save_session(updated)
      {:ok, retrieved} = Store.load_session(stored.id)

      # Verify unicode preserved
      assert retrieved.identifier == unicode_email
      assert retrieved.metadata["description"] == unicode_metadata.description
    end

    @tag :stress
    test "handles cache eviction under memory pressure" do
      # Create more investigations than cache can hold
      max_cache_size = 10_000

      # Create 15,000 investigations (exceeds max cache size)
      investigations =
        Enum.map(1..15_000, fn i ->
          {:ok, ctx} = SessionContext.create(:email, "eviction-#{i}@example.com")
          {:ok, stored} = Store.save_session(ctx)
          stored
        end)

      # Check cache size
      {:ok, stats} = Cache.get_stats()

      # Cache should not exceed max size
      assert stats.size <= max_cache_size,
             "Cache size #{stats.size} exceeded max #{max_cache_size}"

      # Verify all investigations still retrievable (via PostgreSQL fallback)
      sample = Enum.take_random(investigations, 100)

      Enum.each(sample, fn ctx ->
        assert {:ok, _} = Store.load_session(ctx.id)
      end)
    end
  end
end
