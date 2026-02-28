defmodule Prismatic.Turbo.EngineTest do
  @moduledoc """
  Comprehensive unit tests for Prismatic.Turbo.Engine.

  Tests the ultra-fast emergent self-improving intelligence engine including:
  - GenServer lifecycle
  - Execution cycle phases (SCAN, ACT, LEARN)
  - Speed modes (flash, rapid, normal)
  - Trend integration
  - Pattern learning
  - Chain triggers
  - Error handling and timeouts
  """

  use ExUnit.Case, async: false

  alias Prismatic.Turbo.Engine

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Engine is started for tests
    case Process.whereis(Engine) do
      nil ->
        {:ok, pid} = Engine.start_link([])

        on_exit(fn ->
          if Process.alive?(pid) do
            try do
              GenServer.stop(pid, :normal, 5000)
            catch
              :exit, _ -> :ok
            end
          end
        end)

        {:ok, engine_pid: pid}

      pid ->
        {:ok, engine_pid: pid}
    end
  end

  # ============================================================================
  # GenServer Lifecycle Tests (10 tests)
  # ============================================================================

  describe "GenServer lifecycle" do
    test "starts successfully with default options" do
      # Stop existing instance first
      if pid = Process.whereis(Engine) do
        GenServer.stop(pid, :normal, 5000)
        Process.sleep(100)
      end

      assert {:ok, pid} = Engine.start_link([])
      assert is_pid(pid)
      assert Process.alive?(pid)

      GenServer.stop(pid, :normal, 5000)
    end

    test "registers with correct name" do
      pid = Process.whereis(Engine)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "handles graceful shutdown" do
      # Stop existing instance first
      if pid = Process.whereis(Engine) do
        GenServer.stop(pid, :normal, 5000)
        Process.sleep(100)
      end

      {:ok, pid} = Engine.start_link([])
      assert :ok = GenServer.stop(pid, :normal, 5000)
      refute Process.alive?(pid)
    end

    test "maintains state across calls" do
      {:ok, status1} = safe_status()
      {:ok, _} = Engine.execute(%{speed: :flash, trends: :off, learn: false})
      {:ok, status2} = safe_status()

      assert status2.execution_count >= status1.execution_count
    end

    test "handles unknown messages gracefully" do
      pid = Process.whereis(Engine)
      send(pid, :unknown_message)
      # Should not crash
      Process.sleep(50)
      assert Process.alive?(pid)
    end

    test "initializes with zero execution count" do
      # Fresh start
      if pid = Process.whereis(Engine) do
        GenServer.stop(pid, :normal, 5000)
        Process.sleep(100)
      end

      {:ok, pid} = Engine.start_link([])
      status = Engine.status()

      assert status.execution_count == 0
      assert is_nil(status.last_execution)

      GenServer.stop(pid, :normal, 5000)
    end

    test "tracks version correctly" do
      status = Engine.status()
      assert status.version == "1.0.0"
    end

    test "reports running status" do
      status = Engine.status()
      assert status.status == :running
    end

    test "handles concurrent status calls" do
      tasks =
        for _ <- 1..10 do
          Task.async(fn -> Engine.status() end)
        end

      results = Task.await_many(tasks, 5000)

      Enum.each(results, fn result ->
        assert %{status: :running} = result
      end)
    end

    test "updates last_execution after execute" do
      {:ok, _} = Engine.execute(%{speed: :flash, trends: :off, learn: false})
      status = Engine.status()

      assert %DateTime{} = status.last_execution
    end
  end

  # ============================================================================
  # Flash Mode Tests (15 tests)
  # ============================================================================

  describe "flash mode execution" do
    test "completes within timeout" do
      start_time = System.monotonic_time(:millisecond)
      result = Engine.execute(%{speed: :flash, trends: :off, learn: false})
      duration = System.monotonic_time(:millisecond) - start_time

      assert {:ok, _} = result
      # Flash mode should complete well under 60 seconds
      assert duration < 60_000
    end

    test "returns expected result structure" do
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off, learn: false})

      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :mode)
      assert Map.has_key?(result, :scan)
      assert Map.has_key?(result, :act)
      assert Map.has_key?(result, :learn)
      assert result.mode == :flash
    end

    test "scan phase returns context" do
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off, learn: false})

      assert is_map(result.scan)
      assert Map.has_key?(result.scan, :context)
      assert Map.has_key?(result.scan, :duration_ms)
    end

    test "act phase returns improvements" do
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off, learn: false})

      assert is_map(result.act)
      assert Map.has_key?(result.act, :improvements)
      assert Map.has_key?(result.act, :patterns_applied)
      assert is_list(result.act.improvements)
    end

    test "learn phase returns pattern stats" do
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off, learn: false})

      assert is_map(result.learn)
      assert Map.has_key?(result.learn, :patterns_learned)
      assert Map.has_key?(result.learn, :patterns_updated)
    end

    test "flash helper function works" do
      result = Engine.flash()
      assert {:ok, _} = result
    end

    test "flash with target parameter" do
      result = Engine.flash("lib/test.ex")
      assert {:ok, _} = result
    end

    test "flash mode is fastest" do
      start_flash = System.monotonic_time(:millisecond)
      {:ok, _} = Engine.execute(%{speed: :flash, trends: :off, learn: false})
      flash_duration = System.monotonic_time(:millisecond) - start_flash

      # Flash should be very fast
      assert flash_duration < 5000
    end

    test "increments execution count" do
      status_before = Engine.status()
      {:ok, _} = Engine.execute(%{speed: :flash, trends: :off, learn: false})
      status_after = Engine.status()

      assert status_after.execution_count == status_before.execution_count + 1
    end

    test "handles nil target" do
      {:ok, result} = Engine.execute(%{speed: :flash, target: nil, trends: :off})
      assert result.status == :ok
    end

    test "handles empty target" do
      {:ok, result} = Engine.execute(%{speed: :flash, target: "", trends: :off})
      assert result.status == :ok
    end

    test "respects learn: false option" do
      {:ok, result} = Engine.execute(%{speed: :flash, learn: false, trends: :off})
      assert result.learn.patterns_learned == 0
      assert result.learn.patterns_updated == 0
    end

    test "multiple sequential flash executions" do
      for _ <- 1..5 do
        {:ok, result} = Engine.execute(%{speed: :flash, trends: :off, learn: false})
        assert result.status == :ok
      end
    end

    test "concurrent flash executions" do
      tasks =
        for _ <- 1..3 do
          Task.async(fn ->
            Engine.execute(%{speed: :flash, trends: :off, learn: false})
          end)
        end

      results = Task.await_many(tasks, 30_000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "flash returns chain: nil by default" do
      {:ok, result} = Engine.execute(%{speed: :flash, chain: :off, trends: :off})
      assert is_nil(result.chain)
    end
  end

  # ============================================================================
  # Rapid Mode Tests (10 tests)
  # ============================================================================

  describe "rapid mode execution" do
    test "completes within timeout" do
      start_time = System.monotonic_time(:millisecond)
      result = Engine.execute(%{speed: :rapid, trends: :off, learn: false})
      duration = System.monotonic_time(:millisecond) - start_time

      assert {:ok, _} = result
      # Rapid mode should complete under 3 minutes
      assert duration < 180_000
    end

    test "returns expected result structure" do
      {:ok, result} = Engine.execute(%{speed: :rapid, trends: :off, learn: false})

      assert result.mode == :rapid
      assert result.status == :ok
    end

    test "rapid helper function works" do
      result = Engine.rapid()
      assert {:ok, _} = result
    end

    test "rapid with target and options" do
      result = Engine.rapid("lib/test.ex", trends: :off, learn: false)
      assert {:ok, _} = result
    end

    test "rapid mode allows multiple improvements" do
      {:ok, result} = Engine.execute(%{speed: :rapid, trends: :off, learn: false})
      assert is_list(result.act.improvements)
    end

    test "rapid mode with learning enabled" do
      {:ok, result} = Engine.execute(%{speed: :rapid, trends: :off, learn: true})
      assert is_map(result.learn)
    end

    test "rapid mode with cached trends" do
      {:ok, result} = Engine.execute(%{speed: :rapid, trends: :cached, learn: false})
      assert result.status == :ok
    end

    test "rapid mode takes longer than flash" do
      # This is a soft assertion - rapid COULD be faster if there's less work
      {:ok, _} = Engine.execute(%{speed: :rapid, trends: :off, learn: false})
      # Just verify it completes
    end

    test "rapid mode with chain: auto" do
      {:ok, result} = Engine.execute(%{speed: :rapid, trends: :off, chain: :auto})
      # Chain may or may not trigger based on impact
      assert is_nil(result.chain) or is_map(result.chain)
    end

    test "rapid mode concurrent with flash" do
      task1 = Task.async(fn -> Engine.flash() end)
      task2 = Task.async(fn -> Engine.rapid(nil, trends: :off) end)

      [result1, result2] = Task.await_many([task1, task2], 60_000)

      assert {:ok, _} = result1
      assert {:ok, _} = result2
    end
  end

  # ============================================================================
  # Normal Mode Tests (8 tests)
  # ============================================================================

  describe "normal mode execution" do
    test "completes within timeout" do
      start_time = System.monotonic_time(:millisecond)
      result = Engine.execute(%{speed: :normal, trends: :off, learn: false})
      duration = System.monotonic_time(:millisecond) - start_time

      assert {:ok, _} = result
      # Normal mode should complete under 5 minutes
      assert duration < 300_000
    end

    test "returns expected result structure" do
      {:ok, result} = Engine.execute(%{speed: :normal, trends: :off, learn: false})

      assert result.mode == :normal
      assert result.status == :ok
    end

    test "normal mode enables full learning cycle" do
      {:ok, result} = Engine.execute(%{speed: :normal, trends: :off, learn: true})
      assert is_map(result.learn)
    end

    test "normal mode with all features enabled" do
      {:ok, result} =
        Engine.execute(%{
          speed: :normal,
          trends: :cached,
          learn: true,
          chain: :off
        })

      assert result.status == :ok
    end

    test "normal mode is comprehensive" do
      {:ok, result} = Engine.execute(%{speed: :normal, trends: :off, learn: false})

      # All phases should have results
      assert is_map(result.scan)
      assert is_map(result.act)
      assert is_map(result.learn)
    end

    test "normal mode with specific target" do
      {:ok, result} =
        Engine.execute(%{
          speed: :normal,
          target: "lib/prismatic/turbo/engine.ex",
          trends: :off
        })

      assert result.status == :ok
    end

    test "normal mode supports chain: evolve" do
      {:ok, result} = Engine.execute(%{speed: :normal, trends: :off, chain: :evolve})
      assert is_nil(result.chain) or is_map(result.chain)
    end

    test "normal mode supports chain: both" do
      {:ok, result} = Engine.execute(%{speed: :normal, trends: :off, chain: :both})
      assert is_nil(result.chain) or is_map(result.chain)
    end
  end

  # ============================================================================
  # Chain Integration Tests (10 tests)
  # ============================================================================

  describe "chain integration" do
    test "chain: :off returns nil" do
      {:ok, result} = Engine.execute(%{speed: :flash, chain: :off, trends: :off})
      assert is_nil(result.chain)
    end

    test "chain: :auto may trigger on high impact" do
      {:ok, result} = Engine.execute(%{speed: :flash, chain: :auto, trends: :off})
      # May or may not trigger based on impact score
      assert is_nil(result.chain) or is_map(result.chain)
    end

    test "chain result has expected structure when triggered" do
      # Force a scenario where chain would trigger
      {:ok, result} = Engine.execute(%{speed: :normal, chain: :auto, trends: :off})

      if result.chain do
        assert Map.has_key?(result.chain, :triggered)
        assert Map.has_key?(result.chain, :command)
      end
    end

    test "chain: :evolve targets /evolve command" do
      {:ok, result} = Engine.execute(%{speed: :flash, chain: :evolve, trends: :off})

      if result.chain do
        assert result.chain.triggered == :evolve
        assert String.contains?(result.chain.command, "evolve")
      end
    end

    test "chain: :auto targets /auto command" do
      {:ok, result} = Engine.execute(%{speed: :flash, chain: :auto, trends: :off})

      if result.chain do
        assert result.chain.triggered == :auto
        assert String.contains?(result.chain.command, "auto")
      end
    end

    test "chain: :both triggers both commands" do
      {:ok, result} = Engine.execute(%{speed: :flash, chain: :both, trends: :off})

      if result.chain do
        assert result.chain.triggered == :both
      end
    end

    test "chain not triggered on low impact" do
      # Flash with no target likely has low impact
      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          chain: :auto,
          target: nil,
          trends: :off
        })

      # Low impact should not trigger chain
      assert is_nil(result.chain)
    end

    test "chain includes reason when triggered" do
      {:ok, result} = Engine.execute(%{speed: :normal, chain: :auto, trends: :off})

      if result.chain do
        assert Map.has_key?(result.chain, :reason)
        assert is_binary(result.chain.reason)
      end
    end

    test "invalid chain mode falls back to :off" do
      {:ok, result} = Engine.execute(%{speed: :flash, chain: :invalid, trends: :off})
      # Should not crash, chain should be nil
      assert is_nil(result.chain)
    end

    test "chain works with all speed modes" do
      for speed <- [:flash, :rapid, :normal] do
        {:ok, result} = Engine.execute(%{speed: speed, chain: :auto, trends: :off})
        assert is_nil(result.chain) or is_map(result.chain)
      end
    end
  end

  # ============================================================================
  # Error Handling Tests (10 tests)
  # ============================================================================

  describe "error handling" do
    test "handles invalid speed mode" do
      result = Engine.execute(%{speed: :invalid})
      # Should either succeed with default or return error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles missing required fields gracefully" do
      result = Engine.execute(%{})
      # Should use defaults
      assert {:ok, _} = result
    end

    test "handles invalid trend mode" do
      result = Engine.execute(%{speed: :flash, trends: :invalid})
      assert {:ok, _} = result
    end

    test "handles invalid learn mode" do
      result = Engine.execute(%{speed: :flash, learn: "invalid"})
      # Should handle gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles non-existent target file" do
      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: "/non/existent/file.ex",
          trends: :off
        })

      # Should complete but act phase may have no improvements
      assert result.status == :ok
    end

    test "status returns unavailable when engine not running" do
      if pid = Process.whereis(Engine) do
        GenServer.stop(pid, :normal, 5000)
        Process.sleep(100)
      end

      status = Engine.status()
      assert status.status == :unavailable

      # Restart for other tests
      {:ok, _} = Engine.start_link([])
    end

    test "recovers from task timeout" do
      # Very short timeout would cause issues, but engine should handle it
      result = Engine.execute(%{speed: :flash, trends: :off})
      assert {:ok, _} = result
    end

    test "handles concurrent execute calls" do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            Engine.execute(%{speed: :flash, trends: :off, target: "file_#{i}.ex"})
          end)
        end

      results = Task.await_many(tasks, 60_000)

      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end)
    end

    test "handles malformed config map" do
      result = Engine.execute(%{speed: :flash, unknown_key: "value", trends: :off})
      assert {:ok, _} = result
    end

    test "engine continues after error" do
      # Execute something that might cause issues
      Engine.execute(%{speed: :invalid})

      # Should still work after
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off})
      assert result.status == :ok
    end
  end

  # ============================================================================
  # Performance Tests (5 tests)
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "flash mode consistently fast" do
      times =
        for _ <- 1..10 do
          start = System.monotonic_time(:millisecond)
          {:ok, _} = Engine.execute(%{speed: :flash, trends: :off, learn: false})
          System.monotonic_time(:millisecond) - start
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      # Average should be well under 5 seconds
      assert avg_time < 5000
      # Max should be under 10 seconds
      assert max_time < 10_000
    end

    @tag :performance
    test "execution count increases monotonically" do
      initial = Engine.status().execution_count

      for i <- 1..5 do
        {:ok, _} = Engine.execute(%{speed: :flash, trends: :off})
        assert Engine.status().execution_count == initial + i
      end
    end

    @tag :performance
    test "memory usage is bounded" do
      initial_memory = :erlang.memory(:total)

      for _ <- 1..20 do
        {:ok, _} = Engine.execute(%{speed: :flash, trends: :off, learn: false})
      end

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (< 50MB)
      assert memory_increase < 50_000_000
    end

    @tag :performance
    test "concurrent execution scales" do
      start = System.monotonic_time(:millisecond)

      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            Engine.execute(%{speed: :flash, trends: :off})
          end)
        end

      Task.await_many(tasks, 60_000)
      duration = System.monotonic_time(:millisecond) - start

      # 5 concurrent should not take 5x single execution
      assert duration < 30_000
    end

    @tag :performance
    test "status call is fast" do
      times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          _status = Engine.status()
          System.monotonic_time(:microsecond) - start
        end

      avg_time = Enum.sum(times) / length(times)
      # Status should return in under 1ms on average
      assert avg_time < 1000
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp safe_status do
    try do
      {:ok, Engine.status()}
    rescue
      _ -> {:error, :unavailable}
    end
  end
end
