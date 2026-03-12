defmodule Prismatic3NL.Application do
  @moduledoc """
  OTP Application module for Prismatic 3NL.

  Starts and supervises all 3NL components across three neural logic levels:
  - Coordinator (main orchestration)
  - Pipeline (L1 -> L2 -> L3 processing)
  - Fusion Engine (cross-layer information fusion)
  - Performance Monitor (real-time metrics)
  - Layer-specific components

  ## Supervision Tree

  ```
  Prismatic3NL.Supervisor
  ├── PubSub (Phoenix.PubSub)
  ├── PerformanceMonitor (metrics collection)
  ├── Coordinator (main orchestration)
  ├── Telemetry (telemetry handlers)
  └── DynamicSupervisor (dynamic processes)
  ```

  ## Architecture

  The 3NL Integration Layer coordinates:
  - L1 Logic Layer (symbolic reasoning, Prolog integration)
  - L2 Neural Layer (pattern recognition, Nx/Axon integration)
  - L3 Linguistic Layer (language understanding, NLP)

  ## Supervision Strategy

  Uses :one_for_one strategy - individual component failures
  do not affect other components.
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[Prismatic3NL] Starting 3NL Integration Layer...")

    children = [
      # PubSub for cross-layer communication
      {Phoenix.PubSub, name: Prismatic3NL.PubSub},

      # Performance Monitor (must start early for telemetry)
      {Prismatic3NL.PerformanceMonitor, []},

      # L2 Learning Layer Supervisor (Neural Engine, Pattern Recognizer, etc.)
      {Prismatic3NL.L2Learning.Supervisor, []},

      # Main Coordinator
      {Prismatic3NL.Coordinator, []},

      # Telemetry handler setup
      {Task, fn -> setup_telemetry() end},

      # Dynamic supervisor for on-demand processes
      {DynamicSupervisor, name: Prismatic3NL.DynamicSupervisor, strategy: :one_for_one}
    ]

    opts = [strategy: :one_for_one, name: Prismatic3NL.Supervisor]

    Logger.info("[Prismatic3NL] Initializing supervision tree...")

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[Prismatic3NL] 3NL Integration Layer started successfully")
        emit_startup_telemetry()
        log_system_info()
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[Prismatic3NL] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[Prismatic3NL] Shutting down 3NL Integration Layer...")
    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp setup_telemetry do
    # Attach comprehensive telemetry handlers
    events = [
      # Coordinator events
      [:prismatic_3nl, :coordinator, :process_start],
      [:prismatic_3nl, :coordinator, :process_complete],
      [:prismatic_3nl, :coordinator, :layer_configured],
      [:prismatic_3nl, :coordinator, :hot_reload],
      [:prismatic_3nl, :coordinator, :health_check],

      # Pipeline events
      [:prismatic_3nl, :pipeline, :pipeline_start],
      [:prismatic_3nl, :pipeline, :pipeline_complete],
      [:prismatic_3nl, :pipeline, :layer_complete],
      [:prismatic_3nl, :pipeline, :batch_start],
      [:prismatic_3nl, :pipeline, :batch_complete],

      # Fusion events
      [:prismatic_3nl, :fusion, :fusion_start],
      [:prismatic_3nl, :fusion, :fusion_complete],
      [:prismatic_3nl, :fusion, :transfer_complete],

      # Layer events
      [:prismatic_3nl, :l1_logic, :process_complete],
      [:prismatic_3nl, :l2_neural, :process_complete],
      [:prismatic_3nl, :l3_linguistic, :process_complete],

      # L2 Learning Layer events
      [:prismatic_3nl, :l2_learning, :neural_engine, :train_complete],
      [:prismatic_3nl, :l2_learning, :neural_engine, :predict],
      [:prismatic_3nl, :l2_learning, :model_registry, :register],
      [:prismatic_3nl, :l2_learning, :model_registry, :hot_swap],
      [:prismatic_3nl, :l2_learning, :pattern_recognizer, :recognize],
      [:prismatic_3nl, :l2_learning, :memory_network, :remember],
      [:prismatic_3nl, :l2_learning, :memory_network, :recall]
    ]

    :telemetry.attach_many(
      "prismatic-3nl-telemetry-handler",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )

    Logger.info("[Prismatic3NL] Telemetry handlers attached")
  end

  @doc false
  def handle_telemetry_event(event_name, measurements, metadata, _config) do
    # Log telemetry events at debug level
    event_str = event_name |> Enum.join(".")

    Logger.debug(
      "[Prismatic3NL.Telemetry] #{event_str} | " <>
        "Measurements: #{inspect(measurements)} | " <>
        "Metadata: #{inspect(metadata)}"
    )
  end

  defp emit_startup_telemetry do
    :telemetry.execute(
      [:prismatic_3nl, :application, :start],
      %{system_time: System.system_time(:millisecond)},
      %{version: Application.spec(:prismatic_3nl, :vsn) |> to_string()}
    )
  end

  defp log_system_info do
    info = Prismatic3NL.info()

    Logger.info("""
    [Prismatic3NL] System Information:
      Name: #{info.name}
      Version: #{info.version}
      Layers: #{info.layers |> Enum.join(", ")}
      Features: #{info.features |> Enum.take(5) |> Enum.join(", ")}...
      Status: #{info.status}
    """)
  end
end
