defmodule AppAiDrift.Monitoring.HealthCheck do
  @moduledoc """
  Health check endpoints for production monitoring.

  Provides comprehensive health status for:
  - Database connectivity
  - GenServer processes
  - Memory usage
  - Queue depths
  - Detection performance
  """

  alias AppAiDrift.{Repo, Detection.DriftDetector, Ingestion.EventProcessor}

  @type health_status :: :healthy | :degraded | :critical
  @type component_status :: %{
          name: String.t(),
          status: health_status(),
          details: map()
        }

  @doc """
  Performs comprehensive health check of all AI Drift components.
  """
  @spec check() :: {:ok, map()} | {:error, term()}
  def check do
    components = [
      check_database(),
      check_event_processor(),
      check_drift_detector(),
      check_memory(),
      check_queue_depth()
    ]

    overall_status = determine_overall_status(components)

    {:ok,
     %{
       status: overall_status,
       timestamp: DateTime.utc_now(),
       components: components,
       metrics: collect_metrics()
     }}
  end

  @doc """
  Lightweight liveness probe for Kubernetes/container orchestration.
  """
  @spec liveness() :: :ok | {:error, :unhealthy}
  def liveness do
    case Repo.query("SELECT 1") do
      {:ok, _} -> :ok
      _ -> {:error, :unhealthy}
    end
  end

  @doc """
  Readiness probe to determine if service can accept traffic.
  """
  @spec readiness() :: :ok | {:error, :not_ready}
  def readiness do
    with :ok <- check_database_ready(),
         :ok <- check_genservers_ready(),
         :ok <- check_memory_available() do
      :ok
    else
      _ -> {:error, :not_ready}
    end
  end

  # Private functions

  defp check_database do
    start_time = System.monotonic_time()

    status =
      case Repo.query(
             "SELECT COUNT(*) FROM ai_drift_events WHERE inserted_at > NOW() - INTERVAL '1 minute'"
           ) do
        {:ok, %{rows: [[_count]]}} ->
          latency =
            System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

          if latency < 100 do
            :healthy
          else
            :degraded
          end

        _ ->
          :critical
      end

    %{
      name: "database",
      status: status,
      details: %{
        pool_size: get_pool_size(),
        connection_latency:
          System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)
      }
    }
  end

  defp check_event_processor do
    case GenServer.call(EventProcessor, :get_stats, 5000) do
      {:ok, stats} ->
        status = if stats.queue_size < 1000, do: :healthy, else: :degraded

        %{
          name: "event_processor",
          status: status,
          details: stats
        }

      _ ->
        %{
          name: "event_processor",
          status: :critical,
          details: %{error: "timeout"}
        }
    end
  rescue
    _ ->
      %{
        name: "event_processor",
        status: :critical,
        details: %{error: "process_not_running"}
      }
  end

  defp check_drift_detector do
    case GenServer.call(DriftDetector, :get_status, 5000) do
      {:ok, status} ->
        %{
          name: "drift_detector",
          status: :healthy,
          details: status
        }

      _ ->
        %{
          name: "drift_detector",
          status: :critical,
          details: %{error: "timeout"}
        }
    end
  rescue
    _ ->
      %{
        name: "drift_detector",
        status: :critical,
        details: %{error: "process_not_running"}
      }
  end

  defp check_memory do
    memory = :erlang.memory()
    total_mb = div(memory[:total], 1_048_576)
    # 4GB limit
    limit_mb = 4096

    status =
      cond do
        total_mb < limit_mb * 0.7 -> :healthy
        total_mb < limit_mb * 0.9 -> :degraded
        true -> :critical
      end

    %{
      name: "memory",
      status: status,
      details: %{
        total_mb: total_mb,
        limit_mb: limit_mb,
        percentage: Float.round(total_mb / limit_mb * 100, 1)
      }
    }
  end

  defp check_queue_depth do
    # Check message queue depths for all GenServers
    processes = [
      {EventProcessor, "event_processor"},
      {DriftDetector, "drift_detector"}
    ]

    max_depth =
      Enum.reduce(processes, 0, fn {process, _name}, acc ->
        case Process.whereis(process) do
          nil ->
            acc

          pid ->
            {:message_queue_len, len} = Process.info(pid, :message_queue_len)
            max(len, acc)
        end
      end)

    status =
      cond do
        max_depth < 100 -> :healthy
        max_depth < 1000 -> :degraded
        true -> :critical
      end

    %{
      name: "queue_depth",
      status: status,
      details: %{
        max_queue_depth: max_depth
      }
    }
  end

  defp determine_overall_status(components) do
    statuses = Enum.map(components, & &1.status)

    cond do
      :critical in statuses -> :critical
      :degraded in statuses -> :degraded
      true -> :healthy
    end
  end

  defp collect_metrics do
    %{
      events_per_second: calculate_events_per_second(),
      detection_latency_ms: get_detection_latency(),
      active_tenants: count_active_tenants()
    }
  end

  defp calculate_events_per_second do
    case Repo.query(
           "SELECT COUNT(*) FROM ai_drift_events WHERE inserted_at > NOW() - INTERVAL '10 seconds'"
         ) do
      {:ok, %{rows: [[count]]}} -> count / 10
      _ -> 0
    end
  end

  defp get_detection_latency do
    # Get average detection latency from last 100 detections
    case Repo.query("""
           SELECT AVG(EXTRACT(EPOCH FROM (updated_at - inserted_at)) * 1000) as latency_ms
           FROM ai_drift_detections
           WHERE inserted_at > NOW() - INTERVAL '1 hour'
           LIMIT 100
         """) do
      {:ok, %{rows: [[latency]]}} when not is_nil(latency) ->
        Float.round(latency, 2)

      _ ->
        0.0
    end
  end

  defp count_active_tenants do
    case Repo.query("""
           SELECT COUNT(DISTINCT tenant_id)
           FROM ai_drift_events
           WHERE inserted_at > NOW() - INTERVAL '1 hour'
         """) do
      {:ok, %{rows: [[count]]}} -> count
      _ -> 0
    end
  end

  defp get_pool_size do
    # Get current pool size from Repo config
    case Repo.config() do
      config when is_list(config) ->
        Keyword.get(config, :pool_size, 10)

      _ ->
        10
    end
  end

  defp check_database_ready do
    case Repo.query("SELECT 1") do
      {:ok, _} -> :ok
      _ -> {:error, :database_not_ready}
    end
  end

  defp check_genservers_ready do
    required_processes = [EventProcessor, DriftDetector]

    all_running? =
      Enum.all?(required_processes, fn process ->
        Process.whereis(process) != nil
      end)

    if all_running?, do: :ok, else: {:error, :genservers_not_ready}
  end

  defp check_memory_available do
    memory = :erlang.memory()
    total_mb = div(memory[:total], 1_048_576)

    # 90% of 4GB
    if total_mb < 3686, do: :ok, else: {:error, :memory_exhausted}
  end
end
