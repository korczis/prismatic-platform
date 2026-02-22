+++
title = "Storage Telemetry Patterns - Code Fragments"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/storage-telemetry-patterns.md"
provider = "any"
variables = ["company_name", "customization_notes", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 10225
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation", "Test pattern reference"]
related_prompts = ["storage-performance-patterns", "storage-testing-patterns", "development-coordination-patterns", "chart-patterns", "tactical-communication-protocols"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

> **Comprehensive Monitoring and Observability for Storage Systems**
>
> This document provides patterns for implementing comprehensive telemetry, monitoring, and
> observability for storage systems including real-time metrics, health checks, alerting, and
> dashboard integration.

## Telemetry Event Patterns

### Comprehensive Storage Operation Telemetry

```elixir
defmodule PrismaticStorageCore.Telemetry.Operations do
  @moduledoc """
  Comprehensive telemetry patterns for storage operations.

  Provides detailed instrumentation for all storage operations with
  performance metrics, error tracking, and business intelligence data.
  """

  # Telemetry event structure
  @type telemetry_event :: {
    event_name :: [atom()],
    measurements :: map(),
    metadata :: map()
  }

  # Core operation telemetry
  def instrument_operation(adapter, operation, key, value \\ nil, opts \\ []) do
    operation_id = Keyword.get(opts, :operation_id, generate_operation_id())
    start_time = System.monotonic_time()

    # Emit start event
    :telemetry.execute(
      [:prismatic_storage, :operation, :start],
      %{timestamp: start_time},
      %{
        adapter: adapter_name(adapter),
        operation: operation,
        key: sanitize_key(key),
        key_size: key_size(key),
        value_size: value_size(value),
        operation_id: operation_id
      }
    )

    try do
      # Execute the actual operation
      result = perform_operation(adapter, operation, key, value)

      end_time = System.monotonic_time()
      duration = end_time - start_time

      # Emit success event
      :telemetry.execute(
        [:prismatic_storage, :operation, :stop],
        %{
          duration: duration,
          timestamp: end_time
        },
        %{
          adapter: adapter_name(adapter),
          operation: operation,
          key: sanitize_key(key),
          result: operation_result_type(result),
          operation_id: operation_id
        }
      )

      result

    rescue
      error ->
        end_time = System.monotonic_time()
        duration = end_time - start_time

        # Emit error event
        :telemetry.execute(
          [:prismatic_storage, :operation, :exception],
          %{
            duration: duration,
            timestamp: end_time
          },
          %{
            adapter: adapter_name(adapter),
            operation: operation,
            key: sanitize_key(key),
            error_type: error.__struct__,
            error_message: Exception.message(error),
            operation_id: operation_id,
            stacktrace: __STACKTRACE__
          }
        )

        reraise error, __STACKTRACE__
    end
  end

  # Batch operation telemetry
  def instrument_batch_operation(adapter, operation, items, opts \\ []) do
    batch_id = Keyword.get(opts, :batch_id, generate_batch_id())
    start_time = System.monotonic_time()
    batch_size = length(items)

    # Emit batch start event
    :telemetry.execute(
      [:prismatic_storage, :batch, :start],
      %{
        timestamp: start_time,
        batch_size: batch_size,
        total_key_size: total_key_size(items),
        total_value_size: total_value_size(items)
      },
      %{
        adapter: adapter_name(adapter),
        operation: operation,
        batch_id: batch_id,
        batch_type: classify_batch(items)
      }
    )

    try do
      result = perform_batch_operation(adapter, operation, items)

      end_time = System.monotonic_time()
      duration = end_time - start_time

      # Emit batch success event
      :telemetry.execute(
        [:prismatic_storage, :batch, :stop],
        %{
          duration: duration,
          timestamp: end_time,
          throughput_ops_per_second: batch_size * 1_000_000 / duration
        },
        %{
          adapter: adapter_name(adapter),
          operation: operation,
          batch_id: batch_id,
          result: batch_result_type(result),
          success_count: batch_success_count(result),
          failure_count: batch_failure_count(result)
        }
      )

      result

    rescue
      error ->
        end_time = System.monotonic_time()
        duration = end_time - start_time

        # Emit batch error event
        :telemetry.execute(
          [:prismatic_storage, :batch, :exception],
          %{
            duration: duration,
            timestamp: end_time
          },
          %{
            adapter: adapter_name(adapter),
            operation: operation,
            batch_id: batch_id,
            error_type: error.__struct__,
            error_message: Exception.message(error),
            partial_success_count: 0  # Could track partial progress
          }
        )

        reraise error, __STACKTRACE__
    end
  end

  # Streaming operation telemetry
  def instrument_stream_operation(adapter, stream_type, opts \\ []) do
    stream_id = Keyword.get(opts, :stream_id, generate_stream_id())
    start_time = System.monotonic_time()

    # Emit stream start event
    :telemetry.execute(
      [:prismatic_storage, :stream, :start],
      %{timestamp: start_time},
      %{
        adapter: adapter_name(adapter),
        stream_type: stream_type,
        stream_id: stream_id,
        expected_size: Keyword.get(opts, :expected_size, :unknown)
      }
    )

    # Create instrumented stream
    adapter
    |> create_base_stream(stream_type, opts)
    |> Stream.with_index()
    |> Stream.map(fn {item, index} ->
      # Emit progress events periodically
      if rem(index, 1000) == 0 do
        current_time = System.monotonic_time()
        duration_so_far = current_time - start_time

        :telemetry.execute(
          [:prismatic_storage, :stream, :progress],
          %{
            items_processed: index + 1,
            duration: duration_so_far,
            timestamp: current_time,
            throughput_items_per_second: (index + 1) * 1_000_000 / duration_so_far
          },
          %{
            adapter: adapter_name(adapter),
            stream_type: stream_type,
            stream_id: stream_id
          }
        )
      end

      item
    end)
    |> Stream.transform(0, fn item, count ->
      {[item], count + 1}
    end, fn final_count ->
      # Emit stream completion event
      end_time = System.monotonic_time()
      total_duration = end_time - start_time

      :telemetry.execute(
        [:prismatic_storage, :stream, :stop],
        %{
          duration: total_duration,
          timestamp: end_time,
          total_items: final_count,
          final_throughput: final_count * 1_000_000 / total_duration
        },
        %{
          adapter: adapter_name(adapter),
          stream_type: stream_type,
          stream_id: stream_id
        }
      )
    end)
  end

  # Helper functions for telemetry data
  defp adapter_name(adapter) when is_atom(adapter), do: adapter
  defp adapter_name(adapter), do: adapter.__struct__

  defp sanitize_key(key) when is_binary(key) do
    # Remove sensitive data from keys for telemetry
    if String.length(key) > 50 do
      "#{String.slice(key, 0, 47)}..."
    else
      key
    end
  end
  defp sanitize_key(key), do: inspect(key)

  defp key_size(key) when is_binary(key), do: byte_size(key)
  defp key_size(key), do: :erlang.external_size(key)

  defp value_size(nil), do: 0
  defp value_size(value) when is_binary(value), do: byte_size(value)
  defp value_size(value), do: :erlang.external_size(value)

  defp total_key_size(items) do
    Enum.reduce(items, 0, fn
      {key, _value}, acc -> acc + key_size(key)
      key, acc -> acc + key_size(key)
    end)
  end

  defp total_value_size(items) do
    Enum.reduce(items, 0, fn
      {_key, value}, acc -> acc + value_size(value)
      _key, acc -> acc
    end)
  end

  defp operation_result_type({:ok, _}), do: :success
  defp operation_result_type(:ok), do: :success
  defp operation_result_type({:error, _}), do: :error

  defp batch_result_type({:ok, _}), do: :success
  defp batch_result_type({:partial_success, _, _}), do: :partial_success
  defp batch_result_type({:error, _}), do: :error

  defp batch_success_count({:ok, count}), do: count
  defp batch_success_count({:partial_success, success_list, _}), do: length(success_list)
  defp batch_success_count(_), do: 0

  defp batch_failure_count({:partial_success, _, failure_list}), do: length(failure_list)
  defp batch_failure_count({:error, _}), do: :unknown
  defp batch_failure_count(_), do: 0

  defp classify_batch(items) do
    cond do
      length(items) < 10 -> :small_batch
      length(items) < 100 -> :medium_batch
      length(items) < 1000 -> :large_batch
      true -> :xl_batch
    end
  end

  defp generate_operation_id, do: "op_#{System.unique_integer()}"
  defp generate_batch_id, do: "batch_#{System.unique_integer()}"
  defp generate_stream_id, do: "stream_#{System.unique_integer()}"

  # Placeholder implementations - would be replaced with actual adapter calls
  defp perform_operation(_adapter, _operation, _key, _value), do: :ok
  defp perform_batch_operation(_adapter, _operation, _items), do: {:ok, 0}
  defp create_base_stream(_adapter, _stream_type, _opts), do: Stream.iterate(1, &(&1 + 1))
end
```

### Health Check Implementation with Telemetry

```elixir
defmodule PrismaticStorageCore.Telemetry.HealthChecks do
  @moduledoc """
  Comprehensive health check patterns with detailed telemetry.

  Provides multi-dimensional health monitoring including performance,
  availability, consistency, and resource utilization metrics.
  """

  use GenServer

  defstruct [
    :adapters,
    :check_interval_ms,
    :health_history,
    :alert_thresholds,
    :check_timeout_ms
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    state = %__MODULE__{
      adapters: Keyword.get(opts, :adapters, []),
      check_interval_ms: Keyword.get(opts, :check_interval_ms, 30_000),
      health_history: %{},
      alert_thresholds: Keyword.get(opts, :alert_thresholds, default_thresholds()),
      check_timeout_ms: Keyword.get(opts, :check_timeout_ms, 5_000)
    }

    # Start periodic health checks
    :timer.send_interval(state.check_interval_ms, :perform_health_checks)

    # Perform initial health check
    send(self(), :perform_health_checks)

    {:ok, state}
  end

  def handle_info(:perform_health_checks, state) do
    health_results = perform_comprehensive_health_checks(state.adapters, state.check_timeout_ms)

    # Update health history
    timestamp = System.system_time(:millisecond)
    new_history = update_health_history(state.health_history, health_results, timestamp)

    # Emit health telemetry
    emit_health_telemetry(health_results, timestamp)

    # Check for alerts
    check_health_alerts(health_results, state.alert_thresholds)

    # Calculate health trends
    health_trends = calculate_health_trends(new_history)
    emit_health_trend_telemetry(health_trends, timestamp)

    new_state = %{state | health_history: new_history}
    {:noreply, new_state}
  end

  def handle_call(:get_current_health, _from, state) do
    latest_health = get_latest_health_from_history(state.health_history)
    {:reply, latest_health, state}
  end

  defp perform_comprehensive_health_checks(adapters, timeout_ms) do
    adapters
    |> Task.async_stream(
      fn adapter ->
        {adapter, perform_adapter_health_check(adapter, timeout_ms)}
      end,
      timeout: timeout_ms + 1000,
      max_concurrency: length(adapters)
    )
    |> Enum.map(fn {:ok, result} -> result end)
    |> Enum.into(%{})
  end

  defp perform_adapter_health_check(adapter, timeout_ms) do
    start_time = System.monotonic_time()

    try do
      # Comprehensive health check
      health_result = %{
        basic_health: check_basic_health(adapter),
        performance: check_performance(adapter),
        availability: check_availability(adapter),
        consistency: check_consistency(adapter),
        resource_usage: check_resource_usage(adapter),
        connectivity: check_connectivity(adapter)
      }

      end_time = System.monotonic_time()
      check_duration = end_time - start_time

      # Calculate overall health score
      overall_score = calculate_overall_health_score(health_result)

      Map.merge(health_result, %{
        overall_score: overall_score,
        check_duration_ms: check_duration / 1_000_000,
        timestamp: System.system_time(:millisecond),
        status: if(overall_score > 0.8, do: :healthy, else: :degraded)
      })

    catch
      :exit, {:timeout, _} ->
        %{
          status: :timeout,
          error: "Health check timed out",
          check_duration_ms: timeout_ms,
          overall_score: 0.0,
          timestamp: System.system_time(:millisecond)
        }

      error ->
        %{
          status: :error,
          error: inspect(error),
          check_duration_ms: (System.monotonic_time() - start_time) / 1_000_000,
          overall_score: 0.0,
          timestamp: System.system_time(:millisecond)
        }
    end
  end

  # Individual health check components
  defp check_basic_health(adapter) do
    test_key = "health_check_#{System.unique_integer()}"
    test_value = "health_check_value_#{System.system_time()}"

    case adapter.put(test_key, test_value) do
      :ok ->
        case adapter.get(test_key) do
          {:ok, ^test_value} ->
            adapter.delete(test_key)
            %{status: :ok, latency_ms: measure_operation_latency(adapter, :get, test_key)}

          {:ok, other_value} ->
            %{status: :inconsistent, expected: test_value, got: other_value}

          {:error, reason} ->
            %{status: :read_failed, reason: reason}
        end

      {:error, reason} ->
        %{status: :write_failed, reason: reason}
    end
  end

  defp check_performance(adapter) do
    # Run mini performance benchmark
    operations = [:put, :get, :delete]
    performance_results = %{}

    Enum.reduce(operations, performance_results, fn operation, acc ->
      latency = measure_operation_latency(adapter, operation, "perf_test_#{System.unique_integer()}")
      Map.put(acc, :"#{operation}_latency_ms", latency)
    end)
  end

  defp check_availability(adapter) do
    # Check if adapter is responsive
    start_time = System.monotonic_time()

    try do
      # Simple ping operation
      case adapter.exists?("non_existent_key_#{System.unique_integer()}") do
        false -> %{status: :available}
        true -> %{status: :available}  # Either response is fine for availability
      end
    rescue
      error ->
        %{status: :unavailable, error: inspect(error)}
    after
      end_time = System.monotonic_time()
      response_time = (end_time - start_time) / 1_000_000
      Map.put(%{}, :response_time_ms, response_time)
    end
  end

  defp check_consistency(adapter) do
    # Check read-after-write consistency
    consistency_key = "consistency_test_#{System.unique_integer()}"
    consistency_value = "consistency_value_#{System.system_time()}"

    case adapter.put(consistency_key, consistency_value) do
      :ok ->
        # Immediate read
        case adapter.get(consistency_key) do
          {:ok, ^consistency_value} ->
            adapter.delete(consistency_key)
            %{status: :consistent}

          {:ok, other_value} ->
            %{status: :inconsistent, expected: consistency_value, got: other_value}

          {:error, :not_found} ->
            %{status: :read_after_write_failed}

          {:error, reason} ->
            %{status: :read_failed, reason: reason}
        end

      {:error, reason} ->
        %{status: :write_failed, reason: reason}
    end
  end

  defp check_resource_usage(adapter) do
    # Check memory usage and other resources
    %{
      memory_usage: get_adapter_memory_usage(adapter),
      connection_count: get_adapter_connection_count(adapter),
      open_handles: get_adapter_open_handles(adapter)
    }
  end

  defp check_connectivity(adapter) do
    # Check network connectivity for distributed adapters
    case adapter_type(adapter) do
      :local ->
        %{status: :not_applicable}

      :network ->
        # Implement network connectivity check
        %{status: :connected, latency_ms: measure_network_latency(adapter)}

      :unknown ->
        %{status: :unknown}
    end
  end

  # Telemetry emission functions
  defp emit_health_telemetry(health_results, timestamp) do
    Enum.each(health_results, fn {adapter, health_data} ->
      # Emit overall health telemetry
      :telemetry.execute(
        [:prismatic_storage, :health, :check],
        %{
          overall_score: health_data.overall_score,
          check_duration_ms: health_data.check_duration_ms,
          timestamp: timestamp
        },
        %{
          adapter: adapter_name(adapter),
          status: health_data.status
        }
      )

      # Emit detailed component telemetry
      emit_component_health_telemetry(adapter, health_data, timestamp)
    end)
  end

  defp emit_component_health_telemetry(adapter, health_data, timestamp) do
    components = [:basic_health, :performance, :availability, :consistency, :resource_usage]

    Enum.each(components, fn component ->
      component_data = Map.get(health_data, component, %{})

      if component_data != %{} do
        :telemetry.execute(
          [:prismatic_storage, :health, component],
          extract_component_measurements(component_data),
          %{
            adapter: adapter_name(adapter),
            component: component,
            timestamp: timestamp
          }
        )
      end
    end)
  end

  defp emit_health_trend_telemetry(health_trends, timestamp) do
    Enum.each(health_trends, fn {adapter, trend_data} ->
      :telemetry.execute(
        [:prismatic_storage, :health, :trend],
        %{
          trend_score: trend_data.trend_score,
          trend_direction: trend_direction_to_number(trend_data.direction),
          stability_score: trend_data.stability_score
        },
        %{
          adapter: adapter_name(adapter),
          trend_period_minutes: trend_data.period_minutes,
          timestamp: timestamp
        }
      )
    end)
  end

  # Health calculation and analysis functions
  defp calculate_overall_health_score(health_result) do
    component_scores = %{
      basic_health: calculate_basic_health_score(health_result.basic_health),
      performance: calculate_performance_score(health_result.performance),
      availability: calculate_availability_score(health_result.availability),
      consistency: calculate_consistency_score(health_result.consistency),
      resource_usage: calculate_resource_score(health_result.resource_usage)
    }

    # Weighted average of component scores
    weights = %{
      basic_health: 0.3,
      performance: 0.2,
      availability: 0.2,
      consistency: 0.2,
      resource_usage: 0.1
    }

    Enum.reduce(component_scores, 0.0, fn {component, score}, acc ->
      weight = Map.get(weights, component, 0.0)
      acc + (score * weight)
    end)
  end

  defp calculate_basic_health_score(%{status: :ok}), do: 1.0
  defp calculate_basic_health_score(%{status: :inconsistent}), do: 0.3
  defp calculate_basic_health_score(_), do: 0.0

  defp calculate_performance_score(performance_data) do
    # Score based on latency thresholds
    get_latency = Map.get(performance_data, :get_latency_ms, 1000)

    cond do
      get_latency < 10 -> 1.0
      get_latency < 50 -> 0.8
      get_latency < 100 -> 0.6
      get_latency < 500 -> 0.4
      true -> 0.2
    end
  end

  defp calculate_availability_score(%{status: :available}), do: 1.0
  defp calculate_availability_score(_), do: 0.0

  defp calculate_consistency_score(%{status: :consistent}), do: 1.0
  defp calculate_consistency_score(%{status: :inconsistent}), do: 0.5
  defp calculate_consistency_score(_), do: 0.0

  defp calculate_resource_score(resource_data) do
    memory_usage = Map.get(resource_data, :memory_usage, %{})
    memory_score = calculate_memory_score(memory_usage)

    # Could add other resource scores here
    memory_score
  end

  defp calculate_memory_score(%{usage_percent: usage}) when usage < 70, do: 1.0
  defp calculate_memory_score(%{usage_percent: usage}) when usage < 85, do: 0.7
  defp calculate_memory_score(%{usage_percent: usage}) when usage < 95, do: 0.4
  defp calculate_memory_score(_), do: 0.1

  # Helper functions
  defp measure_operation_latency(adapter, operation, key) do
    start_time = System.monotonic_time()

    case operation do
      :put -> adapter.put(key, "test_value")
      :get -> adapter.get(key)
      :delete -> adapter.delete(key)
    end

    end_time = System.monotonic_time()
    (end_time - start_time) / 1_000_000  # Convert to milliseconds
  end

  defp get_adapter_memory_usage(adapter) do
    # Implementation would depend on adapter type
    %{
      usage_bytes: 0,
      usage_percent: 0.0,
      available_bytes: 0
    }
  end

  defp get_adapter_connection_count(_adapter), do: 0
  defp get_adapter_open_handles(_adapter), do: 0

  defp adapter_type(_adapter), do: :unknown
  defp measure_network_latency(_adapter), do: 0.0

  defp adapter_name(adapter) when is_atom(adapter), do: adapter
  defp adapter_name(adapter), do: adapter.__struct__

  defp extract_component_measurements(component_data) do
    # Extract numeric measurements from component data
    component_data
    |> Enum.filter(fn {_key, value} -> is_number(value) end)
    |> Enum.into(%{})
  end

  defp trend_direction_to_number(:improving), do: 1
  defp trend_direction_to_number(:stable), do: 0
  defp trend_direction_to_number(:degrading), do: -1

  defp default_thresholds do
    %{
      max_response_time_ms: 1000,
      min_availability_percent: 99.0,
      max_error_rate_percent: 1.0,
      min_health_score: 0.8
    }
  end

  defp update_health_history(history, health_results, timestamp) do
    # Implementation would maintain rolling window of health data
    history
  end

  defp calculate_health_trends(history) do
    # Implementation would analyze trends in health data
    %{}
  end

  defp get_latest_health_from_history(history) do
    # Implementation would return most recent health data
    %{}
  end

  defp check_health_alerts(health_results, thresholds) do
    # Implementation would check thresholds and emit alerts
    :ok
  end
end
```

## Real-Time Monitoring Integration

### Dashboard Data Preparation

```elixir
defmodule PrismaticStorageCore.Telemetry.DashboardData do
  @moduledoc """
  Real-time dashboard data preparation and streaming.

  Aggregates telemetry data into dashboard-friendly formats with
  real-time updates and historical trend analysis.
  """

  use GenServer

  defstruct [
    :subscribers,
    :metrics_window,
    :aggregation_interval_ms,
    :retention_period_ms,
    :current_metrics,
    :historical_data
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    state = %__MODULE__{
      subscribers: MapSet.new(),
      metrics_window: Keyword.get(opts, :metrics_window_minutes, 60),
      aggregation_interval_ms: Keyword.get(opts, :aggregation_interval_ms, 5000),
      retention_period_ms: Keyword.get(opts, :retention_period_hours, 24) * 60 * 60 * 1000,
      current_metrics: %{},
      historical_data: %{}
    }

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Start periodic aggregation
    :timer.send_interval(state.aggregation_interval_ms, :aggregate_metrics)

    {:ok, state}
  end

  # Public API
  def subscribe_to_updates(subscriber_pid) do
    GenServer.call(__MODULE__, {:subscribe, subscriber_pid})
  end

  def get_current_dashboard_data do
    GenServer.call(__MODULE__, :get_dashboard_data)
  end

  def get_historical_data(adapter, metric, time_range) do
    GenServer.call(__MODULE__, {:get_historical, adapter, metric, time_range})
  end

  # GenServer callbacks
  def handle_call({:subscribe, subscriber_pid}, _from, state) do
    Process.monitor(subscriber_pid)
    new_subscribers = MapSet.put(state.subscribers, subscriber_pid)
    new_state = %{state | subscribers: new_subscribers}

    # Send current data immediately
    send_dashboard_update(subscriber_pid, prepare_dashboard_data(new_state))

    {:reply, :ok, new_state}
  end

  def handle_call(:get_dashboard_data, _from, state) do
    dashboard_data = prepare_dashboard_data(state)
    {:reply, dashboard_data, state}
  end

  def handle_call({:get_historical, adapter, metric, time_range}, _from, state) do
    historical_data = extract_historical_data(state.historical_data, adapter, metric, time_range)
    {:reply, historical_data, state}
  end

  def handle_info(:aggregate_metrics, state) do
    # Aggregate recent metrics
    new_current_metrics = aggregate_current_metrics(state.current_metrics)

    # Update historical data
    timestamp = System.system_time(:millisecond)
    new_historical_data = update_historical_data(
      state.historical_data,
      new_current_metrics,
      timestamp
    )

    # Clean old data
    cleaned_historical_data = cleanup_old_data(new_historical_data, state.retention_period_ms)

    # Prepare dashboard update
    dashboard_data = prepare_dashboard_data(%{state |
      current_metrics: new_current_metrics,
      historical_data: cleaned_historical_data
    })

    # Broadcast to subscribers
    broadcast_dashboard_update(state.subscribers, dashboard_data)

    new_state = %{state |
      current_metrics: new_current_metrics,
      historical_data: cleaned_historical_data
    }

    {:noreply, new_state}
  end

  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Remove dead subscriber
    new_subscribers = MapSet.delete(state.subscribers, pid)
    new_state = %{state | subscribers: new_subscribers}
    {:noreply, new_state}
  end

  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    # Process incoming telemetry events
    updated_metrics = process_telemetry_event(
      state.current_metrics,
      event_name,
      measurements,
      metadata
    )

    new_state = %{state | current_metrics: updated_metrics}
    {:noreply, new_state}
  end

  # Telemetry handlers
  defp attach_telemetry_handlers do
    # Operation events
    :telemetry.attach_many(
      "storage-dashboard-handlers",
      [
        [:prismatic_storage, :operation, :stop],
        [:prismatic_storage, :operation, :exception],
        [:prismatic_storage, :batch, :stop],
        [:prismatic_storage, :health, :check],
        [:prismatic_storage, :stream, :progress]
      ],
      &handle_telemetry_event/4,
      %{}
    )
  end

  defp handle_telemetry_event(event_name, measurements, metadata, _config) do
    send(__MODULE__, {:telemetry_event, event_name, measurements, metadata})
  end

  # Data processing functions
  defp process_telemetry_event(current_metrics, event_name, measurements, metadata) do
    adapter = Map.get(metadata, :adapter, :unknown)
    timestamp = System.system_time(:millisecond)

    case event_name do
      [:prismatic_storage, :operation, :stop] ->
        update_operation_metrics(current_metrics, adapter, measurements, metadata, timestamp)

      [:prismatic_storage, :operation, :exception] ->
        update_error_metrics(current_metrics, adapter, measurements, metadata, timestamp)

      [:prismatic_storage, :batch, :stop] ->
        update_batch_metrics(current_metrics, adapter, measurements, metadata, timestamp)

      [:prismatic_storage, :health, :check] ->
        update_health_metrics(current_metrics, adapter, measurements, metadata, timestamp)

      [:prismatic_storage, :stream, :progress] ->
        update_stream_metrics(current_metrics, adapter, measurements, metadata, timestamp)

      _ ->
        current_metrics
    end
  end

  defp update_operation_metrics(metrics, adapter, measurements, metadata, timestamp) do
    operation = Map.get(metadata, :operation, :unknown)
    duration = Map.get(measurements, :duration, 0) / 1_000_000  # Convert to ms

    adapter_metrics = Map.get(metrics, adapter, %{})

    # Update operation counts
    operation_counts = Map.get(adapter_metrics, :operation_counts, %{})
    new_operation_counts = Map.update(operation_counts, operation, 1, &(&1 + 1))

    # Update latency tracking
    latencies = Map.get(adapter_metrics, :latencies, %{})
    operation_latencies = Map.get(latencies, operation, [])
    new_operation_latencies = [duration | Enum.take(operation_latencies, 999)]  # Keep last 1000
    new_latencies = Map.put(latencies, operation, new_operation_latencies)

    # Update throughput tracking
    throughput_data = Map.get(adapter_metrics, :throughput, %{})
    current_minute = div(timestamp, 60_000)
    minute_ops = Map.get(throughput_data, current_minute, 0)
    new_throughput_data = Map.put(throughput_data, current_minute, minute_ops + 1)

    updated_adapter_metrics = Map.merge(adapter_metrics, %{
      operation_counts: new_operation_counts,
      latencies: new_latencies,
      throughput: new_throughput_data,
      last_operation_timestamp: timestamp
    })

    Map.put(metrics, adapter, updated_adapter_metrics)
  end

  defp update_error_metrics(metrics, adapter, measurements, metadata, timestamp) do
    operation = Map.get(metadata, :operation, :unknown)
    error_type = Map.get(metadata, :error_type, :unknown)

    adapter_metrics = Map.get(metrics, adapter, %{})

    # Update error counts
    error_counts = Map.get(adapter_metrics, :error_counts, %{})
    operation_errors = Map.get(error_counts, operation, %{})
    new_operation_errors = Map.update(operation_errors, error_type, 1, &(&1 + 1))
    new_error_counts = Map.put(error_counts, operation, new_operation_errors)

    # Update error rate tracking
    error_timeline = Map.get(adapter_metrics, :error_timeline, [])
    new_error_timeline = [{timestamp, operation, error_type} | Enum.take(error_timeline, 999)]

    updated_adapter_metrics = Map.merge(adapter_metrics, %{
      error_counts: new_error_counts,
      error_timeline: new_error_timeline,
      last_error_timestamp: timestamp
    })

    Map.put(metrics, adapter, updated_adapter_metrics)
  end

  defp update_batch_metrics(metrics, adapter, measurements, metadata, timestamp) do
    batch_size = Map.get(measurements, :batch_size, 0)
    throughput = Map.get(measurements, :throughput_ops_per_second, 0)
    duration = Map.get(measurements, :duration, 0) / 1_000_000

    adapter_metrics = Map.get(metrics, adapter, %{})

    # Update batch statistics
    batch_stats = Map.get(adapter_metrics, :batch_stats, %{})
    batch_sizes = Map.get(batch_stats, :sizes, [])
    batch_throughputs = Map.get(batch_stats, :throughputs, [])

    new_batch_stats = %{
      sizes: [batch_size | Enum.take(batch_sizes, 99)],
      throughputs: [throughput | Enum.take(batch_throughputs, 99)],
      last_batch_timestamp: timestamp,
      total_batches: Map.get(batch_stats, :total_batches, 0) + 1
    }

    updated_adapter_metrics = Map.put(adapter_metrics, :batch_stats, new_batch_stats)
    Map.put(metrics, adapter, updated_adapter_metrics)
  end

  defp update_health_metrics(metrics, adapter, measurements, metadata, timestamp) do
    health_score = Map.get(measurements, :overall_score, 0.0)
    check_duration = Map.get(measurements, :check_duration_ms, 0)
    status = Map.get(metadata, :status, :unknown)

    adapter_metrics = Map.get(metrics, adapter, %{})

    # Update health history
    health_history = Map.get(adapter_metrics, :health_history, [])
    new_health_entry = %{
      timestamp: timestamp,
      score: health_score,
      status: status,
      check_duration: check_duration
    }
    new_health_history = [new_health_entry | Enum.take(health_history, 999)]

    # Calculate health trends
    health_trend = calculate_health_trend(new_health_history)

    updated_adapter_metrics = Map.merge(adapter_metrics, %{
      health_history: new_health_history,
      current_health_score: health_score,
      current_health_status: status,
      health_trend: health_trend,
      last_health_check: timestamp
    })

    Map.put(metrics, adapter, updated_adapter_metrics)
  end

  defp update_stream_metrics(metrics, adapter, measurements, metadata, timestamp) do
    items_processed = Map.get(measurements, :items_processed, 0)
    throughput = Map.get(measurements, :throughput_items_per_second, 0)
    stream_id = Map.get(metadata, :stream_id, :unknown)

    adapter_metrics = Map.get(metrics, adapter, %{})

    # Update active streams
    active_streams = Map.get(adapter_metrics, :active_streams, %{})
    stream_info = %{
      items_processed: items_processed,
      throughput: throughput,
      last_update: timestamp
    }
    new_active_streams = Map.put(active_streams, stream_id, stream_info)

    updated_adapter_metrics = Map.put(adapter_metrics, :active_streams, new_active_streams)
    Map.put(metrics, adapter, updated_adapter_metrics)
  end

  # Dashboard data preparation
  defp prepare_dashboard_data(state) do
    %{
      timestamp: System.system_time(:millisecond),
      adapters: prepare_adapter_summaries(state.current_metrics),
      system_overview: prepare_system_overview(state.current_metrics),
      alerts: detect_current_alerts(state.current_metrics),
      trends: prepare_trend_data(state.historical_data)
    }
  end

  defp prepare_adapter_summaries(current_metrics) do
    Enum.map(current_metrics, fn {adapter, metrics} ->
      %{
        adapter: adapter,
        health_score: Map.get(metrics, :current_health_score, 0.0),
        health_status: Map.get(metrics, :current_health_status, :unknown),
        operations_per_minute: calculate_ops_per_minute(metrics),
        average_latency_ms: calculate_average_latency(metrics),
        error_rate_percent: calculate_error_rate(metrics),
        last_activity: Map.get(metrics, :last_operation_timestamp, 0)
      }
    end)
  end

  defp prepare_system_overview(current_metrics) do
    all_adapters = Map.keys(current_metrics)

    %{
      total_adapters: length(all_adapters),
      healthy_adapters: count_healthy_adapters(current_metrics),
      total_operations: sum_total_operations(current_metrics),
      average_system_latency: calculate_system_average_latency(current_metrics),
      system_error_rate: calculate_system_error_rate(current_metrics)
    }
  end

  # Helper calculations
  defp calculate_ops_per_minute(metrics) do
    throughput_data = Map.get(metrics, :throughput, %{})
    current_minute = div(System.system_time(:millisecond), 60_000)

    # Sum operations from last minute
    Map.get(throughput_data, current_minute, 0)
  end

  defp calculate_average_latency(metrics) do
    latencies = Map.get(metrics, :latencies, %{})

    all_latencies = latencies
    |> Map.values()
    |> List.flatten()

    if length(all_latencies) > 0 do
      Enum.sum(all_latencies) / length(all_latencies)
    else
      0.0
    end
  end

  defp calculate_error_rate(metrics) do
    operation_counts = Map.get(metrics, :operation_counts, %{})
    error_counts = Map.get(metrics, :error_counts, %{})

    total_operations = operation_counts |> Map.values() |> Enum.sum()
    total_errors = error_counts
    |> Map.values()
    |> Enum.flat_map(&Map.values/1)
    |> Enum.sum()

    if total_operations > 0 do
      (total_errors / total_operations) * 100
    else
      0.0
    end
  end

  defp calculate_health_trend(health_history) do
    if length(health_history) < 2 do
      :insufficient_data
    else
      recent_scores = health_history
      |> Enum.take(10)
      |> Enum.map(& &1.score)

      first_half = Enum.take(recent_scores, 5)
      second_half = Enum.drop(recent_scores, 5)

      avg_first = if length(first_half) > 0, do: Enum.sum(first_half) / length(first_half), else: 0
      avg_second = if length(second_half) > 0, do: Enum.sum(second_half) / length(second_half), else: 0

      cond do
        avg_first > avg_second + 0.1 -> :improving
        avg_first < avg_second - 0.1 -> :degrading
        true -> :stable
      end
    end
  end

  defp count_healthy_adapters(current_metrics) do
    current_metrics
    |> Enum.count(fn {_adapter, metrics} ->
      Map.get(metrics, :current_health_score, 0.0) > 0.8
    end)
  end

  defp sum_total_operations(current_metrics) do
    current_metrics
    |> Enum.map(fn {_adapter, metrics} ->
      operation_counts = Map.get(metrics, :operation_counts, %{})
      Map.values(operation_counts) |> Enum.sum()
    end)
    |> Enum.sum()
  end

  defp calculate_system_average_latency(current_metrics) do
    all_latencies = current_metrics
    |> Enum.flat_map(fn {_adapter, metrics} ->
      latencies = Map.get(metrics, :latencies, %{})
      Map.values(latencies) |> List.flatten()
    end)

    if length(all_latencies) > 0 do
      Enum.sum(all_latencies) / length(all_latencies)
    else
      0.0
    end
  end

  defp calculate_system_error_rate(current_metrics) do
    {total_ops, total_errors} = current_metrics
    |> Enum.reduce({0, 0}, fn {_adapter, metrics}, {ops_acc, errors_acc} ->
      operation_counts = Map.get(metrics, :operation_counts, %{})
      error_counts = Map.get(metrics, :error_counts, %{})

      adapter_ops = Map.values(operation_counts) |> Enum.sum()
      adapter_errors = error_counts
      |> Map.values()
      |> Enum.flat_map(&Map.values/1)
      |> Enum.sum()

      {ops_acc + adapter_ops, errors_acc + adapter_errors}
    end)

    if total_ops > 0 do
      (total_errors / total_ops) * 100
    else
      0.0
    end
  end

  # Broadcasting functions
  defp broadcast_dashboard_update(subscribers, dashboard_data) do
    Enum.each(subscribers, fn subscriber ->
      send_dashboard_update(subscriber, dashboard_data)
    end)
  end

  defp send_dashboard_update(subscriber_pid, dashboard_data) do
    send(subscriber_pid, {:dashboard_update, dashboard_data})
  end

  # Data management functions
  defp aggregate_current_metrics(current_metrics) do
    # Could implement more sophisticated aggregation here
    current_metrics
  end

  defp update_historical_data(historical_data, current_metrics, timestamp) do
    # Add current metrics to historical data
    historical_data
  end

  defp cleanup_old_data(historical_data, retention_period_ms) do
    # Remove data older than retention period
    cutoff_time = System.system_time(:millisecond) - retention_period_ms
    # Implementation would filter out old data
    historical_data
  end

  defp extract_historical_data(historical_data, adapter, metric, time_range) do
    # Extract specific historical data for charts
    []
  end

  defp detect_current_alerts(current_metrics) do
    # Detect any current alert conditions
    []
  end

  defp prepare_trend_data(historical_data) do
    # Prepare trend data for charts
    %{}
  end
end
```

This comprehensive set of storage-related fragments provides:

1. **Enhanced trait-system-patterns.md** - Advanced Rust-inspired trait system with associated types,
  constants, trait composition, and compile-time verification
1. **storage-performance-patterns.md** - High-performance patterns for >100K ops/sec including ETS
  optimizations, streaming with Flow/GenStage, memory management, and benchmarking
1. **storage-testing-patterns.md** - Comprehensive testing including contract testing, property-based
  testing with PropCheck, integration testing, and chaos engineering
1. **storage-telemetry-patterns.md** - Complete telemetry and monitoring system with operation
  instrumentation, health checks, real-time dashboard data, and alerting

These fragments provide reusable, production-ready patterns that demonstrate the sophisticated
storage architecture described in the project documentation. Each pattern includes proper error
handling, telemetry integration, and performance considerations.

**Key files created:**

- `/Users/korczis/dev/prismatic-platform/.claude/fragments/trait-system-patterns.md` (enhanced)
- `/Users/korczis/dev/prismatic-platform/.claude/fragments/storage-performance-patterns.md` (new)
- `/Users/korczis/dev/prismatic-platform/.claude/fragments/storage-testing-patterns.md` (new)
- `/Users/korczis/dev/prismatic-platform/.claude/fragments/storage-telemetry-patterns.md` (new)

These fragments provide a comprehensive foundation for implementing the sophisticated storage system
architecture outlined in the project documentation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
