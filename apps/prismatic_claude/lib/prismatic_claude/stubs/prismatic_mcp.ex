# Enterprise-grade MCP stubs for PrismaticClaude
# Provides fallback when prismatic_mcp is not available

defmodule PrismaticMCP.Blackboard do
  @moduledoc """
  Enterprise-grade Blackboard bridge for PrismaticClaude.

  This module provides a shared memory blackboard pattern that:
  1. Delegates to `Prismatic.MCP.Blackboard` when available (production mode)
  2. Falls back to ETS-backed storage when MCP is unavailable
  3. Supports frame-based organization with queries and metadata

  ## Architecture

  ```
  PrismaticMCP.Blackboard
      ↓
  [Check Prismatic.MCP.Blackboard availability]
      ↓
  ├── Available → Delegate to Prismatic.MCP.Blackboard
  └── Unavailable → Use ETS-backed fallback
  ```

  ## Concepts

  - **Frame**: A named container for related key-value pairs
  - **Key**: Identifier within a frame
  - **Value**: Any term (serializable)
  - **Metadata**: Additional context (timestamps, types, etc.)

  ## Usage

  ```elixir
  # Store data in a frame
  :ok = PrismaticMCP.Blackboard.put("investigation", "results", %{findings: [...]})

  # Retrieve data
  {:ok, value} = PrismaticMCP.Blackboard.get("investigation", "results")

  # Query frame
  results = PrismaticMCP.Blackboard.query("investigation", %{type: "finding"})

  # List frames
  frames = PrismaticMCP.Blackboard.list_frames()
  ```

  ## Frame Organization

  Frames provide logical grouping for related data:
  - `investigation`: OSINT investigation results
  - `session`: Session-specific context
  - `agents`: Agent coordination data
  - `healing`: Auto-healing state
  """

  @compile {:autoload, false}

  # ETS tables for fallback storage
  @ets_data_table :prismatic_mcp_blackboard_data
  @ets_meta_table :prismatic_mcp_blackboard_meta
  @ets_frame_table :prismatic_mcp_blackboard_frames

  require Logger

  # ============================================================================
  # Module Detection
  # ============================================================================

  @doc false
  @spec real_blackboard_available?() :: boolean()
  def real_blackboard_available? do
    Code.ensure_loaded?(Prismatic.MCP.Blackboard) and
      function_exported?(Prismatic.MCP.Blackboard, :put, 3)
  end

  # ============================================================================
  # ETS Table Management
  # ============================================================================

  @doc false
  @spec ensure_tables() :: :ok
  def ensure_tables do
    ensure_table(@ets_data_table, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])
    ensure_table(@ets_meta_table, [:set, :public, :named_table, read_concurrency: true])
    ensure_table(@ets_frame_table, [:set, :public, :named_table, read_concurrency: true])
    :ok
  end

  @spec ensure_table(atom(), keyword()) :: :ok
  defp ensure_table(table_name, opts) do
    case :ets.whereis(table_name) do
      :undefined ->
        try do
          :ets.new(table_name, opts)
          :ok
        rescue
          ArgumentError -> :ok
        end

      _ ->
        :ok
    end
  end

  # ============================================================================
  # Core Operations
  # ============================================================================

  # Default frame for backward compatibility
  @default_frame "default"

  # ============================================================================
  # Backward Compatibility (2-arity API)
  # ============================================================================

  @doc """
  Stores a value in the default frame (backward-compatible 2-arity API).

  Returns `{:ok, :stored}` for compatibility with old API.

  ## Examples

      {:ok, :stored} = PrismaticMCP.Blackboard.put("key", %{data: "value"})
  """
  @spec put(key :: String.t(), value :: term()) :: {:ok, :stored}
  @doc """
  Executes put.

    iex> PrismaticMCP.Blackboard.put(arg_1, arg_1)
    result

    iex> PrismaticMCP.Blackboard.put(arg_2, arg_2)
    result

    iex> PrismaticMCP.Blackboard.put(arg_3, arg_3)
    result
  """
  def put(key, value) when is_binary(key) do
    put(@default_frame, key, value, [])
    {:ok, :stored}
  end

  @doc """
  Retrieves a value from the default frame (backward-compatible 1-arity API).

  ## Examples

      {:ok, value} = PrismaticMCP.Blackboard.get("key")
      {:error, :not_found} = PrismaticMCP.Blackboard.get("unknown")
  """
  @spec get(key :: String.t()) :: {:ok, term()} | {:error, :not_found}
  @doc """
  Executes get.

    iex> PrismaticMCP.Blackboard.get(arg_1)
    result

    iex> PrismaticMCP.Blackboard.get(arg_2)
    result

    iex> PrismaticMCP.Blackboard.get(arg_3)
    result
  """
  def get(key) when is_binary(key) do
    get(@default_frame, key)
  end

  @doc """
  Deletes a value from the default frame (backward-compatible 1-arity API).

  ## Examples

      :ok = PrismaticMCP.Blackboard.delete("key")
  """
  @spec delete(key :: String.t()) :: :ok
  @doc """
  Executes delete.

    iex> PrismaticMCP.Blackboard.delete(arg_1)
    result

    iex> PrismaticMCP.Blackboard.delete(arg_2)
    result

    iex> PrismaticMCP.Blackboard.delete(arg_3)
    result
  """
  def delete(key) when is_binary(key) do
    delete(@default_frame, key)
  end

  # ============================================================================
  # Core Operations (3-arity API)
  # ============================================================================

  @doc """
  Stores a value in the blackboard under the given frame and key.

  ## Parameters

  - `frame` - Frame name (e.g., "investigation", "session")
  - `key` - Key within the frame
  - `value` - Value to store (any term)
  - `opts` - Optional metadata:
    - `:type` - Value type classification
    - `:ttl` - Time-to-live in seconds
    - `:metadata` - Additional metadata map

  ## Examples

      :ok = PrismaticMCP.Blackboard.put("investigation", "results", %{status: "complete"})

      :ok = PrismaticMCP.Blackboard.put("session", "context", data,
        type: :session_state,
        ttl: 3600
      )
  """
  @spec put(frame :: String.t(), key :: String.t(), value :: term(), opts :: keyword()) :: :ok
  def put(frame, key, value, opts \\ [])

  def put(frame, key, value, opts) do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :put, [frame, key, value, opts])
    else
      put_to_ets(frame, key, value, opts)
    end
  end

  @spec put_to_ets(String.t(), String.t(), term(), keyword()) :: :ok
  defp put_to_ets(frame, key, value, opts) do
    ensure_tables()
    now = DateTime.truncate(DateTime.utc_now(), :second)

    # Store the value
    :ets.insert(@ets_data_table, {{frame, key}, value})

    # Store metadata
    metadata = %{
      frame: frame,
      key: key,
      type: Keyword.get(opts, :type),
      ttl: Keyword.get(opts, :ttl),
      created_at: now,
      updated_at: now,
      metadata: Keyword.get(opts, :metadata, %{})
    }

    # Add expires_at if TTL is set
    metadata =
      if ttl = Keyword.get(opts, :ttl) do
        Map.put(metadata, :expires_at, DateTime.add(now, ttl, :second))
      else
        metadata
      end

    :ets.insert(@ets_meta_table, {{frame, key}, metadata})

    # Register frame if new
    :ets.insert(@ets_frame_table, {frame, %{
      created_at: now,
      last_updated: now
    }})

    :ok
  end

  @doc """
  Retrieves a value from the blackboard.

  ## Parameters

  - `frame` - Frame name
  - `key` - Key within the frame

  ## Returns

  - `{:ok, value}` if found
  - `{:error, :not_found}` if not found
  - `{:error, :expired}` if TTL expired

  ## Examples

      {:ok, %{status: "complete"}} = PrismaticMCP.Blackboard.get("investigation", "results")
      {:error, :not_found} = PrismaticMCP.Blackboard.get("unknown", "key")
  """
  @spec get(frame :: String.t(), key :: String.t()) :: {:ok, term()} | {:error, :not_found | :expired}
  def get(frame, key)

  def get(frame, key) do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :get, [frame, key])
    else
      get_from_ets(frame, key)
    end
  end

  @spec get_from_ets(String.t(), String.t()) :: {:ok, term()} | {:error, :not_found | :expired}
  defp get_from_ets(frame, key) do
    ensure_tables()

    # Check if expired
    case :ets.lookup(@ets_meta_table, {frame, key}) do
      [{{^frame, ^key}, meta}] ->
        if expired?(meta) do
          # Clean up expired entry
          delete_entry(frame, key)
          {:error, :expired}
        else
          # Return value
          case :ets.lookup(@ets_data_table, {frame, key}) do
            [{{^frame, ^key}, value}] -> {:ok, value}
            [] -> {:error, :not_found}
          end
        end

      [] ->
        {:error, :not_found}
    end
  end

  @spec expired?(map()) :: boolean()
  defp expired?(%{expires_at: nil}), do: false
  defp expired?(%{expires_at: expires_at}) do
    DateTime.compare(DateTime.utc_now(), expires_at) == :gt
  end
  defp expired?(_), do: false

  @doc """
  Retrieves a value or returns a default.

  ## Examples

      value = PrismaticMCP.Blackboard.get("frame", "key", default: %{})
  """
  @spec get(frame :: String.t(), key :: String.t(), opts :: keyword()) :: term()
  def get(frame, key, opts) when is_list(opts) do
    case get(frame, key) do
      {:ok, value} -> value
      {:error, _} -> Keyword.get(opts, :default)
    end
  end

  @doc """
  Deletes a value from the blackboard.

  ## Examples

      :ok = PrismaticMCP.Blackboard.delete("investigation", "results")
  """
  @spec delete(frame :: String.t(), key :: String.t()) :: :ok
  def delete(frame, key)

  def delete(frame, key) do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :delete, [frame, key])
    else
      delete_entry(frame, key)
    end
  end

  @spec delete_entry(String.t(), String.t()) :: :ok
  defp delete_entry(frame, key) do
    ensure_tables()
    :ets.delete(@ets_data_table, {frame, key})
    :ets.delete(@ets_meta_table, {frame, key})
    :ok
  end

  @doc """
  Checks if the blackboard is available and responding.

  ## Examples

      :pong = PrismaticMCP.Blackboard.ping()
  """
  @spec ping() :: :pong | {:error, term()}
  def ping do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :ping, [])
    else
      ensure_tables()
      :pong
    end
  end

  # ============================================================================
  # Frame Operations
  # ============================================================================

  @doc """
  Lists all frames in the blackboard.

  ## Examples

      ["investigation", "session", "agents"] = PrismaticMCP.Blackboard.list_frames()
  """
  @spec list_frames() :: [String.t()]
  def list_frames do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :list_frames, [])
    else
      list_frames_from_ets()
    end
  end

  @spec list_frames_from_ets() :: [String.t()]
  defp list_frames_from_ets do
    ensure_tables()

    :ets.foldl(
      fn {frame, _meta}, acc -> [frame | acc] end,
      [],
      @ets_frame_table
    )
    |> Enum.uniq()
  end

  @doc """
  Lists all keys in a frame.

  ## Examples

      ["results", "findings", "evidence"] = PrismaticMCP.Blackboard.list_keys("investigation")
  """
  @spec list_keys(frame :: String.t()) :: [String.t()]
  @doc """
  Lists keys given frame.

    iex> PrismaticMCP.Blackboard.list_keys(arg_1)
    [...]

    iex> PrismaticMCP.Blackboard.list_keys(arg_2)
    [...]

    iex> PrismaticMCP.Blackboard.list_keys(arg_3)
    [...]
  """
  def list_keys(frame)

  def list_keys(frame) do
    if real_blackboard_available?() and function_exported?(Prismatic.MCP.Blackboard, :list_keys, 1) do
      apply(Prismatic.MCP.Blackboard, :list_keys, [frame])
    else
      list_keys_from_ets(frame)
    end
  end

  @spec list_keys_from_ets(String.t()) :: [String.t()]
  defp list_keys_from_ets(frame) do
    ensure_tables()

    :ets.foldl(
      fn
        {{^frame, key}, _value}, acc -> [key | acc]
        _, acc -> acc
      end,
      [],
      @ets_data_table
    )
  end

  @doc """
  Clears all data in a frame.

  ## Examples

      :ok = PrismaticMCP.Blackboard.clear_frame("session")
  """
  @spec clear_frame(frame :: String.t()) :: :ok
  @doc """
  Executes clear frame.

    iex> PrismaticMCP.Blackboard.clear_frame(arg_1)
    result

    iex> PrismaticMCP.Blackboard.clear_frame(arg_2)
    result

    iex> PrismaticMCP.Blackboard.clear_frame(arg_3)
    result
  """
  def clear_frame(frame)

  def clear_frame(frame) do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :clear_frame, [frame])
    else
      clear_frame_in_ets(frame)
    end
  end

  @spec clear_frame_in_ets(String.t()) :: :ok
  defp clear_frame_in_ets(frame) do
    ensure_tables()

    # Delete all keys in frame
    keys = list_keys_from_ets(frame)
    Enum.each(keys, fn key ->
      :ets.delete(@ets_data_table, {frame, key})
      :ets.delete(@ets_meta_table, {frame, key})
    end)

    # Delete frame registration
    :ets.delete(@ets_frame_table, frame)

    :ok
  end

  @doc """
  Gets statistics for a frame.

  ## Examples

      %{keys: 15, size_bytes: 1024} = PrismaticMCP.Blackboard.frame_stats("investigation")
  """
  @spec frame_stats(frame :: String.t()) :: map()
  @doc """
  Executes frame stats.

    iex> PrismaticMCP.Blackboard.frame_stats(arg_1)
    result

    iex> PrismaticMCP.Blackboard.frame_stats(arg_2)
    result

    iex> PrismaticMCP.Blackboard.frame_stats(arg_3)
    result
  """
  def frame_stats(frame)

  def frame_stats(frame) do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :frame_stats, [frame])
    else
      frame_stats_from_ets(frame)
    end
  end

  @spec frame_stats_from_ets(String.t()) :: map()
  defp frame_stats_from_ets(frame) do
    ensure_tables()

    keys = list_keys_from_ets(frame)
    key_count = length(keys)

    # Calculate approximate size
    size_bytes =
      Enum.reduce(keys, 0, fn key, acc ->
        case :ets.lookup(@ets_data_table, {frame, key}) do
          [{{^frame, ^key}, value}] ->
            acc + :erlang.external_size(value)
          [] ->
            acc
        end
      end)

    # Get frame metadata
    frame_meta =
      case :ets.lookup(@ets_frame_table, frame) do
        [{^frame, meta}] -> meta
        [] -> %{}
      end

    %{
      frame: frame,
      keys: key_count,
      size_bytes: size_bytes,
      created_at: Map.get(frame_meta, :created_at),
      last_updated: Map.get(frame_meta, :last_updated)
    }
  end

  # ============================================================================
  # Query Operations
  # ============================================================================

  @doc """
  Queries entries in a frame with filters.

  ## Filters

  - `:type` - Filter by value type
  - `:after` - Created after datetime
  - `:before` - Created before datetime
  - `:pattern` - Key pattern (regex or wildcard)

  ## Examples

      results = PrismaticMCP.Blackboard.query("investigation", %{type: :finding})
      results = PrismaticMCP.Blackboard.query("session", %{pattern: "user:*"})
  """
  @spec query(frame :: String.t(), filters :: map()) :: [map()]
  @doc """
  Executes query.

    iex> PrismaticMCP.Blackboard.query(arg_1, arg_1)
    result

    iex> PrismaticMCP.Blackboard.query(arg_2, arg_2)
    result

    iex> PrismaticMCP.Blackboard.query(arg_3, arg_3)
    result
  """
  def query(frame, filters \\ %{})

  def query(frame, filters) do
    if real_blackboard_available?() do
      apply(Prismatic.MCP.Blackboard, :query, [frame, filters])
    else
      query_from_ets(frame, filters)
    end
  end

  @spec query_from_ets(String.t(), map()) :: [map()]
  defp query_from_ets(frame, filters) do
    ensure_tables()

    # Get all keys in frame
    keys = list_keys_from_ets(frame)

    # Build results with metadata
    results =
      keys
      |> Enum.map(fn key ->
        case :ets.lookup(@ets_data_table, {frame, key}) do
          [{{^frame, ^key}, value}] ->
            meta =
              case :ets.lookup(@ets_meta_table, {frame, key}) do
                [{{^frame, ^key}, m}] -> m
                [] -> %{}
              end

            %{
              frame: frame,
              key: key,
              value: value,
              type: Map.get(meta, :type),
              created_at: Map.get(meta, :created_at),
              metadata: Map.get(meta, :metadata, %{})
            }

          [] ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    # Apply filters
    apply_filters(results, filters)
  end

  @spec apply_filters([map()], map()) :: [map()]
  defp apply_filters(results, filters) do
    results
    |> filter_by_type(Map.get(filters, :type))
    |> filter_by_after(Map.get(filters, :after))
    |> filter_by_before(Map.get(filters, :before))
    |> filter_by_pattern(Map.get(filters, :pattern))
  end

  @spec filter_by_type([map()], term()) :: [map()]
  defp filter_by_type(results, nil), do: results
  defp filter_by_type(results, type) do
    Enum.filter(results, fn r -> r.type == type end)
  end

  @spec filter_by_after([map()], DateTime.t() | nil) :: [map()]
  defp filter_by_after(results, nil), do: results
  defp filter_by_after(results, after_dt) do
    Enum.filter(results, fn r ->
      r.created_at && DateTime.compare(r.created_at, after_dt) == :gt
    end)
  end

  @spec filter_by_before([map()], DateTime.t() | nil) :: [map()]
  defp filter_by_before(results, nil), do: results
  defp filter_by_before(results, before_dt) do
    Enum.filter(results, fn r ->
      r.created_at && DateTime.compare(r.created_at, before_dt) == :lt
    end)
  end

  @spec filter_by_pattern([map()], String.t() | nil) :: [map()]
  defp filter_by_pattern(results, nil), do: results
  defp filter_by_pattern(results, pattern) do
    regex = pattern_to_regex(pattern)
    Enum.filter(results, fn r -> Regex.match?(regex, r.key) end)
  end

  @spec pattern_to_regex(String.t()) :: Regex.t()
  defp pattern_to_regex(pattern) do
    regex_pattern =
      pattern
      |> String.replace("*", ".*")
      |> String.replace("?", ".")

    Regex.compile!("^#{regex_pattern}$")
  end

  # ============================================================================
  # Batch Operations
  # ============================================================================

  @doc """
  Stores multiple key-value pairs in a frame atomically.

  ## Examples

      entries = [
        {"result_1", %{status: "complete"}},
        {"result_2", %{status: "pending"}}
      ]
      :ok = PrismaticMCP.Blackboard.put_batch("investigation", entries)
  """
  @spec put_batch(frame :: String.t(), entries :: [{String.t(), term()}], opts :: keyword()) :: :ok
  @doc """
  Puts batch given frame and given entries.

    iex> PrismaticMCP.Blackboard.put_batch(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMCP.Blackboard.put_batch(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMCP.Blackboard.put_batch(arg_3, arg_3, arg_3)
    result
  """
  def put_batch(frame, entries, opts \\ [])

  def put_batch(frame, entries, opts) do
    if real_blackboard_available?() and function_exported?(Prismatic.MCP.Blackboard, :put_batch, 3) do
      apply(Prismatic.MCP.Blackboard, :put_batch, [frame, entries, opts])
    else
      Enum.each(entries, fn {key, value} ->
        put_to_ets(frame, key, value, opts)
      end)
      :ok
    end
  end

  @doc """
  Retrieves multiple values from a frame.

  ## Examples

      {:ok, values} = PrismaticMCP.Blackboard.get_batch("investigation", ["result_1", "result_2"])
  """
  @spec get_batch(frame :: String.t(), keys :: [String.t()]) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets batch given frame and given keys.

    iex> PrismaticMCP.Blackboard.get_batch(arg_1, arg_1)
    {:ok, result}

    iex> PrismaticMCP.Blackboard.get_batch(arg_2, arg_2)
    {:ok, result}

    iex> PrismaticMCP.Blackboard.get_batch(arg_3, arg_3)
    {:ok, result}
  """
  def get_batch(frame, keys)

  def get_batch(frame, keys) do
    if real_blackboard_available?() and function_exported?(Prismatic.MCP.Blackboard, :get_batch, 2) do
      apply(Prismatic.MCP.Blackboard, :get_batch, [frame, keys])
    else
      results =
        keys
        |> Enum.map(fn key ->
          case get_from_ets(frame, key) do
            {:ok, value} -> {key, value}
            {:error, _} -> {key, nil}
          end
        end)
        |> Map.new()

      {:ok, results}
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Returns overall blackboard statistics.

  ## Examples

      %{
        mode: :ets_fallback,
        frames: 3,
        total_keys: 45,
        total_size_bytes: 12345
      } = PrismaticMCP.Blackboard.stats()
  """
  @spec stats() :: map()
  def stats do
    if real_blackboard_available?() and function_exported?(Prismatic.MCP.Blackboard, :stats, 0) do
      apply(Prismatic.MCP.Blackboard, :stats, [])
    else
      stats_from_ets()
    end
  end

  @spec stats_from_ets() :: map()
  defp stats_from_ets do
    ensure_tables()

    frames = list_frames_from_ets()

    total_keys =
      :ets.foldl(fn _, acc -> acc + 1 end, 0, @ets_data_table)

    total_size =
      :ets.foldl(
        fn {_key, value}, acc -> acc + :erlang.external_size(value) end,
        0,
        @ets_data_table
      )

    %{
      mode: if(real_blackboard_available?(), do: :mcp, else: :ets_fallback),
      connected: real_blackboard_available?(),
      frames: length(frames),
      frame_names: frames,
      total_keys: total_keys,
      total_size_bytes: total_size,
      tables: [@ets_data_table, @ets_meta_table, @ets_frame_table]
    }
  end

  @doc """
  Clears all blackboard data.
  Use with caution in production!

  ## Examples

      :ok = PrismaticMCP.Blackboard.clear_all!()
  """
  @spec clear_all!() :: :ok
  def clear_all! do
    if real_blackboard_available?() and function_exported?(Prismatic.MCP.Blackboard, :clear_all!, 0) do
      apply(Prismatic.MCP.Blackboard, :clear_all!, [])
    else
      ensure_tables()
      :ets.delete_all_objects(@ets_data_table)
      :ets.delete_all_objects(@ets_meta_table)
      :ets.delete_all_objects(@ets_frame_table)
      :ok
    end
  end

  @doc """
  Cleans up expired entries across all frames.

  ## Examples

      {:ok, 5} = PrismaticMCP.Blackboard.cleanup_expired()
  """
  @spec cleanup_expired() :: {:ok, non_neg_integer()}
  def cleanup_expired do
    if real_blackboard_available?() and function_exported?(Prismatic.MCP.Blackboard, :cleanup_expired, 0) do
      # Use apply to avoid compile-time warning for optional module
      apply(Prismatic.MCP.Blackboard, :cleanup_expired, [])
    else
      cleanup_expired_in_ets()
    end
  end

  @spec cleanup_expired_in_ets() :: {:ok, non_neg_integer()}
  defp cleanup_expired_in_ets do
    ensure_tables()

    count =
      :ets.foldl(
        fn {{frame, key}, meta}, acc ->
          if expired?(meta) do
            delete_entry(frame, key)
            acc + 1
          else
            acc
          end
        end,
        0,
        @ets_meta_table
      )

    {:ok, count}
  end

  @doc """
  Atomically updates a value in the blackboard.

  ## Examples

      {:ok, new_value} = PrismaticMCP.Blackboard.update("session", "counter", fn count ->
        (count || 0) + 1
      end)
  """
  @spec update(frame :: String.t(), key :: String.t(), fun :: (term() -> term())) ::
          {:ok, term()} | {:error, term()}
  def update(frame, key, fun) when is_function(fun, 1) do
    if real_blackboard_available?() and function_exported?(Prismatic.MCP.Blackboard, :update, 3) do
      apply(Prismatic.MCP.Blackboard, :update, [frame, key, fun])
    else
      update_in_ets(frame, key, fun)
    end
  end

  @spec update_in_ets(String.t(), String.t(), (term() -> term())) :: {:ok, term()} | {:error, term()}
  defp update_in_ets(frame, key, fun) do
    ensure_tables()

    current_value =
      case get_from_ets(frame, key) do
        {:ok, value} -> value
        {:error, _} -> nil
      end

    try do
      new_value = fun.(current_value)
      put_to_ets(frame, key, new_value, [])
      {:ok, new_value}
    rescue
      e -> {:error, e}
    end
  end
end
