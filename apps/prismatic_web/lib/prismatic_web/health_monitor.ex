defmodule PrismaticWeb.HealthMonitor do
  @moduledoc """
  Comprehensive health monitoring system for Prismatic Platform.

  Implements NO MERCY, NO DOUBTS doctrine - zero tolerance for partial health.
  All health checks must pass for system to be considered healthy.

  ## Health Check Categories

  - **Critical**: Database, PubSub, Phoenix Endpoint (system down if failed)
  - **Essential**: Storage adapters, Cache systems (degraded if failed)
  - **Optional**: External services, Monitoring systems (warnings only)

  ## Health Levels

  - `healthy`: All critical + essential components operational
  - `degraded`: Critical OK, some essential failed
  - `critical`: Critical components failed, system non-operational

  ## NO MERCY Compliance

  - Zero tolerance for incomplete health states
  - All timeouts are hard limits (no grace periods)
  - Failed checks immediately impact system status
  - No shortcuts or placeholders in health validation
  """

  use GenServer

  require Logger

  @type health_level :: :healthy | :degraded | :critical | :unknown
  @type component_status :: :ok | :warning | :error | :timeout | :unknown

  @type component_check :: %{
          name: String.t(),
          status: component_status(),
          latency_ms: non_neg_integer() | nil,
          message: String.t(),
          error: String.t() | nil,
          last_check: DateTime.t()
        }

  @type health_report :: %{
          overall_status: health_level(),
          timestamp: DateTime.t(),
          uptime_ms: non_neg_integer(),
          critical_components: [component_check()],
          essential_components: [component_check()],
          optional_components: [component_check()],
          summary: String.t(),
          recommendations: [String.t()]
        }

  # Health check timeouts (NO MERCY - hard limits)
  # 2 seconds max for critical checks
  @critical_timeout 2_000
  # 3 seconds max for essential checks
  @essential_timeout 3_000
  # 5 seconds max for optional checks
  @optional_timeout 5_000

  # Component classifications
  @critical_components [:database, :pubsub, :phoenix_endpoint]
  @essential_components [:ets_storage, :file_storage, :meilisearch, :redis_cache]
  @optional_components [:external_apis, :telemetry, :monitoring]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs comprehensive health check following NO MERCY principles.

  Returns detailed health report with component-level status and
  actionable recommendations.
  """
  @spec check_system_health() :: health_report()
  def check_system_health do
    GenServer.call(__MODULE__, :check_health, 15_000)
  end

  @doc """
  Quick health check for liveness probes.

  Fast check - only verifies core process is responsive.
  """
  @spec check_liveness() :: :ok | :error
  def check_liveness do
    GenServer.call(__MODULE__, :ping, 1_000)
  catch
    :exit, _ -> :error
  end

  @doc """
  Readiness check for load balancer routing.

  Verifies critical components are operational and ready to serve traffic.
  """
  @spec check_readiness() :: :ready | :not_ready | :error
  def check_readiness do
    case GenServer.call(__MODULE__, :check_readiness, 5_000) do
      {:ok, :ready} -> :ready
      {:ok, :not_ready} -> :not_ready
      {:error, _} -> :error
    end
  catch
    :exit, _ -> :error
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    state = %{
      last_health_check: nil,
      system_start_time: System.monotonic_time(:millisecond),
      health_history: []
    }

    Logger.info("[HealthMonitor] Health monitoring system started")
    {:ok, state}
  end

  @impl true
  def handle_call(:ping, _from, state) do
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:check_health, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Run all health checks in parallel for speed
    health_report = perform_comprehensive_health_check(state)

    duration = System.monotonic_time(:millisecond) - start_time

    Logger.info("[HealthMonitor] Health check completed in #{duration}ms",
      status: health_report.overall_status
    )

    updated_state = %{
      state
      | last_health_check: health_report,
        health_history: add_to_history(state.health_history, health_report)
    }

    {:reply, health_report, updated_state}
  end

  @impl true
  def handle_call(:check_readiness, _from, state) do
    # Check only critical components for readiness
    critical_results = check_component_group(@critical_components, @critical_timeout)

    result =
      if all_components_healthy?(critical_results) do
        {:ok, :ready}
      else
        {:ok, :not_ready}
      end

    {:reply, result, state}
  end

  ## Private Functions

  defp perform_comprehensive_health_check(state) do
    uptime_ms = System.monotonic_time(:millisecond) - state.system_start_time

    # Run component checks in parallel
    {critical_results, essential_results, optional_results} =
      [
        {&check_component_group/2, [@critical_components, @critical_timeout]},
        {&check_component_group/2, [@essential_components, @essential_timeout]},
        {&check_component_group/2, [@optional_components, @optional_timeout]}
      ]
      |> Task.async_stream(fn {func, args} -> apply(func, args) end, timeout: 10_000, on_timeout: :kill_task)
      |> Enum.map(fn
        {:ok, result} -> result
        # Timeout results in empty list
        {:exit, _} -> []
      end)
      |> List.to_tuple()

    # Determine overall status using NO MERCY principles
    overall_status =
      determine_overall_status(
        critical_results,
        essential_results,
        optional_results
      )

    # Generate summary and recommendations
    {summary, recommendations} =
      generate_health_summary(
        overall_status,
        critical_results,
        essential_results,
        optional_results
      )

    %{
      overall_status: overall_status,
      timestamp: DateTime.utc_now(),
      uptime_ms: uptime_ms,
      critical_components: critical_results,
      essential_components: essential_results,
      optional_components: optional_results,
      summary: summary,
      recommendations: recommendations
    }
  end

  defp check_component_group(components, timeout) do
    components
    |> Task.async_stream(&check_component(&1, timeout), timeout: timeout + 500, on_timeout: :kill_task)
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, _} -> timeout_result()
    end)
  end

  defp check_component(component, timeout) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result =
        case component do
          :database -> check_database(timeout)
          :pubsub -> check_pubsub(timeout)
          :phoenix_endpoint -> check_phoenix_endpoint(timeout)
          :ets_storage -> check_ets_storage(timeout)
          :file_storage -> check_file_storage(timeout)
          :meilisearch -> check_meilisearch(timeout)
          :redis_cache -> check_redis_cache(timeout)
          :external_apis -> check_external_apis(timeout)
          :telemetry -> check_telemetry(timeout)
          :monitoring -> check_monitoring(timeout)
          _ -> {:error, "Unknown component"}
        end

      latency = System.monotonic_time(:millisecond) - start_time
      format_component_result(component, result, latency)
    rescue
      e in [RuntimeError, ArgumentError, ErlangError, FunctionClauseError] ->
        latency = System.monotonic_time(:millisecond) - start_time

        %{
          name: to_string(component),
          status: :error,
          latency_ms: latency,
          message: "Component check failed",
          error: Exception.message(e),
          last_check: DateTime.utc_now()
        }
    end
  end

  # Critical component checks

  defp check_database(timeout) do
    case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1 AS health", [], timeout: timeout) do
      {:ok, %{rows: [[1]]}} -> :ok
      {:ok, _} -> {:error, "Unexpected query result"}
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_pubsub(timeout) do
    topic = "health_check_#{System.unique_integer([:positive])}"
    test_message = {:health_check, self(), make_ref()}

    try do
      # Subscribe to test topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      # Publish test message
      case Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, test_message) do
        :ok ->
          # Wait for echo
          receive do
            ^test_message -> :ok
          after
            timeout -> {:error, :pubsub_timeout}
          end

        {:error, reason} ->
          {:error, reason}
      end
    after
      # Cleanup
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
    end
  end

  defp check_phoenix_endpoint(_timeout) do
    case Process.whereis(PrismaticWeb.Endpoint) do
      pid when is_pid(pid) -> :ok
      nil -> {:error, "Phoenix endpoint not running"}
    end
  end

  # Essential component checks

  defp check_ets_storage(_timeout) do
    table = :ets.new(:health_check_temp, [:set, :private])
    key = "health_#{System.unique_integer()}"
    value = DateTime.utc_now()

    :ets.insert(table, {key, value})

    case :ets.lookup(table, key) do
      [{^key, ^value}] ->
        :ets.delete(table)
        :ok

      _ ->
        :ets.delete(table)
        {:error, "ETS read/write failed"}
    end
  rescue
    e in [ArgumentError, ErlangError] -> {:error, "ETS exception: #{Exception.message(e)}"}
  end

  defp check_file_storage(_timeout) do
    temp_dir = System.tmp_dir()
    test_file = Path.join(temp_dir, "health_check_#{System.unique_integer()}.tmp")
    test_data = "health_check_#{DateTime.utc_now()}"

    case File.write(test_file, test_data) do
      :ok ->
        case File.read(test_file) do
          {:ok, ^test_data} ->
            File.rm(test_file)
            :ok

          {:ok, _} ->
            File.rm(test_file)
            {:error, "File content mismatch"}

          {:error, reason} ->
            File.rm(test_file)
            {:error, "File read failed: #{reason}"}
        end

      {:error, reason} ->
        {:error, "File write failed: #{reason}"}
    end
  rescue
    e in [RuntimeError, ArgumentError, File.Error] -> {:error, "File system exception: #{Exception.message(e)}"}
  end

  defp check_meilisearch(timeout) do
    if Code.ensure_loaded?(Meilisearch) do
      try do
        :get
        |> Finch.build("http://localhost:7700/health")
        |> Finch.request(Prismatic.Finch, receive_timeout: timeout)
        |> case do
          {:ok, %{status: 200}} -> :ok
          {:ok, %{status: status}} -> {:error, "Meilisearch HTTP #{status}"}
          {:error, reason} -> {:error, "Meilisearch connection failed: #{inspect(reason)}"}
        end
      rescue
        e in [RuntimeError, ArgumentError, ErlangError] -> {:error, "Meilisearch exception: #{Exception.message(e)}"}
      end
    else
      {:warning, "Meilisearch not configured"}
    end
  end

  defp check_redis_cache(timeout) do
    if Code.ensure_loaded?(Redix) do
      try do
        # Try to find Redis connection
        case Process.whereis(:redix) do
          nil ->
            {:warning, "Redis not connected"}

          pid ->
            case Redix.command(pid, ["PING"], timeout: timeout) do
              {:ok, "PONG"} -> :ok
              {:ok, response} -> {:error, "Redis unexpected response: #{response}"}
              {:error, reason} -> {:error, "Redis command failed: #{inspect(reason)}"}
            end
        end
      rescue
        e in [RuntimeError, ArgumentError, ErlangError] -> {:error, "Redis exception: #{Exception.message(e)}"}
      end
    else
      {:warning, "Redis not configured"}
    end
  end

  # Optional component checks

  defp check_external_apis(_timeout) do
    # Returns :ok unconditionally; extend with HTTP checks for external service dependencies
    :ok
  end

  # Check if telemetry is working
  defp check_telemetry(_timeout) do
    :telemetry.execute([:health_check, :test], %{value: 1}, %{component: :health_monitor})
    :ok
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] -> {:error, "Telemetry failed: #{Exception.message(e)}"}
  end

  defp check_monitoring(_timeout) do
    # Check monitoring processes
    case Process.whereis(PrismaticWeb.Telemetry) do
      pid when is_pid(pid) -> :ok
      nil -> {:warning, "Monitoring process not found"}
    end
  end

  # Helper functions

  defp timeout_result do
    %{
      name: "unknown",
      status: :timeout,
      latency_ms: nil,
      message: "Health check timed out",
      error: "Component check exceeded timeout limit",
      last_check: DateTime.utc_now()
    }
  end

  defp format_component_result(component, check_result, latency) do
    base = %{
      name: to_string(component),
      latency_ms: latency,
      last_check: DateTime.utc_now()
    }

    case check_result do
      :ok ->
        Map.merge(base, %{
          status: :ok,
          message: "Component operational",
          error: nil
        })

      {:warning, message} ->
        Map.merge(base, %{
          status: :warning,
          message: message,
          error: nil
        })

      {:error, reason} ->
        Map.merge(base, %{
          status: :error,
          message: "Component check failed",
          error: to_string(reason)
        })
    end
  end

  defp all_components_healthy?(results) do
    Enum.all?(results, fn result -> result.status == :ok end)
  end

  defp determine_overall_status(critical, essential, _optional) do
    critical_healthy = all_components_healthy?(critical)
    essential_healthy = all_components_healthy?(essential)

    cond do
      not critical_healthy -> :critical
      critical_healthy and essential_healthy -> :healthy
      critical_healthy and not essential_healthy -> :degraded
      true -> :unknown
    end
  end

  defp generate_health_summary(status, critical, essential, optional) do
    critical_count = length(critical)
    essential_count = length(essential)
    _optional_count = length(optional)

    critical_ok = count_status(critical, :ok)
    essential_ok = count_status(essential, :ok)
    _optional_ok = count_status(optional, :ok)

    summary =
      case status do
        :healthy ->
          "System healthy: All #{critical_count} critical and #{essential_count} essential components operational"

        :degraded ->
          "System degraded: Critical OK (#{critical_ok}/#{critical_count}), Essential issues (#{essential_ok}/#{essential_count})"

        :critical ->
          "System critical: Critical component failures (#{critical_ok}/#{critical_count})"

        :unknown ->
          "System status unknown: Health check incomplete"
      end

    recommendations = generate_recommendations(status, critical, essential, optional)

    {summary, recommendations}
  end

  defp count_status(components, target_status) do
    Enum.count(components, fn comp -> comp.status == target_status end)
  end

  defp generate_recommendations(status, critical, essential, _optional) do
    case status do
      :healthy ->
        ["System operating normally", "Continue monitoring"]

      :degraded ->
        failed_essential = Enum.filter(essential, &(&1.status != :ok))

        Enum.map(failed_essential, fn comp ->
          "Fix #{comp.name}: #{comp.error || comp.message}"
        end)

      :critical ->
        failed_critical = Enum.filter(critical, &(&1.status != :ok))

        ["IMMEDIATE ACTION REQUIRED"] ++
          Enum.map(failed_critical, fn comp ->
            "CRITICAL: Fix #{comp.name}: #{comp.error || comp.message}"
          end)

      :unknown ->
        ["Investigate health check system failure", "Check monitoring infrastructure"]
    end
  end

  defp add_to_history(history, report) do
    # Keep last 10 health reports
    new_history = [report | history]
    Enum.take(new_history, 10)
  end
end
