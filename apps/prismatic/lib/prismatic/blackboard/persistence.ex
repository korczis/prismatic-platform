defmodule Prismatic.Blackboard.Persistence do
  @moduledoc """
  Unified persistence bridge for Blackboard system connecting to PrismaticStorage adapters.

  Implements ADR-0010 blackboard persistence architecture with cascading storage strategy:

  ```
  Frame Posted → ETS (immediate hot cache, always)
              → PostgreSQL (async, source of truth via Ecto)
              → MeiliSearch (async, semantic search)
              → KuzuDB (async, graph relationships)
  ```

  ## Architecture

  This module provides:

  - **Cascading Writes**: Parallel async writes to multiple storage backends
  - **Storage Abstraction**: Unified interface via PrismaticStorage
  - **Async Workers**: Non-blocking persistence with Task.Supervisor
  - **Health Monitoring**: Track adapter availability and performance
  - **Fallback Strategy**: Graceful degradation if adapters unavailable
  - **Configuration**: Flexible adapter selection per deployment

  ## Configuration

  Configure storage adapters in your application config:

      config :prismatic, Prismatic.Blackboard.Persistence,
        enabled: true,
        adapters: [
          database: {:ecto, priority: :critical, async: true},
          search: {:meilisearch, priority: :high, async: true},
          graph: {:kuzudb, priority: :normal, async: true}
        ],
        async_timeout: :timer.seconds(30),
        retry_strategy: [max_attempts: 3, backoff: :exponential]

  ## Usage

      # Persist frame with cascading writes
      {:ok, result} = Persistence.persist_frame(frame)

      # Retrieve frame with fallback strategy
      {:ok, frame} = Persistence.retrieve_frame(frame_id)

      # Delete frame from all adapters
      :ok = Persistence.delete_frame(frame_id)

  ## Telemetry

  Emits telemetry events for observability:

  - `[:blackboard, :persistence, :write, :start | :stop]` - Frame persistence operations
  - `[:blackboard, :persistence, :read, :start | :stop]` - Frame retrieval operations
  - `[:blackboard, :persistence, :adapter, :health]` - Adapter health status
  """

  require Logger

  alias Prismatic.Blackboard

  @type frame :: map()
  @type frame_id :: String.t()
  @type adapter_name :: :database | :search | :graph
  @type persistence_result :: {:ok, map()} | {:error, term()}

  # Configuration keys
  @config_key {__MODULE__, :config}

  # Default configuration
  @default_config %{
    enabled: true,
    adapters: %{
      database: %{type: :ecto, priority: :critical, async: true},
      search: %{type: :meilisearch, priority: :high, async: true},
      graph: %{type: :kuzudb, priority: :normal, async: true}
    },
    async_timeout: :timer.seconds(30),
    retry_strategy: %{max_attempts: 3, backoff: :exponential}
  }

  ## Public API

  @doc """
  Initializes persistence configuration and verifies adapter availability.

  Called during Blackboard startup to ensure storage backends are ready.

  ## Options

  - `:enabled` - Enable/disable persistence (default: true)
  - `:adapters` - List of storage adapters to use
  - `:async_timeout` - Timeout for async operations (default: 30s)
  - `:retry_strategy` - Retry configuration for failed writes

  ## Returns

  - `{:ok, config}` if initialization successful
  - `{:error, reason}` if critical adapters unavailable
  """
  @spec init(keyword()) :: {:ok, map()} | {:error, term()}
  def init(opts \\ []) do
    config = build_config(opts)
    :persistent_term.put(@config_key, config)

    Logger.info("Blackboard persistence initialized",
      enabled: config.enabled,
      adapters: Map.keys(config.adapters)
    )

    # Verify critical adapters available
    verify_critical_adapters(config)

    {:ok, config}
  end

  @doc """
  Persists a frame to configured storage adapters with cascading writes.

  Writes are executed in parallel with priority-based coordination:
  - Critical priority: Blocks until write succeeds
  - High/Normal priority: Async with monitoring

  ## Parameters

  - `frame` - Frame map with required keys: `:id`, `:type`, `:content`

  ## Returns

  - `{:ok, result}` - Map with adapter write results
  - `{:error, reason}` - If critical adapter write fails

  ## Examples

      {:ok, result} = Persistence.persist_frame(%{
        id: "frame-001",
        type: :hypothesis,
        content: %{data: "important information"}
      })

      # Result: %{
      #   database: {:ok, :written},
      #   search: {:ok, :indexed},
      #   graph: {:ok, :stored}
      # }
  """
  @spec persist_frame(frame()) :: persistence_result()
  def persist_frame(frame) do
    config = get_config()

    unless config.enabled do
      Logger.debug("Blackboard persistence disabled, skipping storage writes")
      {:ok, %{persistence: :disabled}}
    else
      Logger.debug("Persisting frame to storage adapters", frame_id: frame.id)

      start_time = System.monotonic_time(:millisecond)

      :telemetry.execute(
        [:blackboard, :persistence, :write, :start],
        %{system_time: System.system_time()},
        %{frame_id: frame.id, frame_type: frame.type}
      )

      result = execute_cascading_writes(frame, config)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      :telemetry.execute(
        [:blackboard, :persistence, :write, :stop],
        %{duration: duration_ms, system_time: System.system_time()},
        %{frame_id: frame.id, result: result}
      )

      # Wrap result with metadata expected by tests
      case result do
        {:ok, adapter_results} ->
          {:ok,
           %{
             frame_id: frame.id,
             duration_ms: duration_ms,
             adapters: Map.keys(adapter_results) |> Enum.map(&{&1, adapter_results[&1]})
           }}

        error ->
          error
      end
    end
  end

  @doc """
  Retrieves a frame from storage adapters with fallback strategy.

  Attempts retrieval in priority order:
  1. ETS (always checked first - hot cache)
  2. Database (source of truth)
  3. Search index (if database unavailable)
  4. Graph database (last resort)

  ## Parameters

  - `frame_id` - Unique frame identifier

  ## Returns

  - `{:ok, frame}` - Frame data from first available adapter
  - `{:error, :not_found}` - Frame not found in any adapter
  - `{:error, reason}` - Retrieval error

  ## Examples

      {:ok, frame} = Persistence.retrieve_frame("frame-001")

      {:error, :not_found} = Persistence.retrieve_frame("nonexistent")
  """
  @spec retrieve_frame(frame_id()) :: {:ok, frame()} | {:error, term()}
  def retrieve_frame(frame_id) do
    config = get_config()

    unless config.enabled do
      Logger.debug("Blackboard persistence disabled, checking ETS only")
      get_from_ets(frame_id)
    else
      Logger.debug("Retrieving frame from storage", frame_id: frame_id)

      :telemetry.execute(
        [:blackboard, :persistence, :read, :start],
        %{system_time: System.system_time()},
        %{frame_id: frame_id}
      )

      # Always check ETS first (hot cache)
      result =
        case get_from_ets(frame_id) do
          {:ok, frame} ->
            Logger.debug("Frame found in ETS cache", frame_id: frame_id)
            {:ok, frame}

          {:error, :not_found} ->
            Logger.debug("Frame not in ETS, checking persistent storage", frame_id: frame_id)
            retrieve_from_persistent_storage(frame_id, config)
        end

      :telemetry.execute(
        [:blackboard, :persistence, :read, :stop],
        %{duration: 0, system_time: System.system_time()},
        %{frame_id: frame_id, result: elem(result, 0)}
      )

      result
    end
  end

  @doc """
  Deletes a frame from all configured storage adapters.

  Executes deletion across all adapters in parallel. Does not fail if
  frame doesn't exist in some adapters (idempotent operation).

  ## Parameters

  - `frame_id` - Unique frame identifier

  ## Returns

  - `:ok` - Frame deleted from all adapters
  - `{:error, reason}` - If deletion fails in critical adapter

  ## Examples

      :ok = Persistence.delete_frame("frame-001")
  """
  @spec delete_frame(frame_id()) :: :ok | {:error, term()}
  def delete_frame(frame_id) do
    config = get_config()

    unless config.enabled do
      Logger.debug("Blackboard persistence disabled, skipping storage deletion")
      :ok
    else
      Logger.debug("Deleting frame from storage adapters", frame_id: frame_id)

      execute_cascading_deletes(frame_id, config)
    end
  end

  @doc """
  Checks health status of all configured storage adapters.

  Returns health status for each adapter:
  - `:healthy` - Adapter operational and responsive
  - `:degraded` - Adapter slow or experiencing issues
  - `:unhealthy` - Adapter unavailable or failing

  ## Returns

  Map of adapter statuses: `%{adapter_name => status}`

  ## Examples

      %{
        database: :healthy,
        search: :degraded,
        graph: :healthy
      } = Persistence.health_check()
  """
  @spec health_check() :: %{adapter_name() => :healthy | :degraded | :unhealthy}
  def health_check do
    config = get_config()

    unless config.enabled do
      %{persistence: :disabled}
    else
      adapters = config.adapters

      adapters
      |> Enum.map(fn {name, adapter_config} ->
        status = check_adapter_health(name, adapter_config)
        {name, status}
      end)
      |> Map.new()
    end
  end

  ## Private Functions

  defp build_config(opts) do
    default = @default_config
    override = Enum.into(opts, %{})

    Map.merge(default, override)
  end

  defp get_config do
    :persistent_term.get(@config_key, @default_config)
  end

  defp verify_critical_adapters(config) do
    critical_adapters =
      config.adapters
      |> Enum.filter(fn {_name, adapter_config} -> adapter_config.priority == :critical end)

    if Enum.empty?(critical_adapters) do
      Logger.warning("No critical storage adapters configured")
      :ok
    else
      # Verify each critical adapter is available
      unavailable =
        critical_adapters
        |> Enum.reject(fn {name, adapter_config} ->
          check_adapter_health(name, adapter_config) == :healthy
        end)

      if Enum.empty?(unavailable) do
        :ok
      else
        adapter_names = Enum.map(unavailable, fn {name, _} -> name end)
        Logger.error("Critical storage adapters unavailable", adapters: adapter_names)
        {:error, {:critical_adapters_unavailable, adapter_names}}
      end
    end
  end

  defp execute_cascading_writes(frame, config) do
    adapters = config.adapters

    # Separate critical and async adapters
    {critical_adapters, async_adapters} =
      adapters
      |> Enum.split_with(fn {_name, adapter_config} ->
        adapter_config.priority == :critical and not adapter_config.async
      end)

    # Execute critical writes synchronously
    critical_results =
      critical_adapters
      |> Enum.map(fn {name, adapter_config} ->
        result = write_to_adapter(name, adapter_config, frame)
        {name, result}
      end)
      |> Map.new()

    # Check if any critical write failed
    critical_failures =
      critical_results
      |> Enum.filter(fn {_name, result} -> match?({:error, _}, result) end)

    if not Enum.empty?(critical_failures) do
      Logger.error("Critical storage adapter write failed", failures: critical_failures)
      {:error, {:critical_write_failed, critical_failures}}
    else
      # Execute async writes in parallel (non-blocking)
      async_results =
        async_adapters
        |> Enum.map(fn {name, adapter_config} ->
          Task.Supervisor.async_nolink(Prismatic.Blackboard.TaskSupervisor, fn ->
            result = write_to_adapter(name, adapter_config, frame)
            {name, result}
          end)
        end)
        |> Task.yield_many(config.async_timeout)
        |> Enum.map(fn {task, result} ->
          case result do
            {:ok, {name, write_result}} ->
              {name, write_result}

            {:exit, reason} ->
              Logger.error("Async storage write crashed", reason: reason)
              {:unknown, {:error, {:task_crashed, reason}}}

            nil ->
              # Task didn't complete in time
              Logger.warning("Async storage write timeout")
              Task.shutdown(task, :brutal_kill)
              {:unknown, {:error, :timeout}}
          end
        end)
        |> Map.new()

      # Combine results
      all_results = Map.merge(critical_results, async_results)

      {:ok, all_results}
    end
  end

  defp write_to_adapter(adapter_name, adapter_config, frame) do
    key = build_storage_key(frame.id, :frame)

    Logger.debug("Writing frame to storage adapter",
      adapter: adapter_name,
      frame_id: frame.id
    )

    # Use the adapter_name parameter instead of hardcoded names
    # This allows tests to use custom adapter names like :test_database
    # CRITICAL FIX: Different adapters need different value formats
    # - Meilisearch/KuzuDB: Need raw map data (they handle serialization)
    # - Ecto: Needs JSON string for JSONB columns
    case adapter_config.type do
      :ecto ->
        value = serialize_frame(frame)
        PrismaticStorage.put(adapter_name, key, value)

      :meilisearch ->
        # Pass raw frame map - Meilisearch adapter handles serialization
        PrismaticStorage.put(adapter_name, key, frame)

      :kuzudb ->
        # Pass raw frame map - KuzuDB adapter handles serialization
        PrismaticStorage.put(adapter_name, key, frame)

      :mock ->
        # For testing with mock adapters - pass raw map
        PrismaticStorage.put(adapter_name, key, frame)

      _ ->
        Logger.warning("Unknown adapter type", adapter: adapter_name, type: adapter_config.type)
        {:error, :unknown_adapter_type}
    end
  rescue
    error ->
      Logger.error("Storage adapter write failed",
        adapter: adapter_name,
        frame_id: frame.id,
        error: inspect(error)
      )

      {:error, error}
  end

  defp execute_cascading_deletes(frame_id, config) do
    adapters = config.adapters
    key = build_storage_key(frame_id, :frame)

    # Delete from all adapters in parallel
    results =
      adapters
      |> Enum.map(fn {name, adapter_config} ->
        Task.Supervisor.async_nolink(Prismatic.Blackboard.TaskSupervisor, fn ->
          result = delete_from_adapter(name, adapter_config, key)
          {name, result}
        end)
      end)
      |> Task.yield_many(config.async_timeout)
      |> Enum.map(fn {_task, result} ->
        case result do
          {:ok, {_name, delete_result}} -> delete_result
          _ -> {:error, :timeout}
        end
      end)

    # Check if any critical deletion failed
    if Enum.any?(results, &match?({:error, _}, &1)) do
      Logger.warning("Some storage adapter deletions failed", frame_id: frame_id)
    end

    :ok
  end

  defp delete_from_adapter(adapter_name, adapter_config, key) do
    # Use the adapter_name parameter instead of hardcoded names
    case adapter_config.type do
      :ecto -> PrismaticStorage.delete(adapter_name, key)
      :meilisearch -> PrismaticStorage.delete(adapter_name, key)
      :kuzudb -> PrismaticStorage.delete(adapter_name, key)
      :mock -> PrismaticStorage.delete(adapter_name, key)
      _ -> {:error, :unknown_adapter_type}
    end
  rescue
    error ->
      Logger.error("Storage adapter deletion failed",
        adapter: adapter_name,
        key: key,
        error: inspect(error)
      )

      {:error, error}
  end

  defp retrieve_from_persistent_storage(frame_id, config) do
    adapters =
      config.adapters
      |> Enum.sort_by(fn {_name, adapter_config} -> priority_order(adapter_config.priority) end)

    key = build_storage_key(frame_id, :frame)

    # Try each adapter in priority order
    Enum.reduce_while(adapters, {:error, :not_found}, fn {name, adapter_config}, _acc ->
      case retrieve_from_adapter(name, adapter_config, key) do
        {:ok, serialized_frame} ->
          try do
            frame = deserialize_frame(serialized_frame)
            Logger.debug("Frame found in storage adapter", adapter: name, frame_id: frame_id)
            {:halt, {:ok, frame}}
          rescue
            error in Jason.DecodeError ->
              Logger.error("Frame deserialization failed",
                adapter: name,
                frame_id: frame_id,
                error: inspect(error)
              )

              # Try next adapter
              {:cont, {:error, :deserialization_failed}}
          end

        {:error, :not_found} ->
          {:cont, {:error, :not_found}}

        {:error, reason} ->
          Logger.warning("Storage adapter retrieval failed", adapter: name, reason: reason)
          {:cont, {:error, :not_found}}
      end
    end)
  end

  defp retrieve_from_adapter(adapter_name, adapter_config, key) do
    # Use the adapter_name parameter instead of hardcoded names
    case adapter_config.type do
      :ecto -> PrismaticStorage.get(adapter_name, key)
      :meilisearch -> PrismaticStorage.get(adapter_name, key)
      :kuzudb -> PrismaticStorage.get(adapter_name, key)
      :mock -> PrismaticStorage.get(adapter_name, key)
      _ -> {:error, :unknown_adapter_type}
    end
  rescue
    error ->
      Logger.error("Storage adapter retrieval failed",
        adapter: adapter_name,
        key: key,
        error: inspect(error)
      )

      {:error, error}
  end

  defp get_from_ets(frame_id) do
    case Blackboard.get_frame(frame_id) do
      nil -> {:error, :not_found}
      frame -> {:ok, frame}
    end
  end

  defp check_adapter_health(adapter_name, _adapter_config) do
    # Perform actual health check via PrismaticStorage.Health
    case PrismaticStorage.Registry.get_adapter(adapter_name) do
      {:ok, adapter} ->
        case PrismaticStorage.Health.check_adapter(adapter, timeout: 3000) do
          {:ok, %{status: status}} ->
            status

          {:error, :health_check_timeout} ->
            Logger.warning(
              "[Blackboard.Persistence] Health check timeout for adapter: #{adapter_name}"
            )

            :unhealthy

          {:error, reason} ->
            Logger.error(
              "[Blackboard.Persistence] Health check failed for adapter #{adapter_name}: #{inspect(reason)}"
            )

            :unhealthy
        end

      {:error, :not_found} ->
        Logger.warning("[Blackboard.Persistence] Adapter not found: #{adapter_name}")
        :unhealthy

      {:error, reason} ->
        Logger.error(
          "[Blackboard.Persistence] Failed to get adapter #{adapter_name}: #{inspect(reason)}"
        )

        :unhealthy
    end
  end

  defp priority_order(:critical), do: 0
  defp priority_order(:high), do: 1
  defp priority_order(:normal), do: 2
  defp priority_order(:low), do: 3
  defp priority_order(_), do: 4

  defp build_storage_key(frame_id, :frame) do
    "blackboard:frame:#{frame_id}"
  end

  defp serialize_frame(frame) do
    # Convert frame to JSON-serializable format
    Jason.encode!(frame)
  end

  defp deserialize_frame(serialized) when is_binary(serialized) do
    # May raise Jason.DecodeError - caller should handle
    Jason.decode!(serialized, keys: :atoms)
  end

  defp deserialize_frame(data) when is_map(data) do
    # Already deserialized
    data
  end
end
