defmodule Prismatic.CzechCrawler.Pipeline do
  @moduledoc """
  Data processing pipeline for Czech crawler system.

  Orchestrates the flow of data from discovery through extraction,
  processing, and storage across multiple adapters in PrismaticStorage.

  Pipeline stages:
  1. Discovery → Find new data sources
  2. Extraction → Fetch raw data
  3. Processing → Extract entities and relationships
  4. Storage → Store in database, cache, search, graph
  5. Monitoring → Track pipeline health and performance

  Integrates with existing PrismaticStorage trait system.
  """

  require Logger
  alias Prismatic.CzechCrawler.{Sources, DiscoveryJob}
  alias PrismaticStorage

  @doc """
  Trigger discovery for all configured sources.
  """
  @spec trigger_discovery() :: term()
  def trigger_discovery do
    sources = Sources.get_sources_needing_update()

    Logger.info("Triggering discovery for #{map_size(sources)} sources")

    Enum.each(sources, fn {source_name, source_config} ->
      schedule_discovery_job(source_name, source_config)
    end)

    {:ok, map_size(sources)}
  end

  @doc """
  Trigger discovery for a specific source.
  """
  @spec trigger_source_discovery(term(), term()) :: term()
  def trigger_source_discovery(source_name, endpoint \\ "updates") do
    case Sources.get_config(source_name) do
      {:ok, _source_config} ->
        job_args = %{
          "source" => source_name,
          "endpoint" => endpoint
        }

        case %{args: job_args} |> DiscoveryJob.new() |> Oban.insert() do
          {:ok, _job} ->
            Logger.info("Scheduled discovery job for #{source_name}/#{endpoint}")
            {:ok, :scheduled}

          {:error, reason} ->
            Logger.error("Failed to schedule discovery for #{source_name}: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, :source_not_found} ->
        {:error, :source_not_found}
    end
  end

  @doc """
  Get pipeline statistics and health.
  """
  @spec get_pipeline_stats() :: {:ok, term()} | {:error, term()}
  def get_pipeline_stats do
    with {:ok, discovery_stats} <- get_queue_stats(:discovery),
         {:ok, extraction_stats} <- get_queue_stats(:extraction),
         {:ok, processing_stats} <- get_queue_stats(:processing),
         {:ok, storage_stats} <- get_storage_stats() do
      stats = %{
        queues: %{
          discovery: discovery_stats,
          extraction: extraction_stats,
          processing: processing_stats
        },
        storage: storage_stats,
        pipeline_health:
          calculate_pipeline_health(discovery_stats, extraction_stats, processing_stats)
      }

      {:ok, stats}
    else
      {:error, reason} ->
        Logger.error("Failed to get pipeline stats: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get data from storage with unified interface.
  """
  @spec get_data(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_data(key, adapter \\ :cache) do
    case PrismaticStorage.get(adapter, key) do
      {:ok, data} -> {:ok, data}
      {:error, :not_found} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Store data across multiple adapters.
  """
  @spec store_data(term(), term(), term()) :: term()
  def store_data(key, data, adapters \\ [:database, :cache]) do
    results =
      Enum.map(adapters, fn adapter ->
        case PrismaticStorage.put(adapter, key, data) do
          :ok -> {adapter, :ok}
          {:error, reason} -> {adapter, {:error, reason}}
        end
      end)

    success_count = Enum.count(results, fn {_adapter, result} -> result == :ok end)

    if success_count > 0 do
      {:ok, results}
    else
      {:error, results}
    end
  end

  @doc """
  Search processed data.
  """
  @spec search_data(term(), term()) :: term()
  def search_data(query, options \\ []) do
    search_adapter = Keyword.get(options, :adapter, :search)

    case PrismaticStorage.query(search_adapter, query) do
      {:ok, results} -> {:ok, results}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get evidence records by source.
  """
  @spec get_evidence_by_source(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_evidence_by_source(source_name, options \\ []) do
    limit = Keyword.get(options, :limit, 100)
    offset = Keyword.get(options, :offset, 0)

    query = """
    SELECT * FROM evidences
    WHERE meta->>'crawler_source' = $1
    ORDER BY inserted_at DESC
    LIMIT $2 OFFSET $3
    """

    case Prismatic.Repo.query(query, [source_name, limit, offset]) do
      {:ok, %{rows: rows, columns: columns}} ->
        evidence_records =
          Enum.map(rows, fn row ->
            columns
            |> Enum.zip(row)
            |> Enum.into(%{})
          end)

        {:ok, evidence_records}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Monitor pipeline performance.
  """
  @spec monitor_pipeline() :: term()
  def monitor_pipeline do
    with {:ok, stats} <- get_pipeline_stats() do
      health = stats.pipeline_health

      case health.status do
        :healthy ->
          Logger.info("Pipeline healthy: #{health.score}/100")

        :degraded ->
          Logger.warning("Pipeline degraded: #{health.score}/100 - #{inspect(health.issues)}")

        :unhealthy ->
          Logger.error("Pipeline unhealthy: #{health.score}/100 - #{inspect(health.issues)}")
      end

      # Emit telemetry for monitoring
      :telemetry.execute(
        [:prismatic, :czech_crawler, :pipeline, :health_check],
        %{health_score: health.score},
        %{status: health.status, issues: health.issues}
      )

      {:ok, health}
    end
  end

  # Private helper functions

  defp schedule_discovery_job(source_name, source_config) do
    endpoint = determine_endpoint_for_source(source_config)

    job_args = %{
      "source" => source_name,
      "endpoint" => endpoint
    }

    case %{args: job_args} |> DiscoveryJob.new() |> Oban.insert() do
      {:ok, _job} ->
        Logger.info("Scheduled discovery job for #{source_name}/#{endpoint}")

      {:error, reason} ->
        Logger.error("Failed to schedule discovery for #{source_name}: #{inspect(reason)}")
    end
  end

  defp determine_endpoint_for_source(source_config) do
    case source_config.update_frequency do
      :daily -> "daily"
      :weekly -> "updates"
      :monthly -> "monthly"
      _ -> "updates"
    end
  end

  defp get_queue_stats(queue_name) do
    try do
      # Get Oban queue stats using SQL queries
      queue_stats_query = """
      SELECT
        state,
        COUNT(*) as count
      FROM oban_jobs
      WHERE queue = $1
      GROUP BY state
      """

      case Prismatic.Repo.query(queue_stats_query, [to_string(queue_name)]) do
        {:ok, %{rows: rows}} ->
          stats =
            Enum.reduce(rows, %{}, fn [state, count], acc ->
              # SECURITY: Map Oban job states to whitelisted atoms to prevent atom table exhaustion
              state_atom =
                case state do
                  "available" -> :available
                  "scheduled" -> :scheduled
                  "executing" -> :executing
                  "retryable" -> :retryable
                  "completed" -> :completed
                  "discarded" -> :discarded
                  # Safe fallback for unexpected states
                  _ -> :unknown
                end

              Map.put(acc, state_atom, count)
            end)

          # Add default values for missing states
          complete_stats =
            Map.merge(
              %{
                available: 0,
                scheduled: 0,
                executing: 0,
                retryable: 0,
                completed: 0,
                discarded: 0
              },
              stats
            )

          {:ok, complete_stats}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Logger.error("Error getting queue stats for #{queue_name}: #{inspect(e)}")
        {:error, :stats_unavailable}
    end
  end

  defp get_storage_stats do
    # Get basic storage statistics
    stats = %{
      database: get_adapter_stats(:database),
      cache: get_adapter_stats(:cache),
      search: get_adapter_stats(:search),
      graph: get_adapter_stats(:graph)
    }

    {:ok, stats}
  end

  defp get_adapter_stats(adapter) do
    try do
      case PrismaticStorage.health_check(adapter) do
        {:ok, :healthy} -> %{status: :healthy, available: true}
        {:ok, :degraded} -> %{status: :degraded, available: true}
        {:error, _reason} -> %{status: :unhealthy, available: false}
      end
    rescue
      _ -> %{status: :unknown, available: false}
    end
  end

  defp calculate_pipeline_health(discovery_stats, extraction_stats, processing_stats) do
    # Calculate health score based on queue backlogs and error rates
    total_jobs =
      (discovery_stats.available || 0) +
        (extraction_stats.available || 0) +
        (processing_stats.available || 0)

    error_jobs =
      (discovery_stats.retryable || 0) +
        (extraction_stats.retryable || 0) +
        (processing_stats.retryable || 0)

    discarded_jobs =
      (discovery_stats.discarded || 0) +
        (extraction_stats.discarded || 0) +
        (processing_stats.discarded || 0)

    # Calculate health score (0-100)
    score =
      cond do
        total_jobs == 0 and error_jobs == 0 ->
          # No jobs, no errors
          100

        total_jobs > 1000 ->
          # Large backlog
          max(20, 100 - total_jobs / 10)

        error_jobs > 0 ->
          # Error rate calculation
          error_rate = error_jobs / max(total_jobs + error_jobs, 1)
          max(30, 100 - error_rate * 100)

        discarded_jobs > 10 ->
          # Too many discarded jobs
          max(40, 100 - discarded_jobs)

        true ->
          # Healthy
          90
      end

    issues = []
    issues = if total_jobs > 1000, do: ["large_backlog" | issues], else: issues
    issues = if error_jobs > 10, do: ["high_error_rate" | issues], else: issues
    issues = if discarded_jobs > 10, do: ["many_discarded_jobs" | issues], else: issues

    status =
      cond do
        score >= 80 -> :healthy
        score >= 50 -> :degraded
        true -> :unhealthy
      end

    %{
      score: round(score),
      status: status,
      issues: issues,
      total_jobs: total_jobs,
      error_jobs: error_jobs,
      discarded_jobs: discarded_jobs
    }
  end
end
