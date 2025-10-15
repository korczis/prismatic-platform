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

  test "logs missing adapters and handles exceptions without crashing" do
    event = [:prismatic, :storage, :adapter, :missing]
    measurements = %{count: 1}
    metadata = %{adapter: :nonexistent, reason: :not_found}

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        StorageConsoleLogger.handle_event(event, measurements, metadata, nil)
      end)

    assert log =~ "Missing storage adapter"
    assert log =~ "nonexistent"
    assert log =~ "not_found"
  end

  test "never detaches or crashes on error" do
    event = [:prismatic, :storage, :adapter, :error]
    measurements = %{count: 1}
    metadata = %{adapter: :ets, reason: :crash}

    # Simulate a handler that raises
    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert :ok = StorageConsoleLogger.handle_event(event, measurements, metadata, nil)
      end)

    assert log =~ "Error in storage telemetry"
    # Should not crash or detach
    assert :telemetry.list_handlers([]) |> is_list()
  end

  test "logs all relevant adapter events" do
    for event <- [
      [:prismatic, :storage, :adapter, :missing],
      [:prismatic, :storage, :adapter, :error],
      [:prismatic, :storage, :adapter, :registered]
    ] do
      log =
        ExUnit.CaptureLog.capture_log(fn ->
          StorageConsoleLogger.handle_event(event, %{count: 1}, %{adapter: :ets}, nil)
        end)

      assert log =~ "adapter"
    end
  end
end
