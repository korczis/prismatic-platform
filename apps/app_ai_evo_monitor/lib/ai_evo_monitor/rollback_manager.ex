defmodule AppAiEvoMonitor.RollbackManager do
  @moduledoc """
  Automated rollback management for AI system evolution.

  Provides rollback execution, safety assessment, and rollback history
  tracking. Determines when rollback is warranted based on bifurcation
  detection, drift analysis, and safety constraints.

  ## Usage

      # Check if rollback is needed
      analysis = %{bifurcation: %{detected: true, type: :hopf}, drift: %{detected: true, magnitude: 0.5}}
      AppAiEvoMonitor.RollbackManager.should_rollback?("ai-001", analysis)
      #=> true

      # Execute rollback
      {:ok, record} = AppAiEvoMonitor.RollbackManager.rollback("ai-001", "v1.0")

  """

  alias AppAiEvoMonitor.VersionControl

  @table :ai_evo_monitor_rollbacks

  @type entity_id :: String.t()
  @type version :: String.t()
  @type rollback_record :: %{
          id: String.t(),
          entity_id: entity_id(),
          from_version: version() | nil,
          to_version: version(),
          reason: String.t(),
          timestamp: DateTime.t(),
          success: boolean()
        }

  @doc """
  Initializes the ETS table for rollback history storage.
  """
  @spec init() :: :ok
  def init do
    try do
      :ets.new(@table, [:bag, :public, :named_table])
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  @doc """
  Executes a rollback to a specific checkpoint version.

  Verifies the checkpoint exists, creates a rollback record, and emits
  telemetry. The actual state restoration is recorded for audit purposes.

  ## Parameters

  - `entity_id` - Entity to roll back
  - `version` - Target checkpoint version to restore

  ## Options

  - `:reason` - Reason for rollback (default: "manual rollback")

  ## Examples

      {:ok, record} = AppAiEvoMonitor.RollbackManager.rollback("ai-001", "v1.0")
      record.success
      #=> true

  """
  @spec rollback(entity_id(), version(), keyword()) :: {:ok, rollback_record()} | {:error, term()}
  def rollback(entity_id, version, opts \\ []) when is_binary(entity_id) and is_binary(version) do
    init()

    case VersionControl.get_checkpoint(entity_id, version) do
      {:ok, _checkpoint} ->
        current_version =
          case VersionControl.latest(entity_id) do
            {:ok, current} -> current.version
            {:error, _} -> nil
          end

        reason = Keyword.get(opts, :reason, "manual rollback")

        record =
          create_rollback_record(entity_id, %{from: current_version, to: version, reason: reason})

        :ets.insert(@table, {entity_id, record})

        :telemetry.execute(
          [:ai_evo_monitor, :rollback, :executed],
          %{count: 1},
          %{entity_id: entity_id, from: current_version, to: version}
        )

        {:ok, record}

      {:error, :not_found} ->
        {:error, :checkpoint_not_found}
    end
  end

  @doc """
  Determines whether a rollback is warranted based on analysis results.

  Evaluates bifurcation detection results, drift analysis, and metric
  degradation to decide if rollback is necessary.

  ## Decision Criteria

  - Critical bifurcation detected (Hopf or saddle-node with high confidence)
  - Drift detected with magnitude > 0.3
  - Any analysis indicates `unsafe: true`

  ## Parameters

  - `entity_id` - Entity identifier
  - `analysis` - Map containing `:bifurcation` and/or `:drift` results

  ## Examples

      analysis = %{
        bifurcation: %{detected: true, type: :hopf, confidence: 0.9},
        drift: %{detected: true, magnitude: 0.5}
      }
      AppAiEvoMonitor.RollbackManager.should_rollback?("ai-001", analysis)
      #=> true

  """
  @spec should_rollback?(entity_id(), map()) :: boolean()
  def should_rollback?(_entity_id, analysis) when is_map(analysis) do
    bifurcation = Map.get(analysis, :bifurcation, %{})
    drift = Map.get(analysis, :drift, %{})

    Map.get(analysis, :unsafe, false) or
      bifurcation_warrants_rollback?(bifurcation) or
      drift_warrants_rollback?(drift) or
      combined_signals_warrant_rollback?(bifurcation, drift)
  end

  def should_rollback?(_entity_id, _analysis), do: false

  defp bifurcation_warrants_rollback?(bifurcation) do
    Map.get(bifurcation, :detected, false) and
      Map.get(bifurcation, :type, :none) in [:hopf, :saddle_node] and
      Map.get(bifurcation, :confidence, 0.0) > 0.7
  end

  defp drift_warrants_rollback?(drift) do
    Map.get(drift, :detected, false) and Map.get(drift, :magnitude, 0.0) > 0.3
  end

  defp combined_signals_warrant_rollback?(bifurcation, drift) do
    Map.get(bifurcation, :detected, false) and Map.get(drift, :detected, false)
  end

  @doc """
  Finds the most recent safe checkpoint for an entity.

  Scans checkpoints in reverse chronological order and returns the
  first one marked as safe.

  ## Examples

      {:ok, checkpoint} = AppAiEvoMonitor.RollbackManager.safe_checkpoint("ai-001")

  """
  @spec safe_checkpoint(entity_id()) :: {:ok, map()} | {:error, :no_safe_checkpoint}
  def safe_checkpoint(entity_id) when is_binary(entity_id) do
    {:ok, checkpoints} = VersionControl.list_checkpoints(entity_id)

    safe =
      checkpoints
      |> Enum.reverse()
      |> Enum.find(fn cp -> Map.get(cp, :safe, false) end)

    case safe do
      nil -> {:error, :no_safe_checkpoint}
      checkpoint -> {:ok, checkpoint}
    end
  end

  @doc """
  Creates an immutable rollback record for audit purposes.

  ## Parameters

  - `entity_id` - Entity being rolled back
  - `details` - Map with `:from`, `:to`, and `:reason` keys

  ## Examples

      record = AppAiEvoMonitor.RollbackManager.create_rollback_record("ai-001", %{from: "v2.0", to: "v1.0", reason: "drift"})

  """
  @spec create_rollback_record(entity_id(), map()) :: rollback_record()
  def create_rollback_record(entity_id, details) when is_binary(entity_id) and is_map(details) do
    %{
      id: "rb_#{System.unique_integer([:positive])}",
      entity_id: entity_id,
      from_version: Map.get(details, :from),
      to_version: Map.get(details, :to, "unknown"),
      reason: Map.get(details, :reason, "unspecified"),
      timestamp: DateTime.utc_now(),
      success: true
    }
  end

  @doc """
  Lists all rollback records for an entity.

  ## Examples

      {:ok, records} = AppAiEvoMonitor.RollbackManager.list_rollbacks("ai-001")

  """
  @spec list_rollbacks(entity_id()) :: {:ok, [rollback_record()]}
  def list_rollbacks(entity_id) when is_binary(entity_id) do
    init()

    records =
      @table
      |> :ets.lookup(entity_id)
      |> Enum.map(fn {_key, record} -> record end)
      |> Enum.sort_by(& &1.timestamp, {:asc, DateTime})

    {:ok, records}
  end
end
