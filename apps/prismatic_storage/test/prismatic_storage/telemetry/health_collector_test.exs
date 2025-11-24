defmodule PrismaticStorage.Telemetry.HealthCollectorTest do
  use ExUnit.Case, async: false
  use PropCheck

  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.Telemetry.HealthCollector

  describe "HealthCollector GenServer" do
    test "starts successfully with default options" do
      {:ok, pid} = HealthCollector.start_link(name: :test_health_collector)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts successfully with custom interval" do
      {:ok, pid} =
        HealthCollector.start_link(name: :test_health_collector_custom, interval: 10_000)

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "collects health data successfully" do
      {:ok, pid} = HealthCollector.start_link(name: :test_health_collector_health, interval: 100)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      health = HealthCollector.get_health(pid)

      assert is_map(health)

      # Health map should contain adapter data
      if map_size(health) > 0 do
        # Check first adapter health structure
        {_adapter_name, adapter_health} = Enum.at(health, 0)
        assert Map.has_key?(adapter_health, :adapter_name)
        assert Map.has_key?(adapter_health, :status)
        assert Map.has_key?(adapter_health, :last_check)
        assert Map.has_key?(adapter_health, :consecutive_failures)
      end

      GenServer.stop(pid)
    end

    test "pause and resume collection" do
      {:ok, pid} = HealthCollector.start_link(name: :test_health_collector_pause, interval: 100)

      # Wait for initial collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      health1 = HealthCollector.get_health(pid)

      # Extract collection count from state by checking if health updates
      # Pause collection
      send(pid, :pause_collection)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      health2 = HealthCollector.get_health(pid)

      # Resume collection
      send(pid, :resume_collection)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      health3 = HealthCollector.get_health(pid)

      # Health data should be available
      assert is_map(health1)
      assert is_map(health2)
      assert is_map(health3)

      GenServer.stop(pid)
    end
  end

  describe "HealthCollector health data structure" do
    property "collected health data is always a map" do
      forall interval <- pos_integer() do
        constrained_interval = max(100, min(interval, 10_000))

        {:ok, pid} =
          HealthCollector.start_link(
            name: :"test_health_collector_#{:erlang.unique_integer()}",
            interval: constrained_interval
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          constrained_interval + 100 -> :ok
        end

        health = HealthCollector.get_health(pid)

        result = is_map(health)

        GenServer.stop(pid)
        result
      end
    end

    property "adapter health entries have required fields" do
      forall _ <- integer() do
        {:ok, pid} =
          HealthCollector.start_link(
            name: :"test_health_collector_fields_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        health = HealthCollector.get_health(pid)

        result =
          if map_size(health) > 0 do
            # Check all adapter entries have required fields
            Enum.all?(health, fn {adapter_name, adapter_health} ->
              is_atom(adapter_name) and
                is_map(adapter_health) and
                Map.has_key?(adapter_health, :adapter_name) and
                Map.has_key?(adapter_health, :status) and
                Map.has_key?(adapter_health, :last_check) and
                Map.has_key?(adapter_health, :consecutive_failures)
            end)
          else
            # Empty health map is valid (no adapters configured)
            true
          end

        GenServer.stop(pid)
        result
      end
    end

    property "adapter health status is always a valid atom" do
      forall _ <- integer() do
        {:ok, pid} =
          HealthCollector.start_link(
            name: :"test_health_collector_status_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        health = HealthCollector.get_health(pid)

        result =
          if map_size(health) > 0 do
            # Valid health statuses
            valid_statuses = [:healthy, :unhealthy, :degraded, :unknown]

            Enum.all?(health, fn {_adapter_name, adapter_health} ->
              status = Map.get(adapter_health, :status)
              is_atom(status) and Enum.member?(valid_statuses, status)
            end)
          else
            true
          end

        GenServer.stop(pid)
        result
      end
    end

    property "consecutive failures is always a non-negative integer" do
      forall _ <- integer() do
        {:ok, pid} =
          HealthCollector.start_link(
            name: :"test_health_collector_failures_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        health = HealthCollector.get_health(pid)

        result =
          if map_size(health) > 0 do
            Enum.all?(health, fn {_adapter_name, adapter_health} ->
              failures = Map.get(adapter_health, :consecutive_failures, 0)
              is_integer(failures) and failures >= 0
            end)
          else
            true
          end

        GenServer.stop(pid)
        result
      end
    end
  end

  describe "HealthCollector telemetry events" do
    setup do
      test_pid = self()

      :telemetry.attach(
        "test-health-collector",
        [:prismatic_storage, :health, :check],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-health-collector")
      end)

      :ok
    end

    test "emits telemetry events with correct structure" do
      {:ok, pid} =
        HealthCollector.start_link(
          name: :test_health_collector_telemetry,
          interval: 100
        )

      # Wait for at least one collection cycle
      assert_receive {:telemetry_event, event, measurements, metadata}, 500

      assert event == [:prismatic_storage, :health, :check]
      assert is_map(measurements)
      assert is_map(metadata)
      assert metadata.collector == HealthCollector

      # Verify measurements structure
      assert Map.has_key?(measurements, :adapters_total)
      assert Map.has_key?(measurements, :adapters_healthy)
      assert is_integer(measurements.adapters_total)
      assert is_integer(measurements.adapters_healthy)
      assert measurements.adapters_healthy <= measurements.adapters_total

      GenServer.stop(pid)
    end
  end

  describe "HealthCollector fault tolerance" do
    test "survives invalid configuration gracefully" do
      # Start with invalid interval (will be adjusted or handled)
      {:ok, pid} =
        HealthCollector.start_link(
          name: :test_health_collector_invalid,
          interval: -100
        )

      assert Process.alive?(pid)

      # Should still be able to get health data
      health = HealthCollector.get_health(pid)
      assert is_map(health)

      GenServer.stop(pid)
    end

    test "handles pause/resume commands when not collecting" do
      {:ok, pid} =
        HealthCollector.start_link(
          name: :test_health_collector_commands,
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

    test "handles missing adapters gracefully" do
      {:ok, pid} =
        HealthCollector.start_link(
          name: :test_health_collector_missing,
          interval: 100
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Should return empty map or map with adapter entries
      health = HealthCollector.get_health(pid)
      assert is_map(health)

      GenServer.stop(pid)
    end
  end
end
