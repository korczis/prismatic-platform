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
