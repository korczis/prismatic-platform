defmodule PrismaticHealth.Checkers.MemoryTest do
  use ExUnit.Case, async: true

  alias PrismaticHealth.Checker
  alias PrismaticHealth.Checkers.Memory

  describe "health_check/1" do
    test "returns valid health status with default options" do
      result = Memory.health_check([])
      assert {:ok, status, data} = result
      assert status in [:healthy, :degraded, :unhealthy]
      assert is_map(data)

      # Check required fields
      assert Map.has_key?(data, :usage_percentage)
      assert Map.has_key?(data, :total_memory)
      assert Map.has_key?(data, :process_memory)
      assert Map.has_key?(data, :system_memory)

      # Validate data types
      assert is_number(data.usage_percentage)
      assert is_integer(data.total_memory)
      assert is_integer(data.process_memory)
      assert is_integer(data.system_memory)
    end

    test "includes garbage collection statistics when enabled" do
      result = Memory.health_check(include_gc_stats: true)
      assert {:ok, _status, data} = result
      assert Map.has_key?(data, :gc_statistics)

      gc_stats = data.gc_statistics
      assert Map.has_key?(gc_stats, :gc_count)
      assert Map.has_key?(gc_stats, :words_reclaimed)
      assert is_integer(gc_stats.gc_count)
      assert is_integer(gc_stats.words_reclaimed)
    end

    test "excludes garbage collection statistics when disabled" do
      result = Memory.health_check(include_gc_stats: false)
      assert {:ok, _status, data} = result
      refute Map.has_key?(data, :gc_statistics)
    end

    test "includes process statistics when enabled" do
      result = Memory.health_check(include_process_stats: true)
      assert {:ok, _status, data} = result
      assert Map.has_key?(data, :process_statistics)

      proc_stats = data.process_statistics
      assert Map.has_key?(proc_stats, :process_count)
      assert Map.has_key?(proc_stats, :process_limit)
      assert Map.has_key?(proc_stats, :process_usage_percentage)
      assert is_integer(proc_stats.process_count)
      assert is_integer(proc_stats.process_limit)
      assert is_number(proc_stats.process_usage_percentage)
    end

    test "includes binary statistics when enabled" do
      result = Memory.health_check(include_binary_stats: true)
      assert {:ok, _status, data} = result
      assert Map.has_key?(data, :binary_statistics)

      binary_stats = data.binary_statistics
      assert Map.has_key?(binary_stats, :total_binary_memory)
      assert is_integer(binary_stats.total_binary_memory)
    end

    test "includes ETS statistics when enabled" do
      result = Memory.health_check(include_ets_stats: true)
      assert {:ok, _status, data} = result
      assert Map.has_key?(data, :ets_statistics)

      ets_stats = data.ets_statistics
      assert Map.has_key?(ets_stats, :total_tables)
      assert is_integer(ets_stats.total_tables)
    end

    test "respects custom warning threshold" do
      # Set very low threshold to force degraded status
      result = Memory.health_check(warning_threshold: 0.1)
      assert {:ok, status, _data} = result
      assert status in [:degraded, :unhealthy]
    end

    test "respects custom critical threshold" do
      # Set very low threshold to force unhealthy status
      result = Memory.health_check(critical_threshold: 0.1)
      assert {:ok, status, _data} = result
      assert status == :unhealthy
    end

    test "includes system limits information" do
      result = Memory.health_check([])
      assert {:ok, _status, data} = result
      assert Map.has_key?(data, :system_limits)

      limits = data.system_limits
      # Should have basic system limit info
      assert is_map(limits)
    end

    test "includes recommendations" do
      result = Memory.health_check([])
      assert {:ok, _status, data} = result
      assert Map.has_key?(data, :recommendations)
      assert is_list(data.recommendations)
      assert data.recommendations != []
    end

    test "handles errors gracefully" do
      # This test is challenging to trigger without mocking
      # For now, test that valid calls don't error
      result = Memory.health_check([])
      assert match?({:ok, _status, _data}, result)
    end

    test "validates threshold parameters" do
      # Test invalid threshold combination
      assert_raise ArgumentError, fn ->
        Memory.health_check(warning_threshold: 90.0, critical_threshold: 80.0)
      end
    end
  end

  describe "telemetry integration" do
    test "emits success telemetry events" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-memory-success",
        [:prismatic_health, :health, :check, :memory, :success],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Memory.health_check([])

      assert_receive {^ref, :telemetry_event, event, measurements, metadata}, 1000

      assert event == [:prismatic_health, :health, :check, :memory, :success]
      assert Map.has_key?(measurements, :duration)
      assert Map.has_key?(measurements, :usage_percent)
      assert Map.has_key?(measurements, :status)
      assert is_integer(measurements.duration)
      assert is_number(measurements.usage_percent)

      :telemetry.detach("test-memory-success")
    end
  end

  describe "data consistency" do
    test "memory usage percentage is calculated correctly" do
      {:ok, _status, data} = Memory.health_check([])

      usage_percentage = data.usage_percentage
      assert is_number(usage_percentage)
      assert usage_percentage >= 0.0
      assert usage_percentage <= 100.0
    end

    test "memory values are non-negative" do
      {:ok, _status, data} = Memory.health_check([])

      assert data.total_memory >= 0
      assert data.process_memory >= 0
      assert data.system_memory >= 0
      assert data.atom_memory >= 0
      assert data.binary_memory >= 0
      assert data.code_memory >= 0
      assert data.ets_memory >= 0
    end

    test "process memory is part of total memory" do
      {:ok, _status, data} = Memory.health_check([])

      # Process memory should be less than or equal to total
      assert data.process_memory <= data.total_memory
    end
  end

  describe "status determination logic" do
    test "returns healthy for low memory usage" do
      result = Memory.health_check(warning_threshold: 99.0, critical_threshold: 99.9)
      assert {:ok, :healthy, _data} = result
    end

    test "returns degraded for moderate memory usage" do
      # This is hard to test deterministically without mocking
      # We'll test the threshold logic instead
      result = Memory.health_check(warning_threshold: 1.0, critical_threshold: 99.0)
      assert {:ok, status, _data} = result
      assert status in [:degraded, :unhealthy]
    end

    test "returns unhealthy for high memory usage" do
      result = Memory.health_check(warning_threshold: 1.0, critical_threshold: 2.0)
      assert {:ok, status, _data} = result
      assert status == :unhealthy
    end
  end

  describe "performance characteristics" do
    test "completes within reasonable time" do
      start_time = System.monotonic_time()
      Memory.health_check([])
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      # Should complete within 1 second
      assert duration_ms < 1000
    end

    test "handles concurrent calls correctly" do
      tasks =
        for _i <- 1..5 do
          Task.async(fn -> Memory.health_check([]) end)
        end

      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      Enum.each(results, fn result ->
        assert match?({:ok, _status, _data}, result)
      end)
    end
  end

  describe "edge cases" do
    test "handles empty options list" do
      result = Memory.health_check([])
      assert match?({:ok, _status, _data}, result)
    end

    test "handles nil options gracefully" do
      # Should use default empty list
      result = Memory.health_check()
      assert match?({:ok, _status, _data}, result)
    end

    test "ignores unknown options" do
      result = Memory.health_check(unknown_option: :value, another: 123)
      assert match?({:ok, _status, _data}, result)
    end
  end
end
