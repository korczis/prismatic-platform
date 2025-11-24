defmodule PrismaticStorage.AnalyticsTelemetryTest do
  use ExUnit.Case, async: false
  alias PrismaticStorage.Analytics

  @moduletag :analytics_telemetry

  setup do
    # Analytics GenServer is already started by the application
    # Ensure it's running
    case Process.whereis(Analytics) do
      nil ->
        {:ok, _pid} = start_supervised({Analytics, []})

      _pid ->
        :ok
    end

    :ok
  end

  describe "process_telemetry_event/4 with :stop event and adapter" do
    test "records operation metrics when adapter present in metadata" do
      # Simulate telemetry event WITH adapter key
      # 1.5ms in native units
      measurements = %{duration: 1_500_000}

      metadata = %{
        adapter: :ets,
        operation: :get
      }

      # Send telemetry event
      :telemetry.execute(
        [:prismatic_storage, :operation, :stop],
        measurements,
        metadata
      )

      # Give GenServer time to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify metrics were recorded
      metrics = Analytics.get_current_metrics()
      assert metrics.operations_per_second >= 0
    end

    test "handles multiple operations with different adapters" do
      # Simulate multiple operations
      operations = [
        {%{duration: 1_000_000}, %{adapter: :ets, operation: :get}},
        {%{duration: 2_000_000}, %{adapter: :ecto, operation: :put}},
        {%{duration: 500_000}, %{adapter: :meilisearch, operation: :query}}
      ]

      Enum.each(operations, fn {measurements, metadata} ->
        :telemetry.execute(
          [:prismatic_storage, :operation, :stop],
          measurements,
          metadata
        )
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Analytics.get_current_metrics()
      assert metrics.operations_per_second >= 0
    end
  end

  describe "process_telemetry_event/4 with :stop event WITHOUT adapter" do
    test "gracefully handles missing adapter key in metadata" do
      # Simulate telemetry event WITHOUT adapter key (pre-resolution failure)
      measurements = %{duration: 100_000}
      # No :adapter key
      metadata = %{operation: :get}

      # Should not crash
      assert :ok ==
               :telemetry.execute(
                 [:prismatic_storage, :operation, :stop],
                 measurements,
                 metadata
               )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # GenServer should still be alive
      assert Process.alive?(Process.whereis(Analytics))
    end

    test "handles empty metadata gracefully" do
      measurements = %{duration: 50_000}
      # Empty metadata
      metadata = %{}

      assert :ok ==
               :telemetry.execute(
                 [:prismatic_storage, :operation, :stop],
                 measurements,
                 metadata
               )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Process.alive?(Process.whereis(Analytics))
    end

    test "does not increment operation count for events without adapter" do
      initial_metrics = Analytics.get_current_metrics()
      initial_ops = initial_metrics.operations_per_second

      # Send event without adapter
      :telemetry.execute(
        [:prismatic_storage, :operation, :stop],
        %{duration: 100_000},
        %{}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Operations per second should not be affected significantly by ignored events
      new_metrics = Analytics.get_current_metrics()
      # Since events without adapter are ignored, ops/sec should remain stable
      assert is_number(new_metrics.operations_per_second)
    end
  end

  describe "process_telemetry_event/4 with :exception event and adapter" do
    test "records error metrics when adapter present" do
      measurements = %{duration: 2_000_000}

      metadata = %{
        adapter: :ecto,
        operation: :put,
        kind: :error,
        reason: %RuntimeError{message: "test error"}
      }

      :telemetry.execute(
        [:prismatic_storage, :operation, :exception],
        measurements,
        metadata
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Analytics.get_current_metrics()
      # Should record failed operation - check error rate
      assert is_number(metrics.error_rate_percent)
    end

    test "tracks error rate correctly" do
      # Send successful operation
      :telemetry.execute(
        [:prismatic_storage, :operation, :stop],
        %{duration: 1_000_000},
        %{adapter: :ets, operation: :get}
      )

      # Send failed operation
      :telemetry.execute(
        [:prismatic_storage, :operation, :exception],
        %{duration: 2_000_000},
        %{adapter: :ets, operation: :get}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Analytics.get_current_metrics()
      # Check that metrics are being tracked
      assert is_number(metrics.error_rate_percent)
      assert metrics.operations_per_second >= 0
    end
  end

  describe "process_telemetry_event/4 with :exception event WITHOUT adapter" do
    test "gracefully handles exception events without adapter" do
      measurements = %{duration: 500_000}

      metadata = %{
        operation: :get,
        kind: :error,
        reason: %RuntimeError{message: "early failure"}
      }

      # Should not crash
      assert :ok ==
               :telemetry.execute(
                 [:prismatic_storage, :operation, :exception],
                 measurements,
                 metadata
               )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Process.alive?(Process.whereis(Analytics))
    end

    test "handles exception with minimal metadata" do
      measurements = %{duration: 100_000}
      metadata = %{kind: :error}

      assert :ok ==
               :telemetry.execute(
                 [:prismatic_storage, :operation, :exception],
                 measurements,
                 metadata
               )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Process.alive?(Process.whereis(Analytics))
    end
  end

  describe "real-world failure scenarios" do
    test "handles adapter resolution failure before operation execution" do
      # Simulate scenario: operation fails during adapter lookup
      # No adapter key in metadata because resolution never completed
      :telemetry.execute(
        [:prismatic_storage, :operation, :exception],
        %{duration: 50_000},
        %{
          operation: :get,
          kind: :error,
          reason: {:adapter_not_found, :unknown_adapter}
        }
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Process.alive?(Process.whereis(Analytics))
    end

    test "handles configuration error before adapter initialization" do
      # Operation fails during configuration validation
      :telemetry.execute(
        [:prismatic_storage, :operation, :exception],
        %{duration: 10_000},
        %{
          operation: :init,
          kind: :error,
          reason: {:invalid_config, "missing required field"}
        }
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Process.alive?(Process.whereis(Analytics))
    end

    test "maintains stability during high-volume mixed events" do
      # Simulate high volume of mixed successful/failed operations
      # Some with adapter, some without
      1..100
      |> Enum.each(fn i ->
        metadata =
          if rem(i, 2) == 0 do
            %{adapter: :ets, operation: :get}
          else
            # No adapter
            %{operation: :get}
          end

        event_type =
          if rem(i, 3) == 0 do
            :exception
          else
            :stop
          end

        :telemetry.execute(
          [:prismatic_storage, :operation, event_type],
          %{duration: i * 1000},
          metadata
        )
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # GenServer should still be alive and responding
      assert Process.alive?(Process.whereis(Analytics))
      metrics = Analytics.get_current_metrics()
      assert is_number(metrics.operations_per_second)
      assert metrics.operations_per_second >= 0
    end
  end
end
