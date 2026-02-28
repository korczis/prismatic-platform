defmodule PrismaticSignals do
  @moduledoc """
  Public API for Prismatic Signals - Real-time Signal Ingestion and DWT Integration.

  This module provides the main interface for ingesting time-series signals,
  querying weak signal detections, and measuring turbulence for decision gating.

  ## Philosophy

  PrismaticSignals is a SENSOR layer, not a decision maker. It:
  - Ingests temporal signals from various sources
  - Applies multiscale DWT analysis for weak signal detection
  - Measures epistemic turbulence for decision integrity
  - Provides evidence to higher-level decision systems

  It does NOT:
  - Make decisions
  - Provide semantic interpretations
  - Override other system logic

  ## Examples

      # Ingest confidence signal
      PrismaticSignals.ingest("session_123", :confidence, System.system_time(:millisecond), 0.85)

      # Query weak signals for context
      weak_signals = PrismaticSignals.weak_signals("session_123")

      # Check turbulence for decision gating
      turb = PrismaticSignals.turbulence("session_123")
      if turb.level in [:high, :critical] do
        # Gate decision: HOLD/DEFER
      end

  """

  alias PrismaticSignals.{StreamWorker, Types, MetricsCollector}

  require Logger

  @typedoc "Options for querying weak signals"
  @type query_opts :: [
          since: DateTime.t(),
          limit: pos_integer(),
          min_strength: float(),
          channels: [Types.channel_id()]
        ]

  # ============================================================================
  # Public API - Signal Ingestion
  # ============================================================================

  @doc """
  Ingest a single signal sample into the specified context and channel.

  This is the primary entry point for all time-series data flowing into
  the weak signal detection system.

  ## Parameters

  - `context_id` - Identifier for the signal context (e.g., session ID)
  - `channel_id` - Signal channel (e.g., :confidence, :uncertainty)
  - `timestamp` - Unix timestamp in milliseconds
  - `value` - Numerical signal value

  ## Examples

      # Ingest confidence measurement
      :ok = PrismaticSignals.ingest("analysis_001", :confidence, 1609459200000, 0.92)

      # Ingest uncertainty measurement
      :ok = PrismaticSignals.ingest("analysis_001", :uncertainty, 1609459201000, 0.05)

      # Ingest event rate
      :ok = PrismaticSignals.ingest("system_global", :event_rate, timestamp, 15.3)

  """
  @spec ingest(Types.context_id(), Types.channel_id(), Types.timestamp(), float()) ::
          :ok | {:error, term()}
  def ingest(context_id, channel_id, timestamp, value) when is_number(value) do
    sample = %{
      channel_id: channel_id,
      timestamp: timestamp,
      value: Float.round(value / 1.0, 6),  # Ensure float, round to 6 decimals
      metadata: %{}
    }

    # Ensure stream worker exists for this context
    case ensure_stream_worker(context_id) do
      {:ok, _pid} ->
        # Send sample to worker
        GenServer.cast(
          {:via, Registry, {PrismaticSignals.ContextRegistry, context_id}},
          {:ingest_sample, sample}
        )

        # Update metrics
        MetricsCollector.increment_sample_count(context_id, channel_id)
        :ok

      {:error, reason} ->
        Logger.error("Failed to ensure stream worker for context #{context_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Public API - Querying
  # ============================================================================

  @doc """
  Query weak signals detected for the given context.

  Returns a list of weak signal candidates detected by multiscale DWT analysis,
  sorted by detection time (most recent first).

  ## Options

  - `:since` - Only return signals detected after this timestamp
  - `:limit` - Maximum number of signals to return (default: 50)
  - `:min_strength` - Minimum strength threshold (default: 0.0)
  - `:channels` - Filter by specific channels (default: all channels)

  ## Examples

      # Get all weak signals
      signals = PrismaticSignals.weak_signals("analysis_001")

      # Get recent high-strength signals
      signals = PrismaticSignals.weak_signals("analysis_001",
        since: DateTime.add(DateTime.utc_now(), -3600, :second),
        min_strength: 0.7
      )

  """
  @spec weak_signals(Types.context_id(), query_opts()) :: [Types.weak_signal()]
  def weak_signals(context_id, opts \\ []) do
    case Registry.lookup(PrismaticSignals.ContextRegistry, context_id) do
      [{pid, _}] ->
        GenServer.call(pid, {:get_weak_signals, opts})

      [] ->
        []
    end
  end

  @doc """
  Get current turbulence measure for the context.

  Turbulence indicates epistemic instability and can be used by decision
  systems to gate actions (HOLD/DEFER) during periods of high uncertainty.

  Returns a turbulence structure with:
  - Overall turbulence value (0.0..1.0+)
  - Categorical level (:low, :medium, :high, :critical)
  - Component measures (detail energy, entropy, etc.)

  ## Examples

      turb = PrismaticSignals.turbulence("session_123")

      case turb.level do
        :low -> :proceed
        :medium -> :proceed_with_caution
        :high -> :defer
        :critical -> :hold
      end

  """
  @spec turbulence(Types.context_id()) :: Types.turbulence() | nil
  def turbulence(context_id) do
    case Registry.lookup(PrismaticSignals.ContextRegistry, context_id) do
      [{pid, _}] ->
        GenServer.call(pid, :get_turbulence)

      [] ->
        nil
    end
  end

  @doc """
  Get a complete snapshot of the signal state for debugging or UI display.

  Returns current samples, weak signals, turbulence, and statistics
  for the specified context.
  """
  @spec snapshot(Types.context_id()) :: Types.snapshot() | nil
  def snapshot(context_id) do
    case Registry.lookup(PrismaticSignals.ContextRegistry, context_id) do
      [{pid, _}] ->
        GenServer.call(pid, :get_snapshot)

      [] ->
        nil
    end
  end

  # ============================================================================
  # Public API - Management
  # ============================================================================

  @doc """
  Start monitoring a new context with optional configuration.

  Creates a dedicated StreamWorker for the context if it doesn't exist.
  """
  @spec start_context(Types.context_id(), Types.config()) :: {:ok, pid()} | {:error, term()}
  def start_context(context_id, config \\ Types.default_config()) do
    ensure_stream_worker(context_id, config)
  end

  @doc """
  Stop monitoring a context and clean up resources.
  """
  @spec stop_context(Types.context_id()) :: :ok
  def stop_context(context_id) do
    case Registry.lookup(PrismaticSignals.ContextRegistry, context_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(PrismaticSignals.StreamSupervisor, pid)

      [] ->
        :ok
    end
  end

  @doc """
  List all active contexts.
  """
  @spec list_contexts() :: [Types.context_id()]
  def list_contexts do
    Registry.select(PrismaticSignals.ContextRegistry, [{{:"$1", :"$2", :"$3"}, [], [:"$1"]}])
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp ensure_stream_worker(context_id, config \\ Types.default_config()) do
    case Registry.lookup(PrismaticSignals.ContextRegistry, context_id) do
      [{pid, _}] when is_pid(pid) ->
        {:ok, pid}

      [] ->
        # Start new worker
        child_spec = %{
          id: {StreamWorker, context_id},
          start: {StreamWorker, :start_link, [context_id, config]},
          restart: :temporary
        }

        case DynamicSupervisor.start_child(PrismaticSignals.StreamSupervisor, child_spec) do
          {:ok, pid} -> {:ok, pid}
          {:error, {:already_started, pid}} -> {:ok, pid}
          error -> error
        end
    end
  end
end
