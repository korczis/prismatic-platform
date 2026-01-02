defmodule PrismaticOsintSources.Telemetry.ORAdapterTelemetry do
  @moduledoc """
  Telemetry integration for Czech Commercial Register (OR) adapter.

  Provides comprehensive metrics for monitoring OR adapter performance,
  extraction accuracy, and API reliability.

  ## Metrics Collected

  ### Request Metrics
  - `[:prismatic, :osint, :or, :search, :start]` - Search request started
  - `[:prismatic, :osint, :or, :search, :stop]` - Search request completed
  - `[:prismatic, :osint, :or, :search, :exception]` - Search request failed
  - `[:prismatic, :osint, :or, :details, :start]` - Detail fetch started
  - `[:prismatic, :osint, :or, :details, :stop]` - Detail fetch completed
  - `[:prismatic, :osint, :or, :details, :exception]` - Detail fetch failed

  ### Ownership Extraction Metrics
  - `[:prismatic, :osint, :or, :ownership, :start]` - Ownership extraction started
  - `[:prismatic, :osint, :or, :ownership, :stop]` - Ownership extraction completed
  - `[:prismatic, :osint, :or, :ownership, :exception]` - Ownership extraction failed

  ### Cache Metrics
  - `[:prismatic, :osint, :or, :cache, :hit]` - Cache hit
  - `[:prismatic, :osint, :or, :cache, :miss]` - Cache miss
  - `[:prismatic, :osint, :or, :cache, :eviction]` - Cache eviction

  ### Circuit Breaker Metrics
  - `[:prismatic, :osint, :or, :circuit_breaker, :state_change]` - Circuit state changed
  - `[:prismatic, :osint, :or, :circuit_breaker, :trip]` - Circuit tripped

  ## Usage

      # Attach handlers at application start
      PrismaticOsintSources.Telemetry.ORAdapterTelemetry.attach_handlers()

      # Emit custom metrics
      :telemetry.execute(
        [:prismatic, :osint, :or, :ownership, :stop],
        %{duration: 1500, owner_count: 3},
        %{ico: "12345678", company_name: "ACME s.r.o."}
      )

  ## Metrics Aggregation

  Metrics are aggregated for:
  - Request latency histograms (P50, P90, P99)
  - Success/failure rates
  - Cache hit ratios
  - Ownership extraction accuracy scores
  - Circuit breaker trip frequency

  """

  require Logger

  @events [
    # Search events
    [:prismatic, :osint, :or, :search, :start],
    [:prismatic, :osint, :or, :search, :stop],
    [:prismatic, :osint, :or, :search, :exception],
    # Details events
    [:prismatic, :osint, :or, :details, :start],
    [:prismatic, :osint, :or, :details, :stop],
    [:prismatic, :osint, :or, :details, :exception],
    # Ownership events
    [:prismatic, :osint, :or, :ownership, :start],
    [:prismatic, :osint, :or, :ownership, :stop],
    [:prismatic, :osint, :or, :ownership, :exception],
    # Cache events
    [:prismatic, :osint, :or, :cache, :hit],
    [:prismatic, :osint, :or, :cache, :miss],
    [:prismatic, :osint, :or, :cache, :eviction],
    # Circuit breaker events
    [:prismatic, :osint, :or, :circuit_breaker, :state_change],
    [:prismatic, :osint, :or, :circuit_breaker, :trip]
  ]

  @doc """
  Attaches telemetry handlers for OR adapter events.

  Should be called during application startup.
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    :telemetry.attach_many(
      "or-adapter-telemetry",
      @events,
      &__MODULE__.handle_event/4,
      nil
    )

    Logger.info("OR adapter telemetry handlers attached")
    :ok
  end

  @doc """
  Detaches telemetry handlers.
  """
  @spec detach_handlers() :: :ok | {:error, :not_found}
  def detach_handlers do
    :telemetry.detach("or-adapter-telemetry")
  end

  @doc """
  Handles telemetry events with logging and metrics collection.
  """
  @spec handle_event(
          :telemetry.event_name(),
          :telemetry.event_measurements(),
          :telemetry.event_metadata(),
          term()
        ) :: :ok
  def handle_event(event_name, measurements, metadata, _config) do
    case event_name do
      # Search events
      [:prismatic, :osint, :or, :search, :start] ->
        log_search_start(metadata)

      [:prismatic, :osint, :or, :search, :stop] ->
        log_search_stop(measurements, metadata)

      [:prismatic, :osint, :or, :search, :exception] ->
        log_search_exception(measurements, metadata)

      # Details events
      [:prismatic, :osint, :or, :details, :start] ->
        log_details_start(metadata)

      [:prismatic, :osint, :or, :details, :stop] ->
        log_details_stop(measurements, metadata)

      [:prismatic, :osint, :or, :details, :exception] ->
        log_details_exception(measurements, metadata)

      # Ownership events
      [:prismatic, :osint, :or, :ownership, :start] ->
        log_ownership_start(metadata)

      [:prismatic, :osint, :or, :ownership, :stop] ->
        log_ownership_stop(measurements, metadata)

      [:prismatic, :osint, :or, :ownership, :exception] ->
        log_ownership_exception(measurements, metadata)

      # Cache events
      [:prismatic, :osint, :or, :cache, :hit] ->
        log_cache_hit(metadata)

      [:prismatic, :osint, :or, :cache, :miss] ->
        log_cache_miss(metadata)

      [:prismatic, :osint, :or, :cache, :eviction] ->
        log_cache_eviction(metadata)

      # Circuit breaker events
      [:prismatic, :osint, :or, :circuit_breaker, :state_change] ->
        log_circuit_breaker_state_change(measurements, metadata)

      [:prismatic, :osint, :or, :circuit_breaker, :trip] ->
        log_circuit_breaker_trip(measurements, metadata)

      _ ->
        :ok
    end
  end

  # Search event handlers

  defp log_search_start(metadata) do
    Logger.debug("OR search started",
      query: Map.get(metadata, :query),
      search_type: Map.get(metadata, :search_type)
    )
  end

  defp log_search_stop(measurements, metadata) do
    duration_ms = Map.get(measurements, :duration, 0)
    result_count = Map.get(measurements, :result_count, 0)

    Logger.info("OR search completed",
      query: Map.get(metadata, :query),
      search_type: Map.get(metadata, :search_type),
      duration_ms: duration_ms,
      result_count: result_count
    )

    # Record metrics for aggregation
    record_latency_metric(:search, duration_ms)
    record_result_count_metric(:search, result_count)
  end

  defp log_search_exception(measurements, metadata) do
    Logger.error("OR search failed",
      query: Map.get(metadata, :query),
      search_type: Map.get(metadata, :search_type),
      error: Map.get(measurements, :error),
      duration_ms: Map.get(measurements, :duration, 0)
    )

    record_error_metric(:search, Map.get(measurements, :error))
  end

  # Details event handlers

  defp log_details_start(metadata) do
    Logger.debug("OR details fetch started",
      company_id: Map.get(metadata, :company_id),
      ico: Map.get(metadata, :ico)
    )
  end

  defp log_details_stop(measurements, metadata) do
    duration_ms = Map.get(measurements, :duration, 0)

    Logger.info("OR details fetch completed",
      company_id: Map.get(metadata, :company_id),
      ico: Map.get(metadata, :ico),
      duration_ms: duration_ms,
      has_shareholders: Map.get(measurements, :has_shareholders, false),
      shareholder_count: Map.get(measurements, :shareholder_count, 0)
    )

    record_latency_metric(:details, duration_ms)
  end

  defp log_details_exception(measurements, metadata) do
    Logger.error("OR details fetch failed",
      company_id: Map.get(metadata, :company_id),
      ico: Map.get(metadata, :ico),
      error: Map.get(measurements, :error),
      duration_ms: Map.get(measurements, :duration, 0)
    )

    record_error_metric(:details, Map.get(measurements, :error))
  end

  # Ownership event handlers

  defp log_ownership_start(metadata) do
    Logger.debug("OR ownership extraction started",
      company_id: Map.get(metadata, :company_id),
      ico: Map.get(metadata, :ico)
    )
  end

  defp log_ownership_stop(measurements, metadata) do
    duration_ms = Map.get(measurements, :duration, 0)
    owner_count = Map.get(measurements, :owner_count, 0)
    confidence_avg = Map.get(measurements, :confidence_avg, 0.0)

    Logger.info("OR ownership extraction completed",
      company_id: Map.get(metadata, :company_id),
      ico: Map.get(metadata, :ico),
      duration_ms: duration_ms,
      owner_count: owner_count,
      confidence_avg: confidence_avg,
      has_percentage: Map.get(measurements, :has_percentage, false),
      has_share_value: Map.get(measurements, :has_share_value, false)
    )

    record_latency_metric(:ownership, duration_ms)
    record_ownership_metrics(owner_count, confidence_avg)
  end

  defp log_ownership_exception(measurements, metadata) do
    Logger.error("OR ownership extraction failed",
      company_id: Map.get(metadata, :company_id),
      ico: Map.get(metadata, :ico),
      error: Map.get(measurements, :error),
      duration_ms: Map.get(measurements, :duration, 0)
    )

    record_error_metric(:ownership, Map.get(measurements, :error))
  end

  # Cache event handlers

  defp log_cache_hit(metadata) do
    Logger.debug("OR cache hit",
      cache_key: Map.get(metadata, :cache_key),
      cache_age_ms: Map.get(metadata, :cache_age_ms)
    )

    record_cache_metric(:hit)
  end

  defp log_cache_miss(metadata) do
    Logger.debug("OR cache miss",
      cache_key: Map.get(metadata, :cache_key)
    )

    record_cache_metric(:miss)
  end

  defp log_cache_eviction(metadata) do
    Logger.debug("OR cache eviction",
      cache_key: Map.get(metadata, :cache_key),
      reason: Map.get(metadata, :reason, :ttl_expired)
    )

    record_cache_metric(:eviction)
  end

  # Circuit breaker event handlers

  defp log_circuit_breaker_state_change(measurements, metadata) do
    from_state = Map.get(metadata, :from_state)
    to_state = Map.get(metadata, :to_state)

    Logger.warning("OR circuit breaker state changed",
      from_state: from_state,
      to_state: to_state,
      failure_count: Map.get(measurements, :failure_count, 0)
    )
  end

  defp log_circuit_breaker_trip(measurements, metadata) do
    Logger.error("OR circuit breaker tripped",
      failure_count: Map.get(measurements, :failure_count, 0),
      last_error: Map.get(metadata, :last_error),
      timeout_ms: Map.get(measurements, :timeout_ms)
    )
  end

  # Metrics recording helpers

  defp record_latency_metric(operation, duration_ms) do
    # Store in ETS for aggregation (could be replaced with Prometheus/StatsD)
    ensure_metrics_table()
    key = {:latency, operation, bucket_key()}

    case :ets.lookup(:or_telemetry_metrics, key) do
      [{^key, values}] ->
        :ets.insert(:or_telemetry_metrics, {key, [duration_ms | values]})

      [] ->
        :ets.insert(:or_telemetry_metrics, {key, [duration_ms]})
    end
  end

  defp record_result_count_metric(operation, count) do
    ensure_metrics_table()
    key = {:result_count, operation, bucket_key()}

    case :ets.lookup(:or_telemetry_metrics, key) do
      [{^key, values}] ->
        :ets.insert(:or_telemetry_metrics, {key, [count | values]})

      [] ->
        :ets.insert(:or_telemetry_metrics, {key, [count]})
    end
  end

  defp record_error_metric(operation, error) do
    ensure_metrics_table()
    key = {:error, operation, bucket_key()}
    error_type = categorize_error(error)

    case :ets.lookup(:or_telemetry_metrics, key) do
      [{^key, counts}] ->
        updated = Map.update(counts, error_type, 1, &(&1 + 1))
        :ets.insert(:or_telemetry_metrics, {key, updated})

      [] ->
        :ets.insert(:or_telemetry_metrics, {key, %{error_type => 1}})
    end
  end

  defp record_cache_metric(type) do
    ensure_metrics_table()
    key = {:cache, type, bucket_key()}

    case :ets.lookup(:or_telemetry_metrics, key) do
      [{^key, count}] ->
        :ets.insert(:or_telemetry_metrics, {key, count + 1})

      [] ->
        :ets.insert(:or_telemetry_metrics, {key, 1})
    end
  end

  defp record_ownership_metrics(owner_count, confidence_avg) do
    ensure_metrics_table()
    key = {:ownership, :stats, bucket_key()}

    case :ets.lookup(:or_telemetry_metrics, key) do
      [{^key, stats}] ->
        updated = %{
          stats
          | total_owners: stats.total_owners + owner_count,
            extractions: stats.extractions + 1,
            confidence_sum: stats.confidence_sum + confidence_avg
        }

        :ets.insert(:or_telemetry_metrics, {key, updated})

      [] ->
        :ets.insert(
          :or_telemetry_metrics,
          {key,
           %{
             total_owners: owner_count,
             extractions: 1,
             confidence_sum: confidence_avg
           }}
        )
    end
  end

  defp ensure_metrics_table do
    case :ets.whereis(:or_telemetry_metrics) do
      :undefined ->
        :ets.new(:or_telemetry_metrics, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

      _ref ->
        :ok
    end
  end

  defp bucket_key do
    # 5-minute buckets
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    minute = div(now.minute, 5) * 5
    {now.year, now.month, now.day, now.hour, minute}
  end

  defp categorize_error(error) do
    case error do
      :rate_limited -> :rate_limited
      :circuit_open -> :circuit_open
      {:http_error, status} when status >= 500 -> :server_error
      {:http_error, status} when status >= 400 -> :client_error
      {:parse_error, _} -> :parse_error
      :timeout -> :timeout
      _ -> :unknown
    end
  end

  # Public metrics API

  @doc """
  Returns aggregated metrics for the specified time window.

  ## Options
  - `:window_minutes` - Time window in minutes (default: 60)
  - `:operation` - Filter by operation type (:search, :details, :ownership, :all)

  ## Returns
  Map with aggregated metrics including:
  - Latency percentiles (P50, P90, P99)
  - Success/error rates
  - Cache hit ratio
  - Ownership extraction statistics
  """
  @spec get_metrics(keyword()) :: map()
  @doc """
  Gets metrics.

    iex> PrismaticOsintSources.Telemetry.ORAdapterTelemetry.get_metrics(arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Telemetry.ORAdapterTelemetry.get_metrics(arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Telemetry.ORAdapterTelemetry.get_metrics(arg_3)
    {:ok, result}
  """
  def get_metrics(opts \\ []) do
    window_minutes = Keyword.get(opts, :window_minutes, 60)
    operation = Keyword.get(opts, :operation, :all)

    ensure_metrics_table()

    # Calculate time buckets to include
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    buckets = generate_bucket_keys(now, window_minutes)

    # Aggregate metrics
    %{
      window_minutes: window_minutes,
      generated_at: now,
      latency: aggregate_latency_metrics(buckets, operation),
      cache: aggregate_cache_metrics(buckets),
      errors: aggregate_error_metrics(buckets, operation),
      ownership: aggregate_ownership_metrics(buckets)
    }
  end

  defp generate_bucket_keys(now, window_minutes) do
    bucket_count = div(window_minutes, 5) + 1

    0..(bucket_count - 1)
    |> Enum.map(fn i ->
      shifted = DateTime.add(now, -i * 5 * 60, :second)
      minute = div(shifted.minute, 5) * 5
      {shifted.year, shifted.month, shifted.day, shifted.hour, minute}
    end)
  end

  defp aggregate_latency_metrics(buckets, operation) do
    operations = if operation == :all, do: [:search, :details, :ownership], else: [operation]

    Enum.reduce(operations, %{}, fn op, acc ->
      values =
        Enum.flat_map(buckets, fn bucket ->
          case :ets.lookup(:or_telemetry_metrics, {:latency, op, bucket}) do
            [{_, vals}] -> vals
            [] -> []
          end
        end)

      if !Enum.empty?(values) do
        sorted = Enum.sort(values)
        count = length(sorted)

        Map.put(acc, op, %{
          count: count,
          min: List.first(sorted),
          max: List.last(sorted),
          avg: Float.round(Enum.sum(sorted) / count, 2),
          p50: percentile(sorted, 50),
          p90: percentile(sorted, 90),
          p99: percentile(sorted, 99)
        })
      else
        Map.put(acc, op, %{count: 0})
      end
    end)
  end

  defp aggregate_cache_metrics(buckets) do
    hits =
      Enum.reduce(buckets, 0, fn bucket, acc ->
        case :ets.lookup(:or_telemetry_metrics, {:cache, :hit, bucket}) do
          [{_, count}] -> acc + count
          [] -> acc
        end
      end)

    misses =
      Enum.reduce(buckets, 0, fn bucket, acc ->
        case :ets.lookup(:or_telemetry_metrics, {:cache, :miss, bucket}) do
          [{_, count}] -> acc + count
          [] -> acc
        end
      end)

    total = hits + misses

    %{
      hits: hits,
      misses: misses,
      total: total,
      hit_ratio: if(total > 0, do: Float.round(hits / total, 4), else: 0.0)
    }
  end

  defp aggregate_error_metrics(buckets, operation) do
    operations = if operation == :all, do: [:search, :details, :ownership], else: [operation]

    Enum.reduce(operations, %{}, fn op, acc ->
      errors =
        Enum.reduce(buckets, %{}, fn bucket, acc_inner ->
          case :ets.lookup(:or_telemetry_metrics, {:error, op, bucket}) do
            [{_, counts}] ->
              Map.merge(acc_inner, counts, fn _k, v1, v2 -> v1 + v2 end)

            [] ->
              acc_inner
          end
        end)

      Map.put(acc, op, errors)
    end)
  end

  defp aggregate_ownership_metrics(buckets) do
    stats =
      Enum.reduce(buckets, %{total_owners: 0, extractions: 0, confidence_sum: 0}, fn bucket,
                                                                                     acc ->
        case :ets.lookup(:or_telemetry_metrics, {:ownership, :stats, bucket}) do
          [{_, s}] ->
            %{
              total_owners: acc.total_owners + s.total_owners,
              extractions: acc.extractions + s.extractions,
              confidence_sum: acc.confidence_sum + s.confidence_sum
            }

          [] ->
            acc
        end
      end)

    %{
      total_extractions: stats.extractions,
      total_owners_found: stats.total_owners,
      avg_owners_per_company:
        if(stats.extractions > 0,
          do: Float.round(stats.total_owners / stats.extractions, 2),
          else: 0.0
        ),
      avg_confidence:
        if(stats.extractions > 0,
          do: Float.round(stats.confidence_sum / stats.extractions, 4),
          else: 0.0
        )
    }
  end

  defp percentile(sorted_list, p) when is_list(sorted_list) and sorted_list != [] do
    count = length(sorted_list)
    index = max(0, round(count * p / 100) - 1)
    Enum.at(sorted_list, index)
  end

  defp percentile(_, _), do: nil

  @doc """
  Resets all collected metrics.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    ensure_metrics_table()
    :ets.delete_all_objects(:or_telemetry_metrics)
    :ok
  end
end
