defmodule PrismaticStorage.Telemetry.RealDataCollectorTest do
  use ExUnit.Case, async: false
  use PropCheck

  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.Telemetry.RealDataCollector

  describe "RealDataCollector GenServer" do
    test "starts successfully with default options" do
      {:ok, pid} = RealDataCollector.start_link(name: :test_real_data_collector)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts successfully with custom interval" do
      {:ok, pid} =
        RealDataCollector.start_link(name: :test_real_data_collector_custom, interval: 5_000)

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "collects snapshot successfully" do
      {:ok, pid} =
        RealDataCollector.start_link(name: :test_real_data_collector_snapshot, interval: 100)

      Process.sleep(150)
      snapshot = RealDataCollector.get_snapshot(pid)

      assert is_map(snapshot)
      assert Map.has_key?(snapshot, :timestamp)
      assert Map.has_key?(snapshot, :memory_total)
      assert Map.has_key?(snapshot, :process_count)
      assert Map.has_key?(snapshot, :active_adapters)
      assert Map.has_key?(snapshot, :ops_per_second)

      GenServer.stop(pid)
    end

    test "pause and resume collection" do
      {:ok, pid} =
        RealDataCollector.start_link(name: :test_real_data_collector_pause, interval: 100)

      # Get initial snapshot
      Process.sleep(150)
      snapshot1 = RealDataCollector.get_snapshot(pid)
      timestamp1 = snapshot1.timestamp

      # Pause collection
      send(pid, :pause_collection)
      Process.sleep(300)

      snapshot2 = RealDataCollector.get_snapshot(pid)
      timestamp2 = snapshot2.timestamp

      # Timestamp should not have changed during pause
      assert timestamp2 == timestamp1

      # Resume collection
      send(pid, :resume_collection)
      Process.sleep(300)

      snapshot3 = RealDataCollector.get_snapshot(pid)
      timestamp3 = snapshot3.timestamp

      # Timestamp should have changed after resume
      assert timestamp3 > timestamp2

      GenServer.stop(pid)
    end
  end

  describe "RealDataCollector snapshot structure" do
    property "collected snapshots always have required fields" do
      forall interval <- pos_integer() do
        constrained_interval = max(100, min(interval, 10_000))

        {:ok, pid} =
          RealDataCollector.start_link(
            name: :"test_real_data_collector_#{:erlang.unique_integer()}",
            interval: constrained_interval
          )

        Process.sleep(constrained_interval + 100)
        snapshot = RealDataCollector.get_snapshot(pid)

        result =
          is_map(snapshot) and
            Map.has_key?(snapshot, :timestamp) and
            Map.has_key?(snapshot, :memory_total) and
            Map.has_key?(snapshot, :process_count) and
            Map.has_key?(snapshot, :active_adapters) and
            Map.has_key?(snapshot, :ops_per_second)

        GenServer.stop(pid)
        result
      end
    end

    property "timestamp is always a positive integer" do
      forall _ <- integer() do
        {:ok, pid} =
          RealDataCollector.start_link(
            name: :"test_real_data_collector_timestamp_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        snapshot = RealDataCollector.get_snapshot(pid)

        timestamp = Map.get(snapshot, :timestamp, 0)

        result =
          is_integer(timestamp) and
            timestamp > 0

        GenServer.stop(pid)
        result
      end
    end

    property "memory_total is always a positive integer" do
      forall _ <- integer() do
        {:ok, pid} =
          RealDataCollector.start_link(
            name: :"test_real_data_collector_memory_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        snapshot = RealDataCollector.get_snapshot(pid)

        memory_total = Map.get(snapshot, :memory_total, 0)

        result =
          is_integer(memory_total) and
            memory_total > 0

        GenServer.stop(pid)
        result
      end
    end

    property "process_count is always a positive integer within limits" do
      forall _ <- integer() do
        {:ok, pid} =
          RealDataCollector.start_link(
            name: :"test_real_data_collector_proc_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        snapshot = RealDataCollector.get_snapshot(pid)

        process_count = Map.get(snapshot, :process_count, 0)
        process_limit = :erlang.system_info(:process_limit)

        result =
          is_integer(process_count) and
            process_count > 0 and
            process_count <= process_limit

        GenServer.stop(pid)
        result
      end
    end

    property "active_adapters is always a non-negative integer" do
      forall _ <- integer() do
        {:ok, pid} =
          RealDataCollector.start_link(
            name: :"test_real_data_collector_adapters_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        snapshot = RealDataCollector.get_snapshot(pid)

        active_adapters = Map.get(snapshot, :active_adapters, 0)

        result =
          is_integer(active_adapters) and
            active_adapters >= 0

        GenServer.stop(pid)
        result
      end
    end

    property "ops_per_second is always a non-negative number" do
      forall _ <- integer() do
        {:ok, pid} =
          RealDataCollector.start_link(
            name: :"test_real_data_collector_ops_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        snapshot = RealDataCollector.get_snapshot(pid)

        ops_per_second = Map.get(snapshot, :ops_per_second, 0.0)

        result =
          is_number(ops_per_second) and
            ops_per_second >= 0

        GenServer.stop(pid)
        result
      end
    end

    property "timestamps increase over time" do
      forall _ <- integer() do
        {:ok, pid} =
          RealDataCollector.start_link(
            name: :"test_real_data_collector_time_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(100)
        snapshot1 = RealDataCollector.get_snapshot(pid)
        timestamp1 = Map.get(snapshot1, :timestamp, 0)

        Process.sleep(150)
        snapshot2 = RealDataCollector.get_snapshot(pid)
        timestamp2 = Map.get(snapshot2, :timestamp, 0)

        Process.sleep(150)
        snapshot3 = RealDataCollector.get_snapshot(pid)
        timestamp3 = Map.get(snapshot3, :timestamp, 0)

        result = timestamp1 < timestamp2 and timestamp2 < timestamp3

        GenServer.stop(pid)
        result
      end
    end
  end

  describe "RealDataCollector telemetry events" do
    setup do
      test_pid = self()

      :telemetry.attach(
        "test-real-data-collector",
        [:prismatic_storage, :real_data, :snapshot],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-real-data-collector")
      end)

      :ok
    end

    test "emits telemetry events with correct structure" do
      {:ok, pid} =
        RealDataCollector.start_link(
          name: :test_real_data_collector_telemetry,
          interval: 100
        )

      # Wait for at least one collection cycle
      assert_receive {:telemetry_event, event, measurements, metadata}, 500

      assert event == [:prismatic_storage, :real_data, :snapshot]
      assert is_map(measurements)
      assert is_map(metadata)
      assert metadata.collector == RealDataCollector

      # Verify measurements structure (snapshot data is in measurements)
      assert Map.has_key?(measurements, :timestamp)
      assert Map.has_key?(measurements, :memory_total)
      assert Map.has_key?(measurements, :process_count)
      assert Map.has_key?(measurements, :active_adapters)
      assert Map.has_key?(measurements, :ops_per_second)

      GenServer.stop(pid)
    end
  end

  describe "RealDataCollector fault tolerance" do
    test "survives invalid configuration gracefully" do
      # Start with invalid interval
      {:ok, pid} =
        RealDataCollector.start_link(
          name: :test_real_data_collector_invalid,
          interval: -100
        )

      assert Process.alive?(pid)

      # Should still be able to get snapshot
      snapshot = RealDataCollector.get_snapshot(pid)
      assert is_map(snapshot)

      GenServer.stop(pid)
    end

    test "handles pause/resume commands when not collecting" do
      {:ok, pid} =
        RealDataCollector.start_link(
          name: :test_real_data_collector_commands,
          interval: 100
        )

      # Multiple pause commands should not crash
      send(pid, :pause_collection)
      send(pid, :pause_collection)
      send(pid, :pause_collection)

      assert Process.alive?(pid)

      # Multiple resume commands should not crash
      send(pid, :resume_collection)
      send(pid, :resume_collection)
      send(pid, :resume_collection)

      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "handles very short intervals gracefully" do
      {:ok, pid} =
        RealDataCollector.start_link(
          name: :test_real_data_collector_short,
          interval: 1
        )

      assert Process.alive?(pid)

      # Wait for multiple collection cycles
      Process.sleep(100)

      # Should still be alive and functional
      assert Process.alive?(pid)
      snapshot = RealDataCollector.get_snapshot(pid)
      assert is_map(snapshot)

      GenServer.stop(pid)
    end
  end
end
