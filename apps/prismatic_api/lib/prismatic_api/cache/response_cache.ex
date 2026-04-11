defmodule PrismaticApi.Cache.ResponseCache do
  @moduledoc """
  HTTP response caching with smart invalidation for Prismatic API.

  Provides response-level caching for API endpoints with:
  - Cache key generation from request attributes
  - Conditional caching based on response characteristics
  - Smart invalidation on data changes
  - ETag and Last-Modified header support

  ## Cache Strategy

  - **GET requests only**: POST/PUT/DELETE never cached
  - **Success responses only**: Only 200-299 status codes
  - **Idempotent endpoints**: Based on endpoint configuration
  - **TTL-based expiry**: Configurable per-endpoint

  ## Headers

  Responses include:
  - `X-Cache: HIT` or `X-Cache: MISS`
  - `X-Cache-TTL: <seconds>`
  - `ETag: "<hash>"`
  - `Cache-Control: max-age=<seconds>, public`

  ## Telemetry Events

  - `[:prismatic_api, :response_cache, :hit]` - Cache hit
  - `[:prismatic_api, :response_cache, :miss]` - Cache miss
  - `[:prismatic_api, :response_cache, :store]` - Response stored
  - `[:prismatic_api, :response_cache, :invalidate]` - Cache invalidated
  """

  use GenServer

  require Logger

  alias Plug.Conn

  @ets_table :prismatic_api_response_cache
  @ets_meta :prismatic_api_response_cache_meta

  @type cache_entry :: %{
          status: integer(),
          headers: [{String.t(), String.t()}],
          body: binary(),
          etag: String.t(),
          cached_at: integer(),
          expires_at: integer()
        }

  # Client API

  @doc """
  Starts the ResponseCache GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Attempts to serve a response from cache.

  Returns `{:ok, conn}` if cache hit and response sent,
  or `:miss` if cache miss.
  """
  @spec get_cached_response(Conn.t()) :: {:ok, Conn.t()} | :miss
  def get_cached_response(conn) do
    if cacheable_request?(conn) do
      cache_key = build_cache_key(conn)

      case lookup(cache_key) do
        {:ok, entry} ->
          if valid_entry?(entry, conn) do
            emit_hit(cache_key)
            conn = serve_cached_response(conn, entry)
            {:ok, conn}
          else
            emit_miss(cache_key)
            :miss
          end

        :miss ->
          emit_miss(cache_key)
          :miss
      end
    else
      :miss
    end
  end

  @doc """
  Stores a response in the cache.

  Only caches successful GET responses based on configuration.
  """
  @spec cache_response(Conn.t(), keyword()) :: Conn.t()
  def cache_response(conn, opts \\ []) do
    if cacheable_response?(conn) do
      cache_key = build_cache_key(conn)
      ttl = Keyword.get(opts, :ttl, default_ttl(conn))
      body = get_response_body(conn)
      etag = generate_etag(body)

      entry = %{
        status: conn.status,
        headers: cache_headers(conn.resp_headers),
        body: body,
        etag: etag,
        cached_at: System.monotonic_time(:second),
        expires_at: System.monotonic_time(:second) + ttl
      }

      store(cache_key, entry)
      emit_store(cache_key, byte_size(body))

      conn
      |> Conn.put_resp_header("x-cache", "MISS")
      |> Conn.put_resp_header("x-cache-ttl", Integer.to_string(ttl))
      |> Conn.put_resp_header("etag", etag)
      |> Conn.put_resp_header("cache-control", "max-age=#{ttl}, public")
    else
      conn
    end
  end

  @doc """
  Invalidates cache for a specific app/action pattern.

  Supports wildcards:
  - `invalidate("prismatic_labs", "*")` - All lab endpoints
  - `invalidate("*", "*")` - All endpoints
  """
  @spec invalidate(String.t(), String.t()) :: :ok
  def invalidate(app_pattern, action_pattern) do
    GenServer.cast(__MODULE__, {:invalidate, app_pattern, action_pattern})
  end

  @doc """
  Invalidates cache for a specific namespace.
  """
  @spec invalidate_namespace(atom()) :: :ok
  def invalidate_namespace(namespace) do
    GenServer.cast(__MODULE__, {:invalidate_namespace, namespace})
  end

  @doc """
  Clears all response cache.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 15_000)
  end

  @doc """
  Returns cache statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    # Create ETS tables
    ensure_ets_table(@ets_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    ensure_ets_table(@ets_meta, [:set, :named_table, :public, read_concurrency: true])

    config = %{
      max_entries: Keyword.get(opts, :max_entries, 5_000),
      max_body_size: Keyword.get(opts, :max_body_size, 1_048_576),
      default_ttl: Keyword.get(opts, :default_ttl, 300),
      enabled: Keyword.get(opts, :enabled, true)
    }

    state = %{
      config: config,
      stats: %{
        hits: 0,
        misses: 0,
        stores: 0,
        invalidations: 0,
        bytes_served: 0
      }
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    entries = :ets.info(@ets_table, :size)
    memory = :ets.info(@ets_table, :memory) * :erlang.system_info(:wordsize)

    stats =
      state.stats
      |> Map.put(:entries, entries)
      |> Map.put(:memory_bytes, memory)
      |> Map.put(:max_entries, state.config.max_entries)

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@ets_table)
    :ets.delete_all_objects(@ets_meta)
    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:invalidate, app_pattern, action_pattern}, state) do
    count = do_invalidate(app_pattern, action_pattern)
    emit_invalidation(count)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:invalidate_namespace, namespace}, state) do
    count = invalidate_by_namespace(namespace)
    emit_invalidation(count)
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired()
    maybe_evict_lru(state.config.max_entries)
    schedule_cleanup()
    {:noreply, state}
  end

  # Private functions

  defp lookup(cache_key) do
    case :ets.lookup(@ets_table, cache_key) do
      [{^cache_key, entry}] -> {:ok, entry}
      [] -> :miss
    end
  rescue
    ArgumentError -> :miss
  end

  defp store(cache_key, entry) do
    :ets.insert(@ets_table, {cache_key, entry})
    :ets.insert(@ets_meta, {cache_key, entry.expires_at, System.monotonic_time(:second)})
    :ok
  rescue
    ArgumentError -> :ok
  end

  defp valid_entry?(entry, conn) do
    now = System.monotonic_time(:second)

    cond do
      entry.expires_at < now ->
        false

      true ->
        # Entry is not expired, check ETag match for conditional validation
        if_none_match = Conn.get_req_header(conn, "if-none-match")
        # Valid if no ETag check requested or if ETag matches
        if_none_match == [] or entry.etag in if_none_match
    end
  end

  defp serve_cached_response(conn, entry) do
    # Check if we should return 304 Not Modified
    if_none_match = Conn.get_req_header(conn, "if-none-match")

    if if_none_match != [] and entry.etag in if_none_match do
      conn
      |> Conn.put_resp_header("x-cache", "HIT")
      |> Conn.put_resp_header("etag", entry.etag)
      |> Conn.send_resp(304, "")
    else
      ttl = max(0, entry.expires_at - System.monotonic_time(:second))

      conn
      |> put_cached_headers(entry)
      |> Conn.put_resp_header("x-cache", "HIT")
      |> Conn.put_resp_header("x-cache-ttl", Integer.to_string(ttl))
      |> Conn.put_resp_header("etag", entry.etag)
      |> Conn.put_resp_header("cache-control", "max-age=#{ttl}, public")
      |> Conn.send_resp(entry.status, entry.body)
    end
  end

  defp put_cached_headers(conn, entry) do
    Enum.reduce(entry.headers, conn, fn {key, value}, acc ->
      Conn.put_resp_header(acc, key, value)
    end)
  end

  defp cacheable_request?(conn) do
    conn.method == "GET" and
      not has_no_cache_header?(conn) and
      not has_authorization_header?(conn)
  end

  defp cacheable_response?(conn) do
    conn.method == "GET" and
      conn.status >= 200 and
      conn.status < 300 and
      not too_large?(conn)
  end

  defp has_no_cache_header?(conn) do
    case Conn.get_req_header(conn, "cache-control") do
      [value | _] -> String.contains?(value, "no-cache") or String.contains?(value, "no-store")
      [] -> false
    end
  end

  defp has_authorization_header?(conn) do
    Conn.get_req_header(conn, "authorization") != []
  end

  defp too_large?(conn) do
    max_size = get_config(:max_body_size, 1_048_576)
    body = get_response_body(conn)
    byte_size(body) > max_size
  end

  defp build_cache_key(conn) do
    app = conn.path_params["app"] || conn.params["app"] || ""
    action = conn.path_params["action"] || conn.params["action"] || ""
    query = conn.query_string || ""

    {:response, app, action, query}
  end

  defp cache_headers(headers) do
    # Only cache certain headers
    cacheable = ["content-type", "content-encoding", "vary"]

    Enum.filter(headers, fn {key, _} ->
      String.downcase(key) in cacheable
    end)
  end

  defp get_response_body(conn) do
    case conn.resp_body do
      nil -> ""
      body when is_binary(body) -> body
      body when is_list(body) -> IO.iodata_to_binary(body)
      _ -> ""
    end
  end

  defp generate_etag(body) do
    hash = :crypto.hash(:md5, body) |> Base.encode16(case: :lower)
    "\"#{hash}\""
  end

  defp default_ttl(conn) do
    # Could be customized per-endpoint
    app = conn.path_params["app"] || conn.params["app"]

    case app do
      "storage" -> 60
      "labs" -> 30
      _ -> 300
    end
  end

  defp do_invalidate(app_pattern, action_pattern) do
    entries = :ets.tab2list(@ets_table)

    to_delete =
      Enum.filter(entries, fn {{:response, app, action, _query}, _entry} ->
        matches_pattern?(app, app_pattern) and matches_pattern?(action, action_pattern)
      end)

    Enum.each(to_delete, fn {key, _} ->
      :ets.delete(@ets_table, key)
      :ets.delete(@ets_meta, key)
    end)

    length(to_delete)
  rescue
    _e in [RuntimeError, ArgumentError] -> 0
  end

  defp invalidate_by_namespace(_namespace) do
    # Namespace-based invalidation not implemented for response cache
    0
  end

  defp matches_pattern?(_value, "*"), do: true
  defp matches_pattern?(value, pattern), do: value == pattern

  defp cleanup_expired do
    now = System.monotonic_time(:second)

    expired =
      :ets.select(@ets_meta, [{{:"$1", :"$2", :_}, [{:<, :"$2", now}], [:"$1"]}])

    Enum.each(expired, fn key ->
      :ets.delete(@ets_table, key)
      :ets.delete(@ets_meta, key)
    end)
  rescue
    _e in [RuntimeError, ArgumentError] -> :ok
  end

  defp maybe_evict_lru(max_entries) do
    current_size = :ets.info(@ets_table, :size)

    if current_size > max_entries do
      # Evict oldest 10%
      evict_count = div(max_entries, 10)

      oldest =
        :ets.tab2list(@ets_meta)
        |> Enum.sort_by(fn {_, _, accessed_at} -> accessed_at end)
        |> Enum.take(evict_count)

      Enum.each(oldest, fn {key, _, _} ->
        :ets.delete(@ets_table, key)
        :ets.delete(@ets_meta, key)
      end)
    end
  rescue
    _e in [RuntimeError, ArgumentError] -> :ok
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 30_000)
  end

  defp get_config(key, default) do
    Application.get_env(:prismatic_api, __MODULE__, [])
    |> Keyword.get(key, default)
  end

  # Telemetry

  defp emit_hit(cache_key) do
    :telemetry.execute(
      [:prismatic_api, :response_cache, :hit],
      %{count: 1},
      %{cache_key: cache_key}
    )
  end

  defp emit_miss(cache_key) do
    :telemetry.execute(
      [:prismatic_api, :response_cache, :miss],
      %{count: 1},
      %{cache_key: cache_key}
    )
  end

  defp emit_store(cache_key, size) do
    :telemetry.execute(
      [:prismatic_api, :response_cache, :store],
      %{size: size},
      %{cache_key: cache_key}
    )
  end

  defp emit_invalidation(count) do
    :telemetry.execute(
      [:prismatic_api, :response_cache, :invalidate],
      %{count: count},
      %{}
    )
  end

  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        try do
          :ets.new(name, opts)
        rescue
          ArgumentError -> name
        end

      _ref ->
        name
    end
  end
end
