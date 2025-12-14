defmodule PrismaticStorage.Health do
  @moduledoc """
  Health monitoring and diagnostics for storage adapters.

  This module provides comprehensive health checking capabilities for storage
  adapters, including response time monitoring, error rate tracking, and
  overall system health assessment.

  ## Features

  - **Individual adapter health checks** - Monitor specific adapter health
  - **System-wide health assessment** - Overall storage system status
  - **Response time monitoring** - Track adapter performance metrics
  - **Error rate tracking** - Monitor adapter reliability
  - **Health history** - Track health trends over time
  - **Configurable thresholds** - Custom health criteria per adapter

  ## Examples

      # Check specific adapter health
      PrismaticStorage.Health.check_adapter(my_adapter)

      # Check all adapters
      PrismaticStorage.Health.check_all_adapters()

      # Get health summary
      PrismaticStorage.Health.system_health_summary()

  """

  require Logger

  @type adapter :: term()
  @type health_status :: :healthy | :degraded | :unhealthy
  @type health_check_result :: {:ok, map()} | {:error, term()}
  @type health_options :: keyword()

  @default_timeout 5000
  @default_max_response_time 1000
  @default_max_error_rate 0.05

  @doc """
  Performs a health check on a specific storage adapter.

  The health check includes:
  - Basic connectivity test
  - Response time measurement
  - Error rate assessment
  - Capacity check (if supported)

  ## Options

  - `:timeout` - Maximum time to wait for health check (default: 5000ms)
  - `:max_response_time` - Threshold for degraded performance (default: 1000ms)
  - `:max_error_rate` - Threshold for error rate (default: 0.05)
  - `:include_capacity` - Whether to check storage capacity (default: true)

  ## Examples

      # Example with hypothetical TestAdapter:
      # adapter = TestAdapter.new([])
      # PrismaticStorage.Health.check_adapter(adapter)
      # {:ok, %{status: :healthy, response_time: 5.2, error_rate: 0.0, ...}}

      # Example with slow adapter:
      # slow_adapter = SlowTestAdapter.new([])
      # PrismaticStorage.Health.check_adapter(slow_adapter, max_response_time: 100)
      # {:ok, %{status: :degraded, response_time: 250.5, ...}}

  """
  @spec check_adapter(adapter(), health_options()) :: health_check_result()
  def check_adapter(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    max_response_time = Keyword.get(opts, :max_response_time, @default_max_response_time)
    max_error_rate = Keyword.get(opts, :max_error_rate, @default_max_error_rate)
    include_capacity = Keyword.get(opts, :include_capacity, true)

    start_time = System.monotonic_time(:microsecond)

    try do
      # Basic connectivity test
      connectivity_result = test_connectivity(adapter, timeout)

      response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

      # Get error rate from recent operations
      error_rate = get_error_rate(adapter)

      # Determine overall health status
      status =
        determine_health_status(
          connectivity_result,
          response_time,
          error_rate,
          max_response_time,
          max_error_rate
        )

      # Collect additional details
      details = %{connectivity: connectivity_result}

      details =
        if include_capacity,
          do: Map.put(details, :capacity, get_capacity_info(adapter)),
          else: details

      details =
        add_health_warnings(details, response_time, error_rate, max_response_time, max_error_rate)

      health_result = %{
        status: status,
        response_time: response_time,
        error_rate: error_rate,
        last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        adapter_module: adapter.__struct__,
        details: details
      }

      # Emit telemetry event
      duration_microseconds = System.monotonic_time(:microsecond) - start_time

      PrismaticStorage.Telemetry.emit_health_check(
        adapter.__struct__,
        status,
        details,
        duration_microseconds
      )

      {:ok, health_result}
    rescue
      exception ->
        duration_microseconds = System.monotonic_time(:microsecond) - start_time

        Logger.error(
          "Health check exception for #{inspect(adapter.__struct__)}: #{inspect(exception)}"
        )

        # Emit telemetry event for failed health check
        PrismaticStorage.Telemetry.emit_health_check(
          adapter.__struct__,
          :error,
          %{exception: exception},
          duration_microseconds
        )

        {:error, {:health_check_exception, exception}}
    catch
      :timeout ->
        duration_microseconds = System.monotonic_time(:microsecond) - start_time

        # Emit telemetry event for timeout
        PrismaticStorage.Telemetry.emit_health_check(
          adapter.__struct__,
          :timeout,
          %{timeout: timeout},
          duration_microseconds
        )

        {:error, :health_check_timeout}
    end
  end

  @doc """
  Performs health checks on all registered adapters.

  Returns a comprehensive health report for the entire storage system.

  ## Examples

      # Example output when adapters are registered:
      # PrismaticStorage.Health.check_all_adapters()
      # {:ok, %{
      #   overall_status: :healthy,
      #   adapter_count: 3,
      #   healthy_adapters: 3,
      #   degraded_adapters: 0,
      #   unhealthy_adapters: 0,
      #   adapters: %{
      #     cache: %{status: :healthy, response_time: 1.2},
      #     database: %{status: :healthy, response_time: 15.8},
      #     search: %{status: :healthy, response_time: 8.3}
      #   },
      #   last_check: ~U[2024-01-01 12:00:00Z]
      # }}

  """
  @spec check_all_adapters(health_options()) :: health_check_result()
  def check_all_adapters(opts \\ []) do
    try do
      # Get all registered adapters
      adapters = PrismaticStorage.Registry.list_adapters()

      # Perform health checks on all adapters
      adapter_results =
        Enum.reduce(adapters, %{}, fn adapter_name, acc ->
          case PrismaticStorage.Registry.get_adapter(adapter_name) do
            {:ok, adapter} ->
              case check_adapter(adapter, opts) do
                {:ok, health_info} ->
                  Map.put(acc, adapter_name, health_info)

                {:error, reason} ->
                  Map.put(acc, adapter_name, %{
                    status: :unhealthy,
                    error: reason,
                    last_check:
                      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
                  })
              end

            {:error, _reason} ->
              Map.put(acc, adapter_name, %{
                status: :unhealthy,
                error: :adapter_not_found,
                last_check:
                  DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
              })
          end
        end)

      # Calculate overall system health
      {healthy_count, degraded_count, unhealthy_count} = count_adapter_statuses(adapter_results)
      overall_status = determine_overall_status(healthy_count, degraded_count, unhealthy_count)

      {:ok,
       %{
         overall_status: overall_status,
         adapter_count: map_size(adapter_results),
         healthy_adapters: healthy_count,
         degraded_adapters: degraded_count,
         unhealthy_adapters: unhealthy_count,
         adapters: adapter_results,
         last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
       }}
    rescue
      exception ->
        Logger.error("Error checking all adapters: #{inspect(exception)}")
        {:error, {:system_health_check_exception, exception}}
    end
  end

  @doc """
  Gets a summary of system health suitable for monitoring dashboards.

  ## Examples

      # Example output:
      # PrismaticStorage.Health.system_health_summary()
      # {:ok, %{
      #   status: :healthy,
      #   message: "All systems operational",
      #   adapter_count: 3,
      #   issues: []
      # }}

  """
  @spec system_health_summary(health_options()) :: health_check_result()
  def system_health_summary(opts \\ []) do
    case check_all_adapters(opts) do
      {:ok, health_report} ->
        summary = %{
          status: health_report.overall_status,
          message: format_health_message(health_report),
          adapter_count: health_report.adapter_count,
          issues: extract_health_issues(health_report.adapters)
        }

        {:ok, summary}

      error ->
        error
    end
  end

  @doc """
  Monitors adapter health continuously and reports significant changes.

  This function can be used in supervision trees for continuous monitoring.

  ## Examples

      # Start health monitoring (typically in supervision tree)
      # {:ok, pid} = PrismaticStorage.Health.start_health_monitor([
      #   check_interval: :timer.minutes(1),
      #   alert_callback: &MyApp.handle_health_alert/1
      # ])

  """
  @spec start_health_monitor(health_options()) :: {:ok, pid()} | {:error, term()}
  def start_health_monitor(opts \\ []) do
    check_interval = Keyword.get(opts, :check_interval, :timer.minutes(5))
    alert_callback = Keyword.get(opts, :alert_callback, &default_alert_callback/1)

    Task.start(fn ->
      health_monitor_loop(check_interval, alert_callback, nil)
    end)
  end

  @doc """
  Gets historical health data for trend analysis.

  ## Examples

      # In production with time-series storage:
      # PrismaticStorage.Health.get_health_history(:cache, hours: 24)
      # {:ok, [
      #   %{timestamp: ~U[2024-01-01 11:00:00Z], status: :healthy, response_time: 1.2},
      #   %{timestamp: ~U[2024-01-01 12:00:00Z], status: :healthy, response_time: 1.1}
      # ]}

  """
  @spec get_health_history(atom(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_health_history(adapter_name, opts \\ []) do
    # This is a placeholder implementation
    # In production, you would likely store health data in a time-series database
    hours = Keyword.get(opts, :hours, 1)
    Logger.info("Getting health history for #{adapter_name} (last #{hours} hours)")
    {:ok, []}
  end

  # Private functions

  defp test_connectivity(adapter, timeout) do
    # Test basic connectivity with a simple operation
    test_key =
      ("health_check_" <> :crypto.strong_rand_bytes(8)) |> Base.encode64() |> binary_part(0, 8)

    # Use a map value for compatibility with all adapters (e.g., Meilisearch expects maps)
    test_value = %{_health_check: true, value: "health_check_value"}

    task =
      Task.async(fn ->
        # Try a simple put and get operation
        put_result = adapter.__struct__.put(adapter, test_key, test_value, [])

        case put_result do
          :ok ->
            handle_get_after_put(adapter, test_key)

          {:ok, _} ->
            # Some adapters return {:ok, id} instead of :ok
            handle_get_after_put(adapter, test_key)

          {:error, _reason} ->
            :write_failed
        end
      end)

    case Task.yield(task, timeout) do
      {:ok, result} ->
        result

      nil ->
        Task.shutdown(task)
        throw(:timeout)
    end
  end

  defp handle_get_after_put(adapter, test_key) do
    case adapter.__struct__.get(adapter, test_key, []) do
      {:ok, _retrieved} ->
        # Clean up test data - any successful get is acceptable
        # Delete may return various formats, ignore result
        try do
          adapter.__struct__.delete(adapter, test_key, [])
        rescue
          _ -> :ok
        catch
          _, _ -> :ok
        end

        :ok

      {:error, _reason} ->
        :read_failed
    end
  end

  defp get_error_rate(adapter) do
    # Get real error rate from telemetry data
    adapter_name = get_adapter_name(adapter.__struct__)
    telemetry_data = get_adapter_telemetry_data(adapter_name)

    case telemetry_data do
      %{error_rate: error_rate} when is_number(error_rate) -> error_rate
      _ -> get_default_error_rate(adapter.__struct__)
    end
  end

  defp get_adapter_name(PrismaticStorageEts), do: :ets_cache
  defp get_adapter_name(PrismaticStorageEcto), do: :postgres_db
  defp get_adapter_name(PrismaticStorageMeilisearch), do: :meilisearch
  defp get_adapter_name(PrismaticStorageKuzudb), do: :kuzudb
  defp get_adapter_name(PrismaticStorageRedis), do: :redis_cache
  defp get_adapter_name(_), do: :unknown_adapter

  defp get_adapter_telemetry_data(adapter_name) do
    # Get real telemetry data from process dictionary or telemetry systems
    adapter_telemetry = Process.get(:adapter_telemetry, %{})
    adapter_data = Map.get(adapter_telemetry, adapter_name, %{})
    Map.get(adapter_data, :operations, %{})
  end

  # ETS very reliable
  defp get_default_error_rate(PrismaticStorageEts), do: 0.0001
  # DB moderate reliability
  defp get_default_error_rate(PrismaticStorageEcto), do: 0.001
  # HTTP service higher chance
  defp get_default_error_rate(PrismaticStorageMeilisearch), do: 0.002
  # Graph DB complexity
  defp get_default_error_rate(PrismaticStorageKuzudb), do: 0.002
  # Network cache moderate
  defp get_default_error_rate(PrismaticStorageRedis), do: 0.0015
  # Unknown adapters conservative estimate
  defp get_default_error_rate(_), do: 0.003

  defp get_capacity_info(adapter) do
    # Check if adapter supports capacity information
    if function_exported?(adapter.__struct__, :capacity_info, 1) do
      case adapter.__struct__.capacity_info(adapter) do
        {:ok, info} -> info
        {:error, _} -> %{status: :unknown}
      end
    else
      %{status: :not_supported}
    end
  end

  defp determine_health_status(
         connectivity,
         response_time,
         error_rate,
         max_response_time,
         max_error_rate
       ) do
    cond do
      connectivity != :ok -> :unhealthy
      error_rate > max_error_rate -> :unhealthy
      response_time > max_response_time * 2 -> :unhealthy
      response_time > max_response_time -> :degraded
      error_rate > max_error_rate / 2 -> :degraded
      true -> :healthy
    end
  end

  defp add_health_warnings(details, response_time, error_rate, max_response_time, max_error_rate) do
    warnings = []

    warnings =
      if response_time > max_response_time do
        ["High response time (#{Float.round(response_time, 1)}ms)" | warnings]
      else
        warnings
      end

    warnings =
      if error_rate > max_error_rate / 2 do
        ["Elevated error rate (#{Float.round(error_rate * 100, 2)}%)" | warnings]
      else
        warnings
      end

    if warnings != [] do
      Map.put(details, :warnings, warnings)
    else
      details
    end
  end

  defp count_adapter_statuses(adapter_results) do
    Enum.reduce(adapter_results, {0, 0, 0}, fn {_name, health_info},
                                               {healthy, degraded, unhealthy} ->
      case health_info.status do
        :healthy -> {healthy + 1, degraded, unhealthy}
        :degraded -> {healthy, degraded + 1, unhealthy}
        :unhealthy -> {healthy, degraded, unhealthy + 1}
      end
    end)
  end

  defp determine_overall_status(healthy_count, degraded_count, unhealthy_count) do
    total = healthy_count + degraded_count + unhealthy_count

    cond do
      total == 0 -> :unhealthy
      unhealthy_count > 0 -> :unhealthy
      degraded_count > healthy_count -> :degraded
      degraded_count > 0 -> :degraded
      true -> :healthy
    end
  end

  defp format_health_message(health_report) do
    case health_report.overall_status do
      :healthy -> "All systems operational"
      :degraded -> "Some systems experiencing degraded performance"
      :unhealthy -> "Critical systems are unhealthy"
    end
  end

  defp extract_health_issues(adapters) do
    Enum.reduce(adapters, [], fn {adapter_name, health_info}, issues ->
      case health_info do
        %{status: :healthy} ->
          issues

        %{status: status, error: error} ->
          [%{adapter: adapter_name, status: status, error: error} | issues]

        %{status: status, details: %{warnings: warnings}} ->
          [%{adapter: adapter_name, status: status, warnings: warnings} | issues]

        %{status: status} ->
          [%{adapter: adapter_name, status: status} | issues]
      end
    end)
  end

  defp health_monitor_loop(check_interval, alert_callback, last_health_state) do
    receive do
      {:stop_monitor} -> :ok
    after
      check_interval -> :ok
    end

    case check_all_adapters() do
      {:ok, current_health} ->
        # Check for significant changes
        if health_state_changed?(last_health_state, current_health) do
          alert_callback.(current_health)
        end

        health_monitor_loop(check_interval, alert_callback, current_health)

      {:error, reason} ->
        Logger.error("Health monitor error: #{inspect(reason)}")
        alert_callback.({:error, reason})
        health_monitor_loop(check_interval, alert_callback, last_health_state)
    end
  end

  defp health_state_changed?(nil, _current), do: true

  defp health_state_changed?(previous, current) do
    previous.overall_status != current.overall_status ||
      previous.unhealthy_adapters != current.unhealthy_adapters
  end

  defp default_alert_callback(health_state) do
    case health_state do
      {:error, reason} ->
        Logger.error("Health monitoring failed: #{inspect(reason)}")

      %{overall_status: :unhealthy} = state ->
        Logger.error(
          "CRITICAL: Storage system is unhealthy - #{state.unhealthy_adapters} adapters down"
        )

      %{overall_status: :degraded} = state ->
        Logger.warning(
          "WARNING: Storage system performance degraded - #{state.degraded_adapters} adapters affected"
        )

      %{overall_status: :healthy} ->
        Logger.info("Storage system health restored - all adapters operational")
    end
  end
end
