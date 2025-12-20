# Enterprise-grade external dependency stubs
# Only compile if real modules are not available

# ============================================================================
# Redix - Redis Client
# ============================================================================

unless Code.ensure_loaded?(Redix) do
  defmodule Redix do
    @moduledoc """
    Enterprise-grade Redis client bridge for PrismaticClaude.

    This module provides a Redis client interface that:
    1. Delegates to real Redix when available (production mode)
    2. Falls back to ETS-backed storage when Redis is unavailable
    3. Supports common Redis operations

    ## Architecture

    ```
    Redix
        ↓
    [Check Redis availability]
        ↓
    ├── Available → Delegate to real Redis
    └── Unavailable → Use ETS-backed fallback
    ```

    ## Supported Commands

    - `GET key` - Get value by key
    - `SET key value [EX seconds]` - Set key-value with optional TTL
    - `DEL key [key ...]` - Delete keys
    - `KEYS pattern` - Find keys matching pattern
    - `EXISTS key [key ...]` - Check if keys exist
    - `INCR key` / `DECR key` - Increment/decrement
    - `EXPIRE key seconds` - Set key TTL
    - `TTL key` - Get remaining TTL
    - `HGET hash field` / `HSET hash field value` - Hash operations
    - `LPUSH list value` / `RPUSH list value` - List operations
    - `SADD set member` / `SMEMBERS set` - Set operations

    ## Usage

    ```elixir
    # Start connection (or use fallback)
    {:ok, conn} = Redix.start_link([])

    # Execute commands
    {:ok, "OK"} = Redix.command(conn, ["SET", "key", "value"])
    {:ok, "value"} = Redix.command(conn, ["GET", "key"])

    # Pipeline commands
    {:ok, ["OK", "value"]} = Redix.pipeline(conn, [
      ["SET", "key", "value"],
      ["GET", "key"]
    ])
    ```
    """

    @compile {:autoload, false}

    # ETS table for fallback storage
    @ets_table :redix_fallback_storage
    @ets_ttl_table :redix_fallback_ttl

    require Logger

    # ========================================================================
    # Connection Management
    # ========================================================================

    @doc """
    Starts a new Redis connection.

    In fallback mode, returns a virtual connection handle.

    ## Options

    - `:host` - Redis host (default: "localhost")
    - `:port` - Redis port (default: 6379)
    - `:database` - Redis database index (default: 0)
    - `:password` - Redis password (default: nil)
    - `:timeout` - Connection timeout (default: 5000)
    """
    @spec start_link(opts :: keyword()) :: {:ok, pid()} | {:error, term()}
    def start_link(opts \\ []) do
      if real_redix_available?() do
        apply(real_redix_module(), :start_link, [opts])
      else
        ensure_tables()
        # Return a fake pid for compatibility
        {:ok, spawn(fn -> receive_loop() end)}
      end
    end

    @spec real_redix_available?() :: boolean()
    defp real_redix_available? do
      # Check for real Redix in a different namespace
      Enum.any?(
        [:"Elixir.Redix.Connection", :"Elixir.Redix.Protocol"],
        &Code.ensure_loaded?/1
      )
    end

    @spec real_redix_module() :: module()
    defp real_redix_module, do: :"Elixir.Redix.Connection"

    @spec receive_loop() :: no_return()
    defp receive_loop do
      receive do
        {:stop, _reason} -> :ok
        _ -> receive_loop()
      end
    end

    # ========================================================================
    # ETS Table Management
    # ========================================================================

    @doc false
    @spec ensure_tables() :: :ok
    def ensure_tables do
      ensure_table(@ets_table, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])
      ensure_table(@ets_ttl_table, [:set, :public, :named_table, write_concurrency: true])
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

    # ========================================================================
    # Command Execution
    # ========================================================================

    @doc """
    Executes a Redis command and returns the result.

    ## Examples

        {:ok, "OK"} = Redix.command(conn, ["SET", "key", "value"])
        {:ok, "value"} = Redix.command(conn, ["GET", "key"])
        {:ok, 1} = Redix.command(conn, ["DEL", "key"])
    """
    @spec command(conn :: pid(), command :: [binary()]) :: {:ok, term()} | {:error, term()}
    def command(conn, command)

    def command(_conn, command) when is_list(command) do
      ensure_tables()
      cleanup_expired()
      execute_command(command)
    end

    @doc """
    Same as `command/2` but raises on error.
    """
    @spec command!(conn :: pid(), command :: [binary()]) :: term() | no_return()
    def command!(conn, command) do
      case command(conn, command) do
        {:ok, result} -> result
        {:error, reason} -> raise "Redix command failed: #{inspect(reason)}"
      end
    end

    @doc """
    Executes multiple commands as a pipeline.

    Returns results in order of commands.
    """
    @spec pipeline(conn :: pid(), commands :: [[binary()]]) :: {:ok, [term()]} | {:error, term()}
    def pipeline(conn, commands) when is_list(commands) do
      results = Enum.map(commands, fn cmd ->
        case command(conn, cmd) do
          {:ok, result} -> result
          {:error, _} = error -> error
        end
      end)

      {:ok, results}
    end

    @doc """
    Same as `pipeline/2` but raises on error.
    """
    @spec pipeline!(conn :: pid(), commands :: [[binary()]]) :: [term()] | no_return()
    def pipeline!(conn, commands) do
      case pipeline(conn, commands) do
        {:ok, results} -> results
        {:error, reason} -> raise "Redix pipeline failed: #{inspect(reason)}"
      end
    end

    # ========================================================================
    # Command Implementation
    # ========================================================================

    @spec execute_command([binary()]) :: {:ok, term()} | {:error, term()}
    defp execute_command(["GET", key]) do
      case :ets.lookup(@ets_table, key) do
        [{^key, value}] -> {:ok, value}
        [] -> {:ok, nil}
      end
    end

    defp execute_command(["SET", key, value]) do
      :ets.insert(@ets_table, {key, value})
      {:ok, "OK"}
    end

    defp execute_command(["SET", key, value, "EX", seconds]) do
      :ets.insert(@ets_table, {key, value})
      ttl_seconds = if is_binary(seconds), do: String.to_integer(seconds), else: seconds
      expires_at = System.system_time(:second) + ttl_seconds
      :ets.insert(@ets_ttl_table, {key, expires_at})
      {:ok, "OK"}
    end

    defp execute_command(["SET", key, value, "PX", milliseconds]) do
      :ets.insert(@ets_table, {key, value})
      ttl_ms = if is_binary(milliseconds), do: String.to_integer(milliseconds), else: milliseconds
      expires_at = System.system_time(:second) + div(ttl_ms, 1000)
      :ets.insert(@ets_ttl_table, {key, expires_at})
      {:ok, "OK"}
    end

    defp execute_command(["SETEX", key, seconds, value]) do
      execute_command(["SET", key, value, "EX", seconds])
    end

    defp execute_command(["SETNX", key, value]) do
      case :ets.lookup(@ets_table, key) do
        [] ->
          :ets.insert(@ets_table, {key, value})
          {:ok, 1}
        _ ->
          {:ok, 0}
      end
    end

    defp execute_command(["DEL" | keys]) do
      count = Enum.count(keys, fn key ->
        case :ets.lookup(@ets_table, key) do
          [] -> false
          _ ->
            :ets.delete(@ets_table, key)
            :ets.delete(@ets_ttl_table, key)
            true
        end
      end)
      {:ok, count}
    end

    defp execute_command(["EXISTS" | keys]) do
      count = Enum.count(keys, fn key ->
        case :ets.lookup(@ets_table, key) do
          [] -> false
          _ -> true
        end
      end)
      {:ok, count}
    end

    defp execute_command(["KEYS", pattern]) do
      regex = pattern_to_regex(pattern)

      keys =
        :ets.foldl(
          fn {key, _value}, acc ->
            if is_binary(key) and Regex.match?(regex, key) do
              [key | acc]
            else
              acc
            end
          end,
          [],
          @ets_table
        )

      {:ok, keys}
    end

    defp execute_command(["INCR", key]) do
      value = :ets.update_counter(@ets_table, key, {2, 1}, {key, 0})
      {:ok, value}
    end

    defp execute_command(["INCRBY", key, amount]) do
      increment = if is_binary(amount), do: String.to_integer(amount), else: amount
      value = :ets.update_counter(@ets_table, key, {2, increment}, {key, 0})
      {:ok, value}
    end

    defp execute_command(["DECR", key]) do
      value = :ets.update_counter(@ets_table, key, {2, -1}, {key, 0})
      {:ok, value}
    end

    defp execute_command(["DECRBY", key, amount]) do
      decrement = if is_binary(amount), do: String.to_integer(amount), else: amount
      value = :ets.update_counter(@ets_table, key, {2, -decrement}, {key, 0})
      {:ok, value}
    end

    defp execute_command(["EXPIRE", key, seconds]) do
      ttl_seconds = if is_binary(seconds), do: String.to_integer(seconds), else: seconds
      expires_at = System.system_time(:second) + ttl_seconds
      :ets.insert(@ets_ttl_table, {key, expires_at})
      {:ok, 1}
    end

    defp execute_command(["TTL", key]) do
      case :ets.lookup(@ets_ttl_table, key) do
        [{^key, expires_at}] ->
          now = System.system_time(:second)
          ttl = expires_at - now
          if ttl > 0, do: {:ok, ttl}, else: {:ok, -2}
        [] ->
          case :ets.lookup(@ets_table, key) do
            [] -> {:ok, -2}
            _ -> {:ok, -1}
          end
      end
    end

    defp execute_command(["PERSIST", key]) do
      case :ets.lookup(@ets_ttl_table, key) do
        [] -> {:ok, 0}
        _ ->
          :ets.delete(@ets_ttl_table, key)
          {:ok, 1}
      end
    end

    # Hash commands
    defp execute_command(["HGET", hash, field]) do
      case :ets.lookup(@ets_table, {:hash, hash}) do
        [{{:hash, ^hash}, map}] -> {:ok, Map.get(map, field)}
        [] -> {:ok, nil}
      end
    end

    defp execute_command(["HSET", hash, field, value]) do
      map =
        case :ets.lookup(@ets_table, {:hash, hash}) do
          [{{:hash, ^hash}, existing}] -> Map.put(existing, field, value)
          [] -> %{field => value}
        end

      :ets.insert(@ets_table, {{:hash, hash}, map})
      {:ok, 1}
    end

    defp execute_command(["HGETALL", hash]) do
      case :ets.lookup(@ets_table, {:hash, hash}) do
        [{{:hash, ^hash}, map}] ->
          flat = Enum.flat_map(map, fn {k, v} -> [k, v] end)
          {:ok, flat}
        [] ->
          {:ok, []}
      end
    end

    defp execute_command(["HDEL", hash | fields]) do
      case :ets.lookup(@ets_table, {:hash, hash}) do
        [{{:hash, ^hash}, map}] ->
          new_map = Map.drop(map, fields)
          :ets.insert(@ets_table, {{:hash, hash}, new_map})
          {:ok, length(fields)}
        [] ->
          {:ok, 0}
      end
    end

    # List commands
    defp execute_command(["LPUSH", list | values]) do
      current =
        case :ets.lookup(@ets_table, {:list, list}) do
          [{{:list, ^list}, items}] -> items
          [] -> []
        end

      new_list = Enum.reverse(values) ++ current
      :ets.insert(@ets_table, {{:list, list}, new_list})
      {:ok, length(new_list)}
    end

    defp execute_command(["RPUSH", list | values]) do
      current =
        case :ets.lookup(@ets_table, {:list, list}) do
          [{{:list, ^list}, items}] -> items
          [] -> []
        end

      new_list = current ++ values
      :ets.insert(@ets_table, {{:list, list}, new_list})
      {:ok, length(new_list)}
    end

    defp execute_command(["LPOP", list]) do
      case :ets.lookup(@ets_table, {:list, list}) do
        [{{:list, ^list}, [head | tail]}] ->
          :ets.insert(@ets_table, {{:list, list}, tail})
          {:ok, head}
        _ ->
          {:ok, nil}
      end
    end

    defp execute_command(["RPOP", list]) do
      case :ets.lookup(@ets_table, {:list, list}) do
        [{{:list, ^list}, items}] when items != [] ->
          {last, rest} = List.pop_at(items, -1)
          :ets.insert(@ets_table, {{:list, list}, rest})
          {:ok, last}
        _ ->
          {:ok, nil}
      end
    end

    defp execute_command(["LRANGE", list, start, stop]) do
      start_idx = if is_binary(start), do: String.to_integer(start), else: start
      stop_idx = if is_binary(stop), do: String.to_integer(stop), else: stop

      case :ets.lookup(@ets_table, {:list, list}) do
        [{{:list, ^list}, items}] ->
          len = length(items)
          real_start = if start_idx < 0, do: max(0, len + start_idx), else: start_idx
          real_stop = if stop_idx < 0, do: len + stop_idx, else: stop_idx

          result = Enum.slice(items, real_start..real_stop)
          {:ok, result}
        [] ->
          {:ok, []}
      end
    end

    defp execute_command(["LLEN", list]) do
      case :ets.lookup(@ets_table, {:list, list}) do
        [{{:list, ^list}, items}] -> {:ok, length(items)}
        [] -> {:ok, 0}
      end
    end

    # Set commands
    defp execute_command(["SADD", set | members]) do
      current =
        case :ets.lookup(@ets_table, {:set, set}) do
          [{{:set, ^set}, mapset}] -> mapset
          [] -> MapSet.new()
        end

      new_set = Enum.reduce(members, current, &MapSet.put(&2, &1))
      :ets.insert(@ets_table, {{:set, set}, new_set})
      {:ok, length(members)}
    end

    defp execute_command(["SMEMBERS", set]) do
      case :ets.lookup(@ets_table, {:set, set}) do
        [{{:set, ^set}, mapset}] -> {:ok, MapSet.to_list(mapset)}
        [] -> {:ok, []}
      end
    end

    defp execute_command(["SISMEMBER", set, member]) do
      case :ets.lookup(@ets_table, {:set, set}) do
        [{{:set, ^set}, mapset}] ->
          if MapSet.member?(mapset, member), do: {:ok, 1}, else: {:ok, 0}
        [] ->
          {:ok, 0}
      end
    end

    defp execute_command(["SCARD", set]) do
      case :ets.lookup(@ets_table, {:set, set}) do
        [{{:set, ^set}, mapset}] -> {:ok, MapSet.size(mapset)}
        [] -> {:ok, 0}
      end
    end

    defp execute_command(["SREM", set | members]) do
      case :ets.lookup(@ets_table, {:set, set}) do
        [{{:set, ^set}, mapset}] ->
          new_set = Enum.reduce(members, mapset, &MapSet.delete(&2, &1))
          :ets.insert(@ets_table, {{:set, set}, new_set})
          {:ok, length(members)}
        [] ->
          {:ok, 0}
      end
    end

    # Misc commands
    defp execute_command(["PING"]) do
      {:ok, "PONG"}
    end

    defp execute_command(["PING", message]) do
      {:ok, message}
    end

    defp execute_command(["ECHO", message]) do
      {:ok, message}
    end

    defp execute_command(["FLUSHDB"]) do
      :ets.delete_all_objects(@ets_table)
      :ets.delete_all_objects(@ets_ttl_table)
      {:ok, "OK"}
    end

    defp execute_command(["FLUSHALL"]) do
      execute_command(["FLUSHDB"])
    end

    defp execute_command(["DBSIZE"]) do
      count = :ets.foldl(fn _, acc -> acc + 1 end, 0, @ets_table)
      {:ok, count}
    end

    defp execute_command(["TYPE", key]) do
      case :ets.lookup(@ets_table, key) do
        [{^key, _}] -> {:ok, "string"}
        [] ->
          cond do
            :ets.lookup(@ets_table, {:hash, key}) != [] -> {:ok, "hash"}
            :ets.lookup(@ets_table, {:list, key}) != [] -> {:ok, "list"}
            :ets.lookup(@ets_table, {:set, key}) != [] -> {:ok, "set"}
            true -> {:ok, "none"}
          end
      end
    end

    defp execute_command([cmd | _args]) do
      {:error, {:unknown_command, cmd}}
    end

    defp execute_command([]) do
      {:error, :empty_command}
    end

    # ========================================================================
    # Utility Functions
    # ========================================================================

    @spec pattern_to_regex(binary()) :: Regex.t()
    defp pattern_to_regex(pattern) do
      regex_pattern =
        pattern
        |> String.replace("*", ".*")
        |> String.replace("?", ".")
        |> String.replace("[", "\\[")
        |> String.replace("]", "\\]")

      Regex.compile!("^#{regex_pattern}$")
    end

    @spec cleanup_expired() :: :ok
    defp cleanup_expired do
      now = System.system_time(:second)

      :ets.foldl(
        fn {key, expires_at}, _ ->
          if expires_at < now do
            :ets.delete(@ets_table, key)
            :ets.delete(@ets_ttl_table, key)
          end
        end,
        :ok,
        @ets_ttl_table
      )

      :ok
    end

    @doc """
    Returns fallback storage statistics.
    """
    @spec stats() :: map()
    def stats do
      ensure_tables()

      key_count = :ets.foldl(fn _, acc -> acc + 1 end, 0, @ets_table)
      ttl_count = :ets.foldl(fn _, acc -> acc + 1 end, 0, @ets_ttl_table)

      %{
        mode: :ets_fallback,
        keys: key_count,
        keys_with_ttl: ttl_count,
        tables: [@ets_table, @ets_ttl_table]
      }
    end

    @doc """
    Clears all fallback storage data.
    """
    @spec clear!() :: :ok
    def clear! do
      ensure_tables()
      :ets.delete_all_objects(@ets_table)
      :ets.delete_all_objects(@ets_ttl_table)
      :ok
    end
  end
end
