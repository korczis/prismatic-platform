defmodule Prismatic.PromptLibrary.Cache.RenderCache do
  @moduledoc """
  Node-local ETS cache for *deterministic render results* — the rendered
  message lists produced by `Prismatic.PromptLibrary.Renderer.render/3`.

  Entries are keyed by an already-computed
  `Prismatic.PromptLibrary.RenderCacheKey.compute/3` string: this layer does
  **not** recompute key material (that concern is solved upstream). Callers pass
  the opaque key in.

  ## Content-hash index for targeted invalidation

  Render keys are derived FROM a version's content hash, but the hash is not
  recoverable from the (SHA-256) key. To support "invalidate everything rendered
  from this version" without an unsafe full-table scan, a small secondary bag
  table maps `content_hash => render_cache_key`. `put/3` populates it when the
  caller passes `opts[:content_hash]`; `invalidate_by_content_hash_prefix/1`
  consults it and deletes only the matching render entries.

  ## Sensitive-prompt guard

  Per policy, prompts containing sensitive variables must not be render-cached
  unless encrypted caching is explicitly allowed. `cacheable?/1` reports whether
  a `variable_schema` is safe to cache (false if ANY variable is
  `"sensitive" => true`). `put/3` *also* enforces this defensively: if
  `opts[:variable_schema]` is sensitive-flagged the write is a silent no-op
  (returns `:ok`, logs at debug, never logs content).

  ## Lifecycle / TTL / telemetry

  Same shape as `Prismatic.PromptLibrary.Cache.LookupCache`: a GenServer that
  owns its ETS tables, `child_spec/1`-startable, TTL + bounded size via
  `Prismatic.PromptLibrary.Cache.TTLStore`, telemetry with `layer: :render`.
  """

  use GenServer
  require Logger

  alias Prismatic.PromptLibrary.Cache.TTLStore

  @table :prompt_library_render_cache
  @stats_table :prompt_library_render_cache_stats
  @index_table :prompt_library_render_cache_index

  @default_max_entries 10_000
  @default_ttl_ms :timer.minutes(5)
  @layer :render

  # --- lifecycle ---

  @doc """
  Starts the render cache.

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

    :ets.new(@index_table, [
      :named_table,
      :bag,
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

  @doc "Fetches a cached render by its precomputed render-cache key."
  @spec get(String.t()) :: {:hit, term()} | :miss
  def get(key) when is_binary(key) do
    TTLStore.get(ctx(), key, :render)
  end

  @doc """
  Caches `rendered` under `key`.

  Options:

    * `:ttl_ms` — override default TTL for this entry.
    * `:content_hash` — the source version's content hash; when given, indexed
      so `invalidate_by_content_hash_prefix/1` can target this entry.
    * `:variable_schema` — when present and sensitive-flagged, the write is a
      silent no-op (defensive sensitive-prompt guard).
  """
  @spec put(String.t(), term(), keyword()) :: :ok
  def put(key, rendered, opts \\ []) when is_binary(key) do
    schema = Keyword.get(opts, :variable_schema)

    if is_map(schema) and not cacheable?(schema) do
      # Never log the rendered content or the variables — only the reason/key.
      Logger.debug(fn ->
        "[PromptLibrary.RenderCache] skipping render-cache write for sensitive " <>
          "variable schema (key=#{key})"
      end)

      :ok
    else
      TTLStore.put(ctx(), key, rendered, ttl(opts), :render)
      index_content_hash(Keyword.get(opts, :content_hash), key)
      :ok
    end
  end

  @doc "Invalidates a single render entry by key."
  @spec invalidate(String.t()) :: :ok
  def invalidate(key) when is_binary(key) do
    TTLStore.delete(ctx(), key)
    :ok
  end

  @doc """
  Invalidates every render derived from a version whose content hash starts with
  `content_hash` (a full hash is a valid prefix of itself). Uses the secondary
  index — no full-table scan of render entries.
  """
  @spec invalidate_by_content_hash_prefix(String.t()) :: :ok
  def invalidate_by_content_hash_prefix(content_hash) when is_binary(content_hash) do
    ctx = ctx()

    @index_table
    |> :ets.tab2list()
    |> Enum.each(fn {indexed_hash, render_key} ->
      if String.starts_with?(indexed_hash, content_hash) do
        TTLStore.delete(ctx, render_key)
        :ets.delete_object(@index_table, {indexed_hash, render_key})
      end
    end)

    :ok
  end

  @doc """
  Returns `false` when `variable_schema` contains ANY variable declared
  `"sensitive" => true` (or `:sensitive => true`), otherwise `true`.

  Callers should consult this before deciding to cache a render; `put/3` also
  enforces it defensively.
  """
  @spec cacheable?(map()) :: boolean()
  def cacheable?(variable_schema) when is_map(variable_schema) do
    not Enum.any?(variable_schema, fn {_name, spec} -> sensitive_spec?(spec) end)
  end

  def cacheable?(_variable_schema), do: true

  @doc "Returns hit/miss/write/eviction counters plus current size."
  @spec stats() :: map()
  def stats, do: TTLStore.stats(ctx())

  # --- GenServer callbacks ---

  @impl GenServer
  def terminate(_reason, _state) do
    :persistent_term.erase({__MODULE__, :config})
    :ok
  rescue
    ArgumentError -> :ok
  end

  # --- internal ---

  @spec index_content_hash(term(), String.t()) :: :ok
  defp index_content_hash(content_hash, key) when is_binary(content_hash) do
    :ets.insert(@index_table, {content_hash, key})
    :ok
  end

  defp index_content_hash(_content_hash, _key), do: :ok

  @spec sensitive_spec?(term()) :: boolean()
  defp sensitive_spec?(spec) when is_map(spec) do
    Map.get(spec, "sensitive") == true or Map.get(spec, :sensitive) == true
  end

  defp sensitive_spec?(_spec), do: false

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
end
