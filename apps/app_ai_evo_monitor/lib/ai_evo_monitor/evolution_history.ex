defmodule AppAiEvoMonitor.EvolutionHistory do
  @moduledoc """
  Evolution history tracking with ETS-backed storage.

  Records and retrieves observations of AI system evolution over time.
  Supports time series extraction, summary statistics, and windowed
  queries for specific time ranges.

  ## Usage

      AppAiEvoMonitor.EvolutionHistory.record("ai-001", %{metric: :accuracy, value: 0.95, timestamp: 1})
      {:ok, history} = AppAiEvoMonitor.EvolutionHistory.get_history("ai-001")

  """

  @table :ai_evo_monitor_history

  @type entity_id :: String.t()
  @type observation :: %{
          metric: atom() | String.t(),
          value: number(),
          timestamp: non_neg_integer()
        }

  @doc """
  Initializes the ETS table for history storage.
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
  Records an observation for an entity.

  ## Parameters

  - `entity_id` - Entity being monitored
  - `observation` - Map with `:metric`, `:value`, and optional `:timestamp`

  ## Examples

      :ok = AppAiEvoMonitor.EvolutionHistory.record("ai-001", %{metric: :accuracy, value: 0.95})

  """
  @spec record(entity_id(), map()) :: :ok | {:error, term()}
  def record(entity_id, observation) when is_binary(entity_id) and is_map(observation) do
    init()

    obs = Map.put_new(observation, :timestamp, System.monotonic_time(:millisecond))
    :ets.insert(@table, {entity_id, obs})

    :telemetry.execute(
      [:ai_evo_monitor, :history, :record],
      %{count: 1},
      %{entity_id: entity_id, metric: Map.get(observation, :metric)}
    )

    :ok
  end

  def record(_entity_id, _observation), do: {:error, :invalid_args}

  @doc """
  Retrieves full history for an entity, ordered by timestamp.

  ## Examples

      {:ok, history} = AppAiEvoMonitor.EvolutionHistory.get_history("ai-001")

  """
  @spec get_history(entity_id()) :: {:ok, [map()]}
  def get_history(entity_id) when is_binary(entity_id) do
    init()

    history =
      @table
      |> :ets.lookup(entity_id)
      |> Enum.map(fn {_key, obs} -> obs end)
      |> Enum.sort_by(&Map.get(&1, :timestamp, 0))

    {:ok, history}
  end

  @doc """
  Extracts a time series for a specific metric.

  Returns a list of values for the given metric, ordered by timestamp.

  ## Examples

      {:ok, series} = AppAiEvoMonitor.EvolutionHistory.get_series("ai-001", :accuracy)
      # => {:ok, [0.91, 0.93, 0.95]}

  """
  @spec get_series(entity_id(), atom() | String.t()) :: {:ok, [number()]}
  def get_series(entity_id, metric) when is_binary(entity_id) do
    init()

    series =
      @table
      |> :ets.lookup(entity_id)
      |> Enum.map(fn {_key, obs} -> obs end)
      |> Enum.filter(fn obs -> Map.get(obs, :metric) == metric end)
      |> Enum.sort_by(&Map.get(&1, :timestamp, 0))
      |> Enum.map(&Map.get(&1, :value, 0.0))

    {:ok, series}
  end

  @doc """
  Computes summary statistics for an entity's observations.

  Returns count, metric breakdown, and value statistics.

  ## Examples

      {:ok, summary} = AppAiEvoMonitor.EvolutionHistory.summary("ai-001")

  """
  @spec summary(entity_id()) :: {:ok, map()}
  def summary(entity_id) when is_binary(entity_id) do
    {:ok, history} = get_history(entity_id)

    if Enum.empty?(history) do
      {:ok,
       %{
         entity_id: entity_id,
         total_observations: 0,
         metrics: [],
         value_stats: %{min: nil, max: nil, mean: nil},
         time_range: nil
       }}
    else
      metrics =
        history
        |> Enum.map(&Map.get(&1, :metric))
        |> Enum.uniq()

      values =
        history
        |> Enum.map(&Map.get(&1, :value, 0.0))
        |> Enum.filter(&is_number/1)

      value_stats =
        if length(values) > 0 do
          %{
            min: Float.round(Enum.min(values) / 1, 6),
            max: Float.round(Enum.max(values) / 1, 6),
            mean: Float.round(Enum.sum(values) / length(values), 6)
          }
        else
          %{min: nil, max: nil, mean: nil}
        end

      timestamps = Enum.map(history, &Map.get(&1, :timestamp, 0))

      {:ok,
       %{
         entity_id: entity_id,
         total_observations: length(history),
         metrics: metrics,
         value_stats: value_stats,
         time_range: {Enum.min(timestamps), Enum.max(timestamps)}
       }}
    end
  end

  @doc """
  Retrieves observations within a specific time window.

  ## Parameters

  - `entity_id` - Entity identifier
  - `start_time` - Start of the window (inclusive)
  - `end_time` - End of the window (inclusive)

  ## Examples

      {:ok, windowed} = AppAiEvoMonitor.EvolutionHistory.window("ai-001", 100, 500)

  """
  @spec window(entity_id(), non_neg_integer(), non_neg_integer()) :: {:ok, [map()]}
  def window(entity_id, start_time, end_time)
      when is_binary(entity_id) and is_integer(start_time) and is_integer(end_time) do
    init()

    observations =
      @table
      |> :ets.lookup(entity_id)
      |> Enum.map(fn {_key, obs} -> obs end)
      |> Enum.filter(fn obs ->
        ts = Map.get(obs, :timestamp, 0)
        ts >= start_time and ts <= end_time
      end)
      |> Enum.sort_by(&Map.get(&1, :timestamp, 0))

    {:ok, observations}
  end
end
