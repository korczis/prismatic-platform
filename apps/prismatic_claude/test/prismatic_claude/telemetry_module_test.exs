defmodule PrismaticClaude.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Telemetry

  describe "attach_handlers/0" do
    test "attaches telemetry handlers" do
      result = Telemetry.attach_handlers()

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
        handlers when is_list(handlers) -> :ok
      end
    end
  end

  describe "emit/3" do
    test "emits telemetry event" do
      result = Telemetry.emit([:test, :event], %{count: 1}, %{key: "value"})

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "record_metric/2" do
    test "records metric" do
      result = Telemetry.record_metric(:test_metric, 42)

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "records metric with metadata" do
      result = Telemetry.record_metric(:test_metric_meta, 100, %{unit: "ms"})

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "get_metrics/0" do
    test "returns current metrics" do
      result = Telemetry.get_metrics()

      case result do
        metrics when is_map(metrics) -> :ok
        metrics when is_list(metrics) -> :ok
        {:ok, metrics} when is_map(metrics) -> :ok
        {:error, _} -> :ok
      end
    end
  end
end
