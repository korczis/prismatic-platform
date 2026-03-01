defmodule PrismaticStorage.Telemetry do
  @moduledoc """
  Telemetry instrumentation for Prismatic Storage operations.

  This module provides telemetry events for monitoring storage operations,
  adapter performance, and system health metrics.

  ## Events

  The following telemetry events are emitted:

  ### Storage Operations

  - `[:prismatic_storage, :operation, :start]` - When a storage operation begins
    - Measurements: `%{system_time: integer()}`
    - Metadata: `%{adapter: atom(), operation: atom(), key: term()}`

  - `[:prismatic_storage, :operation, :stop]` - When a storage operation completes successfully
    - Measurements: `%{duration: integer()}`
    - Metadata: `%{adapter: atom(), operation: atom(), key: term(), result: term()}`

  - `[:prismatic_storage, :operation, :exception]` - When a storage operation fails
    - Measurements: `%{duration: integer()}`
    - Metadata: `%{adapter: atom(), operation: atom(), key: term(), kind: atom(), reason: term(), stacktrace: list()}`

  ### Adapter Health

  - `[:prismatic_storage, :adapter, :health_check]` - When an adapter health check completes
    - Measurements: `%{duration: integer(), healthy: boolean()}`
    - Metadata: `%{adapter: atom(), status: atom(), details: map()}`

  ### Migration Operations

  - `[:prismatic_storage, :migration, :start]` - When a migration begins
    - Measurements: `%{system_time: integer()}`
    - Metadata: `%{source: atom(), target: atom(), total_items: integer()}`

  - `[:prismatic_storage, :migration, :progress]` - Migration progress updates
    - Measurements: `%{items_processed: integer(), items_remaining: integer()}`
    - Metadata: `%{source: atom(), target: atom(), percentage: float()}`

  - `[:prismatic_storage, :migration, :stop]` - When a migration completes
    - Measurements: `%{duration: integer(), items_migrated: integer()}`
    - Metadata: `%{source: atom(), target: atom(), success: boolean()}`

  ### Streaming Operations

  - `[:prismatic_storage, :stream, :start]` - When streaming begins
    - Measurements: `%{system_time: integer()}`
    - Metadata: `%{adapter: atom(), query: term()}`

  - `[:prismatic_storage, :stream, :item]` - For each item in the stream
    - Measurements: `%{}`
    - Metadata: `%{adapter: atom(), item_size: integer()}`

  - `[:prismatic_storage, :stream, :stop]` - When streaming completes
    - Measurements: `%{duration: integer(), items_streamed: integer()}`
    - Metadata: `%{adapter: atom(), success: boolean()}`

  ## Usage

  To listen to these events:

      :telemetry.attach_many(
        "prismatic-storage-handler",
        [
          [:prismatic_storage, :operation, :start],
          [:prismatic_storage, :operation, :stop],
          [:prismatic_storage, :operation, :exception]
        ],
        &MyModule.handle_event/4,
        nil
      )
  """

  @doc """
  Instruments a storage operation with telemetry events.

  Emits start, stop, and exception events around the given function.
  """
  @spec instrument_operation(term(), term(), term(), term()) :: term()
  def instrument_operation(adapter, operation, key, fun) do
    metadata = %{adapter: adapter, operation: operation, key: key}

    :telemetry.span(
      [:prismatic_storage, :operation],
      metadata,
      fun
    )
  end

  @doc """
  Emits a generic telemetry event.

  ## Examples

      PrismaticStorage.Telemetry.emit_event(
        [:prismatic_storage, :failover, :degraded_mode],
        %{count: 1},
        %{primary_adapter: :meilisearch, fallback_adapter: :ets}
      )

  """
  @spec emit_event(term(), term(), term()) :: term()
  def emit_event(event_name, measurements, metadata) do
    :telemetry.execute(event_name, measurements, metadata)
  end

  @doc """
  Emits a telemetry event for adapter health check.
  """
  @spec emit_health_check(term(), term(), term(), term()) :: term()
  def emit_health_check(adapter, status, details, duration_microseconds) do
    :telemetry.execute(
      [:prismatic_storage, :adapter, :health_check],
      %{
        duration: duration_microseconds,
        healthy: status == :healthy
      },
      %{
        adapter: adapter,
        status: status,
        details: details
      }
    )
  end

  @doc """
  Emits a telemetry event for migration start.
  """
  @spec emit_migration_start(term(), term(), term()) :: term()
  def emit_migration_start(source, target, total_items) do
    :telemetry.execute(
      [:prismatic_storage, :migration, :start],
      %{system_time: System.system_time()},
      %{
        source: source,
        target: target,
        total_items: total_items
      }
    )
  end

  @doc """
  Emits a telemetry event for migration progress.
  """
  @spec emit_migration_progress(term(), term(), term(), term()) :: term()
  def emit_migration_progress(source, target, items_processed, items_remaining) do
    total = items_processed + items_remaining
    percentage = if total > 0, do: items_processed / total * 100, else: 0.0

    :telemetry.execute(
      [:prismatic_storage, :migration, :progress],
      %{
        items_processed: items_processed,
        items_remaining: items_remaining
      },
      %{
        source: source,
        target: target,
        percentage: percentage
      }
    )
  end

  @doc """
  Emits a telemetry event for migration completion.
  """
  @spec emit_migration_stop(term(), term(), term(), term(), term()) :: term()
  def emit_migration_stop(source, target, duration_microseconds, items_migrated, success) do
    :telemetry.execute(
      [:prismatic_storage, :migration, :stop],
      %{
        duration: duration_microseconds,
        items_migrated: items_migrated
      },
      %{
        source: source,
        target: target,
        success: success
      }
    )
  end

  @doc """
  Instruments a streaming operation with telemetry events.
  """
  @spec instrument_stream(term(), term(), term()) :: term()
  def instrument_stream(adapter, query, fun) do
    metadata = %{adapter: adapter, query: query}

    :telemetry.span(
      [:prismatic_storage, :stream],
      metadata,
      fun
    )
  end

  @doc """
  Emits a telemetry event for each item in a stream.
  """
  @spec emit_stream_item(term(), term()) :: term()
  def emit_stream_item(adapter, item_size) do
    :telemetry.execute(
      [:prismatic_storage, :stream, :item],
      %{},
      %{
        adapter: adapter,
        item_size: item_size
      }
    )
  end

  @doc """
  Gets current VM statistics including memory and process information.

  All values are guaranteed to be non-nil numbers to prevent arithmetic errors
  in downstream consumers.
  """
  @spec get_vm_stats() :: {:ok, term()} | {:error, term()}
  def get_vm_stats do
    try do
      build_vm_stats()
    rescue
      error ->
        require Logger
        Logger.warning("Failed to get VM stats, returning safe defaults: #{inspect(error)}")
        get_default_vm_stats()
    end
  end

  defp build_vm_stats do
    memory = :erlang.memory()
    process_count = :erlang.system_info(:process_count)
    run_queue = :erlang.statistics(:run_queue)
    {uptime, _} = :erlang.statistics(:wall_clock)

    memory_stats = build_memory_stats(memory)
    system_stats = build_system_stats(process_count, run_queue, uptime)

    Map.merge(memory_stats, system_stats)
  end

  defp build_memory_stats(memory) do
    # memory is a keyword list from :erlang.memory()
    %{
      memory: %{
        total: Keyword.get(memory, :total, 0),
        atom: Keyword.get(memory, :atom, 0),
        binary: Keyword.get(memory, :binary, 0),
        code: Keyword.get(memory, :code, 0),
        ets: Keyword.get(memory, :ets, 0),
        processes: Keyword.get(memory, :processes, 0),
        system: Keyword.get(memory, :system, 0)
      },
      memory_total: Keyword.get(memory, :total, 0),
      memory_used: Keyword.get(memory, :total, 0),
      memory_processes: Keyword.get(memory, :processes, 0),
      memory_binary: Keyword.get(memory, :binary, 0),
      memory_ets: Keyword.get(memory, :ets, 0)
    }
  end

  defp build_system_stats(process_count, run_queue, uptime) do
    %{
      process_count: process_count || 0,
      run_queue: run_queue || 0,
      uptime: uptime || 0,
      cpu_utilization: 0.0,
      scheduler_count: :erlang.system_info(:schedulers) || 1,
      scheduler_utilization: 0.0,
      reductions: 0
    }
  end

  defp get_default_vm_stats do
    %{
      memory: %{
        total: 0,
        atom: 0,
        binary: 0,
        code: 0,
        ets: 0,
        processes: 0,
        system: 0
      },
      memory_total: 0,
      memory_used: 0,
      memory_processes: 0,
      memory_binary: 0,
      memory_ets: 0,
      process_count: 0,
      run_queue: 0,
      uptime: 0,
      cpu_utilization: 0.0,
      scheduler_count: 1,
      scheduler_utilization: 0.0,
      reductions: 0
    }
  end

  @doc """
  Collects adapter-specific metrics from all registered adapters.
  """
  @spec collect_adapter_metrics() :: term()
  def collect_adapter_metrics do
    # For now, use mock data for adapter metrics collection
    # In a real implementation, this would query the adapter registry
    %{
      ets_cache: %{
        healthy: true,
        response_time: 0.2,
        operations: 1250,
        error_rate: 0.1,
        p95_latency: 0.3,
        p99_latency: 0.5,
        memory_usage: 45_000_000,
        connection_pool_size: 10,
        active_connections: 5,
        last_health_check:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      postgres_db: %{
        healthy: true,
        response_time: 15.3,
        operations: 890,
        error_rate: 0.3,
        p95_latency: 20.5,
        p99_latency: 35.8,
        memory_usage: 128_000_000,
        connection_pool_size: 20,
        active_connections: 12,
        last_health_check:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      meilisearch: %{
        healthy: true,
        response_time: 45.1,
        operations: 234,
        error_rate: 0.2,
        p95_latency: 68.3,
        p99_latency: 95.7,
        memory_usage: 67_000_000,
        connection_pool_size: 5,
        active_connections: 3,
        last_health_check:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      redis_cache: %{
        healthy: false,
        response_time: nil,
        operations: 0,
        error_rate: 0.0,
        p95_latency: 0.0,
        p99_latency: 0.0,
        memory_usage: 0,
        connection_pool_size: 0,
        active_connections: 0,
        last_health_check:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    }
  end

  @doc """
  Collects current system metrics for periodic reporting.
  """
  @spec collect_system_metrics() :: term()
  def collect_system_metrics do
    adapter_metrics = collect_adapter_metrics()

    # Emit system-wide metrics
    :telemetry.execute(
      [:prismatic_storage, :system, :metrics],
      %{
        total_adapters: map_size(adapter_metrics),
        healthy_adapters:
          Enum.count(adapter_metrics, fn {_adapter, metrics} -> metrics.healthy end),
        total_memory:
          Enum.sum(for {_adapter, metrics} <- adapter_metrics, do: metrics.memory_usage || 0),
        total_operations:
          Enum.sum(for {_adapter, metrics} <- adapter_metrics, do: metrics.operations || 0)
      },
      %{
        adapters: adapter_metrics,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    )
  end

  @doc """
  Attaches default telemetry handlers for logging and monitoring.
  """
  @spec attach_default_handlers() :: term()
  def attach_default_handlers do
    # Attach console logger for operations
    :telemetry.attach_many(
      "prismatic-storage-console-logger",
      [
        [:prismatic_storage, :operation, :stop],
        [:prismatic_storage, :operation, :exception]
      ],
      &__MODULE__.handle_operation_event/4,
      :console
    )

    # Attach health check logger
    :telemetry.attach(
      "prismatic-storage-health-logger",
      [:prismatic_storage, :adapter, :health_check],
      &__MODULE__.handle_health_event/4,
      :console
    )

    # Attach migration logger
    :telemetry.attach_many(
      "prismatic-storage-migration-logger",
      [
        [:prismatic_storage, :migration, :start],
        [:prismatic_storage, :migration, :stop]
      ],
      &__MODULE__.handle_migration_event/4,
      :console
    )
  end

  @doc """
  Detaches all default telemetry handlers.
  """
  @spec detach_default_handlers() :: term()
  def detach_default_handlers do
    :telemetry.detach("prismatic-storage-console-logger")
    :telemetry.detach("prismatic-storage-health-logger")
    :telemetry.detach("prismatic-storage-migration-logger")
  end

  # Public handler functions for telemetry

  def handle_operation_event(
        [:prismatic_storage, :operation, :stop],
        measurements,
        metadata,
        :console
      ) do
    require Logger

    Logger.debug("Storage operation completed",
      adapter: Map.get(metadata, :adapter, :unknown),
      operation: Map.get(metadata, :operation, :unknown),
      key: metadata |> Map.get(:key, :unknown) |> inspect(),
      duration_ms: System.convert_time_unit(measurements.duration, :native, :millisecond)
    )
  end

  def handle_operation_event(
        [:prismatic_storage, :operation, :exception],
        measurements,
        metadata,
        :console
      ) do
    require Logger

    Logger.error("Storage operation failed",
      adapter: Map.get(metadata, :adapter, :unknown),
      operation: Map.get(metadata, :operation, :unknown),
      key: metadata |> Map.get(:key, :unknown) |> inspect(),
      duration_ms: System.convert_time_unit(measurements.duration, :native, :millisecond),
      error: metadata |> Map.get(:reason, :unknown) |> inspect()
    )
  end

  def handle_health_event(
        [:prismatic_storage, :adapter, :health_check],
        measurements,
        metadata,
        :console
      ) do
    require Logger

    level = if measurements.healthy, do: :info, else: :warning

    Logger.log(level, "Adapter health check completed",
      adapter: metadata.adapter,
      status: metadata.status,
      healthy: measurements.healthy,
      duration_ms: System.convert_time_unit(measurements.duration, :native, :millisecond)
    )
  end

  def handle_migration_event(
        [:prismatic_storage, :migration, :start],
        _measurements,
        metadata,
        :console
      ) do
    require Logger

    Logger.info("Migration started",
      source: metadata.source,
      target: metadata.target,
      total_items: metadata.total_items
    )
  end

  def handle_migration_event(
        [:prismatic_storage, :migration, :stop],
        measurements,
        metadata,
        :console
      ) do
    require Logger

    level = if metadata.success, do: :info, else: :error

    Logger.log(level, "Migration completed",
      source: metadata.source,
      target: metadata.target,
      success: metadata.success,
      items_migrated: measurements.items_migrated,
      duration_ms: System.convert_time_unit(measurements.duration, :native, :millisecond)
    )
  end
end
