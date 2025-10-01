defmodule PrismaticBrowser.Telemetry do
  @moduledoc """
  Telemetry integration for browser automation monitoring.

  Emits telemetry events for:
  - Browser pool operations
  - Source adapter performance
  - Evidence capture
  - Error tracking
  """

  use GenServer

  require Logger

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc """
  Execute a telemetry event.

  ## Examples

      Telemetry.execute(
        [:browser_pool, :execute, :start],
        %{},
        %{session_id: "abc123"}
      )
  """
  def execute(event_name, measurements, metadata \\ %{}) do
    :telemetry.execute(event_name, measurements, metadata)
  end

  @impl true
  def init(_opts) do
    # Attach telemetry handlers
    events = [
      [:browser_pool, :execute, :start],
      [:browser_pool, :execute, :stop],
      [:browser_pool, :execute, :exception],
      [:source, :search, :start],
      [:source, :search, :stop],
      [:source, :search, :exception],
      [:evidence, :screenshot, :saved]
    ]

    :telemetry.attach_many(
      "prismatic-browser-handler",
      events,
      &handle_event/4,
      nil
    )

    {:ok, %{}}
  end

  defp handle_event([:browser_pool, :execute, :start], _measurements, metadata, _config) do
    Logger.debug("Browser execution started: #{metadata.session_id}")
  end

  defp handle_event([:browser_pool, :execute, :stop], measurements, metadata, _config) do
    Logger.info("Browser execution completed in #{measurements.duration}ms: #{metadata.session_id}")
  end

  defp handle_event([:browser_pool, :execute, :exception], _measurements, metadata, _config) do
    Logger.error("Browser execution failed: #{metadata.session_id} - #{metadata.error}")
  end

  defp handle_event([:source, :search, :start], _measurements, metadata, _config) do
    Logger.debug("Source search started: #{metadata.source}")
  end

  defp handle_event([:source, :search, :stop], measurements, metadata, _config) do
    Logger.info(
      "Source search completed in #{measurements.duration}ms: #{metadata.source} (#{metadata.results_count} results)"
    )
  end

  defp handle_event([:source, :search, :exception], _measurements, metadata, _config) do
    Logger.error("Source search failed: #{metadata.source} - #{metadata.error}")
  end

  defp handle_event([:evidence, :screenshot, :saved], _measurements, metadata, _config) do
    Logger.info("Screenshot saved: #{metadata.path}")
  end
end
