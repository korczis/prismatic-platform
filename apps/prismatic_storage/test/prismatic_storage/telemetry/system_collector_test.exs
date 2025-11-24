defmodule PrismaticStorage.Telemetry.SystemCollectorTest do
  use ExUnit.Case, async: false
  use PropCheck

  # Exclude from standard test runs due to spawn loop issues
  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.Telemetry.SystemCollector

  describe "SystemCollector GenServer" do
    test "starts successfully with default options" do
      {:ok, pid} = SystemCollector.start_link(name: :test_system_collector)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts successfully with custom interval" do
      {:ok, pid} =
        SystemCollector.start_link(name: :test_system_collector_custom, interval: 10_000)

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "collects metrics successfully" do
      {:ok, pid} = SystemCollector.start_link(name: :test_system_collector_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      metrics = SystemCollector.get_metrics(pid)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :timestamp)
      assert Map.has_key?(metrics, :memory_total)
      assert Map.has_key?(metrics, :process_count)

      GenServer.stop(pid)
    end

    test "pause and resume collection" do
      {:ok, pid} = SystemCollector.start_link(name: :test_system_collector_pause, interval: 100)

      # Get initial metrics
      metrics1 = SystemCollector.get_metrics(pid)
      collection_count1 = metrics1.collection_count || 0

      # Pause collection
      SystemCollector.pause(pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      metrics2 = SystemCollector.get_metrics(pid)
      collection_count2 = metrics2.collection_count || 0

      # Should not have collected during pause
      assert collection_count2 == collection_count1

      # Resume collection
      SystemCollector.resume(pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      metrics3 = SystemCollector.get_metrics(pid)
      collection_count3 = metrics3.collection_count || 0

      # Should have collected after resume
      assert collection_count3 > collection_count2

      GenServer.stop(pid)
    end
  end

  describe "SystemCollector metrics structure" do
    property "collected metrics always have required fields" do
      forall interval <- pos_integer() do
        constrained_interval = max(100, min(interval, 10_000))

        {:ok, pid} =
          SystemCollector.start_link(
            name: :"test_collector_#{:erlang.unique_integer()}",
            interval: constrained_interval
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          constrained_interval + 100 -> :ok
        end

        metrics = SystemCollector.get_metrics(pid)

        result =
          is_map(metrics) and
            Map.has_key?(metrics, :timestamp) and
            Map.has_key?(metrics, :memory_total) and
            Map.has_key?(metrics, :process_count) and
            Map.has_key?(metrics, :collection_count)

        GenServer.stop(pid)
        result
      end
    end

    property "memory metrics are always positive integers" do
      forall _ <- integer() do
        {:ok, pid} =
          SystemCollector.start_link(
            name: :"test_collector_mem_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        metrics = SystemCollector.get_metrics(pid)

        memory_fields = [
          :memory_total,
          :memory_processes,
          :memory_atom,
          :memory_binary,
          :memory_ets,
          :memory_code
        ]

        result =
          Enum.all?(memory_fields, fn field ->
            case Map.get(metrics, field) do
              # Field might not be present
              nil -> true
              value when is_integer(value) and value >= 0 -> true
              _ -> false
            end
          end)

        GenServer.stop(pid)
        result
      end
    end

    property "process count is always positive and less than limit" do
      forall _ <- integer() do
        {:ok, pid} =
          SystemCollector.start_link(
            name: :"test_collector_proc_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        metrics = SystemCollector.get_metrics(pid)

        process_count = Map.get(metrics, :process_count, 0)
        process_limit = Map.get(metrics, :process_limit, 1_000_000)

        result =
          is_integer(process_count) and
            process_count > 0 and
            is_integer(process_limit) and
            process_limit > 0 and
            process_count <= process_limit

        GenServer.stop(pid)
        result
      end
    end

    property "collection count increases monotonically" do
      forall _ <- integer() do
        {:ok, pid} =
          SystemCollector.start_link(
            name: :"test_collector_count_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          100 -> :ok
        end

        metrics1 = SystemCollector.get_metrics(pid)
        count1 = Map.get(metrics1, :collection_count, 0)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          150 -> :ok
        end

        metrics2 = SystemCollector.get_metrics(pid)
        count2 = Map.get(metrics2, :collection_count, 0)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          150 -> :ok
        end

        metrics3 = SystemCollector.get_metrics(pid)
        count3 = Map.get(metrics3, :collection_count, 0)

        result = count1 <= count2 and count2 <= count3

        GenServer.stop(pid)
        result
      end
    end
  end

  describe "SystemCollector telemetry events" do
    setup do
      test_pid = self()

      :telemetry.attach(
        "test-system-collector",
        [:prismatic_storage, :system, :metrics],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-system-collector")
      end)

      :ok
    end

    test "emits telemetry events with correct structure" do
      {:ok, pid} =
        SystemCollector.start_link(
          name: :test_system_collector_telemetry,
          interval: 100
        )

      # Wait for at least one collection cycle
      assert_receive {:telemetry_event, event, measurements, metadata}, 500

      assert event == [:prismatic_storage, :system, :metrics]
      assert is_map(measurements)
      assert is_map(metadata)
      assert metadata.collector == SystemCollector

      GenServer.stop(pid)
    end
  end

  describe "SystemCollector fault tolerance" do
    test "survives invalid configuration gracefully" do
      # Start with invalid interval (will be adjusted)
      {:ok, pid} =
        SystemCollector.start_link(
          name: :test_system_collector_invalid,
          interval: -100
        )

      assert Process.alive?(pid)

      # Should still be able to get metrics
      metrics = SystemCollector.get_metrics(pid)
      assert is_map(metrics)

      GenServer.stop(pid)
    end

    test "handles pause/resume commands when not collecting" do
      {:ok, pid} =
        SystemCollector.start_link(
          name: :test_system_collector_commands,
          interval: 100
        )

      # Multiple pause commands should not crash
      SystemCollector.pause(pid)
      SystemCollector.pause(pid)
      SystemCollector.pause(pid)

      assert Process.alive?(pid)

      # Multiple resume commands should not crash
      SystemCollector.resume(pid)
      SystemCollector.resume(pid)
      SystemCollector.resume(pid)

      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end
end
