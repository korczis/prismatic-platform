defmodule Prismatic.CzechCrawler.Dashboard do
  @moduledoc """
  Dashboard utilities for Czech Crawler monitoring and management.

  Provides data and functions for LiveView dashboards to display:
  - Pipeline health and statistics
  - Source-specific metrics
  - Job queue status
  - Rate limiting information
  - Storage adapter health

  Designed to work with existing PrismaticWeb dashboard patterns.
  """

  require Logger
  alias Prismatic.CzechCrawler.{Pipeline, Sources, RateLimiter}
  alias Prismatic.Repo

  @doc """
  Get comprehensive dashboard data.
  """
  @spec get_dashboard_data() :: {:ok, term()} | {:error, term()}
  def get_dashboard_data do
    with {:ok, pipeline_stats} <- Pipeline.get_pipeline_stats(),
         {:ok, source_stats} <- get_source_statistics(),
         {:ok, rate_limiter_status} <- RateLimiter.get_status(),
         {:ok, recent_activities} <- get_recent_activities() do
      dashboard_data = %{
        pipeline: pipeline_stats,
        sources: source_stats,
        rate_limiting: rate_limiter_status,
        recent_activities: recent_activities,
        summary: generate_summary(pipeline_stats, source_stats),
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, dashboard_data}
    else
      {:error, reason} ->
        Logger.error("Failed to get dashboard data: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get statistics for each configured source.
  """
  @spec get_source_statistics() :: {:ok, term()} | {:error, term()}
  def get_source_statistics do
    sources = Sources.list_sources()

    source_stats =
      Enum.map(sources, fn {source_name, source_config} ->
        {source_name, get_individual_source_stats(source_name, source_config)}
      end)
      |> Enum.into(%{})

    {:ok, source_stats}
  end

  @doc """
  Get recent crawler activities.
  """
  @spec get_recent_activities(term()) :: {:ok, term()} | {:error, term()}
  def get_recent_activities(limit \\ 50) do
    try do
      # Get recent Oban jobs for crawler queues
      activities_query = """
      SELECT
        queue,
        args,
        state,
        attempted_at,
        completed_at,
        errors
      FROM oban_jobs
      WHERE queue IN ('discovery', 'extraction', 'processing')
        AND attempted_at IS NOT NULL
      ORDER BY attempted_at DESC
      LIMIT $1
      """

      case Repo.query(activities_query, [limit]) do
        {:ok, %{rows: rows, columns: columns}} ->
          activities =
            Enum.map(rows, fn row ->
              activity =
                columns
                |> Enum.zip(row)
                |> Enum.into(%{})

              # Parse JSON args if present
              args =
                case activity["args"] do
                  nil -> %{}
                  json_string -> Jason.decode!(json_string)
                end

              # Parse errors if present
              errors =
                case activity["errors"] do
                  nil -> []
                  json_string -> Jason.decode!(json_string)
                end

              %{
                queue: activity["queue"],
                args: args,
                state: activity["state"],
                attempted_at: activity["attempted_at"],
                completed_at: activity["completed_at"],
                errors: errors,
                source: Map.get(args, "source", "unknown"),
                type: determine_activity_type(activity["queue"], args)
              }
            end)

          {:ok, activities}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Logger.error("Error getting recent activities: #{inspect(e)}")
        {:error, :activities_unavailable}
    end
  end

  @doc """
  Get job queue metrics for monitoring.
  """
  @spec get_queue_metrics() :: {:ok, term()} | {:error, term()}
  def get_queue_metrics do
    try do
      metrics_query = """
      SELECT
        queue,
        state,
        COUNT(*) as count,
        AVG(EXTRACT(EPOCH FROM (completed_at - attempted_at))) as avg_duration_seconds
      FROM oban_jobs
      WHERE queue IN ('discovery', 'extraction', 'processing')
        AND attempted_at > NOW() - INTERVAL '24 hours'
      GROUP BY queue, state
      ORDER BY queue, state
      """

      case Repo.query(metrics_query) do
        {:ok, %{rows: rows, columns: columns}} ->
          metrics =
            Enum.map(rows, fn row ->
              columns
              |> Enum.zip(row)
              |> Enum.into(%{})
            end)

          grouped_metrics =
            Enum.group_by(metrics, fn metric ->
              metric["queue"]
            end)

          {:ok, grouped_metrics}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Logger.error("Error getting queue metrics: #{inspect(e)}")
        {:error, :metrics_unavailable}
    end
  end

  @doc """
  Trigger manual discovery for dashboard control.
  """
  @spec trigger_manual_discovery(term()) :: term()
  def trigger_manual_discovery(source_name) do
    case Pipeline.trigger_source_discovery(source_name) do
      {:ok, :scheduled} ->
        Logger.info("Manual discovery triggered for #{source_name}")
        {:ok, :triggered}

      {:error, reason} ->
        Logger.error("Failed to trigger manual discovery for #{source_name}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get evidence statistics by source.
  """
  @spec get_evidence_statistics() :: {:ok, term()} | {:error, term()}
  def get_evidence_statistics do
    try do
      stats_query = """
      SELECT
        meta->>'crawler_source' as source,
        status,
        COUNT(*) as count,
        AVG(CASE WHEN extracted_text IS NOT NULL THEN LENGTH(extracted_text) ELSE 0 END) as avg_text_length
      FROM evidences
      WHERE meta->>'crawler_source' IS NOT NULL
      GROUP BY meta->>'crawler_source', status
      ORDER BY source, status
      """

      case Repo.query(stats_query) do
        {:ok, %{rows: rows, columns: columns}} ->
          stats =
            Enum.map(rows, fn row ->
              columns
              |> Enum.zip(row)
              |> Enum.into(%{})
            end)

          grouped_stats =
            Enum.group_by(stats, fn stat ->
              stat["source"]
            end)

          {:ok, grouped_stats}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Logger.error("Error getting evidence statistics: #{inspect(e)}")
        {:error, :evidence_stats_unavailable}
    end
  end

  # Private helper functions

  defp get_individual_source_stats(source_name, source_config) do
    %{
      name: source_config.name,
      base_url: source_config.base_url,
      rate_limit: source_config.rate_limit,
      update_frequency: source_config.update_frequency,
      value_score: source_config.value,
      data_types: source_config.data_types,
      evidence_count: get_evidence_count_for_source(source_name),
      last_discovery: get_last_discovery_time(source_name),
      health_status: get_source_health(source_name)
    }
  end

  defp get_evidence_count_for_source(source_name) do
    try do
      count_query = """
      SELECT COUNT(*) as count
      FROM evidences
      WHERE meta->>'crawler_source' = $1
      """

      case Repo.query(count_query, [source_name]) do
        {:ok, %{rows: [[count]]}} -> count
        _ -> 0
      end
    rescue
      _ -> 0
    end
  end

  defp get_last_discovery_time(source_name) do
    try do
      last_discovery_query = """
      SELECT MAX(attempted_at) as last_attempt
      FROM oban_jobs
      WHERE queue = 'discovery'
        AND args->>'source' = $1
        AND attempted_at IS NOT NULL
      """

      case Repo.query(last_discovery_query, [source_name]) do
        {:ok, %{rows: [[last_attempt]]}} when not is_nil(last_attempt) ->
          last_attempt

        _ ->
          nil
      end
    rescue
      _ -> nil
    end
  end

  defp get_source_health(source_name) do
    # Simple health check based on recent job success rate
    try do
      health_query = """
      SELECT
        COUNT(*) as total_jobs,
        COUNT(CASE WHEN state = 'completed' THEN 1 END) as successful_jobs,
        COUNT(CASE WHEN state = 'discarded' THEN 1 END) as failed_jobs
      FROM oban_jobs
      WHERE args->>'source' = $1
        AND attempted_at > NOW() - INTERVAL '24 hours'
      """

      case Repo.query(health_query, [source_name]) do
        {:ok, %{rows: [[total, successful, failed]]}} ->
          cond do
            total == 0 -> :unknown
            failed / total > 0.2 -> :unhealthy
            successful / total > 0.8 -> :healthy
            true -> :degraded
          end

        _ ->
          :unknown
      end
    rescue
      _ -> :unknown
    end
  end

  defp determine_activity_type("discovery", args) do
    endpoint = Map.get(args, "endpoint", "unknown")
    "discovery:#{endpoint}"
  end

  defp determine_activity_type("extraction", args) do
    type = Map.get(args, "type", "unknown")
    "extraction:#{type}"
  end

  defp determine_activity_type("processing", _args) do
    "processing:entities"
  end

  defp generate_summary(pipeline_stats, source_stats) do
    # Generate a high-level summary of the crawler status
    total_sources = map_size(source_stats)

    healthy_sources =
      Enum.count(source_stats, fn {_name, stats} ->
        stats.health_status == :healthy
      end)

    total_evidence =
      Enum.reduce(source_stats, 0, fn {_name, stats}, acc ->
        acc + stats.evidence_count
      end)

    pipeline_health = pipeline_stats.pipeline_health.status

    %{
      total_sources: total_sources,
      healthy_sources: healthy_sources,
      total_evidence_records: total_evidence,
      pipeline_health: pipeline_health,
      pipeline_score: pipeline_stats.pipeline_health.score,
      overall_status: determine_overall_status(pipeline_health, healthy_sources, total_sources)
    }
  end

  defp determine_overall_status(pipeline_health, healthy_sources, total_sources) do
    cond do
      pipeline_health == :healthy and healthy_sources == total_sources ->
        :excellent

      pipeline_health == :healthy and healthy_sources >= total_sources * 0.8 ->
        :good

      pipeline_health == :degraded or healthy_sources >= total_sources * 0.5 ->
        :fair

      true ->
        :poor
    end
  end
end
