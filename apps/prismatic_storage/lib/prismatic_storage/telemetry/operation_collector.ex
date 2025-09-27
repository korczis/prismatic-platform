defmodule PrismaticStorage.Telemetry.OperationCollector do
  @moduledoc """
  Real-time storage operation metrics collector and aggregator.
  
  This module collects detailed telemetry for all storage operations across adapters,
  providing comprehensive insights into throughput, latency, error rates, and operation
  patterns. It maintains real-time aggregations and historical data for dashboard consumption.
  
  ## Features
  
  - **Operation Tracking** - Monitor get, put, delete, query, stream operations
  - **Adapter-Specific Metrics** - Per-adapter performance and health statistics
  - **Real-time Aggregation** - Live throughput, latency, and error rate calculations
  - **Historical Data** - Maintain operation history with configurable retention
  - **Performance Profiling** - Track operation duration distributions (p50, p95, p99)
  - **Error Analysis** - Detailed error categorization and tracking
  - **Business Metrics** - Data volume, cache hit rates, query complexity
  
  ## Usage
  
      # Start operation metrics collection
      {:ok, pid} = PrismaticStorage.Telemetry.OperationCollector.start_link([])
      
      # Get current operation metrics
      metrics = PrismaticStorage.Telemetry.OperationCollector.get_metrics()
      
      # Get adapter-specific metrics
      adapter_metrics = PrismaticStorage.Telemetry.OperationCollector.get_adapter_metrics(:ets_cache)
      
  ## Telemetry Events Consumed
  
  - `[:prismatic_storage, :operation, :start]` - Operation start events
  - `[:prismatic_storage, :operation, :stop]` - Successful operation completion
  - `[:prismatic_storage, :operation, :exception]` - Operation failures
  - `[:prismatic_storage, :stream, :start]` - Stream operation start
  - `[:prismatic_storage, :stream, :stop]` - Stream operation completion
  - `[:prismatic_storage, :stream, :item]` - Individual stream item processing
  
  ## Telemetry Events Emitted
  
  - `[:prismatic_storage, :metrics, :operations]` - Aggregated operation metrics
  - `[:prismatic_storage, :metrics, :throughput]` - Real-time throughput data
  - `[:prismatic_storage, :metrics, :latency]` - Latency distribution metrics
  - `[:prismatic_storage, :metrics, :errors]` - Error rate and categorization
  - `[:prismatic_storage, :metrics, :business]` - Business intelligence metrics
  """
  
  use GenServer
  require Logger
  
  @default_interval :timer.seconds(5)
  @default_retention_minutes 60
  @max_history_points div(@default_retention_minutes * 60, 5)  # 5-second intervals
  
  # Operation metrics structure
  defstruct [
    :interval,
    :timer_ref,
    :start_time,
    
    # Real-time counters
    total_operations: 0,
    operations_by_type: %{},
    operations_by_adapter: %{},
    
    # Latency tracking
    latency_histogram: %{},
    latency_percentiles: %{},
    
    # Error tracking
    total_errors: 0,
    errors_by_type: %{},
    errors_by_adapter: %{},
    
    # Historical data
    throughput_history: [],
    latency_history: [],
    error_rate_history: [],
    
    # Adapter-specific metrics
    adapter_metrics: %{},
    
    # Stream metrics
    active_streams: %{},
    stream_metrics: %{},
    
    # Business metrics
    data_volume_bytes: 0,
    cache_hit_count: 0,
    cache_miss_count: 0
  ]
  
  ## Public API
  
  @doc """
  Starts the operation metrics collector process.
  
  ## Options
  
  - `:interval` - Metrics aggregation interval in milliseconds (default: 5000)
  - `:retention_minutes` - How long to keep historical data (default: 60)
  - `:name` - Process name for registration (default: __MODULE__)
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end
  
  @doc """
  Gets current aggregated operation metrics.
  """
  def get_metrics(server \\ __MODULE__) do
    GenServer.call(server, :get_metrics)
  end
  
  @doc """
  Gets metrics for a specific adapter.
  """
  def get_adapter_metrics(adapter, server \\ __MODULE__) do
    GenServer.call(server, {:get_adapter_metrics, adapter})
  end
  
  @doc """
  Gets historical throughput data.
  """
  def get_throughput_history(limit \\ @max_history_points, server \\ __MODULE__) do
    GenServer.call(server, {:get_throughput_history, limit})
  end
  
  @doc """
  Gets historical latency data.
  """
  def get_latency_history(limit \\ @max_history_points, server \\ __MODULE__) do
    GenServer.call(server, {:get_latency_history, limit})
  end
  
  @doc """
  Gets current error rate and trends.
  """
  def get_error_metrics(server \\ __MODULE__) do
    GenServer.call(server, :get_error_metrics)
  end
  
  @doc """
  Resets all metrics counters.
  """
  def reset_metrics(server \\ __MODULE__) do
    GenServer.call(server, :reset_metrics)
  end
  
  ## GenServer Implementation
  
  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :interval, @default_interval)
    
    # Attach to telemetry events
    attach_telemetry_handlers()
    
    state = %__MODULE__{
      interval: interval,
      start_time: DateTime.utc_now()
    }
    
    # Schedule first aggregation
    timer_ref = Process.send_after(self(), :aggregate_metrics, interval)
    
    Logger.info("Operation metrics collector started with #{interval}ms interval")
    
    {:ok, %{state | timer_ref: timer_ref}}
  end
  
  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = build_current_metrics(state)
    {:reply, metrics, state}
  end
  
  @impl true
  def handle_call({:get_adapter_metrics, adapter}, _from, state) do
    adapter_metrics = Map.get(state.adapter_metrics, adapter, %{})
    {:reply, adapter_metrics, state}
  end
  
  @impl true
  def handle_call({:get_throughput_history, limit}, _from, state) do
    history = Enum.take(state.throughput_history, limit)
    {:reply, history, state}
  end
  
  @impl true
  def handle_call({:get_latency_history, limit}, _from, state) do
    history = Enum.take(state.latency_history, limit)
    {:reply, history, state}
  end
  
  @impl true
  def handle_call(:get_error_metrics, _from, state) do
    error_metrics = %{
      total_errors: state.total_errors,
      error_rate: calculate_error_rate(state),
      errors_by_type: state.errors_by_type,
      errors_by_adapter: state.errors_by_adapter,
      error_rate_history: Enum.take(state.error_rate_history, 20)
    }
    {:reply, error_metrics, state}
  end
  
  @impl true
  def handle_call(:reset_metrics, _from, state) do
    new_state = %__MODULE__{
      interval: state.interval,
      timer_ref: state.timer_ref,
      start_time: DateTime.utc_now()
    }
    {:reply, :ok, new_state}
  end
  
  @impl true
  def handle_info(:aggregate_metrics, state) do
    # Calculate current metrics
    current_metrics = build_current_metrics(state)
    
    # Emit telemetry events
    emit_metrics_telemetry(current_metrics)
    
    # Update historical data
    new_state = update_historical_data(state, current_metrics)
    
    # Schedule next aggregation
    timer_ref = Process.send_after(self(), :aggregate_metrics, state.interval)
    
    {:noreply, %{new_state | timer_ref: timer_ref}}
  end
  
  # Handle operation start events
  @impl true
  def handle_info({:telemetry_event, [:prismatic_storage, :operation, :start], measurements, metadata}, state) do
    new_state = record_operation_start(state, measurements, metadata)
    {:noreply, new_state}
  end
  
  # Handle operation completion events
  @impl true
  def handle_info({:telemetry_event, [:prismatic_storage, :operation, :stop], measurements, metadata}, state) do
    new_state = record_operation_completion(state, measurements, metadata)
    {:noreply, new_state}
  end
  
  # Handle operation error events
  @impl true
  def handle_info({:telemetry_event, [:prismatic_storage, :operation, :exception], measurements, metadata}, state) do
    new_state = record_operation_error(state, measurements, metadata)
    {:noreply, new_state}
  end
  
  # Handle stream start events
  @impl true
  def handle_info({:telemetry_event, [:prismatic_storage, :stream, :start], measurements, metadata}, state) do
    new_state = record_stream_start(state, measurements, metadata)
    {:noreply, new_state}
  end
  
  # Handle stream completion events
  @impl true
  def handle_info({:telemetry_event, [:prismatic_storage, :stream, :stop], measurements, metadata}, state) do
    new_state = record_stream_completion(state, measurements, metadata)
    {:noreply, new_state}
  end
  
  # Handle stream item events
  @impl true
  def handle_info({:telemetry_event, [:prismatic_storage, :stream, :item], measurements, metadata}, state) do
    new_state = record_stream_item(state, measurements, metadata)
    {:noreply, new_state}
  end
  
  @impl true
  def terminate(_reason, state) do
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)
    detach_telemetry_handlers()
    :ok
  end
  
  ## Private Functions - Telemetry Handlers
  
  defp attach_telemetry_handlers do
    handler_id = "#{__MODULE__}-telemetry-handler"
    
    events = [
      [:prismatic_storage, :operation, :start],
      [:prismatic_storage, :operation, :stop],
      [:prismatic_storage, :operation, :exception],
      [:prismatic_storage, :stream, :start],
      [:prismatic_storage, :stream, :stop],
      [:prismatic_storage, :stream, :item]
    ]
    
    :telemetry.attach_many(
      handler_id,
      events,
      &handle_telemetry_event/4,
      %{collector_pid: self()}
    )
  end
  
  defp detach_telemetry_handlers do
    handler_id = "#{__MODULE__}-telemetry-handler"
    :telemetry.detach(handler_id)
  end
  
  def handle_telemetry_event(event, measurements, metadata, %{collector_pid: pid}) do
    send(pid, {:telemetry_event, event, measurements, metadata})
  end
  
  ## Private Functions - Event Recording
  
  defp record_operation_start(state, _measurements, metadata) do
    adapter = metadata[:adapter]
    operation = metadata[:operation]
    
    state
    |> increment_operations_by_adapter(adapter)
    |> increment_operations_by_type(operation)
  end
  
  defp record_operation_completion(state, measurements, metadata) do
    adapter = metadata[:adapter]
    operation = metadata[:operation]
    duration_us = measurements[:duration]
    
    state
    |> increment_total_operations()
    |> record_operation_latency(adapter, operation, duration_us)
    |> update_adapter_metrics(adapter, :success, duration_us, metadata)
    |> maybe_record_cache_hit(operation, metadata)
  end
  
  defp record_operation_error(state, measurements, metadata) do
    adapter = metadata[:adapter]
    _operation = metadata[:operation]
    error_kind = metadata[:kind] || :error
    duration_us = measurements[:duration]
    
    state
    |> increment_total_errors()
    |> increment_errors_by_adapter(adapter)
    |> increment_errors_by_type(error_kind)
    |> update_adapter_metrics(adapter, :error, duration_us, metadata)
  end
  
  defp record_stream_start(state, measurements, metadata) do
    adapter = metadata[:adapter]
    stream_id = generate_stream_id(adapter, measurements[:system_time])
    
    stream_info = %{
      adapter: adapter,
      start_time: measurements[:system_time],
      items_processed: 0,
      bytes_processed: 0
    }
    
    put_in(state.active_streams[stream_id], stream_info)
  end
  
  defp record_stream_completion(state, measurements, metadata) do
    adapter = metadata[:adapter]
    duration_us = measurements[:duration]
    items_streamed = measurements[:items_streamed] || 0
    
    # Find and remove the completed stream
    {_stream_info, new_active_streams} = 
      Enum.find_value(state.active_streams, {nil, state.active_streams}, fn {stream_id, info} ->
        if info.adapter == adapter do
          {info, Map.delete(state.active_streams, stream_id)}
        else
          nil
        end
      end)
    
    # Update stream metrics
    new_stream_metrics = update_stream_metrics(state.stream_metrics, adapter, duration_us, items_streamed)
    
    %{state | 
      active_streams: new_active_streams,
      stream_metrics: new_stream_metrics
    }
    |> increment_total_operations() # Count streams as operations
  end
  
  defp record_stream_item(state, _measurements, metadata) do
    adapter = metadata[:adapter]
    item_size = metadata[:item_size] || 0
    
    # Update active stream metrics
    new_active_streams = 
      Enum.reduce(state.active_streams, %{}, fn {stream_id, info}, acc ->
        if info.adapter == adapter do
          updated_info = %{info | 
            items_processed: info.items_processed + 1,
            bytes_processed: info.bytes_processed + item_size
          }
          Map.put(acc, stream_id, updated_info)
        else
          Map.put(acc, stream_id, info)
        end
      end)
    
    %{state | 
      active_streams: new_active_streams,
      data_volume_bytes: state.data_volume_bytes + item_size
    }
  end
  
  ## Private Functions - State Updates
  
  defp increment_total_operations(state) do
    %{state | total_operations: state.total_operations + 1}
  end
  
  defp increment_total_errors(state) do
    %{state | total_errors: state.total_errors + 1}
  end
  
  defp increment_operations_by_adapter(state, adapter) do
    new_count = Map.get(state.operations_by_adapter, adapter, 0) + 1
    put_in(state.operations_by_adapter[adapter], new_count)
  end
  
  defp increment_operations_by_type(state, operation) do
    new_count = Map.get(state.operations_by_type, operation, 0) + 1
    put_in(state.operations_by_type[operation], new_count)
  end
  
  defp increment_errors_by_adapter(state, adapter) do
    new_count = Map.get(state.errors_by_adapter, adapter, 0) + 1
    put_in(state.errors_by_adapter[adapter], new_count)
  end
  
  defp increment_errors_by_type(state, error_type) do
    new_count = Map.get(state.errors_by_type, error_type, 0) + 1
    put_in(state.errors_by_type[error_type], new_count)
  end
  
  defp record_operation_latency(state, adapter, operation, duration_us) do
    duration_ms = duration_us / 1000
    
    # Update latency histogram
    bucket = latency_bucket(duration_ms)
    histogram_key = {adapter, operation, bucket}
    new_count = Map.get(state.latency_histogram, histogram_key, 0) + 1
    new_histogram = Map.put(state.latency_histogram, histogram_key, new_count)
    
    %{state | latency_histogram: new_histogram}
  end
  
  defp update_adapter_metrics(state, adapter, result, duration_us, metadata) do
    current_metrics = Map.get(state.adapter_metrics, adapter, default_adapter_metrics())
    
    updated_metrics = case result do
      :success ->
        %{current_metrics |
          total_operations: current_metrics.total_operations + 1,
          successful_operations: current_metrics.successful_operations + 1,
          total_latency_us: current_metrics.total_latency_us + duration_us,
          last_success: DateTime.utc_now()
        }
      :error ->
        %{current_metrics |
          total_operations: current_metrics.total_operations + 1,
          failed_operations: current_metrics.failed_operations + 1,
          last_error: DateTime.utc_now(),
          last_error_reason: metadata[:reason]
        }
    end
    
    put_in(state.adapter_metrics[adapter], updated_metrics)
  end
  
  defp maybe_record_cache_hit(state, operation, metadata) do
    adapter = metadata[:adapter]

    case {operation, metadata[:result], adapter} do
      {:get, {:ok, _}, adapter} when adapter in [:ets_cache, :redis_cache] ->
        %{state | cache_hit_count: state.cache_hit_count + 1}
      {:get, :not_found, adapter} when adapter in [:ets_cache, :redis_cache] ->
        %{state | cache_miss_count: state.cache_miss_count + 1}
      _ ->
        state
    end
  end
  
  defp update_stream_metrics(stream_metrics, adapter, duration_us, items_count) do
    current = Map.get(stream_metrics, adapter, %{
      total_streams: 0,
      total_items: 0,
      total_duration_us: 0,
      avg_items_per_stream: 0.0,
      avg_duration_ms: 0.0
    })
    
    new_total_streams = current.total_streams + 1
    new_total_items = current.total_items + items_count
    new_total_duration = current.total_duration_us + duration_us
    
    updated = %{current |
      total_streams: new_total_streams,
      total_items: new_total_items,
      total_duration_us: new_total_duration,
      avg_items_per_stream: new_total_items / new_total_streams,
      avg_duration_ms: new_total_duration / new_total_streams / 1000
    }
    
    Map.put(stream_metrics, adapter, updated)
  end
  
  ## Private Functions - Metrics Calculation
  
  defp build_current_metrics(state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.start_time)
    operations_per_second = if uptime_seconds > 0, do: state.total_operations / uptime_seconds, else: 0.0
    
    %{
      # Throughput metrics
      total_operations: state.total_operations,
      operations_per_second: Float.round(operations_per_second, 2),
      operations_by_type: state.operations_by_type,
      operations_by_adapter: state.operations_by_adapter,
      
      # Latency metrics
      latency_percentiles: calculate_latency_percentiles(state.latency_histogram),
      avg_latency_ms: calculate_average_latency(state.adapter_metrics),
      
      # Error metrics
      total_errors: state.total_errors,
      error_rate: calculate_error_rate(state),
      errors_by_type: state.errors_by_type,
      errors_by_adapter: state.errors_by_adapter,
      
      # Stream metrics
      active_streams_count: map_size(state.active_streams),
      stream_metrics: state.stream_metrics,
      
      # Business metrics
      data_volume_mb: Float.round(state.data_volume_bytes / 1_048_576, 2),
      cache_hit_rate: calculate_cache_hit_rate(state),
      
      # System metrics
      uptime_seconds: uptime_seconds,
      timestamp: DateTime.utc_now()
    }
  end
  
  defp calculate_latency_percentiles(histogram) do
    if map_size(histogram) == 0 do
      %{p50: 0.0, p95: 0.0, p99: 0.0}
    else
      # Convert histogram to sorted list of latencies
      latencies = 
        Enum.flat_map(histogram, fn {{_adapter, _op, bucket}, count} ->
          List.duplicate(bucket_to_latency(bucket), count)
        end)
        |> Enum.sort()
      
      total_count = length(latencies)
      
      if total_count > 0 do
        %{
          p50: percentile(latencies, 0.50),
          p95: percentile(latencies, 0.95),
          p99: percentile(latencies, 0.99)
        }
      else
        %{p50: 0.0, p95: 0.0, p99: 0.0}
      end
    end
  end
  
  defp calculate_average_latency(adapter_metrics) do
    if map_size(adapter_metrics) == 0 do
      0.0
    else
      {total_latency, total_ops} = 
        Enum.reduce(adapter_metrics, {0, 0}, fn {_adapter, metrics}, {lat_acc, ops_acc} ->
          {lat_acc + metrics.total_latency_us, ops_acc + metrics.successful_operations}
        end)
      
      if total_ops > 0 do
        Float.round(total_latency / total_ops / 1000, 2) # Convert to ms
      else
        0.0
      end
    end
  end
  
  defp calculate_error_rate(state) do
    if state.total_operations > 0 do
      Float.round(state.total_errors / state.total_operations * 100, 3)
    else
      0.0
    end
  end
  
  defp calculate_cache_hit_rate(state) do
    total_cache_ops = state.cache_hit_count + state.cache_miss_count
    if total_cache_ops > 0 do
      Float.round(state.cache_hit_count / total_cache_ops * 100, 2)
    else
      0.0
    end
  end
  
  ## Private Functions - Historical Data
  
  defp update_historical_data(state, current_metrics) do
    timestamp = current_metrics.timestamp
    
    # Create history entries
    throughput_entry = %{
      timestamp: timestamp,
      operations_per_second: current_metrics.operations_per_second,
      total_operations: current_metrics.total_operations
    }
    
    latency_entry = %{
      timestamp: timestamp,
      avg_latency: current_metrics.avg_latency_ms,
      p95_latency: current_metrics.latency_percentiles.p95,
      p99_latency: current_metrics.latency_percentiles.p99
    }
    
    error_entry = %{
      timestamp: timestamp,
      error_rate: current_metrics.error_rate,
      total_errors: current_metrics.total_errors
    }
    
    %{state |
      throughput_history: trim_history([throughput_entry | state.throughput_history]),
      latency_history: trim_history([latency_entry | state.latency_history]),
      error_rate_history: trim_history([error_entry | state.error_rate_history])
    }
  end
  
  defp trim_history(history) do
    Enum.take(history, @max_history_points)
  end
  
  ## Private Functions - Telemetry Emission
  
  defp emit_metrics_telemetry(metrics) do
    # Emit aggregated operations metrics
    :telemetry.execute(
      [:prismatic_storage, :metrics, :operations],
      %{
        total_operations: metrics.total_operations,
        operations_per_second: metrics.operations_per_second
      },
      %{
        by_type: metrics.operations_by_type,
        by_adapter: metrics.operations_by_adapter,
        timestamp: metrics.timestamp
      }
    )
    
    # Emit throughput metrics
    :telemetry.execute(
      [:prismatic_storage, :metrics, :throughput],
      %{
        current_ops_per_sec: metrics.operations_per_second,
        total_operations: metrics.total_operations
      },
      %{timestamp: metrics.timestamp}
    )
    
    # Emit latency metrics
    :telemetry.execute(
      [:prismatic_storage, :metrics, :latency],
      %{
        avg_latency_ms: metrics.avg_latency_ms,
        p95_latency_ms: metrics.latency_percentiles.p95,
        p99_latency_ms: metrics.latency_percentiles.p99
      },
      %{timestamp: metrics.timestamp}
    )
    
    # Emit error metrics
    :telemetry.execute(
      [:prismatic_storage, :metrics, :errors],
      %{
        error_rate_percent: metrics.error_rate,
        total_errors: metrics.total_errors
      },
      %{
        errors_by_type: metrics.errors_by_type,
        errors_by_adapter: metrics.errors_by_adapter,
        timestamp: metrics.timestamp
      }
    )
    
    # Emit business metrics
    :telemetry.execute(
      [:prismatic_storage, :metrics, :business],
      %{
        data_volume_mb: metrics.data_volume_mb,
        cache_hit_rate_percent: metrics.cache_hit_rate,
        active_streams: metrics.active_streams_count
      },
      %{
        stream_metrics: metrics.stream_metrics,
        timestamp: metrics.timestamp
      }
    )
  end
  
  ## Private Functions - Utilities
  
  defp default_adapter_metrics do
    %{
      total_operations: 0,
      successful_operations: 0,
      failed_operations: 0,
      total_latency_us: 0,
      last_success: nil,
      last_error: nil,
      last_error_reason: nil
    }
  end
  
  defp generate_stream_id(adapter, timestamp) do
    "#{adapter}_#{timestamp}_#{:rand.uniform(10000)}"
  end
  
  defp latency_bucket(latency_ms) when latency_ms < 1, do: :under_1ms
  defp latency_bucket(latency_ms) when latency_ms < 5, do: :under_5ms
  defp latency_bucket(latency_ms) when latency_ms < 10, do: :under_10ms
  defp latency_bucket(latency_ms) when latency_ms < 50, do: :under_50ms
  defp latency_bucket(latency_ms) when latency_ms < 100, do: :under_100ms
  defp latency_bucket(latency_ms) when latency_ms < 500, do: :under_500ms
  defp latency_bucket(latency_ms) when latency_ms < 1000, do: :under_1s
  defp latency_bucket(_), do: :over_1s
  
  defp bucket_to_latency(:under_1ms), do: 0.5
  defp bucket_to_latency(:under_5ms), do: 2.5
  defp bucket_to_latency(:under_10ms), do: 7.5
  defp bucket_to_latency(:under_50ms), do: 30.0
  defp bucket_to_latency(:under_100ms), do: 75.0
  defp bucket_to_latency(:under_500ms), do: 300.0
  defp bucket_to_latency(:under_1s), do: 750.0
  defp bucket_to_latency(:over_1s), do: 1500.0
  
  defp percentile([], _), do: 0.0
  defp percentile([single], _), do: single
  defp percentile(sorted_list, percentile) do
    index = (length(sorted_list) - 1) * percentile
    lower_index = floor(index)
    upper_index = ceil(index)
    
    if lower_index == upper_index do
      Enum.at(sorted_list, round(index))
    else
      lower_value = Enum.at(sorted_list, lower_index)
      upper_value = Enum.at(sorted_list, upper_index)
      weight = index - lower_index
      
      Float.round(lower_value + weight * (upper_value - lower_value), 2)
    end
  end
end
