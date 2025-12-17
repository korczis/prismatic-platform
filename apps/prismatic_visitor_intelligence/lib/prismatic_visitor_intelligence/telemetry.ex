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
    # System Health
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
    [:visitor_intelligence, :compliance, :blocked],

    # NEW: Epistemic Honesty Metrics
    [:visitor_intelligence, :abstention, :unknown],
    [:visitor_intelligence, :abstention, :insufficient_confidence],
    [:visitor_intelligence, :abstention, :role_cluster_only],
    [:visitor_intelligence, :abstention, :legal_risk],
    [:visitor_intelligence, :abstention, :proceed],
    [:visitor_intelligence, :provider, :disagreement],
    [:visitor_intelligence, :provider, :agreement],
    [:visitor_intelligence, :signal, :coverage],
    [:visitor_intelligence, :entropy, :calculated]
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
  Emit abstention metric (epistemic honesty).

  Tracks when system refuses to make inference due to insufficient data quality.

  ## Examples

      emit_abstention(:insufficient_confidence, %{
        reason: "High provider disagreement",
        signal_density: 0.3,
        session_id: "sess_123"
      })
  """
  @spec emit_abstention(atom(), map()) :: :ok
  def emit_abstention(abstention_state, metadata \\ %{}) do
    event_name = [:visitor_intelligence, :abstention, abstention_state]

    :telemetry.execute(event_name, %{count: 1}, metadata)
  end

  @doc """
  Emit provider disagreement metric.

  Tracks when multiple data providers return conflicting information.

  ## Examples

      emit_provider_disagreement(["ip_vs_enrichment", "data_age_180_days"], %{
        conflict_rate: 0.67,
        session_id: "sess_123"
      })
  """
  @spec emit_provider_disagreement([String.t()], map()) :: :ok
  def emit_provider_disagreement(conflicts, metadata \\ %{}) when is_list(conflicts) do
    :telemetry.execute(
      [:visitor_intelligence, :provider, :disagreement],
      %{count: 1, conflict_count: length(conflicts)},
      Map.put(metadata, :conflicts, conflicts)
    )
  end

  @doc """
  Emit provider agreement metric.

  Tracks when multiple data providers return consistent information.
  """
  @spec emit_provider_agreement(map()) :: :ok
  def emit_provider_agreement(metadata \\ %{}) do
    :telemetry.execute(
      [:visitor_intelligence, :provider, :agreement],
      %{count: 1},
      metadata
    )
  end

  @doc """
  Emit signal coverage metric.

  Tracks number of independent data sources available for inference.

  ## Examples

      emit_signal_coverage(4, %{
        session_id: "sess_123",
        sources: ["ip", "behavioral", "enrichment", "email"]
      })
  """
  @spec emit_signal_coverage(non_neg_integer(), map()) :: :ok
  def emit_signal_coverage(source_count, metadata \\ %{}) do
    :telemetry.execute(
      [:visitor_intelligence, :signal, :coverage],
      %{source_count: source_count},
      metadata
    )
  end

  @doc """
  Emit entropy metric (uncertainty measurement).

  Shannon entropy ranging from 0.0 (certain) to 1.0 (maximum uncertainty).

  ## Examples

      emit_entropy(0.67, %{
        session_id: "sess_123",
        role_hypotheses: 5
      })
  """
  @spec emit_entropy(float(), map()) :: :ok
  def emit_entropy(entropy, metadata \\ %{}) do
    :telemetry.execute(
      [:visitor_intelligence, :entropy, :calculated],
      %{entropy: entropy},
      metadata
    )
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
      # Tier 1: System Health (What the System Does)
      system_health: %{
        pipeline: %{
          events_received: 0,
          events_processed: 0,
          events_failed: 0,
          batches_processed: 0,
          total_latency_ms: 0,
          avg_latency_ms: 0.0
        },
        storage: %{
          write_operations: 0,
          read_operations: 0,
          write_latency_ms: 0,
          read_latency_ms: 0,
          cache_hit_rate: 0.0  # RENAMED from "hit_rate"
        },
        enrichment: %{
          api_calls_attempted: 0,      # RENAMED from total_enrichments
          api_calls_successful: 0,      # RENAMED - HTTP 200 (not data quality)
          api_calls_failed: 0,          # RENAMED - HTTP 4xx/5xx
          api_error_rate: 0.0,
          total_api_latency_ms: 0,
          avg_api_latency_ms: 0.0,
          by_provider: %{}
        }
      },

      # Tier 2: Signal Quality (What Data We Have)
      signal_quality: %{
        coverage: %{
          visitors_with_ip_data: 0,
          visitors_with_enrichment_data: 0,
          visitors_with_behavioral_data: 0,
          visitors_with_email: 0,
          visitors_with_3plus_sources: 0  # SIGNAL COVERAGE
        },
        freshness: %{
          enrichment_age_0_30: 0,
          enrichment_age_31_90: 0,
          enrichment_age_91_180: 0,
          enrichment_age_180plus: 0  # STALE DATA
        },
        provider_agreement: %{
          single_provider_sessions: 0,
          multi_provider_sessions: 0,
          providers_agree: 0,
          providers_disagree: 0,      # CONFLICTS
          disagreement_rate: 0.0
        }
      },

      # Tier 3: Inference Characteristics (How Certain We Are)
      inference_characteristics: %{
        abstention: %{
          total_attempts: 0,
          abstained_unknown: 0,
          abstained_insufficient_confidence: 0,
          abstained_role_cluster_only: 0,
          abstained_legal_risk: 0,
          proceeded_with_inference: 0,
          abstention_rate: 0.0  # PRIMARY EPISTEMIC HONESTY METRIC
        },
        confidence_distribution: initialize_histogram(10),
        entropy_distribution: initialize_histogram(10),
        role_inference: %{
          inferences_with_role: 0,
          inferences_with_cluster: 0,
          inferences_abstained: 0,
          total_entropy: 0.0,
          avg_entropy: 0.0,         # RENAMED from avg_confidence
          high_entropy_count: 0,
          high_entropy_rate: 0.0    # % with entropy > 0.7
        }
      },

      # Tier 4: Business Activity (What Happened)
      business_activity: %{
        sessions: %{
          total_sessions: 0,
          new_visitors: 0,
          returning_visitors: 0,
          return_rate: 0.0
        },
        engagement: %{
          scores_calculated: 0,
          score_distribution: initialize_histogram(10),
          total_score: 0.0,
          median_score: 0.0  # RENAMED from avg_score
        },
        intent: %{
          scores_calculated: 0,
          score_distribution: initialize_histogram(10),
          total_score: 0.0,
          median_score: 0.0  # RENAMED from avg_score
        },
        identification: %{
          business_ip_detected: 0,
          business_ip_rate: 0.0,
          role_hypothesis_generated: 0,
          role_hypothesis_abstained: 0,
          role_inference_rate: 0.0
        },
        compliance: %{
          consent_decisions: 0,  # RENAMED from decisions
          consent_allowed: 0,    # RENAMED from allowed
          consent_blocked: 0,    # RENAMED from blocked
          consent_limited: 0,    # RENAMED from limited
          gdpr_abstentions: 0    # NEW
        }
      }
    }
  end

  defp initialize_histogram(buckets) do
    0..(buckets - 1)
    |> Enum.map(fn i -> {:"bucket_#{i * 10}_#{(i + 1) * 10}", 0} end)
    |> Map.new()
  end

  defp update_metrics(metrics, [:visitor_intelligence, :pipeline, :event_received], measurements, _metadata) do
    pipeline = metrics.system_health.pipeline
    new_pipeline = %{pipeline | events_received: pipeline.events_received + Map.get(measurements, :count, 1)}
    put_in(metrics, [:system_health, :pipeline], new_pipeline)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :pipeline, :event_processed], measurements, _metadata) do
    pipeline = metrics.system_health.pipeline
    new_processed = pipeline.events_processed + 1
    new_total_time = pipeline.total_latency_ms + Map.get(measurements, :duration_ms, 0)
    new_avg = if new_processed > 0, do: new_total_time / new_processed, else: 0.0

    new_pipeline = %{pipeline |
      events_processed: new_processed,
      total_latency_ms: new_total_time,
      avg_latency_ms: Float.round(new_avg, 2)
    }

    put_in(metrics, [:system_health, :pipeline], new_pipeline)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :pipeline, :batch_processed], measurements, _metadata) do
    pipeline = metrics.system_health.pipeline
    batch_size = Map.get(measurements, :batch_size, 0)

    new_pipeline = %{pipeline |
      batches_processed: pipeline.batches_processed + 1,
      events_processed: pipeline.events_processed + batch_size
    }

    put_in(metrics, [:system_health, :pipeline], new_pipeline)
  end

  # Tier 1: System Health - Enrichment handlers
  defp update_metrics(metrics, [:visitor_intelligence, :enrichment, :start], _measurements, _metadata) do
    enrichment = metrics.system_health.enrichment
    new_enrichment = %{enrichment | api_calls_attempted: enrichment.api_calls_attempted + 1}
    put_in(metrics, [:system_health, :enrichment], new_enrichment)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :enrichment, :stop], measurements, metadata) do
    enrichment = metrics.system_health.enrichment
    new_successful = enrichment.api_calls_successful + 1
    new_total_time = enrichment.total_api_latency_ms + Map.get(measurements, :duration_ms, 0)
    new_avg = if new_successful > 0, do: new_total_time / new_successful, else: 0.0

    provider = Map.get(metadata, :provider, :unknown)
    by_provider = Map.update(enrichment.by_provider, provider, 1, &(&1 + 1))

    new_enrichment = %{enrichment |
      api_calls_successful: new_successful,
      total_api_latency_ms: new_total_time,
      avg_api_latency_ms: Float.round(new_avg, 2),
      by_provider: by_provider
    }

    # Calculate error rate
    total_calls = new_enrichment.api_calls_successful + new_enrichment.api_calls_failed
    error_rate = if total_calls > 0, do: new_enrichment.api_calls_failed / total_calls, else: 0.0
    new_enrichment = %{new_enrichment | api_error_rate: Float.round(error_rate, 3)}

    put_in(metrics, [:system_health, :enrichment], new_enrichment)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :enrichment, :error], _measurements, metadata) do
    enrichment = metrics.system_health.enrichment
    provider = Map.get(metadata, :provider, :unknown)
    by_provider = Map.update(enrichment.by_provider, :"#{provider}_errors", 1, &(&1 + 1))

    new_enrichment = %{enrichment |
      api_calls_failed: enrichment.api_calls_failed + 1,
      by_provider: by_provider
    }

    # Recalculate error rate
    total_calls = new_enrichment.api_calls_successful + new_enrichment.api_calls_failed
    error_rate = if total_calls > 0, do: new_enrichment.api_calls_failed / total_calls, else: 0.0
    new_enrichment = %{new_enrichment | api_error_rate: Float.round(error_rate, 3)}

    put_in(metrics, [:system_health, :enrichment], new_enrichment)
  end

  # Tier 1: System Health - Storage handlers
  defp update_metrics(metrics, [:visitor_intelligence, :storage, :write], measurements, _metadata) do
    storage = metrics.system_health.storage
    new_storage = %{storage |
      write_operations: storage.write_operations + 1,
      write_latency_ms: storage.write_latency_ms + Map.get(measurements, :duration_ms, 0)
    }
    put_in(metrics, [:system_health, :storage], new_storage)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :storage, :read], measurements, _metadata) do
    storage = metrics.system_health.storage
    new_storage = %{storage |
      read_operations: storage.read_operations + 1,
      read_latency_ms: storage.read_latency_ms + Map.get(measurements, :duration_ms, 0)
    }
    put_in(metrics, [:system_health, :storage], new_storage)
  end

  # Tier 2: Signal Quality - Provider agreement handlers
  defp update_metrics(metrics, [:visitor_intelligence, :provider, :agreement], _measurements, _metadata) do
    agreement = metrics.signal_quality.provider_agreement
    new_agreement = %{agreement | providers_agree: agreement.providers_agree + 1}

    # Recalculate disagreement rate
    total = new_agreement.providers_agree + new_agreement.providers_disagree
    rate = if total > 0, do: new_agreement.providers_disagree / total, else: 0.0
    new_agreement = %{new_agreement | disagreement_rate: Float.round(rate, 3)}

    put_in(metrics, [:signal_quality, :provider_agreement], new_agreement)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :provider, :disagreement], measurements, _metadata) do
    agreement = metrics.signal_quality.provider_agreement
    conflict_count = Map.get(measurements, :conflict_count, 1)
    new_agreement = %{agreement | providers_disagree: agreement.providers_disagree + conflict_count}

    # Recalculate disagreement rate
    total = new_agreement.providers_agree + new_agreement.providers_disagree
    rate = if total > 0, do: new_agreement.providers_disagree / total, else: 0.0
    new_agreement = %{new_agreement | disagreement_rate: Float.round(rate, 3)}

    put_in(metrics, [:signal_quality, :provider_agreement], new_agreement)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :signal, :coverage], measurements, _metadata) do
    coverage = metrics.signal_quality.coverage
    source_count = Map.get(measurements, :source_count, 0)

    new_coverage = if source_count >= 3 do
      %{coverage | visitors_with_3plus_sources: coverage.visitors_with_3plus_sources + 1}
    else
      coverage
    end

    put_in(metrics, [:signal_quality, :coverage], new_coverage)
  end

  # Tier 3: Inference Characteristics - Abstention handlers (PRIMARY EPISTEMIC HONESTY)
  defp update_metrics(metrics, [:visitor_intelligence, :abstention, :unknown], _measurements, _metadata) do
    abstention = metrics.inference_characteristics.abstention
    new_abstention = %{abstention |
      total_attempts: abstention.total_attempts + 1,
      abstained_unknown: abstention.abstained_unknown + 1
    }

    # Recalculate abstention rate (PRIMARY METRIC)
    total_abstained = new_abstention.abstained_unknown +
                      new_abstention.abstained_insufficient_confidence +
                      new_abstention.abstained_role_cluster_only +
                      new_abstention.abstained_legal_risk

    rate = if new_abstention.total_attempts > 0 do
      total_abstained / new_abstention.total_attempts
    else
      0.0
    end

    new_abstention = %{new_abstention | abstention_rate: Float.round(rate, 3)}
    put_in(metrics, [:inference_characteristics, :abstention], new_abstention)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :abstention, :insufficient_confidence], _measurements, _metadata) do
    abstention = metrics.inference_characteristics.abstention
    new_abstention = %{abstention |
      total_attempts: abstention.total_attempts + 1,
      abstained_insufficient_confidence: abstention.abstained_insufficient_confidence + 1
    }

    # Recalculate abstention rate
    total_abstained = new_abstention.abstained_unknown +
                      new_abstention.abstained_insufficient_confidence +
                      new_abstention.abstained_role_cluster_only +
                      new_abstention.abstained_legal_risk

    rate = if new_abstention.total_attempts > 0 do
      total_abstained / new_abstention.total_attempts
    else
      0.0
    end

    new_abstention = %{new_abstention | abstention_rate: Float.round(rate, 3)}
    put_in(metrics, [:inference_characteristics, :abstention], new_abstention)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :abstention, :role_cluster_only], _measurements, _metadata) do
    abstention = metrics.inference_characteristics.abstention
    new_abstention = %{abstention |
      total_attempts: abstention.total_attempts + 1,
      abstained_role_cluster_only: abstention.abstained_role_cluster_only + 1
    }

    # Recalculate abstention rate
    total_abstained = new_abstention.abstained_unknown +
                      new_abstention.abstained_insufficient_confidence +
                      new_abstention.abstained_role_cluster_only +
                      new_abstention.abstained_legal_risk

    rate = if new_abstention.total_attempts > 0 do
      total_abstained / new_abstention.total_attempts
    else
      0.0
    end

    new_abstention = %{new_abstention | abstention_rate: Float.round(rate, 3)}
    put_in(metrics, [:inference_characteristics, :abstention], new_abstention)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :abstention, :legal_risk], _measurements, _metadata) do
    abstention = metrics.inference_characteristics.abstention
    new_abstention = %{abstention |
      total_attempts: abstention.total_attempts + 1,
      abstained_legal_risk: abstention.abstained_legal_risk + 1
    }

    # Recalculate abstention rate
    total_abstained = new_abstention.abstained_unknown +
                      new_abstention.abstained_insufficient_confidence +
                      new_abstention.abstained_role_cluster_only +
                      new_abstention.abstained_legal_risk

    rate = if new_abstention.total_attempts > 0 do
      total_abstained / new_abstention.total_attempts
    else
      0.0
    end

    new_abstention = %{new_abstention | abstention_rate: Float.round(rate, 3)}
    put_in(metrics, [:inference_characteristics, :abstention], new_abstention)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :abstention, :proceed], _measurements, _metadata) do
    abstention = metrics.inference_characteristics.abstention
    new_abstention = %{abstention |
      total_attempts: abstention.total_attempts + 1,
      proceeded_with_inference: abstention.proceeded_with_inference + 1
    }

    # Recalculate abstention rate
    total_abstained = new_abstention.abstained_unknown +
                      new_abstention.abstained_insufficient_confidence +
                      new_abstention.abstained_role_cluster_only +
                      new_abstention.abstained_legal_risk

    rate = if new_abstention.total_attempts > 0 do
      total_abstained / new_abstention.total_attempts
    else
      0.0
    end

    new_abstention = %{new_abstention | abstention_rate: Float.round(rate, 3)}
    put_in(metrics, [:inference_characteristics, :abstention], new_abstention)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :entropy, :calculated], measurements, _metadata) do
    role_inference = metrics.inference_characteristics.role_inference
    entropy_value = Map.get(measurements, :entropy, 0.0)

    new_total_entropy = role_inference.total_entropy + entropy_value
    new_count = role_inference.inferences_with_role + 1
    new_avg = if new_count > 0, do: new_total_entropy / new_count, else: 0.0

    # Track high entropy (> 0.7)
    new_high_count = if entropy_value > 0.7 do
      role_inference.high_entropy_count + 1
    else
      role_inference.high_entropy_count
    end

    new_high_rate = if new_count > 0, do: new_high_count / new_count, else: 0.0

    new_role_inference = %{role_inference |
      total_entropy: new_total_entropy,
      avg_entropy: Float.round(new_avg, 3),
      high_entropy_count: new_high_count,
      high_entropy_rate: Float.round(new_high_rate, 3),
      inferences_with_role: new_count
    }

    put_in(metrics, [:inference_characteristics, :role_inference], new_role_inference)
  end

  # Tier 4: Business Activity - Engagement/Intent handlers
  defp update_metrics(metrics, [:visitor_intelligence, :scoring, :engagement], measurements, _metadata) do
    engagement = metrics.business_activity.engagement
    score = Map.get(measurements, :score, 0.0)

    new_count = engagement.scores_calculated + 1
    new_total = engagement.total_score + score

    # Update histogram
    bucket_index = min(trunc(score * 10), 9)
    bucket_key = :"bucket_#{bucket_index * 10}_#{(bucket_index + 1) * 10}"
    new_distribution = Map.update(engagement.score_distribution, bucket_key, 1, &(&1 + 1))

    new_engagement = %{engagement |
      scores_calculated: new_count,
      total_score: new_total,
      score_distribution: new_distribution
    }

    put_in(metrics, [:business_activity, :engagement], new_engagement)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :scoring, :intent], measurements, _metadata) do
    intent = metrics.business_activity.intent
    score = Map.get(measurements, :score, 0.0)

    new_count = intent.scores_calculated + 1
    new_total = intent.total_score + score

    # Update histogram
    bucket_index = min(trunc(score * 10), 9)
    bucket_key = :"bucket_#{bucket_index * 10}_#{(bucket_index + 1) * 10}"
    new_distribution = Map.update(intent.score_distribution, bucket_key, 1, &(&1 + 1))

    new_intent = %{intent |
      scores_calculated: new_count,
      total_score: new_total,
      score_distribution: new_distribution
    }

    put_in(metrics, [:business_activity, :intent], new_intent)
  end

  # Tier 4: Business Activity - Compliance handlers
  defp update_metrics(metrics, [:visitor_intelligence, :compliance, :decision], _measurements, metadata) do
    compliance = metrics.business_activity.compliance

    updated = case Map.get(metadata, :decision) do
      :allowed -> %{compliance |
        consent_decisions: compliance.consent_decisions + 1,
        consent_allowed: compliance.consent_allowed + 1
      }
      :limited -> %{compliance |
        consent_decisions: compliance.consent_decisions + 1,
        consent_limited: compliance.consent_limited + 1
      }
      _ -> %{compliance | consent_decisions: compliance.consent_decisions + 1}
    end

    put_in(metrics, [:business_activity, :compliance], updated)
  end

  defp update_metrics(metrics, [:visitor_intelligence, :compliance, :blocked], _measurements, _metadata) do
    compliance = metrics.business_activity.compliance
    new_compliance = %{compliance |
      consent_decisions: compliance.consent_decisions + 1,
      consent_blocked: compliance.consent_blocked + 1
    }
    put_in(metrics, [:business_activity, :compliance], new_compliance)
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
      # Tier 1: System Health
      events_processed: metrics.system_health.pipeline.events_processed,
      api_calls_successful: metrics.system_health.enrichment.api_calls_successful,
      api_error_rate: metrics.system_health.enrichment.api_error_rate,

      # Tier 2: Signal Quality (NEW)
      providers_disagree_rate: metrics.signal_quality.provider_agreement.disagreement_rate,
      signal_coverage_3plus: metrics.signal_quality.coverage.visitors_with_3plus_sources,

      # Tier 3: Inference Characteristics (NEW - PRIMARY EPISTEMIC HONESTY)
      abstention_rate: metrics.inference_characteristics.abstention.abstention_rate,
      avg_entropy: metrics.inference_characteristics.role_inference.avg_entropy,
      high_entropy_rate: metrics.inference_characteristics.role_inference.high_entropy_rate,

      # Tier 4: Business Activity
      engagement_median: calculate_median(metrics.business_activity.engagement.score_distribution),
      intent_median: calculate_median(metrics.business_activity.intent.score_distribution)
    })

    # Keep only last 24 hours
    hourly = hourly
      |> Enum.sort_by(fn {k, _v} -> k end, {:desc, DateTime})
      |> Enum.take(24)
      |> Map.new()

    %{aggregations | hourly: hourly}
  end

  defp calculate_median(distribution) when is_map(distribution) do
    # Calculate median from histogram buckets using cumulative distribution
    total = distribution |> Map.values() |> Enum.sum()

    if total == 0 do
      0.0
    else
      target = total / 2

      # Sort buckets by their range midpoint and find median
      distribution
      |> Enum.sort_by(fn {bucket, _count} -> parse_bucket_midpoint(bucket) end)
      |> Enum.reduce_while({0, 0.0}, fn {bucket, count}, {cumulative, _median} ->
        new_cumulative = cumulative + count
        if new_cumulative >= target do
          {:halt, {new_cumulative, parse_bucket_midpoint(bucket)}}
        else
          {:cont, {new_cumulative, 0.0}}
        end
      end)
      |> elem(1)
    end
  end

  defp parse_bucket_midpoint(bucket) when is_binary(bucket) do
    # Parse bucket format like "0.0-0.1", "0.5-0.6", etc.
    case String.split(bucket, "-") do
      [low, high] ->
        {low_val, _} = Float.parse(low)
        {high_val, _} = Float.parse(high)
        (low_val + high_val) / 2
      _ ->
        # Fallback for unexpected format
        0.5
    end
  end
  defp parse_bucket_midpoint(bucket) when is_atom(bucket) do
    # Handle atom buckets like :low, :medium, :high
    case bucket do
      :low -> 0.25
      :medium -> 0.5
      :high -> 0.75
      _ -> 0.5
    end
  end
  defp parse_bucket_midpoint(_), do: 0.5

  defp log_metrics_summary(metrics) do
    Logger.info("""
    [Telemetry] HAWKEYE Visitor Intelligence Summary (4-Tier Epistemic Honesty):

      🔧 Tier 1 - System Health (What the System Does):
        Pipeline: #{metrics.system_health.pipeline.events_processed} events (#{metrics.system_health.pipeline.avg_latency_ms}ms avg)
        Enrichment: #{metrics.system_health.enrichment.api_calls_successful} API successes, #{metrics.system_health.enrichment.api_calls_failed} failures (#{Float.round(metrics.system_health.enrichment.api_error_rate * 100, 1)}% error rate)
        Storage: #{metrics.system_health.storage.write_operations} writes, #{metrics.system_health.storage.read_operations} reads

      📊 Tier 2 - Signal Quality (What Data We Have):
        Coverage: #{metrics.signal_quality.coverage.visitors_with_3plus_sources} visitors with ≥3 sources
        Provider Agreement: #{metrics.signal_quality.provider_agreement.providers_agree} agree, #{metrics.signal_quality.provider_agreement.providers_disagree} disagree (#{Float.round(metrics.signal_quality.provider_agreement.disagreement_rate * 100, 1)}% conflict rate)

      🎯 Tier 3 - Inference Characteristics (How Certain We Are):
        ⚠️  PRIMARY METRIC - Abstention Rate: #{Float.round(metrics.inference_characteristics.abstention.abstention_rate * 100, 1)}%
        Abstentions: #{metrics.inference_characteristics.abstention.abstained_unknown} unknown, #{metrics.inference_characteristics.abstention.abstained_insufficient_confidence} low confidence, #{metrics.inference_characteristics.abstention.abstained_role_cluster_only} cluster only, #{metrics.inference_characteristics.abstention.abstained_legal_risk} legal risk
        Entropy: avg=#{metrics.inference_characteristics.role_inference.avg_entropy}, high-entropy rate=#{Float.round(metrics.inference_characteristics.role_inference.high_entropy_rate * 100, 1)}%

      💼 Tier 4 - Business Activity (What Happened):
        Engagement: #{metrics.business_activity.engagement.scores_calculated} scores calculated
        Intent: #{metrics.business_activity.intent.scores_calculated} scores calculated
        Compliance: #{metrics.business_activity.compliance.consent_allowed} allowed, #{metrics.business_activity.compliance.consent_blocked} blocked
    """)
  end
end
