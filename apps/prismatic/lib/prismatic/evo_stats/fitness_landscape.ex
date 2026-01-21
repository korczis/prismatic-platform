defmodule Prismatic.EvoStats.FitnessLandscape do
  @moduledoc """
  ETS-backed fitness cache with spatial indexing for parameter space queries.

  Features:
  - Cache fitness evaluations to avoid re-computation
  - Track parameter space exploration
  - Multi-objective Pareto frontier
  - Confidence intervals from MC samples
  - TTL-based expiration

  ## Architecture

  Uses two ETS tables:
  - `:evo_stats_fitness_cache` - Main cache (key -> fitness, params, metadata)
  - `:evo_stats_pareto_front` - Pareto frontier for multi-objective optimization
  """

  use GenServer

  require Logger

  @cache_table :evo_stats_fitness_cache
  @pareto_table :evo_stats_pareto_front
  @default_ttl :timer.hours(1)
  @cleanup_interval :timer.minutes(5)

  @type fitness_entry :: %{
          fitness: float(),
          params: map(),
          confidence_interval: {float(), float()} | nil,
          sample_size: pos_integer(),
          created_at: DateTime.t(),
          expires_at: DateTime.t()
        }

  @type pareto_point :: %{
          params: map(),
          objectives: %{atom() => float()},
          crowding_distance: float(),
          dominance_rank: pos_integer(),
          hypervolume: float()
        }

  @type objective :: %{
          name: atom(),
          weight: float(),
          minimize: boolean(),
          constraint: {float(), float()} | nil
        }

  # Client API

  @doc """
  Starts the FitnessLandscape GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generates a cache key for given parameters.
  """
  @spec cache_key(map()) :: String.t()
  def cache_key(params) when is_map(params) do
    params
    |> Enum.sort()
    |> :erlang.term_to_binary()
    |> :erlang.md5()
    |> Base.encode16(case: :lower)
  end

  @doc """
  Looks up fitness for a cache key.

  Returns `{:ok, fitness}` if found, `:miss` otherwise.
  """
  @spec lookup(String.t()) :: {:ok, float()} | :miss
  def lookup(key) do
    case :ets.lookup(@cache_table, key) do
      [{^key, entry}] ->
        if DateTime.compare(DateTime.utc_now(), entry.expires_at) == :lt do
          {:ok, entry.fitness}
        else
          :miss
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError ->
      :miss
  end

  @doc """
  Stores fitness value for a cache key.

  ## Options

    * `:confidence_interval` - `{lower, upper}` bounds
    * `:sample_size` - Number of MC samples used
    * `:ttl` - Time-to-live in milliseconds
  """
  @spec store(String.t(), float(), map(), keyword()) :: :ok
  def store(key, fitness, params, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    confidence_interval = Keyword.get(opts, :confidence_interval)
    sample_size = Keyword.get(opts, :sample_size, 0)

    now = DateTime.utc_now()

    entry = %{
      fitness: fitness,
      params: params,
      confidence_interval: confidence_interval,
      sample_size: sample_size,
      created_at: now,
      expires_at: DateTime.add(now, ttl, :millisecond)
    }

    :ets.insert(@cache_table, {key, entry})
    :ok
  rescue
    ArgumentError ->
      :ok
  end

  @doc """
  Returns all cached fitness entries.
  """
  @spec get_all() :: [fitness_entry()]
  def get_all do
    @cache_table
    |> :ets.tab2list()
    |> Enum.map(fn {_key, entry} -> entry end)
  rescue
    ArgumentError -> []
  end

  @doc """
  Returns cache statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Clears all cached entries.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  @doc """
  Adds a point to the Pareto frontier.

  Returns `:ok` if added, `:dominated` if dominated by existing point.
  """
  @spec add_to_pareto(map(), %{atom() => float()}) :: :ok | :dominated
  def add_to_pareto(params, objectives) do
    GenServer.call(__MODULE__, {:add_to_pareto, params, objectives})
  end

  @doc """
  Returns the current Pareto frontier.
  """
  @spec get_pareto_front() :: [pareto_point()]
  def get_pareto_front do
    @pareto_table
    |> :ets.tab2list()
    |> Enum.map(fn {_key, point} -> point end)
  rescue
    ArgumentError -> []
  end

  @doc """
  Returns points within a parameter range.

  Useful for local search and interpolation.
  """
  @spec query_region(map(), map()) :: [fitness_entry()]
  def query_region(lower_bounds, upper_bounds) do
    get_all()
    |> Enum.filter(fn entry ->
      params_in_region?(entry.params, lower_bounds, upper_bounds)
    end)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    _config = Keyword.get(opts, :config, %{})

    # Create ETS tables
    :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@pareto_table, [:set, :public, :named_table, read_concurrency: true])

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      cache_hits: 0,
      cache_misses: 0,
      total_entries: 0,
      pareto_size: 0
    }

    Logger.info("[EvoStats.FitnessLandscape] Started")

    {:ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    cache_size = :ets.info(@cache_table, :size)
    pareto_size = :ets.info(@pareto_table, :size)

    stats = %{
      cache_size: cache_size,
      pareto_size: pareto_size,
      memory_bytes: :ets.info(@cache_table, :memory) * :erlang.system_info(:wordsize)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@cache_table)
    :ets.delete_all_objects(@pareto_table)
    {:reply, :ok, %{state | total_entries: 0, pareto_size: 0}}
  end

  @impl true
  def handle_call({:add_to_pareto, params, objectives}, _from, state) do
    current_front = get_pareto_front()

    # Check if new point is dominated
    dominated? =
      Enum.any?(current_front, fn point ->
        dominates?(point.objectives, objectives)
      end)

    if dominated? do
      {:reply, :dominated, state}
    else
      # Remove points dominated by new point
      non_dominated =
        Enum.reject(current_front, fn point ->
          dominates?(objectives, point.objectives)
        end)

      # Clear and rebuild Pareto table
      :ets.delete_all_objects(@pareto_table)

      new_point = %{
        params: params,
        objectives: objectives,
        crowding_distance: 0.0
      }

      all_points = [new_point | non_dominated]

      # Calculate crowding distances
      with_crowding = calculate_crowding_distances(all_points)

      Enum.each(with_crowding, fn point ->
        key = cache_key(point.params)
        :ets.insert(@pareto_table, {key, point})
      end)

      {:reply, :ok, %{state | pareto_size: Enum.count(with_crowding)}}
    end
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove expired entries
    now = DateTime.utc_now()

    expired_keys =
      @cache_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_key, entry} ->
        DateTime.compare(now, entry.expires_at) != :lt
      end)
      |> Enum.map(fn {key, _entry} -> key end)

    Enum.each(expired_keys, fn key ->
      :ets.delete(@cache_table, key)
    end)

    if Enum.any?(expired_keys) do
      Logger.debug(
        "[EvoStats.FitnessLandscape] Cleaned up #{Enum.count(expired_keys)} expired entries"
      )
    end

    schedule_cleanup()
    {:noreply, state}
  end

  # Private helpers

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp params_in_region?(params, lower_bounds, upper_bounds) do
    Enum.all?(Map.keys(lower_bounds), fn key ->
      value = Map.get(params, key)
      lower = Map.get(lower_bounds, key)
      upper = Map.get(upper_bounds, key)

      is_number(value) and value >= lower and value <= upper
    end)
  end

  defp dominates?(obj1, obj2) do
    # obj1 dominates obj2 if it's at least as good in all objectives
    # and strictly better in at least one
    keys = Map.keys(obj1)

    at_least_as_good =
      Enum.all?(keys, fn key ->
        Map.get(obj1, key, 0) >= Map.get(obj2, key, 0)
      end)

    strictly_better =
      Enum.any?(keys, fn key ->
        Map.get(obj1, key, 0) > Map.get(obj2, key, 0)
      end)

    at_least_as_good and strictly_better
  end

  defp calculate_crowding_distances([]), do: []
  defp calculate_crowding_distances([p]), do: [%{p | crowding_distance: :infinity}]
  defp calculate_crowding_distances([p1, p2]), do: [%{p1 | crowding_distance: :infinity}, %{p2 | crowding_distance: :infinity}]

  defp calculate_crowding_distances(points) do
    objectives = points |> List.first() |> Map.get(:objectives) |> Map.keys()

    # Initialize distances
    indexed =
      points
      |> Enum.with_index()
      |> Enum.map(fn {p, i} -> {i, %{p | crowding_distance: 0.0}} end)
      |> Map.new()

    # For each objective, add crowding contribution
    final_indexed =
      Enum.reduce(objectives, indexed, fn obj, acc ->
        # Sort by this objective
        sorted =
          acc
          |> Enum.sort_by(fn {_i, p} -> Map.get(p.objectives, obj, 0) end)
          |> Enum.map(fn {i, _p} -> i end)

        n = Enum.count(sorted)

        # Boundary points get infinite distance
        first_idx = List.first(sorted)
        last_idx = List.last(sorted)

        acc = put_in(acc[first_idx].crowding_distance, :infinity)
        acc = put_in(acc[last_idx].crowding_distance, :infinity)

        # Calculate range for normalization
        min_val = Map.get(acc[first_idx].objectives, obj, 0)
        max_val = Map.get(acc[last_idx].objectives, obj, 0)
        range = max(max_val - min_val, 0.0001)

        # Add contribution for intermediate points
        Enum.reduce(1..(n - 2), acc, fn j, inner_acc ->
          idx = Enum.at(sorted, j)
          prev_idx = Enum.at(sorted, j - 1)
          next_idx = Enum.at(sorted, j + 1)

          prev_val = Map.get(inner_acc[prev_idx].objectives, obj, 0)
          next_val = Map.get(inner_acc[next_idx].objectives, obj, 0)

          contribution = (next_val - prev_val) / range

          current_distance = inner_acc[idx].crowding_distance

          new_distance =
            case current_distance do
              :infinity -> :infinity
              d -> d + contribution
            end

          put_in(inner_acc[idx].crowding_distance, new_distance)
        end)
      end)

    Map.values(final_indexed)
  end
end
