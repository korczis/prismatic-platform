defmodule AppAiEvoMonitor do
  @moduledoc """
  Evolution Monitoring Engine for AI systems.

  Tracks AI system evolution over time, detects bifurcation points
  (sudden behavioral changes), detects concept drift, manages AI
  versions through checkpointing, and provides automated rollback
  on dangerous evolution patterns.

  Implements Alignable, Evolvable, Observable, Configurable, and
  Measurable traits from PrismaticAiAlignmentCore.

  ## Usage

      # Start monitoring an AI entity
      {:ok, status} = AppAiEvoMonitor.start_monitor(entity_id: "ai-001", metrics: [:accuracy, :loss])

      # Record observations
      :ok = AppAiEvoMonitor.record_observation("ai-001", %{metric: :accuracy, value: 0.95})

      # Detect bifurcation in a time series
      {:ok, result} = AppAiEvoMonitor.detect_bifurcation(time_series: [0.1, 0.2, 0.8, 0.9], detector: :hopf)

      # Detect concept drift
      {:ok, drift} = AppAiEvoMonitor.detect_drift(observations: [0.1, 0.1, 0.9, 0.9], method: :page_hinkley)

      # Create checkpoint
      {:ok, checkpoint} = AppAiEvoMonitor.checkpoint("ai-001", %{version: "v1.0", state: %{}, metrics: %{}})

      # Rollback if needed
      {:ok, record} = AppAiEvoMonitor.rollback("ai-001", "v1.0")

      # Get evolution history
      {:ok, history} = AppAiEvoMonitor.get_history("ai-001")

  """

  alias AppAiEvoMonitor.{
    BifurcationDetector,
    DriftDetector,
    EvolutionHistory,
    MycelialBridge,
    RollbackManager,
    VersionControl
  }

  # Monitoring

  @doc """
  Starts monitoring an AI entity.

  Initializes monitoring infrastructure for the specified entity,
  including history tracking and version control.

  ## Options

  - `:entity_id` - Unique identifier for the entity (required)
  - `:metrics` - List of metrics to track (default: `[]`)
  - `:bifurcation_detectors` - List of bifurcation detector types (default: `[:hopf, :saddle_node]`)

  ## Examples

      {:ok, status} = AppAiEvoMonitor.start_monitor(entity_id: "ai-001", metrics: [:accuracy])

  """
  @spec start_monitor(keyword()) :: {:ok, map()} | {:error, term()}
  def start_monitor(opts \\ []) do
    entity_id = Keyword.get(opts, :entity_id)

    if entity_id == nil do
      {:error, :missing_entity_id}
    else
      metrics = Keyword.get(opts, :metrics, [])
      detectors = Keyword.get(opts, :bifurcation_detectors, [:hopf, :saddle_node])

      EvolutionHistory.init()
      VersionControl.init()

      :telemetry.execute(
        [:ai_evo_monitor, :monitor, :started],
        %{count: 1},
        %{entity_id: entity_id}
      )

      {:ok,
       %{
         entity_id: entity_id,
         metrics: metrics,
         bifurcation_detectors: detectors,
         status: :active,
         started_at: DateTime.utc_now()
       }}
    end
  end

  @doc """
  Records a metric observation for an entity.

  ## Parameters

  - `entity_id` - Entity being monitored
  - `observation` - Map with `:metric`, `:value`, and optional `:timestamp`

  ## Examples

      :ok = AppAiEvoMonitor.record_observation("ai-001", %{metric: :accuracy, value: 0.95})

  """
  @spec record_observation(String.t(), map()) :: :ok | {:error, term()}
  def record_observation(entity_id, observation) do
    EvolutionHistory.record(entity_id, observation)
  end

  # Bifurcation Detection

  @doc """
  Detects bifurcation points in a time series.

  Analyzes the provided time series using the specified detector type
  to identify critical behavioral transitions.

  ## Options

  - `:time_series` - List of numeric values (required)
  - `:detector` - Detector type (`:hopf`, `:saddle_node`, `:pitchfork`, `:transcritical`). Default: `:hopf`

  ## Examples

      {:ok, result} = AppAiEvoMonitor.detect_bifurcation(time_series: [0.1, 0.1, 0.8, 0.9], detector: :hopf)
      result.detected
      #=> true

  """
  @spec detect_bifurcation(keyword()) :: {:ok, map()} | {:error, term()}
  def detect_bifurcation(opts \\ []) do
    time_series = Keyword.get(opts, :time_series)
    detector = Keyword.get(opts, :detector, :hopf)

    if time_series == nil do
      {:error, :missing_time_series}
    else
      result = BifurcationDetector.detect(time_series, detector)
      {:ok, result}
    end
  end

  # Drift Detection

  @doc """
  Detects concept drift in a sequence of observations.

  ## Options

  - `:observations` - List of numeric values (required)
  - `:method` - Detection method (`:page_hinkley`, `:adwin`, `:kswin`). Default: `:page_hinkley`

  ## Examples

      {:ok, drift} = AppAiEvoMonitor.detect_drift(observations: [0.1, 0.1, 0.9, 0.9])
      drift.detected
      #=> true

  """
  @spec detect_drift(keyword()) :: {:ok, map()} | {:error, term()}
  def detect_drift(opts \\ []) do
    observations = Keyword.get(opts, :observations)
    method = Keyword.get(opts, :method, :page_hinkley)

    if observations == nil do
      {:error, :missing_observations}
    else
      result = DriftDetector.detect(observations, method: method)
      {:ok, result}
    end
  end

  # Version Control

  @doc """
  Creates a versioned checkpoint of an entity's state.

  ## Parameters

  - `entity_id` - Entity identifier
  - `spec` - Checkpoint specification with `:version`, `:state`, `:metrics`

  ## Examples

      {:ok, cp} = AppAiEvoMonitor.checkpoint("ai-001", %{version: "v1.0", state: %{}, metrics: %{}})

  """
  @spec checkpoint(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def checkpoint(entity_id, spec) do
    VersionControl.checkpoint(entity_id, spec)
  end

  # Rollback

  @doc """
  Rolls back an entity to a previous checkpoint version.

  ## Parameters

  - `entity_id` - Entity to roll back
  - `version` - Target checkpoint version

  ## Examples

      {:ok, record} = AppAiEvoMonitor.rollback("ai-001", "v1.0")

  """
  @spec rollback(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def rollback(entity_id, version, opts \\ []) do
    RollbackManager.rollback(entity_id, version, opts)
  end

  # History

  @doc """
  Retrieves the full evolution history for an entity.

  ## Examples

      {:ok, history} = AppAiEvoMonitor.get_history("ai-001")

  """
  @spec get_history(String.t()) :: {:ok, [map()]}
  def get_history(entity_id) do
    EvolutionHistory.get_history(entity_id)
  end

  @doc """
  Gets the current monitoring status for an entity.

  Aggregates history, checkpoints, and rollback information into
  a comprehensive status report.

  ## Examples

      {:ok, status} = AppAiEvoMonitor.get_status("ai-001")

  """
  @spec get_status(String.t()) :: {:ok, map()}
  def get_status(entity_id) when is_binary(entity_id) do
    {:ok, history} = EvolutionHistory.get_history(entity_id)
    {:ok, checkpoints} = VersionControl.list_checkpoints(entity_id)
    {:ok, rollbacks} = RollbackManager.list_rollbacks(entity_id)

    {:ok,
     %{
       entity_id: entity_id,
       observation_count: length(history),
       checkpoint_count: length(checkpoints),
       rollback_count: length(rollbacks),
       latest_checkpoint:
         case VersionControl.latest(entity_id) do
           {:ok, cp} -> cp.version
           _ -> nil
         end,
       status: :active,
       timestamp: DateTime.utc_now()
     }}
  end

  # Mycelial

  @doc """
  Propagates an evolution event through the mycelial knowledge network.

  ## Examples

      :ok = AppAiEvoMonitor.propagate(%{type: :evolution, data: %{}})

  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(event), do: MycelialBridge.propagate(event)

  @doc """
  Creates a knowledge state for mycelial synchronization.

  ## Examples

      {:ok, state} = AppAiEvoMonitor.create_knowledge(:evolution, %{generation: 5})

  """
  @spec create_knowledge(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_knowledge(domain, data), do: MycelialBridge.create_knowledge(domain, data)
end
