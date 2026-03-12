defmodule PrismaticIsds.Telemetry do
  @moduledoc """
  Telemetry event definitions for the ISDS client.

  Events emitted:
  - `[:prismatic_isds, :request, :start]` - SOAP request initiated
  - `[:prismatic_isds, :request, :stop]` - SOAP request completed
  """

  require Logger

  @doc "Attaches default log handler for ISDS telemetry events."
  def attach_default_handler do
    :telemetry.attach_many(
      "prismatic-isds-logger",
      [
        [:prismatic_isds, :request, :start],
        [:prismatic_isds, :request, :stop]
      ],
      &__MODULE__.handle_event/4,
      nil
    )
  end

  @doc false
  def handle_event([:prismatic_isds, :request, :start], _measurements, metadata, _config) do
    Logger.debug("ISDS request started: #{metadata.operation} -> #{metadata.url}")
  end

  @doc false
  def handle_event([:prismatic_isds, :request, :stop], measurements, metadata, _config) do
    Logger.info(
      "ISDS request completed: #{metadata.operation} (#{measurements.duration}ms) -> #{metadata.result}"
    )
  end
end
