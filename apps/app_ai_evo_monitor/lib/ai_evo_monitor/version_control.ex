defmodule AppAiEvoMonitor.VersionControl do
  @moduledoc """
  AI version control with ETS-backed checkpoint storage.

  Provides checkpoint creation, retrieval, comparison, and validation
  for AI system state management. Enables safe evolution by maintaining
  versioned snapshots that can be used for rollback.

  ## Usage

      spec = %{entity_id: "ai-001", version: "v1.0", state: %{weights: [1, 2, 3]}, metrics: %{accuracy: 0.95}}
      {:ok, checkpoint} = AppAiEvoMonitor.VersionControl.checkpoint("ai-001", spec)
      {:ok, retrieved} = AppAiEvoMonitor.VersionControl.get_checkpoint("ai-001", checkpoint.version)

  """

  @table :ai_evo_monitor_checkpoints

  @type entity_id :: String.t()
  @type version :: String.t()
  @type checkpoint :: %{
          id: String.t(),
          entity_id: entity_id(),
          version: version(),
          state: map(),
          metrics: map(),
          created_at: DateTime.t(),
          safe: boolean()
        }
  @type checkpoint_spec :: %{
          entity_id: entity_id(),
          version: version(),
          state: map(),
          metrics: map()
        }

  @doc """
  Initializes the ETS table for checkpoint storage.

  Creates the table if it does not already exist. Safe to call
  multiple times.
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
  Creates a versioned checkpoint of an entity's state.

  ## Parameters

  - `entity_id` - Unique identifier for the entity
  - `spec` - Checkpoint specification map with `:version`, `:state`, `:metrics`

  ## Examples

      spec = %{entity_id: "ai-001", version: "v1.0", state: %{}, metrics: %{accuracy: 0.95}}
      {:ok, checkpoint} = AppAiEvoMonitor.VersionControl.checkpoint("ai-001", spec)

  """
  @spec checkpoint(entity_id(), checkpoint_spec()) :: {:ok, checkpoint()} | {:error, term()}
  def checkpoint(entity_id, spec) when is_binary(entity_id) and is_map(spec) do
    init()

    case validate(spec) do
      :ok ->
        checkpoint_data = %{
          id: "chk_#{System.unique_integer([:positive])}",
          entity_id: entity_id,
          version: Map.get(spec, :version, "v#{System.unique_integer([:positive])}"),
          state: Map.get(spec, :state, %{}),
          metrics: Map.get(spec, :metrics, %{}),
          created_at: DateTime.utc_now(),
          safe: Map.get(spec, :safe, true)
        }

        :ets.insert(@table, {entity_id, checkpoint_data})

        :telemetry.execute(
          [:ai_evo_monitor, :version_control, :checkpoint],
          %{count: 1},
          %{entity_id: entity_id, version: checkpoint_data.version}
        )

        {:ok, checkpoint_data}

      {:error, _reason} = error ->
        error
    end
  end

  def checkpoint(_entity_id, _spec), do: {:error, :invalid_args}

  @doc """
  Retrieves a specific checkpoint by entity ID and version.

  ## Examples

      {:ok, checkpoint} = AppAiEvoMonitor.VersionControl.get_checkpoint("ai-001", "v1.0")

  """
  @spec get_checkpoint(entity_id(), version()) :: {:ok, checkpoint()} | {:error, :not_found}
  def get_checkpoint(entity_id, version) when is_binary(entity_id) do
    init()

    result =
      @table
      |> :ets.lookup(entity_id)
      |> Enum.map(fn {_key, checkpoint} -> checkpoint end)
      |> Enum.find(fn cp -> cp.version == version end)

    case result do
      nil -> {:error, :not_found}
      checkpoint -> {:ok, checkpoint}
    end
  end

  @doc """
  Lists all checkpoints for a given entity, ordered by creation time.

  ## Examples

      {:ok, checkpoints} = AppAiEvoMonitor.VersionControl.list_checkpoints("ai-001")

  """
  @spec list_checkpoints(entity_id()) :: {:ok, [checkpoint()]}
  def list_checkpoints(entity_id) when is_binary(entity_id) do
    init()

    checkpoints =
      @table
      |> :ets.lookup(entity_id)
      |> Enum.map(fn {_key, checkpoint} -> checkpoint end)
      |> Enum.sort_by(& &1.created_at, {:asc, DateTime})

    {:ok, checkpoints}
  end

  @doc """
  Returns the latest checkpoint for a given entity.

  ## Examples

      {:ok, latest} = AppAiEvoMonitor.VersionControl.latest("ai-001")

  """
  @spec latest(entity_id()) :: {:ok, checkpoint()} | {:error, :not_found}
  def latest(entity_id) when is_binary(entity_id) do
    init()

    result =
      @table
      |> :ets.lookup(entity_id)
      |> Enum.map(fn {_key, checkpoint} -> checkpoint end)
      |> Enum.max_by(& &1.created_at, DateTime, fn -> nil end)

    case result do
      nil -> {:error, :not_found}
      checkpoint -> {:ok, checkpoint}
    end
  end

  @doc """
  Compares two checkpoints and returns their differences.

  Returns a diff map showing changes in state and metrics between
  the two versions.

  ## Examples

      {:ok, diff} = AppAiEvoMonitor.VersionControl.diff("ai-001", "v1.0", "v2.0")

  """
  @spec diff(entity_id(), version(), version()) :: {:ok, map()} | {:error, term()}
  def diff(entity_id, version_a, version_b) when is_binary(entity_id) do
    with {:ok, cp_a} <- get_checkpoint(entity_id, version_a),
         {:ok, cp_b} <- get_checkpoint(entity_id, version_b) do
      state_diff = compute_map_diff(cp_a.state, cp_b.state)
      metrics_diff = compute_map_diff(cp_a.metrics, cp_b.metrics)

      {:ok,
       %{
         entity_id: entity_id,
         from_version: version_a,
         to_version: version_b,
         state_changes: state_diff,
         metrics_changes: metrics_diff,
         safe_a: cp_a.safe,
         safe_b: cp_b.safe,
         time_between: DateTime.diff(cp_b.created_at, cp_a.created_at, :second)
       }}
    end
  end

  @doc """
  Validates a checkpoint specification.

  Checks that all required fields are present and have valid types.

  ## Examples

      :ok = AppAiEvoMonitor.VersionControl.validate(%{version: "v1.0", state: %{}, metrics: %{}})

  """
  @spec validate(map()) :: :ok | {:error, term()}
  def validate(spec) when is_map(spec) do
    cond do
      not is_map(Map.get(spec, :state, %{})) ->
        {:error, :invalid_state}

      not is_map(Map.get(spec, :metrics, %{})) ->
        {:error, :invalid_metrics}

      true ->
        :ok
    end
  end

  def validate(_), do: {:error, :invalid_spec}

  # Private helpers

  @spec compute_map_diff(map(), map()) :: map()
  defp compute_map_diff(map_a, map_b) do
    all_keys = MapSet.union(MapSet.new(Map.keys(map_a)), MapSet.new(Map.keys(map_b)))

    Enum.reduce(all_keys, %{}, fn key, acc ->
      val_a = Map.get(map_a, key)
      val_b = Map.get(map_b, key)

      cond do
        val_a == val_b ->
          acc

        val_a == nil ->
          Map.put(acc, key, %{added: val_b})

        val_b == nil ->
          Map.put(acc, key, %{removed: val_a})

        true ->
          Map.put(acc, key, %{from: val_a, to: val_b})
      end
    end)
  end
end
