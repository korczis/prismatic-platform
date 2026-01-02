defmodule PrismaticCore.Telemetry.StorageConsoleLogger do
  @moduledoc """
  Telemetry handler for storage adapter events that logs errors and warnings
  without detaching on missing adapters or other handler errors.

  This handler is robust: if an adapter is missing or misconfigured, it logs a clear error
  using [`PrismaticCore.Utils.Logging`](apps/prismatic_core/lib/prismatic_core/utils/logging.ex:1) and continues operation.
  """

  alias PrismaticCore.Utils.Logging

  @handler_id "prismatic-storage-console-logger"

  @storage_events [
    [:prismatic, :storage, :adapter, :get, :exception],
    [:prismatic, :storage, :adapter, :put, :exception],
    [:prismatic, :storage, :adapter, :delete, :exception],
    [:prismatic, :storage, :adapter, :query, :exception],
    [:prismatic, :storage, :adapter, :get, :stop],
    [:prismatic, :storage, :adapter, :put, :stop],
    [:prismatic, :storage, :adapter, :delete, :stop],
    [:prismatic, :storage, :adapter, :query, :stop]
  ]

  @doc """
  Attaches the robust storage telemetry handler.
  Call this at application startup (e.g., in your Application.start/2).
  """
  @spec attach() :: term()
  def attach do
    PrismaticCore.Utils.Telemetry.attach_many(
      @handler_id,
      @storage_events,
      &__MODULE__.handle_event/4
    )
  end

  @doc """
  The robust event handler for storage telemetry.
  Logs errors and warnings, but never detaches itself.
  """
  @spec handle_event(term(), term(), term(), term()) :: term()
  @doc """
  Handles event given  event and given measurements and given metadata and given  config.

    iex> PrismaticCore.Telemetry.StorageConsoleLogger.handle_event(arg_1, arg_1, arg_1, %{})
    result

    iex> PrismaticCore.Telemetry.StorageConsoleLogger.handle_event(arg_2, arg_2, arg_2, %{})
    result

    iex> PrismaticCore.Telemetry.StorageConsoleLogger.handle_event(arg_3, arg_3, arg_3, %{})
    result
  """
  def handle_event(_event, measurements, metadata, _config) do
    try do
      cond do
        Map.get(metadata, :result) == {:error, :adapter_not_found} ->
          Logging.error(
            "Storage adapter not found for telemetry event",
            Map.merge(metadata, %{measurements: measurements})
          )

        Map.has_key?(metadata, :exception) ->
          Logging.error(
            "Exception in storage adapter operation",
            Map.merge(metadata, %{measurements: measurements})
          )

        Map.get(measurements, :duration, 0) > 5_000_000 ->
          Logging.warn(
            "Slow storage operation detected",
            Map.merge(metadata, %{duration_us: measurements.duration})
          )

        true ->
          :ok
      end
    rescue
      err ->
        Logging.error(
          "Error in storage telemetry handler: #{Exception.message(err)}",
          %{original_metadata: metadata, original_measurements: measurements}
        )
        :ok
    end
  end
end
