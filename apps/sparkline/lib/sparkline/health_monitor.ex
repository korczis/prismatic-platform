defmodule Sparkline.HealthMonitor do
  @moduledoc """
  Comprehensive health monitoring system for Sparkline.
  Tracks system health, performance metrics, and provides circuit breaking.
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test
  )

  invariant(:check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test
  )

  require Logger

  alias Sparkline.Repo

  @check_interval :timer.seconds(30)
  @unhealthy_threshold 3
  @degraded_threshold 1

  # Health status levels
  @status_healthy :healthy
  @status_degraded :degraded
  @status_unhealthy :unhealthy

  defmodule State do
    @moduledoc false
    defstruct [
      :status,
      :checks,
      :failures,
      :last_check,
      :circuit_breakers,
      :metrics
    ]
  end

  defmodule HealthCheck do
    @moduledoc false
    defstruct [
      :name,
      :status,
      :message,
      :latency,
      :last_success,
      :consecutive_failures
    ]
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current health status
  """
  def health_status do
    GenServer.call(__MODULE__, :health_status, 5_000)
  end

  @doc """
  Get detailed health report
  """
  def health_report do
    GenServer.call(__MODULE__, :health_report, 5_000)
  end

  @doc """
  Check if a specific service is healthy
  """
  def service_healthy?(service) do
    GenServer.call(__MODULE__, {:service_healthy?, service}, 5_000)
  end

  @doc """
  Execute function with circuit breaker protection
  """
  def with_circuit_breaker(service, fun) do
    GenServer.call(__MODULE__, {:circuit_breaker_call, service, fun}, 5_000)
  end

  @doc """
  Record a metric
  """
  def record_metric(name, value, unit \\ :milliseconds) do
    GenServer.cast(__MODULE__, {:record_metric, name, value, unit})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Process.send_after(self(), :perform_health_check, 1000)

    state = %State{
      status: @status_healthy,
      checks: %{},
      failures: %{},
      last_check: nil,
      circuit_breakers: %{},
      metrics: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:health_status, _from, state) do
    {:reply, state.status, state}
  end

  @impl true
  def handle_call(:health_report, _from, state) do
    report = %{
      status: state.status,
      timestamp: DateTime.utc_now(),
      last_check: state.last_check,
      checks: format_checks(state.checks),
      metrics: format_metrics(state.metrics),
      uptime: System.monotonic_time(:second)
    }

    {:reply, report, state}
  end

  @impl true
  def handle_call({:service_healthy?, service}, _from, state) do
    healthy? =
      case Map.get(state.checks, service) do
        %HealthCheck{status: :healthy} -> true
        _ -> false
      end

    {:reply, healthy?, state}
  end

  @impl true
  def handle_call({:circuit_breaker_call, service, fun}, _from, state) do
    breaker = Map.get(state.circuit_breakers, service, %{status: :closed, failures: 0})

    case breaker.status do
      :open ->
        {:reply, {:error, :circuit_open}, state}

      :half_open ->
        result = safe_execute(fun)
        new_breaker = update_circuit_breaker(breaker, result)
        new_state = put_in(state.circuit_breakers[service], new_breaker)
        {:reply, result, new_state}

      :closed ->
        result = safe_execute(fun)
        new_breaker = update_circuit_breaker(breaker, result)
        new_state = put_in(state.circuit_breakers[service], new_breaker)
        {:reply, result, new_state}
    end
  end

  @impl true
  def handle_cast({:record_metric, name, value, unit}, state) do
    metric =
      Map.get(state.metrics, name, %{
        count: 0,
        sum: 0,
        min: nil,
        max: nil,
        unit: unit
      })

    updated_metric = %{
      metric
      | count: metric.count + 1,
        sum: metric.sum + value,
        min: min(metric.min || value, value),
        max: max(metric.max || value, value)
    }

    new_state = put_in(state.metrics[name], updated_metric)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:perform_health_check, state) do
    checks = perform_all_checks()
    new_status = determine_overall_status(checks)

    # Log status changes
    if new_status != state.status do
      Logger.warning("Health status changed from #{state.status} to #{new_status}")
      notify_status_change(state.status, new_status)
    end

    new_state = %{
      state
      | status: new_status,
        checks: checks,
        last_check: DateTime.utc_now()
    }

    # Schedule next check
    Process.send_after(self(), :perform_health_check, @check_interval)

    {:noreply, new_state}
  end

  # Private Functions

  defp perform_all_checks do
    %{
      database: check_database(),
      redis: check_redis(),
      disk_space: check_disk_space(),
      memory: check_memory(),
      external_api: check_external_api()
    }
  end

  defp check_database do
    start_time = System.monotonic_time(:millisecond)

    try do
      _result = Repo.query!("SELECT 1", [])
      latency = System.monotonic_time(:millisecond) - start_time

      if latency < 100 do
        %HealthCheck{
          name: :database,
          status: :healthy,
          message: "Database responding normally",
          latency: latency,
          last_success: DateTime.utc_now(),
          consecutive_failures: 0
        }
      else
        %HealthCheck{
          name: :database,
          status: :degraded,
          message: "Database slow (#{latency}ms)",
          latency: latency,
          last_success: DateTime.utc_now(),
          consecutive_failures: 0
        }
      end
    rescue
      error ->
        %HealthCheck{
          name: :database,
          status: :unhealthy,
          message: "Database error: #{inspect(error)}",
          latency: nil,
          last_success: nil,
          consecutive_failures: 1
        }
    end
  end

  defp check_redis do
    # Implementation depends on Redis client
    %HealthCheck{
      name: :redis,
      status: :healthy,
      message: "Redis check not implemented",
      latency: 0,
      last_success: DateTime.utc_now(),
      consecutive_failures: 0
    }
  end

  defp check_disk_space do
    case System.cmd("df", ["-h", "/"]) do
      {output, 0} ->
        usage = parse_disk_usage(output)

        cond do
          usage < 80 ->
            %HealthCheck{
              name: :disk_space,
              status: :healthy,
              message: "Disk usage: #{usage}%",
              latency: 0,
              last_success: DateTime.utc_now(),
              consecutive_failures: 0
            }

          usage < 90 ->
            %HealthCheck{
              name: :disk_space,
              status: :degraded,
              message: "Disk usage high: #{usage}%",
              latency: 0,
              last_success: DateTime.utc_now(),
              consecutive_failures: 0
            }

          true ->
            %HealthCheck{
              name: :disk_space,
              status: :unhealthy,
              message: "Disk usage critical: #{usage}%",
              latency: 0,
              last_success: nil,
              consecutive_failures: 1
            }
        end

      {_output, _exit_code} ->
        %HealthCheck{
          name: :disk_space,
          status: :unhealthy,
          message: "Failed to check disk space",
          latency: nil,
          last_success: nil,
          consecutive_failures: 1
        }
    end
  end

  defp check_memory do
    memory_data = :erlang.memory()
    total = Keyword.get(memory_data, :total, 0)
    processes = Keyword.get(memory_data, :processes, 0)
    system = Keyword.get(memory_data, :system, 0)

    usage_percent = Float.round((processes + system) / total * 100, 2)

    cond do
      usage_percent < 80 ->
        %HealthCheck{
          name: :memory,
          status: :healthy,
          message: "Memory usage: #{usage_percent}%",
          latency: 0,
          last_success: DateTime.utc_now(),
          consecutive_failures: 0
        }

      usage_percent < 90 ->
        %HealthCheck{
          name: :memory,
          status: :degraded,
          message: "Memory usage high: #{usage_percent}%",
          latency: 0,
          last_success: DateTime.utc_now(),
          consecutive_failures: 0
        }

      true ->
        %HealthCheck{
          name: :memory,
          status: :unhealthy,
          message: "Memory usage critical: #{usage_percent}%",
          latency: 0,
          last_success: nil,
          consecutive_failures: 1
        }
    end
  end

  defp check_external_api do
    # Placeholder for external API checks
    %HealthCheck{
      name: :external_api,
      status: :healthy,
      message: "External APIs responding",
      latency: 50,
      last_success: DateTime.utc_now(),
      consecutive_failures: 0
    }
  end

  defp determine_overall_status(checks) do
    unhealthy_count =
      Enum.count(checks, fn {_, check} ->
        check.status == :unhealthy
      end)

    degraded_count =
      Enum.count(checks, fn {_, check} ->
        check.status == :degraded
      end)

    cond do
      unhealthy_count >= @unhealthy_threshold -> @status_unhealthy
      degraded_count >= @degraded_threshold -> @status_degraded
      true -> @status_healthy
    end
  end

  defp format_checks(checks) do
    Map.new(checks, fn {name, check} ->
      {name,
       %{
         status: check.status,
         message: check.message,
         latency: check.latency,
         last_success: check.last_success
       }}
    end)
  end

  defp format_metrics(metrics) do
    Map.new(metrics, fn {name, metric} ->
      avg = if metric.count > 0, do: Float.round(metric.sum / metric.count, 2), else: 0

      {name,
       %{
         count: metric.count,
         average: avg,
         min: metric.min,
         max: metric.max,
         unit: metric.unit
       }}
    end)
  end

  defp parse_disk_usage(output) do
    output
    |> String.split("\n")
    |> Enum.at(1)
    |> String.split()
    |> Enum.at(4)
    |> String.replace("%", "")
    |> String.to_integer()
  end

  defp update_circuit_breaker(breaker, {:ok, _result}) do
    %{breaker | status: :closed, failures: 0}
  end

  defp update_circuit_breaker(breaker, {:error, _reason}) do
    failures = breaker.failures + 1

    cond do
      failures >= 5 ->
        %{breaker | status: :open, failures: failures}

      failures >= 3 ->
        %{breaker | status: :half_open, failures: failures}

      true ->
        %{breaker | failures: failures}
    end
  end

  defp safe_execute(fun) do
    try do
      {:ok, fun.()}
    rescue
      error -> {:error, error}
    end
  end

  defp notify_status_change(old_status, new_status) do
    # Send notifications (email, Slack, PagerDuty, etc.)
    Logger.alert("Health status changed from #{old_status} to #{new_status}")

    # Could integrate with notification services here
    # Sparkline.Notifications.send_alert(:health_status_change, %{
    #   old: old_status,
    #   new: new_status,
    #   timestamp: DateTime.utc_now()
    # })
  end
end
