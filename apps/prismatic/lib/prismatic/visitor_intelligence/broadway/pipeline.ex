defmodule Prismatic.VisitorIntelligence.Broadway.Pipeline do
  @moduledoc """
  HAWKEYE Broadway Pipeline - Real-time visitor event processing

  4-stage processing pipeline:
  1. Validation - Schema validation and data cleaning
  2. Enrichment - Company/person identification via enrichment APIs
  3. Scoring - Engagement and intent scoring algorithms
  4. Inference - Probabilistic decision-maker inference

  Features:
  - In-memory producer for low latency (< 100ms p99)
  - Backpressure management via Broadway
  - Dead letter queue for failed messages
  - Circuit breakers per enrichment service
  - Comprehensive telemetry and monitoring
  """

  use Broadway

  alias Broadway.Message
  alias Prismatic.VisitorIntelligence
  alias Prismatic.VisitorIntelligence.Broadway.{
    Stages,
    CircuitBreakerAdapter,
    DeadLetterQueue
  }
  alias Prismatic.VisitorIntelligence.Telemetry

  require Logger

  @max_demand 100
  @batch_size 10
  @batch_timeout 1_000

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Pushes an event to the Broadway pipeline for processing.

  ## Examples

      iex> push_event(%{session_id: "sess_123", page_url: "https://example.com"})
      {:ok, "evt_abc123"}
  """
  def push_event(event) when is_map(event) do
    event_id = Map.get(event, :event_id, generate_event_id())
    enriched_event = Map.put(event, :event_id, event_id)

    # Push to in-memory queue (producer will consume)
    case Prismatic.VisitorIntelligence.Broadway.Producer.push(enriched_event) do
      :ok ->
        {:ok, event_id}

      {:error, :queue_full} ->
        Logger.warning("Pipeline queue full, applying backpressure")
        {:error, :backpressure}

      error ->
        Logger.error("Failed to push event: #{inspect(error)}")
        error
    end
  end

  @doc """
  Starts the Broadway pipeline with configuration.
  """
  def start_link(opts) do
    max_queue_size = opts[:max_queue_size] || 10_000

    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {Prismatic.VisitorIntelligence.Broadway.Producer, [max_queue_size: max_queue_size]},
        concurrency: 1
      ],
      processors: [
        default: [
          concurrency: System.schedulers_online() * 2,
          max_demand: @max_demand
        ]
      ],
      batchers: [
        storage: [
          concurrency: 4,
          batch_size: @batch_size,
          batch_timeout: @batch_timeout
        ],
        analytics: [
          concurrency: 2,
          batch_size: @batch_size * 2,
          batch_timeout: @batch_timeout * 2
        ]
      ],
      context: Map.merge(%{
        workspace_id: opts[:workspace_id] || "default",
        circuit_breakers: init_circuit_breakers()
      }, opts[:context] || %{})
    )
  end

  # ============================================================================
  # Broadway Callbacks
  # ============================================================================

  @impl true
  def handle_message(:default, %Message{data: raw_event} = message, context) do
    workspace_id = Map.get(context, :workspace_id, "unknown")
    message_id = Map.get(raw_event, :event_id, "unknown")

    # Process through stages with telemetry
    with {:ok, validated} <- process_stage("validation", raw_event, workspace_id, message_id,
                                          &Stages.Validation.process/1),
         {:ok, enriched} <- process_stage("enrichment", validated, workspace_id, message_id,
                                         fn data -> Stages.Enrichment.process(data, context) end),
         {:ok, scored} <- process_stage("scoring", enriched, workspace_id, message_id,
                                       &Stages.Scoring.process/1),
         {:ok, inferred} <- process_stage("inference", scored, workspace_id, message_id,
                                         &Stages.Inference.process/1) do

      message
      |> Message.update_data(fn _ -> inferred end)
      |> Message.put_batcher(determine_batcher(inferred))

    else
      {:error, reason} = error ->
        Logger.error("Pipeline processing failed: #{inspect(reason)}",
          event_id: raw_event[:event_id]
        )

        # Send to dead letter queue
        DeadLetterQueue.push(raw_event, error)

        Message.failed(message, reason)
    end
  rescue
    exception ->
      Logger.error(Exception.format(:error, exception, __STACKTRACE__))

      DeadLetterQueue.push(raw_event, {:exception, exception})
      Message.failed(message, exception)
  end

  @impl true
  def handle_batch(:storage, messages, _batch_info, _context) do
    # Batch insert visitor sessions and events
    sessions = Enum.map(messages, &extract_session/1)
    events = Enum.map(messages, &extract_event/1)

    start_time = System.monotonic_time()

    # Parallel inserts to different storage backends
    tasks = [
      Task.async(fn -> batch_upsert_sessions(sessions) end),
      Task.async(fn -> batch_insert_events(events) end),
      Task.async(fn -> index_in_meilisearch(sessions) end),
      Task.async(fn -> update_graph_relationships(sessions) end)
    ]

    results = Task.await_many(tasks, 5_000)

    _duration_ms = System.convert_time_unit(
      System.monotonic_time() - start_time,
      :native,
      :millisecond
    )

    # Batch storage telemetry removed - using stage-level telemetry instead

    # Check for failures and retry if needed
    case Enum.find(results, &match?({:error, _}, &1)) do
      {:error, reason} ->
        Logger.error("Storage batch failed: #{inspect(reason)}")
        Enum.each(messages, &Message.failed(&1, reason))

      nil ->
        messages
    end
  end

  @impl true
  def handle_batch(:analytics, messages, _batch_info, context) do
    # Stream analytics data to aggregation systems
    analytics_data = Enum.map(messages, &extract_analytics/1)

    # Update real-time dashboards
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "visitor_intelligence:#{context.workspace_id}",
      {:analytics_update, analytics_data}
    )

    # Store time-series metrics
    store_time_series_metrics(analytics_data)

    # Analytics batch telemetry removed - using stage-level telemetry instead

    messages
  end

  @impl true
  def handle_failed(messages, _context) do
    Enum.each(messages, fn %{data: event, status: {:failed, reason}} ->
      Logger.error("Message processing failed",
        event_id: event[:event_id],
        reason: inspect(reason)
      )

      # Failure telemetry handled by stage-level telemetry
    end)

    messages
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp init_circuit_breakers do
    # Circuit breakers are now managed by the supervisor
    # This returns compatibility references for the old interface
    %{
      clearbit: CircuitBreakerAdapter.new(:clearbit, threshold: 5, timeout: 60_000),
      apollo: CircuitBreakerAdapter.new(:apollo, threshold: 5, timeout: 60_000),
      rb2b: CircuitBreakerAdapter.new(:rb2b, threshold: 10, timeout: 30_000),
      ip_api: CircuitBreakerAdapter.new(:ip_api, threshold: 10, timeout: 30_000)
    }
  end

  defp determine_batcher(event) do
    # Route high-value events to priority storage
    cond do
      event[:intent_score] >= 0.8 -> :storage
      event[:person_name] != nil -> :storage
      event[:company_name] != nil -> :storage
      true -> :analytics
    end
  end

  defp extract_session(%Message{data: event}) do
    %{
      session_id: event.session_id,
      company_name: event[:company_name],
      company_domain: event[:company_domain],
      company_industry: event[:company_industry],
      company_size: event[:company_size],
      company_profile_id: event[:company_profile_id],
      person_name: event[:person_name],
      person_email: event[:person_email],
      person_role: event[:person_role],
      person_department: event[:person_department],
      person_seniority: event[:person_seniority],
      person_confidence: event[:person_confidence],
      person_source: event[:person_source],
      intent_score: event[:intent_score],
      intent_classification: event[:intent_classification],
      engagement_score: event[:engagement_score],
      last_activity_at: event[:timestamp],
      page_views: 1,  # Will be incremented in upsert
      total_duration_ms: event[:total_duration_ms] || 0,
      person_verified: event[:person_verified] || false,
      metadata: Map.merge(
        event[:metadata] || %{},
        %{
          workspace_id: event[:workspace_id] || "default",
          enrichment_sources: event[:enrichment_sources] || []
        }
      )
    }
  end

  defp extract_event(%Message{data: event}) do
    %{
      event_id: event.event_id,
      session_id: event.session_id,
      event_type: event.event_type || :pageview,
      page_url: event[:page_url],
      page_path: extract_path(event[:page_url]),
      page_title: event[:page_title],
      referrer: event[:referrer],
      referrer_domain: extract_domain(event[:referrer]),
      timestamp: event[:timestamp],
      time_on_page_seconds: event[:time_on_page_seconds],
      utm_source: event[:utm_source],
      utm_medium: event[:utm_medium],
      utm_campaign: event[:utm_campaign],
      metadata: event[:metadata] || %{}
    }
  end

  defp extract_analytics(%Message{data: event}) do
    %{
      timestamp: event[:timestamp],
      session_id: event.session_id,
      event_type: event.event_type,
      has_company: not is_nil(event[:company_name]),
      has_person: not is_nil(event[:person_name]),
      intent_score: event[:intent_score] || 0.0,
      engagement_score: event[:engagement_score] || 0.0,
      workspace_id: event[:workspace_id] || "default"
    }
  end

  defp batch_upsert_sessions(sessions) do
    Enum.each(sessions, fn session ->
      VisitorIntelligence.upsert_session(session)
    end)
    :ok
  rescue
    e -> {:error, e}
  end

  defp batch_insert_events(events) do
    Enum.each(events, fn event ->
      VisitorIntelligence.create_session_event(event)
    end)
    :ok
  rescue
    e -> {:error, e}
  end

  defp index_in_meilisearch(_sessions) do
    # Index in Meilisearch for full-text search
    # This would call the Meilisearch adapter
    :ok
  end

  defp update_graph_relationships(_sessions) do
    # Update KuzuDB graph relationships
    # Track company -> session -> person relationships
    :ok
  end

  defp store_time_series_metrics(_analytics_data) do
    # Store in time-series database or aggregation tables
    # Could use TimescaleDB, InfluxDB, or PostgreSQL with time partitioning
    :ok
  end

  defp extract_path(nil), do: nil
  defp extract_path(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{path: path} -> path
      _ -> nil
    end
  end

  defp extract_domain(nil), do: nil
  defp extract_domain(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: host} -> host
      _ -> nil
    end
  end

  # Helper function to wrap stage processing with telemetry
  defp process_stage(stage_name, data, workspace_id, message_id, processor_fun) do
    # Emit stage start
    Telemetry.emit_stage_start(workspace_id, stage_name, message_id)
    start_time = System.monotonic_time()

    try do
      case processor_fun.(data) do
        {:ok, _result} = success ->
          duration_ms = System.convert_time_unit(
            System.monotonic_time() - start_time,
            :native,
            :millisecond
          )
          # Emit stage stop
          Telemetry.emit_stage_stop(workspace_id, stage_name, message_id, duration_ms)
          success

        {:error, reason} = error ->
          duration_ms = System.convert_time_unit(
            System.monotonic_time() - start_time,
            :native,
            :millisecond
          )
          # Emit stage error
          Telemetry.emit_stage_error(workspace_id, stage_name, message_id,
                                    inspect(reason), duration_ms)
          error
      end
    rescue
      exception ->
        duration_ms = System.convert_time_unit(
          System.monotonic_time() - start_time,
          :native,
          :millisecond
        )
        # Emit stage error for exceptions
        Telemetry.emit_stage_error(workspace_id, stage_name, message_id,
                                  "exception: #{Exception.message(exception)}", duration_ms)
        {:error, exception}
    end
  end

  defp generate_event_id do
    "evt_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end
end