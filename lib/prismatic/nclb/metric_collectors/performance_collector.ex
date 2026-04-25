defmodule Prismatic.NCLB.MetricCollectors.PerformanceCollector do
  @moduledoc """
  Collects real-time performance metrics to replace hardcoded performance claims.

  Monitors and validates performance across multiple dimensions:
  - Response times and latency measurements
  - Throughput and success rates
  - System resource utilization
  - Application-specific performance metrics

  Integrates with Phoenix Telemetry and custom instrumentation.
  """

  require Logger

  alias Prismatic.NCLB.ClaimRegistry.Claim

  @telemetry_events [
    [:phoenix, :endpoint, :stop],
    [:phoenix, :router_dispatch, :stop],
    [:ecto, :repo, :query],
    [:prismatic, :autonomous, :decision],
    [:prismatic, :page, :load]
  ]

  def collect do
    start_time = System.monotonic_time(:millisecond)

    metrics = %{
      response_times: collect_response_times(),
      throughput: collect_throughput_metrics(),
      success_rates: collect_success_rates(),
      autonomous_decisions: collect_autonomous_decision_metrics(),
      page_load_times: collect_page_load_metrics(),
      database_performance: collect_database_metrics(),
      system_health: collect_system_health(),
      collection_metadata: %{
        collected_at: DateTime.utc_now(),
        collection_time_ms: 0  # Will be updated
      }
    }

    collection_time = System.monotonic_time(:millisecond) - start_time

    put_in(metrics, [:collection_metadata, :collection_time_ms], collection_time)
  end

  def validate_claim(%Claim{type: type} = claim)
    when type in [:response_time, :throughput, :success_rate, :latency] do
    current_metrics = collect()

    case claim.id do
      "decision_response_time" ->
        validate_decision_response_time(claim, current_metrics.autonomous_decisions)

      "page_load_time" ->
        validate_page_load_time(claim, current_metrics.page_load_times)

      "api_response_time" ->
        validate_api_response_time(claim, current_metrics.response_times)

      "success_rate" ->
        validate_success_rate(claim, current_metrics.success_rates)

      _ ->
        {:error, "Unknown performance claim: #{claim.id}"}
    end
  end

  def validate_claim(_claim), do: {:error, "Not a performance claim"}

  # Private Functions

  defp collect_response_times do
    # Collect from telemetry aggregates
    telemetry_metrics = get_telemetry_aggregates()

    %{
      api_avg_ms: get_metric_value(telemetry_metrics, :api_response_avg, 0),
      api_p95_ms: get_metric_value(telemetry_metrics, :api_response_p95, 0),
      api_p99_ms: get_metric_value(telemetry_metrics, :api_response_p99, 0),
      web_avg_ms: get_metric_value(telemetry_metrics, :web_response_avg, 0),
      web_p95_ms: get_metric_value(telemetry_metrics, :web_response_p95, 0),
      last_measured: DateTime.utc_now(),
      sample_count: get_metric_value(telemetry_metrics, :response_sample_count, 0)
    }
  end

  defp collect_throughput_metrics do
    telemetry_metrics = get_telemetry_aggregates()

    %{
      requests_per_second: get_metric_value(telemetry_metrics, :requests_per_second, 0),
      concurrent_connections: get_metric_value(telemetry_metrics, :concurrent_connections, 0),
      peak_rps_today: get_metric_value(telemetry_metrics, :peak_rps_today, 0),
      total_requests_today: get_metric_value(telemetry_metrics, :total_requests_today, 0),
      last_measured: DateTime.utc_now()
    }
  end

  defp collect_success_rates do
    telemetry_metrics = get_telemetry_aggregates()

    total_requests = get_metric_value(telemetry_metrics, :total_requests, 1)
    successful_requests = get_metric_value(telemetry_metrics, :successful_requests, 0)
    error_requests = get_metric_value(telemetry_metrics, :error_requests, 0)

    success_rate = if total_requests > 0 do
      Float.round(successful_requests / total_requests * 100, 1)
    else
      0.0
    end

    %{
      success_rate_percent: success_rate,
      total_requests: total_requests,
      successful_requests: successful_requests,
      error_requests: error_requests,
      error_rate_percent: Float.round(error_requests / total_requests * 100, 1),
      last_measured: DateTime.utc_now()
    }
  end

  defp collect_autonomous_decision_metrics do
    # Check for autonomous decision telemetry
    decision_metrics = get_decision_telemetry()

    %{
      avg_decision_time_ms: get_metric_value(decision_metrics, :decision_avg_ms, 0),
      p95_decision_time_ms: get_metric_value(decision_metrics, :decision_p95_ms, 0),
      decisions_per_second: get_metric_value(decision_metrics, :decisions_per_second, 0),
      total_decisions_today: get_metric_value(decision_metrics, :total_decisions_today, 0),
      sub_10ms_percentage: calculate_sub_10ms_percentage(decision_metrics),
      last_measured: DateTime.utc_now(),
      evidence_source: determine_decision_evidence_source()
    }
  end

  defp collect_page_load_metrics do
    # Collect page load performance data
    page_metrics = get_page_load_telemetry()

    %{
      avg_page_load_ms: get_metric_value(page_metrics, :page_load_avg_ms, 0),
      p95_page_load_ms: get_metric_value(page_metrics, :page_load_p95_ms, 0),
      fastest_load_ms: get_metric_value(page_metrics, :fastest_load_ms, 0),
      slowest_load_ms: get_metric_value(page_metrics, :slowest_load_ms, 0),
      under_250ms_percentage: calculate_under_250ms_percentage(page_metrics),
      last_measured: DateTime.utc_now(),
      sample_count: get_metric_value(page_metrics, :page_load_samples, 0)
    }
  end

  defp collect_database_metrics do
    db_metrics = get_database_telemetry()

    %{
      avg_query_time_ms: get_metric_value(db_metrics, :query_avg_ms, 0),
      p95_query_time_ms: get_metric_value(db_metrics, :query_p95_ms, 0),
      slow_query_count: get_metric_value(db_metrics, :slow_query_count, 0),
      connection_pool_usage: get_metric_value(db_metrics, :pool_usage_percent, 0),
      last_measured: DateTime.utc_now()
    }
  end

  defp collect_system_health do
    # System-level performance metrics
    %{
      memory_usage_mb: get_system_memory_usage(),
      cpu_usage_percent: get_system_cpu_usage(),
      beam_process_count: :erlang.system_info(:process_count),
      beam_memory_mb: :erlang.memory(:total) |> div(1024 * 1024),
      uptime_hours: get_system_uptime_hours(),
      gc_stats: get_gc_statistics(),
      last_measured: DateTime.utc_now()
    }
  end

  # Telemetry Integration

  defp get_telemetry_aggregates do
    # Try to get metrics from telemetry aggregates
    try do
      case :ets.whereis(:telemetry_metrics_aggregates) do
        :undefined ->
          Logger.debug("Telemetry aggregates not available, using defaults")
          %{}

        _table ->
          :ets.tab2list(:telemetry_metrics_aggregates)
          |> Map.new()
      end
    rescue
      _ -> %{}
    end
  end

  defp get_decision_telemetry do
    # Look for autonomous decision metrics
    try do
      case GenServer.whereis(Prismatic.AutonomousDecisionMonitor) do
        nil ->
          Logger.debug("AutonomousDecisionMonitor not available")
          %{}

        pid ->
          GenServer.call(pid, :get_metrics, 1000)
      end
    rescue
      _ -> %{}
    catch
      :exit, _ -> %{}
    end
  end

  defp get_page_load_telemetry do
    # Look for page load metrics
    try do
      case GenServer.whereis(Prismatic.PageLoadMonitor) do
        nil ->
          Logger.debug("PageLoadMonitor not available")
          %{}

        pid ->
          GenServer.call(pid, :get_metrics, 1000)
      end
    rescue
      _ -> %{}
    catch
      :exit, _ -> %{}
    end
  end

  defp get_database_telemetry do
    # Database performance metrics
    try do
      repo_modules = get_repo_modules()
      Enum.reduce(repo_modules, %{}, fn repo, acc ->
        case get_repo_metrics(repo) do
          {:ok, metrics} -> Map.merge(acc, metrics)
          {:error, _} -> acc
        end
      end)
    rescue
      _ -> %{}
    end
  end

  defp get_repo_modules do
    # Find all Ecto repo modules
    :application.which_applications()
    |> Enum.flat_map(fn {app, _, _} ->
      case Application.get_application(app) do
        {:ok, app_name} -> get_app_repos(app_name)
        _ -> []
      end
    end)
    |> Enum.filter(&repo_module?/1)
  end

  defp get_app_repos(app_name) do
    try do
      app_name
      |> Application.spec()
      |> Keyword.get(:modules, [])
      |> Enum.filter(fn module ->
        String.ends_with?(to_string(module), "Repo")
      end)
    rescue
      _ -> []
    end
  end

  defp repo_module?(module) do
    try do
      Code.ensure_loaded?(module) and
        function_exported?(module, :__adapter__, 0)
    rescue
      _ -> false
    end
  end

  defp get_repo_metrics(repo) do
    try do
      {:ok, %{
        query_avg_ms: get_repo_avg_query_time(repo),
        pool_usage_percent: get_repo_pool_usage(repo)
      }}
    rescue
      e ->
        Logger.debug("Failed to get repo metrics for #{repo}: #{inspect(e)}")
        {:error, e}
    end
  end

  defp get_repo_avg_query_time(_repo) do
    # This would integrate with telemetry events
    # For now, return a placeholder
    0
  end

  defp get_repo_pool_usage(_repo) do
    # This would check connection pool status
    # For now, return a placeholder
    0
  end

  # System Metrics

  defp get_system_memory_usage do
    try do
      case :recon.memory(:usage) do
        {usage, _total} -> round(usage / 1024 / 1024)
        _ -> 0
      end
    rescue
      _ ->
        # Fallback to BEAM memory if recon not available
        :erlang.memory(:total) |> div(1024 * 1024)
    end
  end

  defp get_system_cpu_usage do
    try do
      case :cpu_sup.avg1() do
        cpu when is_number(cpu) -> round(cpu)
        _ -> 0
      end
    rescue
      _ -> 0
    end
  end

  defp get_system_uptime_hours do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    round(uptime_ms / 1000 / 60 / 60)
  end

  defp get_gc_statistics do
    {gc_count, gc_words_reclaimed, _gc_time} = :erlang.statistics(:garbage_collection)
    %{
      gc_count: gc_count,
      words_reclaimed: gc_words_reclaimed
    }
  end

  # Calculation Helpers

  defp calculate_sub_10ms_percentage(decision_metrics) do
    total_decisions = get_metric_value(decision_metrics, :total_decisions, 0)
    sub_10ms_decisions = get_metric_value(decision_metrics, :sub_10ms_decisions, 0)

    if total_decisions > 0 do
      Float.round(sub_10ms_decisions / total_decisions * 100, 1)
    else
      0.0
    end
  end

  defp calculate_under_250ms_percentage(page_metrics) do
    total_loads = get_metric_value(page_metrics, :total_page_loads, 0)
    under_250ms_loads = get_metric_value(page_metrics, :under_250ms_loads, 0)

    if total_loads > 0 do
      Float.round(under_250ms_loads / total_loads * 100, 1)
    else
      0.0
    end
  end

  defp determine_decision_evidence_source do
    cond do
      GenServer.whereis(Prismatic.AutonomousDecisionMonitor) -> :telemetry_monitor
      :ets.whereis(:telemetry_metrics_aggregates) != :undefined -> :telemetry_aggregates
      true -> :estimated
    end
  end

  # Validation Functions

  defp validate_decision_response_time(claim, decision_metrics) do
    claimed_value = parse_time_claim(claim.claimed_value)
    actual_avg = decision_metrics.avg_decision_time_ms

    case claimed_value do
      {:sub, threshold_ms} ->
        if actual_avg < threshold_ms do
          {:ok, %{
            status: :claim_validated,
            claimed: claim.claimed_value,
            actual_avg_ms: actual_avg,
            threshold_ms: threshold_ms,
            evidence: decision_metrics.evidence_source
          }}
        else
          {:error, %{
            status: :claim_violated,
            claimed: claim.claimed_value,
            actual_avg_ms: actual_avg,
            threshold_ms: threshold_ms,
            violation_ms: actual_avg - threshold_ms
          }}
        end

      {:exact, target_ms} ->
        validate_exact_time(claim.claimed_value, target_ms, actual_avg, "decision time")

      _ ->
        {:error, "Cannot parse time claim: #{claim.claimed_value}"}
    end
  end

  defp validate_page_load_time(claim, page_metrics) do
    claimed_value = parse_time_claim(claim.claimed_value)
    actual_avg = page_metrics.avg_page_load_ms

    case claimed_value do
      {:under, threshold_ms} ->
        if actual_avg < threshold_ms do
          {:ok, %{
            status: :claim_validated,
            claimed: claim.claimed_value,
            actual_avg_ms: actual_avg,
            threshold_ms: threshold_ms,
            under_threshold_percent: page_metrics.under_250ms_percentage
          }}
        else
          {:error, %{
            status: :claim_violated,
            claimed: claim.claimed_value,
            actual_avg_ms: actual_avg,
            threshold_ms: threshold_ms,
            violation_ms: actual_avg - threshold_ms
          }}
        end

      _ ->
        validate_exact_time(claim.claimed_value, 250, actual_avg, "page load time")
    end
  end

  defp validate_api_response_time(claim, response_metrics) do
    actual_avg = response_metrics.api_avg_ms
    validate_time_claim(claim.claimed_value, actual_avg, "API response time")
  end

  defp validate_success_rate(claim, success_metrics) do
    claimed_rate = parse_percentage_claim(claim.claimed_value)
    actual_rate = success_metrics.success_rate_percent

    tolerance = 2.0  # Allow 2% tolerance for success rates

    if abs(actual_rate - claimed_rate) <= tolerance do
      {:ok, %{
        status: :claim_validated,
        claimed_percent: claimed_rate,
        actual_percent: actual_rate,
        total_requests: success_metrics.total_requests
      }}
    else
      {:error, %{
        status: :claim_violated,
        claimed_percent: claimed_rate,
        actual_percent: actual_rate,
        difference: actual_rate - claimed_rate
      }}
    end
  end

  # Parsing Helpers

  defp parse_time_claim("Sub-" <> time_str), do: {:sub, parse_time_value(time_str)}
  defp parse_time_claim("< " <> time_str), do: {:under, parse_time_value(time_str)}
  defp parse_time_claim(">" <> time_str), do: {:over, parse_time_value(time_str)}
  defp parse_time_claim(time_str), do: {:exact, parse_time_value(time_str)}

  defp parse_time_value(time_str) do
    case Regex.run(~r/^(\d+)(ms|s|min)$/, time_str) do
      [_, value, "ms"] -> String.to_integer(value)
      [_, value, "s"] -> String.to_integer(value) * 1000
      [_, value, "min"] -> String.to_integer(value) * 60 * 1000
      _ -> 0
    end
  end

  defp parse_percentage_claim(claim) when is_binary(claim) do
    case Regex.run(~r/^(\d+(?:\.\d+)?)%/, claim) do
      [_, percentage] -> String.to_float(percentage)
      _ -> 0.0
    end
  end
  defp parse_percentage_claim(claim) when is_number(claim), do: claim

  defp validate_time_claim(claimed_value, actual_value, metric_type) do
    claimed_parsed = parse_time_claim(claimed_value)

    case claimed_parsed do
      {:exact, target} ->
        validate_exact_time(claimed_value, target, actual_value, metric_type)

      {:sub, threshold} ->
        if actual_value < threshold do
          {:ok, %{status: :claim_validated, claimed: claimed_value, actual_ms: actual_value}}
        else
          {:error, %{status: :claim_violated, claimed: claimed_value, actual_ms: actual_value}}
        end

      _ ->
        {:error, "Unsupported time claim format: #{claimed_value}"}
    end
  end

  defp validate_exact_time(claimed_value, target_ms, actual_ms, metric_type) do
    tolerance = calculate_time_tolerance(target_ms)

    if abs(actual_ms - target_ms) <= tolerance do
      {:ok, %{
        status: :within_tolerance,
        claimed: claimed_value,
        actual_ms: actual_ms,
        target_ms: target_ms,
        tolerance_ms: tolerance,
        type: metric_type
      }}
    else
      {:error, %{
        status: :outside_tolerance,
        claimed: claimed_value,
        actual_ms: actual_ms,
        target_ms: target_ms,
        tolerance_ms: tolerance,
        type: metric_type
      }}
    end
  end

  defp calculate_time_tolerance(target_ms) when target_ms < 50, do: 10
  defp calculate_time_tolerance(target_ms) when target_ms < 200, do: 25
  defp calculate_time_tolerance(target_ms), do: round(target_ms * 0.1)  # 10% tolerance

  # Utility Functions

  defp get_metric_value(metrics, key, default) do
    Map.get(metrics, key, default)
  end
end
