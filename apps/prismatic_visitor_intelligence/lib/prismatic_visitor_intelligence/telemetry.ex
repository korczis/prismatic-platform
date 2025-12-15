defmodule PrismaticVisitorIntelligence.Telemetry do
  @moduledoc """
  Telemetry and metrics for Visitor Intelligence.

  ## Telemetry Events

  ### Pipeline Events
  - `[:visitor_intelligence, :pipeline, :event_received]` - Event ingested
  - `[:visitor_intelligence, :pipeline, :event_processed]` - Event fully processed
  - `[:visitor_intelligence, :pipeline, :batch_processed]` - Batch completed

  ### Enrichment Events
  - `[:visitor_intelligence, :enrichment, :start]` - Enrichment started
  - `[:visitor_intelligence, :enrichment, :stop]` - Enrichment completed
  - `[:visitor_intelligence, :enrichment, :error]` - Enrichment failed

  ### Scoring Events
  - `[:visitor_intelligence, :scoring, :engagement]` - Engagement score calculated
  - `[:visitor_intelligence, :scoring, :intent]` - Intent score calculated

  ### Storage Events
  - `[:visitor_intelligence, :storage, :write]` - Data written to storage
  - `[:visitor_intelligence, :storage, :read]` - Data read from storage

  ### Compliance Events
  - `[:visitor_intelligence, :compliance, :decision]` - Consent decision made
  - `[:visitor_intelligence, :compliance, :blocked]` - Processing blocked

  ## Usage

      # Attach handlers at application start
      PrismaticVisitorIntelligence.Telemetry.attach_handlers()

      # Emit metrics
      :telemetry.execute(
        [:visitor_intelligence, :pipeline, :event_received],
        %{count: 1},
        %{source: "web"}
      )

  """

  use GenServer

  require Logger

  defstruct [
    :metrics,
    :started_at,
    :aggregations
  ]

  @telemetry_events [
    [:visitor_intelligence, :pipeline, :event_received],
    [:visitor_intelligence, :pipeline, :event_processed],
    [:visitor_intelligence, :pipeline, :batch_processed],
    [:visitor_intelligence, :enrichment, :start],
    [:visitor_intelligence, :enrichment, :stop],
    [:visitor_intelligence, :enrichment, :error],
    [:visitor_intelligence, :scoring, :engagement],
    [:visitor_intelligence, :scoring, :intent],
    [:visitor_intelligence, :storage, :write],
    [:visitor_intelligence, :storage, :read],
    [:visitor_intelligence, :compliance, :decision],
    [:visitor_intelligence, :compliance, :blocked]
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Attach telemetry handlers for Visitor Intelligence events.
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    :telemetry.attach_many(
      "visitor-intelligence-handler",
      @telemetry_events,
      &__MODULE__.handle_event/4,
      nil
    )
  end

  @doc """
  Get current metrics.
  """
  @spec metrics() :: map()
  def metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  @doc """
  Get metrics for specific category.
  """
  @spec metrics(atom()) :: map()
  def metrics(category) do
    GenServer.call(__MODULE__, {:get_metrics, category})
  end

  @doc """
  Reset all metrics.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.cast(__MODULE__, :reset_metrics)
  end

  @doc """
  Emit event received metric.
  """
  @spec emit_event_received(map()) :: :ok
  def emit_event_received(metadata \\ %{}) do
    :telemetry.execute(
      [:visitor_intelligence, :pipeline, :event_received],
      %{count: 1, system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Emit event processed metric with duration.
  """
  @spec emit_event_processed(map(), non_neg_integer()) :: :ok
  def emit_event_processed(metadata \\ %{}, duration_ms) do
    :telemetry.execute(
      [:visitor_intelligence, :pipeline, :event_processed],
      %{count: 1, duration_ms: duration_ms},
      metadata
    )
  end

  @doc """
  Emit batch processed metric.
  """
  @spec emit_batch_processed(non_neg_integer(), non_neg_integer()) :: :ok
  def emit_batch_processed(batch_size, duration_ms) do
    :telemetry.execute(
      [:visitor_intelligence, :pipeline, :batch_processed],
      %{batch_size: batch_size, duration_ms: duration_ms},
      %{}
    )
  end

  @doc """
  Emit enrichment start metric.
  """
  @spec emit_enrichment_start(atom(), String.t()) :: :ok
  def emit_enrichment_start(enrichment_type, ip_address) do
    :telemetry.execute(
      [:visitor_intelligence, :enrichment, :start],
      %{system_time: System.system_time()},
      %{type: enrichment_type, ip_address: ip_address}
    )
  end

  @doc """
  Emit enrichment stop metric with duration.
  """
  @spec emit_enrichment_stop(atom(), non_neg_integer(), atom()) :: :ok
  def emit_enrichment_stop(enrichment_type, duration_ms, status \\ :success) do
    :telemetry.execute(
      [:visitor_intelligence, :enrichment, :stop],
      %{duration_ms: duration_ms},
      %{type: enrichment_type, status: status}
    )
  end

  @doc """
  Emit enrichment error metric.
  """
  @spec emit_enrichment_error(atom(), term()) :: :ok
  def emit_enrichment_error(enrichment_type, error) do
    :telemetry.execute(
      [:visitor_intelligence, :enrichment, :error],
      %{count: 1},
      %{type: enrichment_type, error: inspect(error)}
    )
  end

  @doc """
  Emit scoring metric.
  """
  @spec emit_score(atom(), float(), map()) :: :ok
  def emit_score(score_type, score, metadata \\ %{}) do
    event_name = case score_type do
      :engagement -> [:visitor_intelligence, :scoring, :engagement]
      :intent -> [:visitor_intelligence, :scoring, :intent]
      _ -> [:visitor_intelligence, :scoring, score_type]
    end

    :telemetry.execute(event_name, %{score: score}, metadata)
  end

  @doc """
  Emit compliance decision metric.
  """
  @spec emit_compliance_decision(atom(), map()) :: :ok
  def emit_compliance_decision(decision, metadata \\ %{}) do
    event_name = case decision do
      :blocked -> [:visitor_intelligence, :compliance, :blocked]
      _ -> [:visitor_intelligence, :compliance, :decision]
    end

    :telemetry.execute(event_name, %{count: 1}, Map.put(metadata, :decision, decision))
  end

  @doc """
  Telemetry event handler.
  """
  def handle_event(event_name, measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:telemetry_event, event_name, measurements, metadata})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("[Telemetry] Starting Visitor Intelligence telemetry...")

    state = %__MODULE__{
      metrics: initial_metrics(),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      aggregations: %{
        hourly: %{},
        daily: %{}
      }
    }

    # Attach handlers
    attach_handlers()

    # Schedule periodic aggregation
    schedule_aggregation()

    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics_with_uptime = Map.put(state.metrics, :uptime_seconds, uptime_seconds(state))
    {:reply, metrics_with_uptime, state}
  end

  @impl true
  def handle_call({:get_metrics, category}, _from, state) do
    category_metrics = Map.get(state.metrics, category, %{})
    {:reply, category_metrics, state}
  end

  @impl true
  def handle_cast(:reset_metrics, state) do
    {:noreply, %{state | metrics: initial_metrics()}}
  end

  @impl true
  def handle_cast({:telemetry_event, event_name, measurements, metadata}, state) do
    new_metrics = update_metrics(state.metrics, event_name, measurements, metadata)
    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_info(:aggregate, state) do
    # Perform periodic aggregation
    new_aggregations = aggregate_metrics(state.metrics, state.aggregations)

    # Log summary
    log_metrics_summary(state.metrics)

    # Schedule next aggregation
    schedule_aggregation()

    {:noreply, %{state | aggregations: new_aggregations}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp initial_metrics do
    %{
      pipeline: %{
        events_received: 0,
        events_processed: 0,
        batches_processed: 0,
        total_processing_time_ms: 0,
        avg_processing_time_ms: 0.0
      },
      enrichment: %{
        total_enrichments: 0,
        successful_enrichments: 0,
        failed_enrichments: 0,
        total_enrichment_time_ms: 0,
        avg_enrichment_time_ms: 0.0,
        by_type: %{}
      },
      scoring: %{
        engagement_scores: 0,
        intent_scores: 0,
        avg_engagement_score: 0.0,
        avg_intent_score: 0.0,
        total_engagement_score: 0.0,
        total_intent_score: 0.0
      },
      storage: %{
        writes: 0,
        reads: 0,
        write_time_ms: 0,
        read_time_ms: 0
      },
      compliance: %{
        decisions: 0,
        allowed: 0,
        blocked: 0,
        limited: 0
      }
    }
  end

  defp update_metrics(metrics, [:visitor_intelligence, :pipeline, :event_received], measurements, _metadata) do
    put_in(metrics, [:pipeline, :events_received], metrics.pipeline.events_received + (Map.get(measurements, :count, 1)))
  end

  defp update_metrics(metrics, [:visitor_intelligence, :pipeline, :event_processed], measurements, _metadata) do
    pipeline = metrics.pipeline
    new_processed = pipeline.events_processed + 1
    new_total_time = pipeline.total_processing_time_ms + (Map.get(measurements, :duration_ms, 0))
    new_avg = if new_processed > 0, do: new_total_time / new_processed, else: 0.0

    %{metrics | pipeline: %{pipeline |
      events_processed: new_processed,
      total_processing_time_ms: new_total_time,
      avg_processing_time_ms: Float.round(new_avg, 2)
    }}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :pipeline, :batch_processed], measurements, _metadata) do
    put_in(metrics, [:pipeline, :batches_processed], metrics.pipeline.batches_processed + 1)
    |> update_in([:pipeline, :events_processed], &(&1 + (Map.get(measurements, :batch_size, 0))))
  end

  defp update_metrics(metrics, [:visitor_intelligence, :enrichment, :start], _measurements, _metadata) do
    put_in(metrics, [:enrichment, :total_enrichments], metrics.enrichment.total_enrichments + 1)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :enrichment, :stop], measurements, metadata) do
    enrichment = metrics.enrichment
    new_successful = enrichment.successful_enrichments + 1
    new_total_time = enrichment.total_enrichment_time_ms + (Map.get(measurements, :duration_ms, 0))
    new_avg = if new_successful > 0, do: new_total_time / new_successful, else: 0.0

    enrichment_type = Map.get(metadata, :type, :unknown)
    by_type = Map.update(enrichment.by_type, enrichment_type, 1, &(&1 + 1))

    %{metrics | enrichment: %{enrichment |
      successful_enrichments: new_successful,
      total_enrichment_time_ms: new_total_time,
      avg_enrichment_time_ms: Float.round(new_avg, 2),
      by_type: by_type
    }}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :enrichment, :error], _measurements, metadata) do
    enrichment = metrics.enrichment
    enrichment_type = Map.get(metadata, :type, :unknown)
    by_type = Map.update(enrichment.by_type, :"#{enrichment_type}_errors", 1, &(&1 + 1))

    %{metrics | enrichment: %{enrichment |
      failed_enrichments: enrichment.failed_enrichments + 1,
      by_type: by_type
    }}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :scoring, :engagement], measurements, _metadata) do
    scoring = metrics.scoring
    new_count = scoring.engagement_scores + 1
    new_total = scoring.total_engagement_score + (Map.get(measurements, :score, 0))
    new_avg = if new_count > 0, do: new_total / new_count, else: 0.0

    %{metrics | scoring: %{scoring |
      engagement_scores: new_count,
      total_engagement_score: new_total,
      avg_engagement_score: Float.round(new_avg, 3)
    }}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :scoring, :intent], measurements, _metadata) do
    scoring = metrics.scoring
    new_count = scoring.intent_scores + 1
    new_total = scoring.total_intent_score + (Map.get(measurements, :score, 0))
    new_avg = if new_count > 0, do: new_total / new_count, else: 0.0

    %{metrics | scoring: %{scoring |
      intent_scores: new_count,
      total_intent_score: new_total,
      avg_intent_score: Float.round(new_avg, 3)
    }}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :compliance, :decision], _measurements, metadata) do
    compliance = metrics.compliance

    updated = case Map.get(metadata, :decision) do
      :allowed -> %{compliance | decisions: compliance.decisions + 1, allowed: compliance.allowed + 1}
      :limited -> %{compliance | decisions: compliance.decisions + 1, limited: compliance.limited + 1}
      _ -> %{compliance | decisions: compliance.decisions + 1}
    end

    %{metrics | compliance: updated}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :compliance, :blocked], _measurements, _metadata) do
    compliance = metrics.compliance
    %{metrics | compliance: %{compliance |
      decisions: compliance.decisions + 1,
      blocked: compliance.blocked + 1
    }}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :storage, :write], measurements, _metadata) do
    storage = metrics.storage
    %{metrics | storage: %{storage |
      writes: storage.writes + 1,
      write_time_ms: storage.write_time_ms + (Map.get(measurements, :duration_ms, 0))
    }}
  end

  defp update_metrics(metrics, [:visitor_intelligence, :storage, :read], measurements, _metadata) do
    storage = metrics.storage
    %{metrics | storage: %{storage |
      reads: storage.reads + 1,
      read_time_ms: storage.read_time_ms + (Map.get(measurements, :duration_ms, 0))
    }}
  end

  defp update_metrics(metrics, _event_name, _measurements, _metadata), do: metrics

  defp uptime_seconds(state) do
    DateTime.diff(DateTime.utc_now(), state.started_at, :second)
  end

  defp schedule_aggregation do
    Process.send_after(self(), :aggregate, :timer.minutes(5))
  end

  defp aggregate_metrics(metrics, aggregations) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
    hour_key = DateTime.truncate(timestamp, :second) |> Map.put(:minute, 0) |> Map.put(:second, 0)

    hourly = Map.put(aggregations.hourly, hour_key, %{
      events_processed: metrics.pipeline.events_processed,
      enrichments: metrics.enrichment.successful_enrichments,
      avg_engagement: metrics.scoring.avg_engagement_score,
      avg_intent: metrics.scoring.avg_intent_score
    })

    # Keep only last 24 hours
    hourly = hourly
      |> Enum.sort_by(fn {k, _v} -> k end, {:desc, DateTime})
      |> Enum.take(24)
      |> Map.new()

    %{aggregations | hourly: hourly}
  end

  defp log_metrics_summary(metrics) do
    Logger.info("""
    [Telemetry] Visitor Intelligence Summary:
      Pipeline: #{metrics.pipeline.events_processed} events (#{metrics.pipeline.avg_processing_time_ms}ms avg)
      Enrichment: #{metrics.enrichment.successful_enrichments} successful, #{metrics.enrichment.failed_enrichments} failed
      Scoring: Engagement avg=#{metrics.scoring.avg_engagement_score}, Intent avg=#{metrics.scoring.avg_intent_score}
      Compliance: #{metrics.compliance.allowed} allowed, #{metrics.compliance.blocked} blocked
    """)
  end
end
