defmodule Prismatic.PromptLibrary.Cache.LookupCache do
  @moduledoc """
  Node-local ETS cache for Prompt Library Definition/Version lookups
  (mission §8.1.A — "safe for general use with version-aware invalidation").

  This is an L1 hot cache in front of the definition/version stores: it holds
  already-loaded domain values keyed by definition id/slug and by
  `{definition_id, version}`. It is intentionally node-local (no cross-node
  coherence) — invalidation is version-aware so a stale node self-heals on the
  next generation bump + TTL sweep rather than needing distributed signalling.

  ## O(1) invalidation via namespace versioning

  `invalidate_definition/1` does NOT scan-and-delete every cached version under
  a definition. Instead each definition id/slug owns a monotonic **generation**
  counter, and that generation is baked into every cache key
  (`{:definition, id, gen}` / `{:version, definition_id, version, gen}`).
  Bumping the generation (a single `:ets.update_counter/4`) makes *all* prior
  entries for that definition unreachable in O(1); the orphaned rows are later
  reclaimed by ordinary TTL expiry / size eviction. This is the "namespace
  versioning" pattern from the mission.

  ## Lifecycle

  This module is a GenServer that owns its ETS tables (so the tables live and
  die with the process). It is NOT auto-started here — expose
  `child_spec/1` / `start_link/1` so a later integration step can add it to a
  supervision tree, and tests can `start_supervised!/1` it directly.

  ## Bounded size & TTL

  Backed by `Prismatic.PromptLibrary.Cache.TTLStore`: default max
  `#{10_000}` entries with oldest-first eviction, default TTL
  `#{:timer.minutes(5)}` ms (both overridable via `start_link/1` opts and, for
  TTL, per-write via `opts[:ttl_ms]`).

  ## Telemetry

  Emits `[:prismatic, :prompt_library, :cache, :hit | :miss | :write |
  :eviction]` with metadata `%{layer: :lookup, key_type: :definition |
  :version}` (types only — never raw ids/content).
  """

  use GenServer

  alias Prismatic.PromptLibrary.Cache.TTLStore

  @table :prompt_library_lookup_cache
  @stats_table :prompt_library_lookup_cache_stats
  @gen_table :prompt_library_lookup_cache_gens

  @default_max_entries 10_000
  @default_ttl_ms :timer.minutes(5)
  @layer :lookup

  # --- lifecycle ---

  @doc """
  Starts the lookup cache.

  ## Options

    * `:max_entries` — bounded-size cap (default `#{@default_max_entries}`)
    * `:default_ttl_ms` — default entry TTL in ms (default `#{@default_ttl_ms}`)
    * `:name` — GenServer name (default `#{inspect(__MODULE__)}`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @impl GenServer
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    Process.flag(:trap_exit, true)
    TTLStore.init_tables(@table, @stats_table)

    :ets.new(@gen_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    config = %{
      max_entries: Keyword.get(opts, :max_entries, @default_max_entries),
      default_ttl_ms: Keyword.get(opts, :default_ttl_ms, @default_ttl_ms)
    }

    :persistent_term.put({__MODULE__, :config}, config)
    {:ok, config}
  end

  # --- public API ---

  @doc "Fetches a cached definition by id or slug."
  @spec get_definition(String.t()) :: {:hit, term()} | :miss
  def get_definition(id_or_slug) when is_binary(id_or_slug) do
    TTLStore.get(ctx(), definition_key(id_or_slug), :definition)
  end

  @doc """
  Caches a definition value under its id or slug.

  Options: `:ttl_ms` (overrides the configured default TTL for this entry).
  """
  @spec put_definition(String.t(), term(), keyword()) :: :ok
  def put_definition(id_or_slug, value, opts \\ []) when is_binary(id_or_slug) do
    TTLStore.put(ctx(), definition_key(id_or_slug), value, ttl(opts), :definition)
  end

  @doc "Fetches a cached version by `{definition_id, version}`."
  @spec get_version(String.t(), String.t()) :: {:hit, term()} | :miss
  def get_version(definition_id, version)
      when is_binary(definition_id) and is_binary(version) do
    TTLStore.get(ctx(), version_key(definition_id, version), :version)
  end

  @doc """
  Caches a version value under `{definition_id, version}`.

  Options: `:ttl_ms` (overrides the configured default TTL for this entry).
  """
  @spec put_version(String.t(), String.t(), term(), keyword()) :: :ok
  def put_version(definition_id, version, value, opts \\ [])
      when is_binary(definition_id) and is_binary(version) do
    TTLStore.put(ctx(), version_key(definition_id, version), value, ttl(opts), :version)
  end

  @doc """
  Invalidates a definition AND every cached version under it in O(1) by bumping
  the definition's generation counter (namespace versioning). Prior entries
  become unreachable immediately and are swept later by TTL/size eviction.
  """
  @spec invalidate_definition(String.t()) :: :ok
  def invalidate_definition(id_or_slug) when is_binary(id_or_slug) do
    :ets.update_counter(@gen_table, id_or_slug, {2, 1}, {id_or_slug, 0})
    :ok
  end

  @doc "Returns hit/miss/write/eviction counters plus current size."
  @spec stats() :: map()
  def stats, do: TTLStore.stats(ctx())

  # --- GenServer callbacks (tables are owned here; no hot-path call routing) ---

  @impl GenServer
  def terminate(_reason, _state) do
    :persistent_term.erase({__MODULE__, :config})
    :ok
  rescue
    ArgumentError -> :ok
  end

  # --- internal ---

  @spec ctx() :: TTLStore.ctx()
  defp ctx do
    config = :persistent_term.get({__MODULE__, :config}, %{})

    %{
      table: @table,
      stats_table: @stats_table,
      max_entries: Map.get(config, :max_entries, @default_max_entries),
      default_ttl_ms: Map.get(config, :default_ttl_ms, @default_ttl_ms),
      layer: @layer
    }
  end

  @spec ttl(keyword()) :: pos_integer()
  defp ttl(opts) do
    case Keyword.get(opts, :ttl_ms) do
      ttl when is_integer(ttl) and ttl > 0 -> ttl
      _ -> ctx().default_ttl_ms
    end
  end

  # The definition's generation namespace key is the id/slug itself, so bumping
  # it invalidates both the definition entry and all versions whose
  # `definition_id` equals that id/slug.
  @spec definition_key(String.t()) :: tuple()
  defp definition_key(id_or_slug), do: {:definition, id_or_slug, generation(id_or_slug)}

  @spec version_key(String.t(), String.t()) :: tuple()
  defp version_key(definition_id, version),
    do: {:version, definition_id, version, generation(definition_id)}

  @spec generation(String.t()) :: non_neg_integer()
  defp generation(namespace) do
    case :ets.lookup(@gen_table, namespace) do
      [{^namespace, gen}] -> gen
      [] -> 0
    end
  end
end
