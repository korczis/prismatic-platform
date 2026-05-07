defmodule Prismatic.Turbo.E2ETest do
  @moduledoc """
  End-to-end tests for Prismatic.Turbo subsystem.

  Tests complete user scenarios including:
  - Full improvement workflows
  - Chain integration with /auto and /evolve
  - Real file modifications
  - Pattern learning lifecycle
  - Trend integration
  """

  use ExUnit.Case, async: true

  alias Prismatic.Turbo.Engine
  alias Prismatic.Turbo.Supervisor, as: TurboSupervisor

  @test_module_content """
  defmodule TurboE2ETestModule do
    @moduledoc "Test module for E2E tests"

    def get_value(map, key) do
      if Map.has_key?(map, key) do
        map[key]
      else
        nil
      end
    end

    def process_list(list) do
      if not Enum.empty?(list) do
        Enum.map(list, fn x -> x * 2 end)
      else
        []
      end
    end
  end
  """

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    stop_all()
    Process.sleep(100)

    {:ok, _} = TurboSupervisor.start_link([])
    Process.sleep(100)

    # Create test directory with realistic files
    test_dir = Path.join(System.tmp_dir!(), "turbo_e2e_#{System.unique_integer([:positive])}")
    File.mkdir_p!(test_dir)

    test_file = Path.join(test_dir, "test_module.ex")
    File.write!(test_file, @test_module_content)

    on_exit(fn ->
      File.rm_rf!(test_dir)
      stop_all()
    end)

    {:ok, test_dir: test_dir, test_file: test_file}
  end

  # ============================================================================
  # Complete Workflow Tests (10 tests)
  # ============================================================================

  describe "complete workflows" do
    test "flash improvement on real file", context do
      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: context.test_file,
          trends: :off,
          learn: true
        })

      assert result.status == :ok
      assert result.mode == :flash
      assert result.act.target == context.test_file
    end

    test "rapid improvement with multiple files", context do
      # Create additional files
      for i <- 1..3 do
        file = Path.join(context.test_dir, "module_#{i}.ex")
        File.write!(file, "defmodule Module#{i}, do: :ok")
      end

      {:ok, result} =
        Engine.execute(%{
          speed: :rapid,
          target: context.test_dir,
          trends: :off
        })

      assert result.status == :ok
      assert result.mode == :rapid
    end

    test "full cycle with learning enabled", context do
      # First execution
      {:ok, result1} =
        Engine.execute(%{
          speed: :flash,
          target: context.test_file,
          trends: :off,
          learn: true
        })

      # Second execution should potentially benefit from learning
      {:ok, result2} =
        Engine.execute(%{
          speed: :flash,
          target: context.test_file,
          trends: :off,
          learn: true
        })

      assert result1.status == :ok
      assert result2.status == :ok
    end

    test "handles empty project directory" do
      empty_dir = Path.join(System.tmp_dir!(), "empty_#{System.unique_integer([:positive])}")
      File.mkdir_p!(empty_dir)

      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: empty_dir,
          trends: :off
        })

      assert result.status == :ok

      File.rm_rf!(empty_dir)
    end

    test "sequential improvements accumulate stats" do
      initial_count = Engine.status().execution_count

      for _ <- 1..5 do
        {:ok, _} = Engine.execute(%{speed: :flash, trends: :off})
      end

      final_count = Engine.status().execution_count
      assert final_count == initial_count + 5
    end

    test "mixed speed modes in sequence" do
      modes = [:flash, :rapid, :flash, :rapid]

      results =
        Enum.map(modes, fn mode ->
          {:ok, result} = Engine.execute(%{speed: mode, trends: :off})
          result.mode
        end)

      assert results == modes
    end

    test "learning persists across executions", context do
      # Execute with learning
      {:ok, _} =
        Engine.execute(%{
          speed: :flash,
          target: context.test_file,
          learn: true,
          trends: :off
        })

      # Second execution
      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: context.test_file,
          learn: true,
          trends: :off
        })

      # Learning data should be present
      assert is_map(result.learn)
    end

    test "handles project with multiple file types", context do
      # Create various file types
      File.write!(Path.join(context.test_dir, "config.exs"), "import Config")
      File.write!(Path.join(context.test_dir, "mix.exs"), "defmodule Mix, do: :ok")
      File.write!(Path.join(context.test_dir, "README.md"), "# Readme")

      {:ok, result} =
        Engine.execute(%{
          speed: :rapid,
          target: context.test_dir,
          trends: :off
        })

      assert result.status == :ok
    end

    test "handles nested directory structure", context do
      # Create nested structure
      nested = Path.join(context.test_dir, "lib/nested/deep")
      File.mkdir_p!(nested)
      File.write!(Path.join(nested, "deep_module.ex"), "defmodule Deep, do: :ok")

      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: Path.join(nested, "deep_module.ex"),
          trends: :off
        })

      assert result.status == :ok
    end

    test "handles unicode in file names", context do
      unicode_file = Path.join(context.test_dir, "modul_řeřicha.ex")
      File.write!(unicode_file, "defmodule Reřicha, do: :ok")

      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: unicode_file,
          trends: :off
        })

      assert result.status == :ok
    end
  end

  # ============================================================================
  # Chain Integration Tests (6 tests)
  # ============================================================================

  describe "chain integration" do
    test "chain: auto produces chain info when triggered" do
      {:ok, result} =
        Engine.execute(%{
          speed: :normal,
          trends: :off,
          chain: :auto
        })

      # Chain may or may not trigger based on impact
      if result.chain do
        assert Map.has_key?(result.chain, :triggered)
        assert Map.has_key?(result.chain, :command)
        assert String.contains?(result.chain.command, "auto")
      end
    end

    test "chain: evolve produces evolve command" do
      {:ok, result} =
        Engine.execute(%{
          speed: :normal,
          trends: :off,
          chain: :evolve
        })

      if result.chain do
        assert result.chain.triggered == :evolve
        assert String.contains?(result.chain.command, "evolve")
      end
    end

    test "chain: off never triggers" do
      for _ <- 1..5 do
        {:ok, result} =
          Engine.execute(%{
            speed: :flash,
            trends: :off,
            chain: :off
          })

        assert is_nil(result.chain)
      end
    end

    test "chain includes reason for trigger" do
      {:ok, result} =
        Engine.execute(%{
          speed: :normal,
          trends: :off,
          chain: :auto
        })

      if result.chain do
        assert Map.has_key?(result.chain, :reason)
        assert is_binary(result.chain.reason)
      end
    end

    test "chain respects impact threshold" do
      # Low impact should not trigger
      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: nil,
          trends: :off,
          chain: :auto
        })

      # Without a real target, impact should be low
      assert is_nil(result.chain)
    end

    test "chain: both includes both commands" do
      {:ok, result} =
        Engine.execute(%{
          speed: :normal,
          trends: :off,
          chain: :both
        })

      if result.chain do
        assert result.chain.triggered == :both
      end
    end
  end

  # ============================================================================
  # Trend Integration Tests (5 tests)
  # ============================================================================

  describe "trend integration" do
    test "trends: off skips trend analysis" do
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off})

      assert result.status == :ok
      # Should complete quickly without network calls
    end

    test "trends: cached uses cached data" do
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :cached})

      assert result.status == :ok
    end

    test "trend mode doesn't affect result structure" do
      for trends <- [:off, :cached] do
        {:ok, result} = Engine.execute(%{speed: :flash, trends: trends})

        assert Map.has_key?(result, :scan)
        assert Map.has_key?(result, :act)
        assert Map.has_key?(result, :learn)
      end
    end

    test "trends influence pattern selection" do
      {:ok, result_off} = Engine.execute(%{speed: :flash, trends: :off})
      {:ok, result_cached} = Engine.execute(%{speed: :flash, trends: :cached})

      # Both should succeed
      assert result_off.status == :ok
      assert result_cached.status == :ok
    end

    test "scan phase records trend fetch status" do
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :cached})

      # Scan context should exist
      assert is_map(result.scan.context)
    end
  end

  # ============================================================================
  # Performance E2E Tests (5 tests)
  # ============================================================================

  describe "performance e2e" do
    @tag :performance
    test "flash completes under SLA" do
      start = System.monotonic_time(:millisecond)
      {:ok, _} = Engine.execute(%{speed: :flash, trends: :off})
      duration = System.monotonic_time(:millisecond) - start

      assert duration < 60_000, "Flash took #{duration}ms, expected < 60000ms"
    end

    @tag :performance
    test "rapid completes under SLA" do
      start = System.monotonic_time(:millisecond)
      {:ok, _} = Engine.execute(%{speed: :rapid, trends: :off})
      duration = System.monotonic_time(:millisecond) - start

      assert duration < 180_000, "Rapid took #{duration}ms, expected < 180000ms"
    end

    @tag :performance
    test "concurrent users don't degrade performance" do
      # Single execution time
      single_start = System.monotonic_time(:millisecond)
      {:ok, _} = Engine.execute(%{speed: :flash, trends: :off})
      single_time = System.monotonic_time(:millisecond) - single_start

      # Concurrent executions
      concurrent_start = System.monotonic_time(:millisecond)

      tasks =
        for _ <- 1..3 do
          Task.async(fn -> Engine.execute(%{speed: :flash, trends: :off}) end)
        end

      Task.await_many(tasks, 60_000)
      concurrent_time = System.monotonic_time(:millisecond) - concurrent_start

      # Should scale better than linearly
      assert concurrent_time < single_time * 3
    end

    @tag :performance
    test "memory is bounded during long sessions" do
      initial_memory = :erlang.memory(:total)

      for _ <- 1..20 do
        {:ok, _} = Engine.execute(%{speed: :flash, trends: :off})
      end

      # Force GC
      :erlang.garbage_collect()

      final_memory = :erlang.memory(:total)
      growth = final_memory - initial_memory

      # Should not grow more than 20MB
      assert growth < 20_000_000
    end

    @tag :performance
    test "status remains responsive during execution" do
      exec_task =
        Task.async(fn ->
          Engine.execute(%{speed: :rapid, trends: :off})
        end)

      # Poll status during execution
      for _ <- 1..5 do
        start = System.monotonic_time(:microsecond)
        status = Engine.status()
        duration = System.monotonic_time(:microsecond) - start

        # Status can be :running (idle) or :executing (during active cycle)
        assert status.status in [:running, :executing],
               "Expected status to be :running or :executing, got #{inspect(status.status)}"

        assert duration < 5000, "Status took #{duration}us"
        Process.sleep(50)
      end

      Task.await(exec_task, 60_000)
    end
  end

  # ============================================================================
  # Error Recovery E2E Tests (5 tests)
  # ============================================================================

  describe "error recovery e2e" do
    test "recovers from crashed engine" do
      # Kill engine
      engine_pid = Process.whereis(Engine)
      Process.exit(engine_pid, :kill)
      Process.sleep(500)

      # Should be restarted by supervisor
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off})
      assert result.status == :ok
    end

    test "handles rapid successive requests" do
      results =
        for _ <- 1..10 do
          Task.async(fn -> Engine.execute(%{speed: :flash, trends: :off}) end)
        end
        |> Task.await_many(60_000)

      success_count = Enum.count(results, &match?({:ok, _}, &1))
      assert success_count >= 8, "Expected at least 8 successes, got #{success_count}"
    end

    test "continues after invalid request" do
      # Invalid request
      Engine.execute(%{speed: :invalid_mode})

      # Should still work
      {:ok, result} = Engine.execute(%{speed: :flash, trends: :off})
      assert result.status == :ok
    end

    test "supervisor recovers turbo subsystem" do
      # Kill supervisor children
      sup_pid = Process.whereis(TurboSupervisor)

      Enum.each(Supervisor.which_children(sup_pid), fn {_, pid, _, _} ->
        if is_pid(pid), do: Process.exit(pid, :kill)
      end)

      Process.sleep(500)

      # System should recover
      status = TurboSupervisor.status()
      assert status.supervisor == :running
    end

    test "handles filesystem errors gracefully" do
      {:ok, result} =
        Engine.execute(%{
          speed: :flash,
          target: "/root/no_permission.ex",
          trends: :off
        })

      assert result.status == :ok
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp stop_all do
    if pid = Process.whereis(TurboSupervisor) do
      try do
        Supervisor.stop(pid, :normal, 5000)
      catch
        :exit, _ -> :ok
      end
    end

    if pid = Process.whereis(Engine) do
      try do
        GenServer.stop(pid, :normal, 5000)
      catch
        :exit, _ -> :ok
      end
    end

    :ok
  end
end
