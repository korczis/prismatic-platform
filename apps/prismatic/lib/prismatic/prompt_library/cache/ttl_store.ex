defmodule Prismatic.PromptLibrary.Cache.TTLStore do
  @moduledoc """
  Internal TTL + bounded-size ETS store shared by the Prompt Library cache
  layers (`LookupCache`, `RenderCache`).

  This module is a *mechanism*, not a public cache API: it operates on an
  already-created ETS table whose rows have the shape

      {key, value, expires_at_ms, inserted_at_ms}

  and centralises the read-time staleness check, the bounded-size eviction and
  the `[:prismatic, :prompt_library, :cache, _]` telemetry emission so those
  concerns live in exactly one place instead of being copy-pasted into every
  layer.

  ## Why not a background sweep?

  Staleness is checked lazily at read time (`get/3`): a hit whose entry has
  passed its expiry counts as a `:miss` and is removed on the spot. That keeps
  the store correct without a timer process. A layer MAY still add its own
  periodic sweep, but correctness never depends on one.

  ## Telemetry cardinality safety

  Metadata carries only atoms/booleans (`:layer`, `:key_type`) — never raw
  cache keys, rendered content or variable values — so the emitted events are
  safe to aggregate without unbounded label cardinality.

  ## Stats

  Hit/miss/write/eviction counters are kept in a companion `stats_table` via
  `:ets.update_counter/4` (lock-free, no GenServer bottleneck).
  """

  alias PrismaticCore.Utils.EtsInfo

  @typedoc "Runtime context describing one cache layer's tables + limits."
  @type ctx :: %{
          table: atom(),
          stats_table: atom(),
          max_entries: pos_integer(),
          default_ttl_ms: pos_integer(),
          layer: atom()
        }

  @doc """
  Creates the main data table and the companion stats table for a layer.

  Both are `:named_table, :public` so reads/writes go straight to ETS from any
  caller process without routing through the owning process. Called once from
  the owning GenServer's `init/1`; the owning process therefore holds the
  tables and they are reclaimed automatically when it terminates.
  """
  @spec init_tables(atom(), atom()) :: :ok
  def init_tables(table, stats_table) do
    :ets.new(table, [:named_table, :set, :public, read_concurrency: true, write_concurrency: true])

    :ets.new(stats_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    for counter <- [:hits, :misses, :writes, :evictions] do
      :ets.insert(stats_table, {counter, 0})
    end

    :ok
  end

  @doc """
  Reads `key`. Returns `{:hit, value}` when present and unexpired, otherwise
  `:miss`. An expired entry is deleted lazily and reported as a miss.
  """
  @spec get(ctx(), term(), atom()) :: {:hit, term()} | :miss
  def get(%{table: table} = ctx, key, key_type) do
    case :ets.lookup(table, key) do
      [{^key, value, expires_at_ms, _inserted_at_ms}] ->
        if now_ms() < expires_at_ms do
          bump(ctx, :hits)
          emit(ctx, :hit, key_type)
          {:hit, value}
        else
          :ets.delete(table, key)
          bump(ctx, :misses)
          emit(ctx, :miss, key_type)
          :miss
        end

      [] ->
        bump(ctx, :misses)
        emit(ctx, :miss, key_type)
        :miss
    end
  end

  @doc """
  Writes `key => value` with an explicit `ttl_ms`, then enforces the bounded
  size (evicting oldest-by-insertion entries when over `:max_entries`).
  """
  @spec put(ctx(), term(), term(), pos_integer(), atom()) :: :ok
  def put(%{table: table} = ctx, key, value, ttl_ms, key_type) do
    now = now_ms()
    :ets.insert(table, {key, value, now + ttl_ms, now})
    bump(ctx, :writes)
    emit(ctx, :write, key_type)
    evict_if_needed(ctx, key_type)
    :ok
  end

  @doc "Deletes `key` unconditionally."
  @spec delete(ctx(), term()) :: :ok
  def delete(%{table: table}, key) do
    :ets.delete(table, key)
    :ok
  end

  @doc """
  Returns the hit/miss/write/eviction counters plus current size.

  `size` is `nil` when the layer's entry table does not exist (the layer is
  down or restarting): the size was not measured. It used to be the atom
  `:undefined`, because `:ets.info/2 || 0` never falls back for a missing table.
  """
  @spec stats(ctx()) :: %{
          hits: non_neg_integer(),
          misses: non_neg_integer(),
          writes: non_neg_integer(),
          evictions: non_neg_integer(),
          size: non_neg_integer() | nil
        }
  def stats(%{table: table, stats_table: stats_table}) do
    %{
      hits: counter(stats_table, :hits),
      misses: counter(stats_table, :misses),
      writes: counter(stats_table, :writes),
      evictions: counter(stats_table, :evictions),
      size: EtsInfo.size_or(table, nil)
    }
  end

  @doc "Monotonic-ish wall-clock millisecond timestamp used for TTL math."
  @spec now_ms() :: integer()
  def now_ms, do: System.monotonic_time(:millisecond)

  # --- internal ---

  # Evict oldest-by-insertion entries when the table exceeds its cap. This is a
  # deliberately simple "oldest inserted_at first" policy (not a true LRU): this
  # is an L1 hot cache, not correctness-critical storage, so approximate
  # recency is acceptable and cheaper.
  @spec evict_if_needed(ctx(), atom()) :: :ok
  defp evict_if_needed(%{table: table, max_entries: max} = ctx, key_type) do
    # put/5 has just inserted into `table`, so it exists here; if it vanished in
    # between, raise the typed error rather than compare :undefined > max (true).
    size = EtsInfo.size!(table)

    if size > max do
      to_drop = size - max

      table
      |> :ets.select([{{:"$1", :_, :_, :"$2"}, [], [{{:"$1", :"$2"}}]}])
      |> Enum.sort_by(fn {_key, inserted_at} -> inserted_at end)
      |> Enum.take(to_drop)
      |> Enum.each(fn {key, _inserted_at} ->
        :ets.delete(table, key)
        bump(ctx, :evictions)
        emit(ctx, :eviction, key_type)
      end)
    end

    :ok
  end

  @spec bump(ctx(), atom()) :: :ok
  defp bump(%{stats_table: stats_table}, counter) do
    :ets.update_counter(stats_table, counter, {2, 1}, {counter, 0})
    :ok
  end

  @spec counter(atom(), atom()) :: non_neg_integer()
  defp counter(stats_table, key) do
    case :ets.lookup(stats_table, key) do
      [{^key, n}] -> n
      [] -> 0
    end
  end

  @spec emit(ctx(), atom(), atom()) :: :ok
  defp emit(%{layer: layer}, event, key_type) do
    :telemetry.execute(
      [:prismatic, :prompt_library, :cache, event],
      %{count: 1},
      %{layer: layer, key_type: key_type}
    )

    :ok
  end
end
