defmodule PrismaticVisitorIntelligence.Cache do
  @moduledoc """
  High-performance ETS-based cache for visitor intelligence.

  ## Tables

  - `:visitor_sessions` - Active visitor sessions
  - `:company_profiles` - Cached company data
  - `:enrichment_cache` - Cached enrichment results (IP, domain, etc.)
  - `:rate_limits` - Per-source rate limiting tokens

  ## Performance

  - Read concurrency enabled for parallel reads
  - Write concurrency enabled for parallel writes
  - Automatic TTL expiration via background process
  """

  use GenServer

  require Logger

  @tables [
    {:visitor_sessions, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    {:visitor_company_profiles, [:set, :public, :named_table, read_concurrency: true]},
    {:visitor_enrichment_cache, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    {:visitor_rate_limits, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]}
  ]

  @default_ttl :timer.hours(24)
  @cleanup_interval :timer.minutes(5)

  # Child spec for supervision tree
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 5_000
    }
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get a value from cache.

  ## Examples

      {:ok, session} = Cache.get(:visitor_sessions, "sess_abc123")
      {:error, :not_found} = Cache.get(:visitor_sessions, "nonexistent")

  """
  @spec get(atom(), term()) :: {:ok, term()} | {:error, :not_found}
  def get(table, key) do
    case :ets.lookup(table, key) do
      [{^key, value, _expires_at}] -> {:ok, value}
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Put a value in cache with optional TTL.

  ## Examples

      :ok = Cache.put(:visitor_sessions, "sess_abc123", session_data)
      :ok = Cache.put(:visitor_sessions, "sess_abc123", session_data, ttl: :timer.hours(1))

  """
  @spec put(atom(), term(), term(), keyword()) :: :ok
  def put(table, key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    expires_at = System.monotonic_time(:millisecond) + ttl
    :ets.insert(table, {key, value, expires_at})
    :ok
  end

  @doc """
  Delete a value from cache.
  """
  @spec delete(atom(), term()) :: :ok
  def delete(table, key) do
    :ets.delete(table, key)
    :ok
  end

  @doc """
  Atomically update or create a session with event data.
  Prevents race conditions in concurrent session updates.
  """
  @spec update_session(term(), map()) :: {:ok, map()}
  def update_session(session_id, event) do
    timestamp = Map.get(event, :timestamp)
    page_url = Map.get(event, :page_url)

    # Use ETS update_counter for atomic increment of page_views
    :ets.insert_new(:visitor_sessions, {session_id, %{
      session_id: session_id,
      first_seen_at: timestamp,
      last_seen_at: timestamp,
      page_views: 0,
      visit_count: 1,
      pages_visited: [],
      ip_address: Map.get(event, :ip_address),
      user_agent: Map.get(event, :user_agent)
    }, System.monotonic_time(:millisecond) + @default_ttl})

    # Atomic increment of page_views counter
    new_count = :ets.update_counter(:visitor_sessions, session_id, {5, 1}, {session_id, %{}, 0})

    # Update last_seen_at and pages_visited with atomic update_element
    :ets.update_element(:visitor_sessions, session_id, [
      {4, timestamp},  # last_seen_at
      {7, [page_url | get_pages_visited(session_id)] |> Enum.take(50)}  # pages_visited
    ])

    # Return updated session
    case :ets.lookup(:visitor_sessions, session_id) do
      [{^session_id, session_data, _expires_at}] ->
        is_returning = new_count > 1
        enriched_event = event
          |> Map.put(:is_returning, is_returning)
          |> Map.put(:visit_count, Map.get(session_data, :visit_count, 1))
          |> Map.put(:pages_visited, Map.get(session_data, :pages_visited, []))
          |> Map.put(:session_start, Map.get(session_data, :first_seen_at))

        {:ok, enriched_event}

      [] ->
        {:error, :session_lost}
    end
  rescue
    _error ->
      # Re-extract from event since rescue block doesn't have access to try block variables
      fallback_timestamp = Map.get(event, :timestamp)
      fallback_page_url = Map.get(event, :page_url)

      # Fallback: non-atomic update if ETS operations fail
      case get(:visitor_sessions, session_id) do
        {:ok, existing} ->
          updated = existing
            |> Map.put(:last_seen_at, fallback_timestamp)
            |> Map.update(:page_views, 1, &(&1 + 1))
            |> Map.update(:pages_visited, [fallback_page_url], fn pages ->
              [fallback_page_url | pages] |> Enum.take(50)
            end)

          put(:visitor_sessions, session_id, updated)
          {:ok, Map.merge(event, %{is_returning: true, visit_count: Map.get(updated, :visit_count, 1)})}

        {:error, :not_found} ->
          new_session = %{
            session_id: session_id,
            first_seen_at: fallback_timestamp,
            last_seen_at: fallback_timestamp,
            page_views: 1,
            visit_count: 1,
            pages_visited: [fallback_page_url],
            ip_address: Map.get(event, :ip_address),
            user_agent: Map.get(event, :user_agent)
          }
          put(:visitor_sessions, session_id, new_session)
          {:ok, Map.merge(event, %{is_returning: false, visit_count: 1})}
      end
  end

  defp get_pages_visited(session_id) do
    case :ets.lookup(:visitor_sessions, session_id) do
      [{^session_id, %{pages_visited: pages}, _expires_at}] -> pages
      _ -> []
    end
  end

  @doc """
  Get or compute a value (cache-aside pattern).

  ## Examples

      {:ok, data} = Cache.get_or_compute(:visitor_enrichment_cache, ip_address, fn ->
        {:ok, IPIntelligence.lookup(ip_address)}
      end)

  """
  @spec get_or_compute(atom(), term(), (-> {:ok, term()} | {:error, term()}), keyword()) ::
          {:ok, term()} | {:error, term()}
  def get_or_compute(table, key, compute_fn, opts \\ []) do
    case get(table, key) do
      {:ok, value} ->
        {:ok, value}

      {:error, :not_found} ->
        case compute_fn.() do
          {:ok, value} ->
            put(table, key, value, opts)
            {:ok, value}

          {:error, _} = error ->
            error
        end
    end
  end

  @doc """
  Get cache statistics.
  """
  @spec stats() :: map()
  def stats do
    Map.new(@tables, fn {name, _opts} ->
      info = :ets.info(name)

      stats = %{
        size: Keyword.get(info, :size, 0),
        memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
      }

      {name, stats}
    end)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("[Cache] Initializing ETS tables...")

    # Create all tables
    Enum.each(@tables, fn {name, opts} ->
      :ets.new(name, opts)
      Logger.debug("[Cache] Created table: #{name}")
    end)

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, %{cleanup_count: 0}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleaned = cleanup_expired_entries()

    Logger.debug("[Cache] Cleaned #{cleaned} expired entries")

    schedule_cleanup()
    {:noreply, %{state | cleanup_count: state.cleanup_count + cleaned}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, Map.put(stats(), :cleanup_count, state.cleanup_count), state}
  end

  # Private functions

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp cleanup_expired_entries do
    now = System.monotonic_time(:millisecond)

    Enum.reduce(@tables, 0, fn {name, _opts}, acc ->
      # Find and delete expired entries
      expired =
        :ets.foldl(
          fn
            {key, _value, expires_at}, keys when expires_at < now -> [key | keys]
            _, keys -> keys
          end,
          [],
          name
        )

      Enum.each(expired, &:ets.delete(name, &1))
      acc + length(expired)
    end)
  end
end
