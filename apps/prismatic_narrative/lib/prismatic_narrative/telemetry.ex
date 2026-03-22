# TACH:EXEMPT - Pre-existing module, rescue/security fix only
defmodule PrismaticNarrative.Telemetry do
  @moduledoc """
  Telemetry integration for the Narrative Layer.

  Provides observability for narrative composition, projection,
  and execution metrics.

  ## Metrics

  - `prismatic.narrative.composition.duration` - Narrative composition time
  - `prismatic.narrative.projection.duration` - Projection processing time
  - `prismatic.narrative.safety.violation` - Safety constraint violations

  """

  use Supervisor

  require Logger

  @doc """
  Starts the telemetry supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Telemetry poller for periodic metrics
      {:telemetry_poller,
       name: :prismatic_narrative_poller,
       measurements: [
         {__MODULE__, :measure_registry_size, []}
       ],
       period: :timer.seconds(30)}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Measures the size of the narrative registry.
  """
  @spec measure_registry_size() :: :ok
  def measure_registry_size do
    count = Registry.count(PrismaticNarrative.Registry)

    :telemetry.execute(
      [:prismatic, :narrative, :registry, :size],
      %{count: count},
      %{}
    )

    :ok
  rescue
    e in [ArgumentError, ErlangError] ->
      Logger.debug("[NarrativeTelemetry] Registry not available: #{inspect(e)}")
      :ok
  end

  @doc """
  Attaches default telemetry handlers.
  """
  @spec attach_default_handlers() :: :ok
  def attach_default_handlers do
    events = [
      [:prismatic, :narrative, :composition, :start],
      [:prismatic, :narrative, :composition, :stop],
      [:prismatic, :narrative, :projection, :start],
      [:prismatic, :narrative, :projection, :stop],
      [:prismatic, :narrative, :safety, :violation]
    ]

    # Detach existing handler to prevent duplicate attachment errors on restart
    _ = :telemetry.detach("prismatic-narrative-default-handler")

    # Use function capture - telemetry 1.3.0 requires actual function, not MFA tuple
    :telemetry.attach_many(
      "prismatic-narrative-default-handler",
      events,
      &__MODULE__.handle_event/4,
      nil
    )

    :ok
  end

  # Event handlers - public to allow function capture
  @doc false
  def handle_event([:prismatic, :narrative, :composition, :stop], measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(Map.get(measurements, :duration), :native, :millisecond)

    Logger.debug(
      "[Narrative] Composition completed in #{duration_ms}ms",
      narrative_type: Map.get(metadata, :type)
    )
  end

  def handle_event([:prismatic, :narrative, :safety, :violation], _measurements, metadata, _config) do
    Logger.warning(
      "[Narrative] Safety violation detected: #{inspect(metadata[:reason])}",
      violation_type: Map.get(metadata, :type)
    )
  end

  def handle_event(_event, _measurements, _metadata, _config), do: :ok
end
