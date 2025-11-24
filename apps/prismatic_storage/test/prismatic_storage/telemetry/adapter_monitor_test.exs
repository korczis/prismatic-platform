defmodule PrismaticStorage.Telemetry.AdapterMonitorTest do
  use ExUnit.Case, async: false
  use PropCheck

  # Exclude property tests from standard runs - they timeout
  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.Telemetry.AdapterMonitor

  describe "AdapterMonitor GenServer" do
    test "starts successfully with default options" do
      {:ok, pid} = AdapterMonitor.start_link(name: :test_adapter_monitor)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts successfully with custom interval" do
      {:ok, pid} = AdapterMonitor.start_link(name: :test_adapter_monitor_custom, interval: 60_000)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "collects alerts successfully" do
      {:ok, pid} = AdapterMonitor.start_link(name: :test_adapter_monitor_alerts, interval: 100)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      alerts = AdapterMonitor.get_alerts(pid)

      assert is_list(alerts)

      GenServer.stop(pid)
    end

    test "pause and resume monitoring" do
      {:ok, pid} = AdapterMonitor.start_link(name: :test_adapter_monitor_pause, interval: 100)

      # Get initial alerts
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      alerts1 = AdapterMonitor.get_alerts(pid)
      count1 = length(alerts1)

      # Pause monitoring
      send(pid, :pause_collection)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      alerts2 = AdapterMonitor.get_alerts(pid)
      count2 = length(alerts2)

      # Alert count should not have grown during pause
      assert count2 == count1

      # Resume monitoring
      send(pid, :resume_collection)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      alerts3 = AdapterMonitor.get_alerts(pid)

      # Alerts list should still be valid after resume
      assert is_list(alerts3)

      GenServer.stop(pid)
    end
  end

  describe "AdapterMonitor alert structure" do
    property "alert history is always a list" do
      forall interval <- pos_integer() do
        constrained_interval = max(100, min(interval, 10_000))

        {:ok, pid} =
          AdapterMonitor.start_link(
            name: :"test_adapter_monitor_#{:erlang.unique_integer()}",
            interval: constrained_interval
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          constrained_interval + 100 -> :ok
        end

        alerts = AdapterMonitor.get_alerts(pid)

        result = is_list(alerts)

        GenServer.stop(pid)
        result
      end
    end

    property "alert history grows monotonically or stays same" do
      forall _ <- integer() do
        {:ok, pid} =
          AdapterMonitor.start_link(
            name: :"test_adapter_monitor_grow_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          100 -> :ok
        end

        alerts1 = AdapterMonitor.get_alerts(pid)
        count1 = length(alerts1)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          150 -> :ok
        end

        alerts2 = AdapterMonitor.get_alerts(pid)
        count2 = length(alerts2)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          150 -> :ok
        end

        alerts3 = AdapterMonitor.get_alerts(pid)
        count3 = length(alerts3)

        # Alert count should grow or stay the same (never decrease)
        result = count1 <= count2 and count2 <= count3

        GenServer.stop(pid)
        result
      end
    end

    property "alert entries are always maps when present" do
      forall _ <- integer() do
        {:ok, pid} =
          AdapterMonitor.start_link(
            name: :"test_adapter_monitor_maps_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        alerts = AdapterMonitor.get_alerts(pid)

        result =
          if length(alerts) > 0 do
            Enum.all?(alerts, fn alert ->
              is_map(alert)
            end)
          else
            # Empty alert list is valid
            true
          end

        GenServer.stop(pid)
        result
      end
    end
  end

  describe "AdapterMonitor monitoring behavior" do
    test "continues monitoring after multiple cycles" do
      {:ok, pid} =
        AdapterMonitor.start_link(
          name: :test_adapter_monitor_cycles,
          interval: 100
        )

      # Wait for multiple monitoring cycles
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      assert Process.alive?(pid)
      alerts = AdapterMonitor.get_alerts(pid)
      assert is_list(alerts)

      GenServer.stop(pid)
    end

    test "handles long intervals correctly" do
      {:ok, pid} =
        AdapterMonitor.start_link(
          name: :test_adapter_monitor_long,
          interval: 10_000
        )

      assert Process.alive?(pid)

      # Check immediately (before first cycle)
      alerts = AdapterMonitor.get_alerts(pid)
      assert is_list(alerts)
      assert Enum.empty?(alerts)

      GenServer.stop(pid)
    end
  end

  describe "AdapterMonitor state management" do
    property "maintains consistent state across calls" do
      forall _ <- integer() do
        {:ok, pid} =
          AdapterMonitor.start_link(
            name: :"test_adapter_monitor_state_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        # Multiple consecutive calls should return consistent results
        alerts1 = AdapterMonitor.get_alerts(pid)
        alerts2 = AdapterMonitor.get_alerts(pid)
        alerts3 = AdapterMonitor.get_alerts(pid)

        result =
          is_list(alerts1) and
            is_list(alerts2) and
            is_list(alerts3) and
            alerts1 == alerts2 and
            alerts2 == alerts3

        GenServer.stop(pid)
        result
      end
    end
  end

  describe "AdapterMonitor fault tolerance" do
    test "survives invalid configuration gracefully" do
      # Start with invalid interval should fail gracefully
      result =
        AdapterMonitor.start_link(
          name: :test_adapter_monitor_invalid,
          interval: -100
        )

      # Should return error tuple, not crash
      assert {:error, {:invalid_config, _}} = result
    end

    test "handles pause/resume commands when not monitoring" do
      {:ok, pid} =
        AdapterMonitor.start_link(
          name: :test_adapter_monitor_commands,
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
        AdapterMonitor.start_link(
          name: :test_adapter_monitor_short,
          interval: 1
        )

      assert Process.alive?(pid)

      # Wait for multiple monitoring cycles
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Should still be alive and functional
      assert Process.alive?(pid)
      alerts = AdapterMonitor.get_alerts(pid)
      assert is_list(alerts)

      GenServer.stop(pid)
    end

    test "handles concurrent get_alerts calls" do
      {:ok, pid} =
        AdapterMonitor.start_link(
          name: :test_adapter_monitor_concurrent,
          interval: 100
        )

      # Spawn multiple processes calling get_alerts simultaneously
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            AdapterMonitor.get_alerts(pid)
          end)
        end

      results = Task.await_many(tasks)

      # All calls should succeed and return lists
      assert length(results) == 10
      assert Enum.all?(results, &is_list/1)

      GenServer.stop(pid)
    end
  end
end
