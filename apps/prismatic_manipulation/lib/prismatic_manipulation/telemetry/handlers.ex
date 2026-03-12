defmodule PrismaticManipulation.Telemetry.Handlers do
  @moduledoc """
  Telemetry handlers for manipulation detection metrics.
  """

  use GenServer
  require Logger

  @events [
    [:prismatic_manipulation, :detection, :start],
    [:prismatic_manipulation, :detection, :stop],
    [:prismatic_manipulation, :detection, :exception],
    [:prismatic_manipulation, :safety_gate, :authorize],
    [:prismatic_manipulation, :safety_gate, :reject],
    [:prismatic_manipulation, :alert, :generated]
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    attach_handlers()
    {:ok, %{}}
  end

  defp attach_handlers do
    :telemetry.attach_many(
      "prismatic-manipulation-handlers",
      @events,
      &__MODULE__.handle_event/4,
      nil
    )
  end

  @doc false
  def handle_event([:prismatic_manipulation, :detection, :start], _measurements, metadata, _config) do
    Logger.debug("[Telemetry] Detection started: #{inspect(metadata)}")
  end

  def handle_event([:prismatic_manipulation, :detection, :stop], measurements, metadata, _config) do
    Logger.debug(
      "[Telemetry] Detection completed in #{measurements[:duration]}ms: detected=#{metadata[:detected]}"
    )
  end

  def handle_event([:prismatic_manipulation, :detection, :exception], _measurements, metadata, _config) do
    Logger.error("[Telemetry] Detection exception: #{inspect(metadata[:reason])}")
  end

  def handle_event([:prismatic_manipulation, :safety_gate, :authorize], _measurements, metadata, _config) do
    Logger.debug("[Telemetry] Operation authorized: #{metadata[:operation]}")
  end

  def handle_event([:prismatic_manipulation, :safety_gate, :reject], _measurements, metadata, _config) do
    Logger.warning("[Telemetry] Operation rejected: #{metadata[:operation]} - #{metadata[:reason]}")
  end

  def handle_event([:prismatic_manipulation, :alert, :generated], _measurements, metadata, _config) do
    Logger.info("[Telemetry] Alert generated: severity=#{metadata[:severity]}")
  end

  def handle_event(event, measurements, metadata, _config) do
    Logger.debug("[Telemetry] Event: #{inspect(event)} #{inspect(measurements)} #{inspect(metadata)}")
  end
end
