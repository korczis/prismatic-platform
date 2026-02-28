defmodule Prismatic.MCP.Context do
  @moduledoc """
  Context Manager for MCP Gateway - Phase 4.

  Provides shared context storage for cross-instance state management:
  - ETS-backed distributed state storage
  - TTL-based automatic expiration
  - Namespace isolation for different contexts
  - Atomic operations with conflict resolution
  - Automatic cleanup of expired entries

  ## Context Structure

      %{
        key: string(),
        value: term(),
        namespace: string(),
        created_at: DateTime.t(),
        expires_at: DateTime.t() | nil,
        metadata: map()
      }

  ## Namespaces

  - `session` - User session data (TTL: 30 minutes)
  - `task` - Task coordination state (TTL: 1 hour)
  - `cache` - Shared cache data (TTL: 5 minutes)
  - `config` - Configuration data (no TTL)
  """

  use GenServer
  require Logger

  @table_name :mcp_context
  # 1 minute
  @cleanup_interval 60_000

  # Default TTLs (in seconds)
  @default_ttls %{
    # 30 minutes
    session: 1800,
    # 1 hour
    task: 3600,
    # 5 minutes
    cache: 300,
    # no expiration
    config: nil
  }

  # Client API

  @doc """
  Starts the Context Manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store a value in the context.

  ## Options

  - `:namespace` - Context namespace (default: "cache")
  - `:ttl` - Time-to-live in seconds (overrides namespace default)
  - `:metadata` - Additional metadata

  ## Examples

      iex> Prismatic.MCP.Context.put("user:123", %{name: "Alice"}, namespace: "session")
      :ok

      iex> Prismatic.MCP.Context.put("task:456", %{status: :running}, namespace: "task", ttl: 7200)
      :ok
  """
  @spec put(term(), term(), term()) :: term()
  def put(key, value, opts \\ []) do
    GenServer.call(__MODULE__, {:put, key, value, opts}, 30_000)
  end

  @doc """
  Retrieve a value from the context.

  Returns `{:ok, value}` if found and not expired, `{:error, :not_found}` otherwise.

  ## Examples

      iex> Prismatic.MCP.Context.get("user:123")
      {:ok, %{name: "Alice"}}

      iex> Prismatic.MCP.Context.get("nonexistent")
      {:error, :not_found}
  """
  @spec get(term(), term()) :: term()
  def get(key, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, "cache")
    full_key = {namespace, key}

    case :ets.lookup(@table_name, full_key) do
      [{^full_key, entry}] ->
        if expired?(entry) do
          # Remove expired entry
          :ets.delete(@table_name, full_key)
          {:error, :not_found}
        else
          {:ok, entry.value}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Delete a value from the context.

  ## Examples

      iex> Prismatic.MCP.Context.delete("user:123")
      :ok
  """
  @spec delete(term(), term()) :: term()
  def delete(key, opts \\ []) do
    GenServer.call(__MODULE__, {:delete, key, opts}, 30_000)
  end

  @doc """
  Update a value atomically.

  The update function receives the current value (or nil if not found)
  and should return the new value.

  ## Examples

      iex> Prismatic.MCP.Context.update("counter", fn
      ...>   nil -> 1
      ...>   count -> count + 1
      ...> end)
      {:ok, 1}
  """
  @spec update(term(), term(), term()) :: term()
  def update(key, update_fn, opts \\ []) do
    GenServer.call(__MODULE__, {:update, key, update_fn, opts}, 30_000)
  end

  @doc """
  List all keys in a namespace.

  ## Examples

      iex> Prismatic.MCP.Context.list_keys(namespace: "session")
      ["user:123", "user:456"]
  """
  @spec list_keys(term()) :: list()
  def list_keys(opts \\ []) do
    namespace = Keyword.get(opts, :namespace, "cache")

    :ets.match(@table_name, {{namespace, :"$1"}, :_})
    |> Enum.map(fn [key] -> key end)
  end

  @doc """
  Get statistics for the context manager.

  ## Examples

      iex> Prismatic.MCP.Context.stats()
      %{
        total_entries: 42,
        by_namespace: %{
          session: 10,
          task: 5,
          cache: 25,
          config: 2
        },
        expired_entries: 3
      }
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Clear all entries in a namespace (or all if no namespace specified).

  ## Examples

      iex> Prismatic.MCP.Context.clear(namespace: "session")
      :ok

      iex> Prismatic.MCP.Context.clear()  # Clear all
      :ok
  """
  @spec clear(term()) :: term()
  def clear(opts \\ []) do
    GenServer.call(__MODULE__, {:clear, opts}, 30_000)
  end

  # Private Helpers

  # SECURITY: Memory-safe namespace to atom conversion with validation
  defp safe_namespace_to_atom(namespace) when is_binary(namespace) do
    try do
      String.to_existing_atom(namespace)
    rescue
      ArgumentError ->
        # Namespace atom doesn't exist yet - only allow known namespaces
        case namespace do
          "session" ->
            :session

          "task" ->
            :task

          "cache" ->
            :cache

          "config" ->
            :config

          _ ->
            Logger.warning(
              "[MCP Context] Unknown namespace: #{namespace}, falling back to :cache"
            )

            :cache
        end
    end
  end

  defp safe_namespace_to_atom(namespace) when is_atom(namespace), do: namespace

  defp do_put_internal(key, value, opts) do
    namespace = Keyword.get(opts, :namespace, "cache")
    namespace_atom = safe_namespace_to_atom(namespace)
    ttl = Keyword.get(opts, :ttl, Map.get(@default_ttls, namespace_atom))
    metadata = Keyword.get(opts, :metadata, %{})

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    expires_at = if ttl, do: DateTime.add(now, ttl, :second), else: nil

    entry = %{
      key: key,
      value: value,
      namespace: namespace,
      created_at: now,
      expires_at: expires_at,
      metadata: metadata
    }

    full_key = {namespace, key}
    :ets.insert(@table_name, {full_key, entry})

    Logger.debug("Context stored: #{namespace}/#{key} (TTL: #{inspect(ttl)})")

    :telemetry.execute(
      [:mcp, :context, :put],
      %{},
      %{namespace: namespace, ttl: ttl}
    )

    :ok
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    # Handle existing table (e.g., from test environment or restart)
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          # Create new table
          :ets.new(@table_name, [:named_table, :public, :set, {:read_concurrency, true}])

        tid ->
          # Table already exists (reuse it)
          Logger.info("Reusing existing ETS table: #{inspect(tid)}")
          tid
      end

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      table: table,
      cleanup_interval: @cleanup_interval
    }

    Logger.info("MCP Context Manager started")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:put, key, value, opts}, _from, state) do
    namespace = Keyword.get(opts, :namespace, "cache")
    namespace_atom = safe_namespace_to_atom(namespace)
    ttl = Keyword.get(opts, :ttl, Map.get(@default_ttls, namespace_atom))
    metadata = Keyword.get(opts, :metadata, %{})

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    expires_at = if ttl, do: DateTime.add(now, ttl, :second), else: nil

    entry = %{
      key: key,
      value: value,
      namespace: namespace,
      created_at: now,
      expires_at: expires_at,
      metadata: metadata
    }

    full_key = {namespace, key}
    :ets.insert(@table_name, {full_key, entry})

    Logger.debug("Context stored: #{namespace}/#{key} (TTL: #{inspect(ttl)})")

    :telemetry.execute(
      [:mcp, :context, :put],
      %{},
      %{namespace: namespace, ttl: ttl}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:delete, key, opts}, _from, state) do
    namespace = Keyword.get(opts, :namespace, "cache")
    full_key = {namespace, key}

    :ets.delete(@table_name, full_key)

    Logger.debug("Context deleted: #{namespace}/#{key}")

    :telemetry.execute(
      [:mcp, :context, :delete],
      %{},
      %{namespace: namespace}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:update, key, update_fn, opts}, _from, state) do
    namespace = Keyword.get(opts, :namespace, "cache")
    full_key = {namespace, key}

    result =
      case :ets.lookup(@table_name, full_key) do
        [{^full_key, entry}] ->
          if expired?(entry) do
            # Expired, treat as nil
            new_value = update_fn.(nil)
            do_put_internal(key, new_value, opts)
            {:ok, new_value}
          else
            # Update existing
            new_value = update_fn.(entry.value)
            do_put_internal(key, new_value, opts)
            {:ok, new_value}
          end

        [] ->
          # New entry
          new_value = update_fn.(nil)
          do_put_internal(key, new_value, opts)
          {:ok, new_value}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    all_entries = :ets.tab2list(@table_name)

    by_namespace =
      Enum.reduce(all_entries, %{}, fn {{namespace, _key}, _entry}, acc ->
        Map.update(acc, namespace, 1, &(&1 + 1))
      end)

    expired_count =
      Enum.count(all_entries, fn {_full_key, entry} ->
        expired?(entry)
      end)

    stats = %{
      total_entries: length(all_entries),
      by_namespace: by_namespace,
      expired_entries: expired_count
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:clear, opts}, _from, state) do
    case Keyword.get(opts, :namespace) do
      nil ->
        # Clear all
        :ets.delete_all_objects(@table_name)
        Logger.info("Context cleared: all namespaces")

      namespace ->
        # Clear specific namespace - use correct pattern (not a list!)
        :ets.match_delete(@table_name, {{namespace, :_}, :_})
        Logger.info("Context cleared: #{namespace}")
    end

    {:reply, :ok, state}
  end

  @impl true
  def terminate(_reason, _state) do
    safe_delete_table(@table_name)
    :ok
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:cleanup, state) do
    # Remove expired entries
    all_entries = :ets.tab2list(@table_name)

    removed =
      Enum.reduce(all_entries, 0, fn {full_key, entry}, acc ->
        if expired?(entry) do
          :ets.delete(@table_name, full_key)
          acc + 1
        else
          acc
        end
      end)

    if removed > 0 do
      Logger.debug("Context cleanup: removed #{removed} expired entries")

      :telemetry.execute(
        [:mcp, :context, :cleanup],
        %{entries_removed: removed},
        %{}
      )
    end

    schedule_cleanup()
    {:noreply, state}
  end

  # Private Helpers

  defp safe_delete_table(table) do
    if :ets.whereis(table) != :undefined, do: :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end

  defp expired?(%{expires_at: nil}), do: false

  defp expired?(%{expires_at: expires_at}) do
    DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), expires_at) == :gt
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
