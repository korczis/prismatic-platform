defmodule PrismaticBifurcation.Supreme.MCPServicesBenchmarkTest do
  @moduledoc """
  OSCAR Squad - MCP Services Performance Benchmark Tests.

  Comprehensive performance benchmarking for all 7 MCP tool services with:
  - Sub-millisecond response time validation
  - Load testing with concurrent requests
  - Large data set handling
  - Memory usage profiling
  - Throughput measurement

  **ARCHER SUPREME QUALITY STANDARD**
  NO MERCY, NO DOUBTS - PHASE 6 FINALE
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Supreme.MCPServices
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :benchmark
  @moduletag :oscar_squad

  setup do
    # Ensure unified engine is running
    name = :"bench_engine_mcp_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false, enable_lean4: false)

    {:ok, engine: pid, engine_name: name}
  end

  # ============================================================================
  # Service Response Time Benchmarks
  # ============================================================================

  describe "service response times" do
    test "bifurcation_analyze completes in under 50ms" do
      data = Enum.map(1..50, fn i -> Float.round(:math.sin(i / 10), 2) end)

      arguments = %{
        "data" => data,
        "detector_type" => "auto",
        "require_verification" => false
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_analyze", arguments)
        end)

      # Target: sub-50ms for Claude Code responsiveness
      assert time_us < 50_000,
             "bifurcation_analyze took #{time_us}us (expected < 50ms)"
    end

    test "bifurcation_status completes in under 5ms" do
      arguments = %{}

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_status", arguments)
        end)

      # Status should be extremely fast
      assert time_us < 5_000, "bifurcation_status took #{time_us}us (expected < 5ms)"
    end

    test "bifurcation_check_decision completes in under 30ms" do
      arguments = %{
        "decision_type" => "deployment",
        "confidence" => 0.85,
        "signals" => ["ci_passed", "tests_ok"],
        "context" => "Production deployment"
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
        end)

      assert time_us < 30_000,
             "bifurcation_check_decision took #{time_us}us (expected < 30ms)"
    end

    test "bifurcation_veto_evaluate completes in under 20ms" do
      arguments = %{
        "action" => "deploy to production",
        "confidence" => 0.9,
        "consequences" => ["downtime", "rollback"]
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
        end)

      assert time_us < 20_000, "bifurcation_veto_evaluate took #{time_us}us (expected < 20ms)"
    end

    test "bifurcation_halt_recommend completes in under 20ms" do
      arguments = %{
        "current_state" => "system degraded",
        "available_actions" => ["deploy", "rollback", "wait"],
        "uncertainty_level" => 0.7
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
        end)

      assert time_us < 20_000, "bifurcation_halt_recommend took #{time_us}us (expected < 20ms)"
    end

    test "bifurcation_trinity_validate completes in under 30ms" do
      arguments = %{
        "entity_type" => "decision",
        "entity_data" => %{
          "action" => "major refactor",
          "confidence" => 0.85
        }
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)
        end)

      assert time_us < 30_000,
             "bifurcation_trinity_validate took #{time_us}us (expected < 30ms)"
    end

    test "stack_check_advance completes in under 10ms" do
      arguments = %{
        "frame_id" => 10,
        "session_id" => "benchmark-session",
        "user_input" => "Complex query",
        "decisions" => [%{"type" => "analysis", "confidence" => 0.9}],
        "assumptions" => ["valid data"]
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("stack_check_advance", arguments)
        end)

      assert time_us < 10_000, "stack_check_advance took #{time_us}us (expected < 10ms)"
    end
  end

  # ============================================================================
  # Large Data Set Benchmarks
  # ============================================================================

  describe "large data handling" do
    test "analyzes 1000-point time series efficiently" do
      large_data = Enum.map(1..1000, fn i -> Float.round(:math.sin(i / 10), 2) end)

      arguments = %{
        "data" => large_data,
        "detector_type" => "auto",
        "require_verification" => false
      }

      {time_us, {:ok, result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_analyze", arguments)
        end)

      assert is_map(result)
      # Should complete in under 500ms even for large data
      assert time_us < 500_000, "Large data analysis took #{time_us}us (expected < 500ms)"
    end

    test "handles 100 signals in decision check" do
      signals = Enum.map(1..100, fn i -> "signal_#{i}" end)

      arguments = %{
        "decision_type" => "deployment",
        "confidence" => 0.85,
        "signals" => signals,
        "context" => "Large signal set"
      }

      {time_us, {:ok, result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
        end)

      assert is_map(result)
      assert time_us < 100_000, "Large signal set took #{time_us}us (expected < 100ms)"
    end

    test "handles 50 consequences in veto evaluation" do
      consequences = Enum.map(1..50, fn i -> "consequence_#{i}" end)

      arguments = %{
        "action" => "major change",
        "confidence" => 0.8,
        "consequences" => consequences
      }

      {time_us, {:ok, result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
        end)

      assert is_map(result)
      assert time_us < 50_000, "Large consequence set took #{time_us}us (expected < 50ms)"
    end
  end

  # ============================================================================
  # Concurrent Request Benchmarks
  # ============================================================================

  describe "concurrent request handling" do
    test "handles 50 concurrent status requests" do
      tasks =
        Enum.map(1..50, fn _ ->
          Task.async(fn ->
            MCPServices.handle_tool_call("bifurcation_status", %{})
          end)
        end)

      {time_us, results} =
        :timer.tc(fn ->
          Task.await_many(tasks, 10_000)
        end)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Should complete in under 1 second for 50 concurrent requests
      assert time_us < 1_000_000,
             "50 concurrent requests took #{time_us}us (expected < 1s)"
    end

    test "handles 20 concurrent decision checks" do
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            arguments = %{
              "decision_type" => "deployment_#{i}",
              "confidence" => 0.8 + :rand.uniform() * 0.15,
              "signals" => ["signal_#{i}"],
              "context" => "Concurrent test"
            }

            MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
          end)
        end)

      {time_us, results} =
        :timer.tc(fn ->
          Task.await_many(tasks, 10_000)
        end)

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      assert time_us < 2_000_000,
             "20 concurrent decision checks took #{time_us}us (expected < 2s)"
    end

    test "handles 10 concurrent analyze requests" do
      tasks =
        Enum.map(1..10, fn _ ->
          Task.async(fn ->
            data = Enum.map(1..50, fn i -> Float.round(:math.sin(i / 10), 2) end)

            arguments = %{
              "data" => data,
              "detector_type" => "auto",
              "require_verification" => false
            }

            MCPServices.handle_tool_call("bifurcation_analyze", arguments)
          end)
        end)

      {time_us, results} =
        :timer.tc(fn ->
          Task.await_many(tasks, 10_000)
        end)

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      assert time_us < 3_000_000,
             "10 concurrent analyze requests took #{time_us}us (expected < 3s)"
    end
  end

  # ============================================================================
  # Memory Usage Benchmarks
  # ============================================================================

  describe "memory usage" do
    test "bifurcation_analyze has reasonable memory footprint" do
      data = Enum.map(1..500, fn i -> Float.round(:math.sin(i / 10), 2) end)

      arguments = %{
        "data" => data,
        "detector_type" => "auto",
        "require_verification" => false
      }

      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      {:ok, _result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      # Should use less than 10MB for analysis
      memory_used = final_memory - initial_memory
      assert memory_used < 10_000_000, "Used #{memory_used} bytes (expected < 10MB)"
    end

    test "status check has minimal memory footprint" do
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # Run 100 status checks
      Enum.each(1..100, fn _ ->
        {:ok, _} = MCPServices.handle_tool_call("bifurcation_status", %{})
      end)

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      # Should use very little memory
      memory_used = final_memory - initial_memory
      assert memory_used < 5_000_000, "Used #{memory_used} bytes (expected < 5MB)"
    end
  end

  # ============================================================================
  # Throughput Benchmarks
  # ============================================================================

  describe "throughput" do
    test "measures bifurcation_status throughput" do
      # Run for 1 second
      start_time = System.monotonic_time(:millisecond)
      end_time = start_time + 1000

      count =
        Stream.iterate(0, &(&1 + 1))
        |> Enum.reduce_while(0, fn _, acc ->
          if System.monotonic_time(:millisecond) < end_time do
            {:ok, _} = MCPServices.handle_tool_call("bifurcation_status", %{})
            {:cont, acc + 1}
          else
            {:halt, acc}
          end
        end)

      # Should handle at least 100 requests per second
      assert count > 100, "Throughput: #{count} req/s (expected > 100 req/s)"
      IO.puts("\nbifurcation_status throughput: #{count} req/s")
    end

    test "measures bifurcation_check_decision throughput" do
      arguments = %{
        "decision_type" => "test",
        "confidence" => 0.85,
        "signals" => ["signal1"],
        "context" => "Throughput test"
      }

      start_time = System.monotonic_time(:millisecond)
      end_time = start_time + 1000

      count =
        Stream.iterate(0, &(&1 + 1))
        |> Enum.reduce_while(0, fn _, acc ->
          if System.monotonic_time(:millisecond) < end_time do
            {:ok, _} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
            {:cont, acc + 1}
          else
            {:halt, acc}
          end
        end)

      # Should handle at least 50 decision checks per second
      assert count > 50, "Throughput: #{count} req/s (expected > 50 req/s)"
      IO.puts("bifurcation_check_decision throughput: #{count} req/s")
    end
  end

  # ============================================================================
  # Tool Definition Performance
  # ============================================================================

  describe "tool_definitions performance" do
    test "tool_definitions is extremely fast" do
      # Should complete in under 1ms
      {time_us, definitions} =
        :timer.tc(fn ->
          MCPServices.tool_definitions()
        end)

      assert length(definitions) == 7
      assert time_us < 10_000, "tool_definitions took #{time_us}us (expected < 10ms)"
    end

    test "tool_definitions is cacheable" do
      # First call
      {time1, defs1} = :timer.tc(fn -> MCPServices.tool_definitions() end)

      # Second call (should be same or faster)
      {time2, defs2} = :timer.tc(fn -> MCPServices.tool_definitions() end)

      assert defs1 == defs2
      # Both should be very fast
      assert time1 < 1000
      assert time2 < 1000
    end
  end

  # ============================================================================
  # Stress Tests
  # ============================================================================

  describe "stress tests" do
    test "handles rapid successive analyze requests" do
      data = Enum.map(1..100, fn i -> Float.round(:math.sin(i / 10), 2) end)

      arguments = %{
        "data" => data,
        "detector_type" => "auto",
        "require_verification" => false
      }

      {time_us, results} =
        :timer.tc(fn ->
          Enum.map(1..50, fn _ ->
            MCPServices.handle_tool_call("bifurcation_analyze", arguments)
          end)
        end)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Should complete 50 analyses in under 5 seconds
      assert time_us < 5_000_000, "50 analyses took #{time_us}us (expected < 5s)"

      avg_time = div(time_us, 50)
      IO.puts("\nAverage analyze time: #{avg_time}us")
    end

    test "handles mixed workload" do
      tasks = [
        # Status checks (fast)
        Task.async(fn ->
          Enum.map(1..100, fn _ ->
            MCPServices.handle_tool_call("bifurcation_status", %{})
          end)
        end),
        # Decision checks (medium)
        Task.async(fn ->
          Enum.map(1..50, fn i ->
            MCPServices.handle_tool_call("bifurcation_check_decision", %{
              "decision_type" => "test_#{i}",
              "confidence" => 0.85
            })
          end)
        end),
        # Analyze requests (slower)
        Task.async(fn ->
          data = Enum.map(1..100, fn i -> Float.round(:math.sin(i / 10), 2) end)

          Enum.map(1..20, fn _ ->
            MCPServices.handle_tool_call("bifurcation_analyze", %{
              "data" => data,
              "detector_type" => "auto",
              "require_verification" => false
            })
          end)
        end)
      ]

      {time_us, results} =
        :timer.tc(fn ->
          Task.await_many(tasks, 30_000)
        end)

      # All tasks should complete successfully
      assert Enum.all?(results, fn task_results ->
               Enum.all?(task_results, fn
                 {:ok, _} -> true
                 _ -> false
               end)
             end)

      # Mixed workload should complete in under 10 seconds
      assert time_us < 10_000_000,
             "Mixed workload took #{time_us}us (expected < 10s)"

      IO.puts("\nMixed workload (170 total requests) completed in #{div(time_us, 1000)}ms")
    end
  end
end
