defmodule PrismaticCore.Telemetry.StorageConsoleLoggerTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Telemetry.StorageConsoleLogger

  setup do
    # Detach any existing handlers to avoid test pollution
    :telemetry.list_handlers([])
    |> Enum.filter(fn %{id: id} -> id == :storage_console_logger end)
    |> Enum.each(fn %{id: id, event: event} -> :telemetry.detach({id, event}) end)
    :ok
  end

  test "logs adapter not found errors" do
    # Test the actual error condition that triggers logging
    event = [:prismatic, :storage, :adapter, :get, :stop]
    measurements = %{duration: 1000}
    metadata = %{adapter: :nonexistent, result: {:error, :adapter_not_found}}

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        StorageConsoleLogger.handle_event(event, measurements, metadata, nil)
      end)

    assert log =~ "Storage adapter not found"
  end

  test "logs exceptions in storage operations" do
    event = [:prismatic, :storage, :adapter, :get, :exception]
    measurements = %{duration: 1000}
    metadata = %{adapter: :ets, exception: %RuntimeError{message: "test error"}}

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert :ok = StorageConsoleLogger.handle_event(event, measurements, metadata, nil)
      end)

    assert log =~ "Exception in storage adapter"
  end

  test "does not log on successful operations" do
    # Normal operation should not produce logs
    event = [:prismatic, :storage, :adapter, :get, :stop]
    measurements = %{duration: 1000}
    metadata = %{adapter: :ets, result: {:ok, "value"}}

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        StorageConsoleLogger.handle_event(event, measurements, metadata, nil)
      end)

    # No error logs for successful operations
    assert log == ""
  end
end
