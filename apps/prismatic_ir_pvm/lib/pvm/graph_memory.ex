defmodule PVM.GraphMemory do
  @moduledoc "Graph Memory structure for Phase 3.C memory hierarchy."

  use Ecto.Schema

  import Ecto.Changeset

  require Logger

  @type tier :: :hot | :warm | :cold
  @type eviction_policy :: :lru | :lfu | :lru_with_frequency | :adaptive
  @type graph_index :: map()

  @primary_key {:id, :binary_id, autogenerate: true}

  embedded_schema do
    field(:belief_network_id, :binary_id)
    field(:network_snapshot, :map, default: %{})
    field(:hot_table_name, :string, default: nil)
    field(:warm_store, :map, default: %{})
    field(:cold_store_path, :string)
    field(:capacity_mb, :integer, default: 512)
    field(:current_usage_bytes, :integer, default: 0)

    field(:eviction_policy, Ecto.Enum,
      values: [:lru, :lfu, :lru_with_frequency, :adaptive],
      default: :lru_with_frequency
    )

    field(:graph_index, :map, default: %{})
    field(:message_index, :map, default: %{})
    field(:belief_cache, :map, default: %{})
    field(:convergence_prediction, :map, default: %{})
    field(:iteration_history, {:array, :map}, default: [])

    field(:tier_stats, :map,
      default: %{
        hot: %{entries: 0, bytes: 0, hits: 0, misses: 0},
        warm: %{entries: 0, bytes: 0, hits: 0, misses: 0},
        cold: %{entries: 0, bytes: 0, hits: 0, misses: 0}
      }
    )

    field(:eviction_queue, {:array, :map}, default: [])
    field(:access_history, {:array, :map}, default: [])
    field(:context, :map, default: %{})
    field(:timestamp, :utc_datetime)
    field(:metadata, :map, default: %{})
  end

  @spec new(keyword()) :: {:ok, %__MODULE__{}} | {:error, atom() | Ecto.Changeset.t()}
  def new(opts) when is_list(opts) do
    network = Keyword.get(opts, :belief_network)
    capacity_mb = Keyword.get(opts, :capacity_mb, 512)
    eviction_policy = Keyword.get(opts, :eviction_policy, :lru_with_frequency)
    context = Keyword.get(opts, :context, %{})

    cond do
      is_nil(network) ->
        {:error, :belief_network_required}

      not is_integer(capacity_mb) or capacity_mb <= 0 ->
        {:error, :invalid_capacity}

      true ->
        build_graph_memory(network, capacity_mb, eviction_policy, context)
    end
  end

  @spec get_belief(%__MODULE__{}, binary()) :: {:ok, map()} | {:error, :not_found}
  def get_belief(%__MODULE__{} = graph_mem, var_id) do
    case Map.fetch(graph_mem.belief_cache, var_id) do
      {:ok, belief} ->
        emit_cache_hit(graph_mem, :hot, var_id)
        {:ok, belief}

      :error ->
        case Map.fetch(graph_mem.warm_store, var_id) do
          {:ok, entry} ->
            emit_cache_hit(graph_mem, :warm, var_id)
            {:ok, entry.value}

          :error ->
            emit_cache_miss(graph_mem, var_id)
            {:error, :not_found}
        end
    end
  end

  @spec set_belief(%__MODULE__{}, binary(), map()) :: {:ok, %__MODULE__{}}
  def set_belief(%__MODULE__{} = graph_mem, var_id, belief) when is_map(belief) do
    size_bytes = estimate_size(belief)
    # Subtract old entry size if updating to avoid double-counting
    old_size =
      case Map.fetch(graph_mem.belief_cache, var_id) do
        {:ok, old_belief} -> estimate_size(old_belief)
        :error -> 0
      end

    updated = %{
      graph_mem
      | belief_cache: Map.put(graph_mem.belief_cache, var_id, belief),
        current_usage_bytes: graph_mem.current_usage_bytes - old_size + size_bytes
    }

    if updated.current_usage_bytes > updated.capacity_mb * 1_000_000 do
      {:ok, evicted_mem} = evict_entries(updated)
      emit_belief_updated(evicted_mem, var_id)
      {:ok, evicted_mem}
    else
      emit_belief_updated(updated, var_id)
      {:ok, updated}
    end
  end

  @spec neighbors(%__MODULE__{}, binary()) :: {:ok, [binary()]} | {:error, :not_found}
  def neighbors(%__MODULE__{graph_index: index}, var_id) do
    case Map.fetch(index, var_id) do
      {:ok, %{neighbors: neighbors}} -> {:ok, neighbors}
      :error -> {:error, :not_found}
    end
  end

  @spec update_message(%__MODULE__{}, {atom(), binary(), binary()}, map()) :: {:ok, %__MODULE__{}} | {:error, atom()}
  def update_message(%__MODULE__{} = graph_mem, msg_key, message) when is_map(message) do
    updated = %{
      graph_mem
      | message_index:
          Map.put(graph_mem.message_index, msg_key, %{
            value: message,
            timestamp: System.system_time(:microsecond),
            access_count: 0
          })
    }

    emit_message_updated(updated, msg_key)
    {:ok, updated}
  end

  @spec prefetch_neighborhood(%__MODULE__{}, binary()) :: {:ok, %__MODULE__{}} | {:error, atom()}
  def prefetch_neighborhood(%__MODULE__{} = graph_mem, var_id) do
    with {:ok, neighbors} <- neighbors(graph_mem, var_id) do
      updated =
        Enum.reduce(neighbors, graph_mem, fn neighbor_id, mem ->
          case get_belief(mem, neighbor_id) do
            {:ok, _belief} -> mem
            {:error, :not_found} -> mem
          end
        end)

      emit_prefetch_completed(updated, var_id, Enum.count(neighbors))
      {:ok, updated}
    end
  end

  @spec predict_convergence(%__MODULE__{}) :: {:ok, map()} | {:error, atom()}
  def predict_convergence(%__MODULE__{iteration_history: []} = _graph_mem) do
    {:ok, %{predicted_converged: false, confidence: 0.0, iterations_remaining: :unknown}}
  end

  def predict_convergence(%__MODULE__{iteration_history: history} = _graph_mem) when length(history) < 3 do
    {:ok, %{predicted_converged: false, confidence: 0.0, iterations_remaining: :insufficient_data}}
  end

  def predict_convergence(%__MODULE__{iteration_history: history} = graph_mem) when length(history) >= 3 do
    recent = Enum.take(history, -3)
    deltas = Enum.map(recent, &Map.get(&1, :max_delta, 1.0))
    avg_delta = Enum.sum(deltas) / Enum.count(deltas)
    trend = Enum.at(deltas, -1, 0.0) - Enum.at(deltas, -2, 0.0)
    threshold = Map.get(graph_mem.context, :convergence_threshold, 1.0e-6)

    iterations_remaining =
      if trend < 0 and avg_delta > 0 do
        max(1, trunc(:math.log(threshold / (avg_delta + 0.0001)) / :math.log(0.5)))
      else
        :unknown
      end

    predicted_converged = avg_delta < threshold

    {:ok,
     %{
       predicted_converged: predicted_converged,
       confidence: min(1.0, 1.0 - avg_delta / threshold),
       iterations_remaining: iterations_remaining,
       trend: trend,
       avg_delta: avg_delta
     }}
  end

  @spec record_iteration(%__MODULE__{}, map()) :: {:ok, %__MODULE__{}}
  def record_iteration(%__MODULE__{} = graph_mem, iteration_data) when is_map(iteration_data) do
    updated = %{graph_mem | iteration_history: graph_mem.iteration_history ++ [iteration_data]}
    {:ok, updated}
  end

  @spec cache_status(%__MODULE__{}) :: map()
  def cache_status(%__MODULE__{} = graph_mem) do
    hot_count = Enum.count(graph_mem.belief_cache)
    warm_count = Enum.count(graph_mem.warm_store)
    cold_count = 0
    capacity_bytes = graph_mem.capacity_mb * 1_000_000
    utilization_pct = Float.round(graph_mem.current_usage_bytes / capacity_bytes * 100.0, 2)

    %{
      hot_tier: %{
        entries: hot_count,
        bytes: estimate_map_size(graph_mem.belief_cache),
        hits: Map.get(graph_mem.tier_stats.hot, :hits, 0),
        misses: Map.get(graph_mem.tier_stats.hot, :misses, 0)
      },
      warm_tier: %{
        entries: warm_count,
        bytes: estimate_map_size(graph_mem.warm_store),
        hits: Map.get(graph_mem.tier_stats.warm, :hits, 0),
        misses: Map.get(graph_mem.tier_stats.warm, :misses, 0)
      },
      cold_tier: %{
        entries: cold_count,
        path: graph_mem.cold_store_path || "none"
      },
      total: %{
        entries: hot_count + warm_count + cold_count,
        bytes: graph_mem.current_usage_bytes,
        capacity_bytes: capacity_bytes,
        utilization_pct: utilization_pct
      },
      eviction_policy: graph_mem.eviction_policy
    }
  end

  defp build_graph_memory(network, capacity_mb, eviction_policy, context) do
    graph_index = build_graph_index(network)
    # hot_table_name reserved for Phase 3.C in-process ETS cache;
    # not created here to avoid untracked ETS leaks
    attrs = %{
      belief_network_id: network.id,
      hot_table_name: nil,
      capacity_mb: capacity_mb,
      eviction_policy: eviction_policy,
      graph_index: graph_index,
      context: context,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case changeset(%__MODULE__{}, attrs) do
      %{valid?: true} = cs ->
        graph_mem = apply_changes(cs) |> ensure_id()
        emit_graph_memory_created(graph_mem)
        {:ok, graph_mem}

      cs ->
        {:error, cs}
    end
  end

  defp build_graph_index(network) do
    network.variable_adjacency
    |> Map.new(fn {var_id, factor_ids} ->
      neighbors =
        factor_ids
        |> Enum.flat_map(fn factor_id -> Map.get(network.factor_adjacency, factor_id, []) end)
        |> Enum.uniq()
        |> Enum.reject(&(&1 == var_id))

      {var_id, %{neighbors: neighbors, degree: Enum.count(neighbors), cached: false}}
    end)
  end

  defp evict_entries(%__MODULE__{eviction_policy: :lru_with_frequency} = graph_mem) do
    count = Enum.count(graph_mem.belief_cache)
    evict_count = max(1, div(count, 10))

    # Sort by key for deterministic eviction (Phase 3.C will track real access times)
    keys_to_evict =
      graph_mem.belief_cache
      |> Map.keys()
      |> Enum.sort()
      |> Enum.take(evict_count)

    {evicted_entries, new_belief_cache} = Map.split(graph_mem.belief_cache, keys_to_evict)
    removed_size = evicted_entries |> Map.values() |> Enum.reduce(0, &(estimate_size(&1) + &2))

    {:ok,
     %{
       graph_mem
       | belief_cache: new_belief_cache,
         current_usage_bytes: max(0, graph_mem.current_usage_bytes - removed_size)
     }}
  end

  defp evict_entries(%__MODULE__{} = graph_mem) do
    {:ok, graph_mem}
  end

  defp estimate_size(value) do
    case value do
      %{} -> Enum.count(value) * 100
      _ -> 100
    end
  end

  defp estimate_map_size(map) when is_map(map) do
    map
    |> Enum.map(fn {_k, v} -> estimate_size(v) end)
    |> Enum.sum()
  end

  defp ensure_id(%__MODULE__{id: nil} = graph_mem) do
    %{graph_mem | id: Ecto.UUID.generate()}
  end

  defp ensure_id(%__MODULE__{} = graph_mem), do: graph_mem

  @spec changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(graph_mem, attrs) do
    graph_mem
    |> cast(attrs, [
      :belief_network_id,
      :hot_table_name,
      :capacity_mb,
      :current_usage_bytes,
      :eviction_policy,
      :graph_index,
      :message_index,
      :belief_cache,
      :warm_store,
      :cold_store_path,
      :convergence_prediction,
      :iteration_history,
      :tier_stats,
      :eviction_queue,
      :access_history,
      :context,
      :timestamp,
      :metadata
    ])
    |> validate_required([:belief_network_id, :capacity_mb])
    |> validate_number(:capacity_mb, greater_than: 0)
  end

  defp emit_graph_memory_created(%__MODULE__{} = graph_mem) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :graph_memory, :created],
      %{count: 1, capacity_mb: graph_mem.capacity_mb, graph_size: Enum.count(graph_mem.graph_index)},
      %{eviction_policy: graph_mem.eviction_policy}
    )

    Logger.debug(
      "GraphMemory created: id=#{graph_mem.id} capacity=#{graph_mem.capacity_mb}MB nodes=#{Enum.count(graph_mem.graph_index)}"
    )

    :ok
  end

  defp emit_belief_updated(%__MODULE__{} = graph_mem, var_id) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :graph_memory, :belief_updated],
      %{count: 1},
      %{graph_memory_id: graph_mem.id, var_id: var_id}
    )

    :ok
  end

  defp emit_message_updated(%__MODULE__{} = graph_mem, msg_key) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :graph_memory, :message_updated],
      %{count: 1},
      %{graph_memory_id: graph_mem.id, message_key: inspect(msg_key)}
    )

    :ok
  end

  defp emit_cache_hit(%__MODULE__{} = graph_mem, tier, var_id) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :graph_memory, :cache_hit],
      %{count: 1},
      %{graph_memory_id: graph_mem.id, tier: tier, var_id: var_id}
    )

    :ok
  end

  defp emit_cache_miss(%__MODULE__{} = graph_mem, var_id) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :graph_memory, :cache_miss],
      %{count: 1},
      %{graph_memory_id: graph_mem.id, var_id: var_id}
    )

    :ok
  end

  defp emit_prefetch_completed(%__MODULE__{} = graph_mem, var_id, prefetch_count) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :graph_memory, :prefetch_completed],
      %{count: 1, prefetch_count: prefetch_count},
      %{graph_memory_id: graph_mem.id, var_id: var_id}
    )

    :ok
  end
end
