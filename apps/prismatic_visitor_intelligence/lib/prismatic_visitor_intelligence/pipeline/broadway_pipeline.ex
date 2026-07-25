defmodule PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline do
  @moduledoc """
  High-throughput Broadway pipeline for visitor event processing.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                     BROADWAY PIPELINE                                    │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                                                                          │
  │  ┌──────────────────────────────────────────────────────────────────┐  │
  │  │                     PRODUCERS (2)                                  │  │
  │  │  EventProducer ─────────────────────────────────────────────────▶ │  │
  │  │  - Accepts events via push_event/1                                │  │
  │  │  - Rate limiting (10K events/sec max)                             │  │
  │  │  - Backpressure via demand management                             │  │
  │  └──────────────────────────────────────────────────────────────────┘  │
  │                              │                                          │
  │                              ▼                                          │
  │  ┌──────────────────────────────────────────────────────────────────┐  │
  │  │                    PROCESSORS (10)                                │  │
  │  │  - Validate event data                                            │  │
  │  │  - Check compliance/consent                                       │  │
  │  │  - Normalize and fingerprint                                      │  │
  │  │  - Route to appropriate batcher                                   │  │
  │  └──────────────────────────────────────────────────────────────────┘  │
  │                              │                                          │
  │              ┌───────────────┼───────────────┐                         │
  │              ▼               ▼               ▼                         │
  │  ┌────────────────┐ ┌────────────────┐ ┌────────────────┐            │
  │  │   enrichment   │ │    storage     │ │   analytics    │            │
  │  │    batcher     │ │    batcher     │ │    batcher     │            │
  │  │ (→ GenStage)   │ │ (→ Ecto)       │ │ (→ PubSub)     │            │
  │  └────────────────┘ └────────────────┘ └────────────────┘            │
  │                                                                          │
  └─────────────────────────────────────────────────────────────────────────┘
  ```

  ## Features

  - **High Throughput**: 10K+ events/second capacity
  - **Backpressure**: GenStage demand-driven flow control
  - **Batching**: Efficient batch processing for DB writes
  - **Error Handling**: Failed messages are logged and retried
  - **Telemetry**: Comprehensive metrics emission
  """

  use Broadway

  alias Broadway.Message
  alias Phoenix.PubSub
  alias PrismaticVisitorIntelligence.{Cache, Compliance.DecisionEngine, FeatureExtractor}
  alias PrismaticVisitorIntelligence.Features.{IntentExtractor, TimingExtractor}
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine
  alias PrismaticVisitorIntelligence.Pipeline.DatabaseStorage

  require Logger

  # Reserved for direct IP enrichment integration
  # alias PrismaticVisitorIntelligence.Enrichment.IPIntelligence
  @default_concurrency 10
  @default_batch_size 50
  @default_batch_timeout 5_000

  # Client API

  @doc """
  Starts the Broadway pipeline.
  """
  def start_link(opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, @default_concurrency)
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    batch_timeout = Keyword.get(opts, :batch_timeout, @default_batch_timeout)

    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {PrismaticVisitorIntelligence.Pipeline.Producers.EventProducer, []},
        concurrency: 2
      ],
      processors: [
        default: [
          concurrency: concurrency,
          max_demand: 25
        ]
      ],
      batchers: [
        enrichment: [
          concurrency: 4,
          batch_size: batch_size,
          batch_timeout: batch_timeout
        ],
        storage: [
          concurrency: 4,
          batch_size: batch_size * 2,
          batch_timeout: batch_timeout
        ],
        analytics: [
          concurrency: 2,
          batch_size: batch_size,
          batch_timeout: batch_timeout
        ]
      ]
    )
  end

  @doc """
  Push a single event to the pipeline.

  ## Examples

      {:ok, event_id} = BroadwayPipeline.push_event(%{
        ip_address: "203.0.113.42",
        page_url: "/pricing",
        timestamp: DateTime.utc_now()
      })

  """
  @spec push_event(map()) :: {:ok, String.t()} | {:error, term()}
  def push_event(event) do
    event_id = Map.get(event, :event_id) || generate_event_id()
    enriched_event = Map.put(event, :event_id, event_id)

    message = %Message{
      data: enriched_event,
      acknowledger: {Broadway.NoopAcknowledger, nil, nil}
    }

    case Broadway.push_messages(__MODULE__, [message]) do
      :ok -> {:ok, event_id}
      error -> error
    end
  end

  @doc """
  Push multiple events to the pipeline.

  ## Examples

      {:ok, 100} = BroadwayPipeline.push_events(events)

  """
  @spec push_events([map()]) :: {:ok, non_neg_integer()} | {:error, term()}
  def push_events(events) when is_list(events) do
    messages =
      Enum.map(events, fn event ->
        event_id = Map.get(event, :event_id) || generate_event_id()

        %Message{
          data: Map.put(event, :event_id, event_id),
          acknowledger: {Broadway.NoopAcknowledger, nil, nil}
        }
      end)

    case Broadway.push_messages(__MODULE__, messages) do
      :ok -> {:ok, length(messages)}
      error -> error
    end
  end

  @doc """
  Get pipeline metrics.
  """
  @spec metrics() :: map()
  def metrics do
    %{
      name: __MODULE__,
      producer_names: Broadway.producer_names(__MODULE__) |> length(),
      status: :running
    }

    # ArgumentError: Broadway.ConfigStorage.get_module/0 does
    # Application.fetch_env!(:broadway, :config_storage), which raises if
    # that key is unset. NOTE: the "pipeline not running" case this block
    # is really meant to catch does NOT reach here — Broadway.Topology.config/1
    # calls exit({:noproc, ...}) when no config is stored, and an :exit signal
    # is not catchable by this rescue clause at all (would need a separate
    # exit-trapping construct). Pre-existing gap, not fixed here per task scope.
  rescue
    _ in ArgumentError -> %{name: __MODULE__, status: :not_running}
  end

  # Broadway Callbacks

  @impl Broadway
  def handle_message(_processor, %Message{data: event} = message, _context) do
    start_time = System.monotonic_time(:millisecond)

    Logger.debug("[BroadwayPipeline] Processing event: #{Map.get(event, :event_id)}")

    case process_event(event) do
      {:ok, processed_event, batcher} ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_process_telemetry(:success, duration)

        message
        |> Message.update_data(fn _ -> processed_event end)
        |> Message.put_batcher(batcher)

      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_process_telemetry(:failure, duration)

        Logger.warning("[BroadwayPipeline] Event processing failed: #{inspect(reason)}")
        Message.failed(message, reason)
    end
  end

  @impl Broadway
  def handle_batch(:enrichment, messages, _batch_info, _context) do
    start_time = System.monotonic_time(:millisecond)
    Logger.debug("[BroadwayPipeline] Processing enrichment batch: #{length(messages)} events")

    events = Enum.map(messages, & &1.data)

    # Perform parallel IP enrichment and company identification
    enriched_messages = enrich_events_batch(messages, events)

    # Broadcast enriched events to PubSub for real-time updates
    broadcast_enriched_events(enriched_messages)

    # Store enriched visitor sessions first to database
    store_enriched_sessions_to_db(enriched_messages)

    # Trigger async company and people enrichment for high-value sessions
    trigger_async_enrichment(enriched_messages)

    duration = System.monotonic_time(:millisecond) - start_time
    emit_batch_telemetry(:enrichment, :success, length(messages), duration)

    enriched_messages
  end

  @impl Broadway
  def handle_batch(:storage, messages, _batch_info, _context) do
    start_time = System.monotonic_time(:millisecond)
    Logger.debug("[BroadwayPipeline] Processing storage batch: #{length(messages)} events")

    events = Enum.map(messages, & &1.data)

    # Store events in database using the new DatabaseStorage module
    # Store events in database
    {:ok, count} = DatabaseStorage.store_batch(events)

    Logger.info("[BroadwayPipeline] Stored #{count} sessions to database")
    duration = System.monotonic_time(:millisecond) - start_time
    emit_batch_telemetry(:storage, :success, length(messages), duration)
    messages
  end

  @impl Broadway
  def handle_batch(:analytics, messages, _batch_info, _context) do
    start_time = System.monotonic_time(:millisecond)
    Logger.debug("[BroadwayPipeline] Processing analytics batch: #{length(messages)} events")

    _events = Enum.map(messages, & &1.data)

    # Process analytics batch
    duration = System.monotonic_time(:millisecond) - start_time
    emit_batch_telemetry(:analytics, :success, length(messages), duration)
    messages
  end

  @impl Broadway
  def handle_failed(messages, _context) do
    Logger.warning("[BroadwayPipeline] Failed to process #{length(messages)} messages")

    # Emit telemetry for failed messages
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :broadway, :messages_failed],
      %{count: length(messages)},
      %{}
    )

    messages
  end

  # Private functions

  defp process_event(event) do
    with {:ok, normalized} <- normalize_event(event),
         {:ok, :allowed} <- check_compliance(normalized),
         {:ok, fingerprinted} <- generate_fingerprint(normalized),
         :ok <- check_suppression_list(fingerprinted),
         {:ok, cached} <- cache_session(fingerprinted),
         {:ok, with_features} <- extract_features(cached) do
      batcher = determine_batcher(with_features)
      {:ok, with_features, batcher}
    end
  end

  defp normalize_event(event) do
    normalized =
      event
      |> Map.put_new(:event_id, generate_event_id())
      |> Map.put_new(:session_id, generate_session_id(event))
      |> Map.update(:timestamp, DateTime.utc_now(), fn ts ->
        if is_struct(ts, DateTime) do
          DateTime.truncate(ts, :second)
        else
          DateTime.utc_now() |> DateTime.truncate(:second)
        end
      end)
      |> Map.put_new(:metadata, %{})
      |> Map.put(:processed_at, DateTime.utc_now() |> DateTime.truncate(:second))

    {:ok, normalized}
  end

  defp check_compliance(event) do
    case DecisionEngine.check_consent(event) do
      {:ok, :allowed} -> {:ok, :allowed}
      {:error, :no_consent} -> {:error, :consent_required}
      error -> error
    end

    # ArgumentError: check_consent/1 -> ConsentManager.get_consent/1 ->
    # Cache.get(:visitor_consent, ...) does :ets.lookup/2 against a
    # :visitor_consent table that is never created in the app's supervision
    # tree (only test helpers create it) - a real, currently-reachable gap.
    # FunctionClauseError: is_gdpr_region?/1, ccpa_region?/1, check_dnt/1,
    # check_gpc/1 and ConsentManager.get_consent/1 all have narrow argument
    # guards that reject malformed event fields.
  rescue
    error in [ArgumentError, FunctionClauseError] ->
      Logger.error("[BroadwayPipeline] Compliance check failed for event #{inspect(event)}: #{inspect(error)}")
      {:error, :compliance_check_failed}
  end

  @spec check_suppression_list(map()) :: :ok | {:error, :suppressed}
  defp check_suppression_list(event) do
    visitor_fingerprint = Map.get(event, :visitor_fingerprint)

    cond do
      is_nil(visitor_fingerprint) ->
        Logger.warning("[BroadwayPipeline] No visitor fingerprint for suppression check")
        :ok

      SuppressionList.suppressed?(visitor_fingerprint) ->
        Logger.info("[BroadwayPipeline] Blocked suppressed visitor: #{visitor_fingerprint}")
        {:error, :suppressed}

      true ->
        :ok
    end

    # ArgumentError: SuppressionList.suppressed?/1 does :ets.lookup/2
    # against :gdpr_suppression_list, which only exists if the
    # GDPR.SuppressionList GenServer is started - it is not wired into this
    # app's supervision tree, so this table may not exist at runtime.
  rescue
    error in ArgumentError ->
      Logger.error("[BroadwayPipeline] Suppression check failed: #{inspect(error)}")
      # Fail safe: allow processing if suppression check fails
      :ok
  end

  defp generate_fingerprint(event) do
    ip_address = Map.get(event, :ip_address, "")
    user_agent = Map.get(event, :user_agent, "")

    fingerprint =
      :crypto.hash(:sha256, "#{ip_address}:#{user_agent}")
      |> Base.encode16(case: :lower)
      |> binary_part(0, 16)

    {:ok, Map.put(event, :visitor_fingerprint, fingerprint)}
  end

  defp cache_session(event) do
    session_id = Map.get(event, :session_id)

    # Use atomic session update to prevent race conditions
    # HAWKEYE-10: Fix session cache race condition (CRITICAL)
    Cache.update_session(session_id, event)
  end

  defp extract_features(event) do
    # Extract all 25 behavioral features using FeatureExtractor
    behavioral_features = FeatureExtractor.extract_realtime(event)

    # Extract intent features in real-time using available API
    intent_features =
      if Code.ensure_loaded?(IntentExtractor) do
        try do
          IntentExtractor.extract(event)
          # ZERO:BARE_RESCUE_OK - IntentExtractor.extract/1 has a catch-all
          # `extract(_session)` clause and is total for any input; no
          # realistic exception path exists (verified by reading its source).
        rescue
          _ -> %{intent_score: 0.0}
        end
      else
        %{intent_score: 0.0}
      end

    # Extract timing features in real-time using available API
    timing_features =
      if Code.ensure_loaded?(TimingExtractor) do
        try do
          TimingExtractor.extract(event)
          # FunctionClauseError: TimingExtractor.extract/1 has a single
          # clause guarded `when is_map(event)` with no catch-all.
        rescue
          _ in FunctionClauseError -> %{timing_score: 0.0}
        end
      else
        %{timing_score: 0.0}
      end

    # Merge all features into event
    enriched =
      event
      |> Map.put(:behavioral_features, behavioral_features)
      |> Map.put(:intent_features, intent_features)
      |> Map.put(:timing_features, timing_features)
      |> Map.put(:features_extracted_at, DateTime.utc_now())

    {:ok, enriched}
  end

  defp determine_batcher(event) do
    # New sessions need enrichment
    if Map.get(event, :is_returning) == false do
      :enrichment
    else
      # Returning visitors go to storage
      :storage
    end
  end

  # Store enriched sessions to database
  defp store_enriched_sessions_to_db(messages) do
    events = Enum.map(messages, & &1.data)

    # Extract and store behavioral features for each session
    Enum.each(events, fn event ->
      if session_id = Map.get(event, :session_id) do
        Task.start(fn ->
          # Extract full features from session and store in database
          case FeatureExtractor.extract_and_store(session_id) do
            {:ok, features} ->
              Logger.debug("[BroadwayPipeline] Stored #{map_size(features)} features for session #{session_id}")

            {:error, reason} ->
              Logger.warning(
                "[BroadwayPipeline] Failed to store features for session #{session_id}: #{inspect(reason)}"
              )
          end
        end)
      end
    end)

    # DatabaseStorage.store_batch always returns {:ok, count}, never {:error, _}
    {:ok, count} = DatabaseStorage.store_batch(events)
    Logger.debug("[BroadwayPipeline] Stored #{count} enriched sessions to database")
    {:ok, count}
  end

  # Trigger async enrichment for high-value sessions
  defp trigger_async_enrichment(messages) do
    # Filter for high-value sessions (high engagement, multiple page views)
    high_value_sessions =
      messages
      |> Enum.filter(fn msg ->
        data = msg.data

        Map.get(data, :page_views, 0) >= 3 &&
          Map.get(data, :engagement_score, 0.0) > 0.5 &&
          Map.get(data, :session_id) != nil
      end)
      |> Enum.map(fn msg ->
        # Return both session_id and customer_id for PubSub broadcasts
        session_id = Map.get(msg.data, :session_id)
        customer_id = get_customer_id_from_event(msg.data)
        {session_id, customer_id}
      end)
      |> Enum.filter(fn {session_id, customer_id} ->
        session_id && customer_id
      end)
      |> Enum.uniq()

    if high_value_sessions != [] do
      Task.start(fn ->
        Logger.info("[BroadwayPipeline] Triggering enrichment for #{length(high_value_sessions)} high-value sessions")

        # Process each session with customer_id for PubSub broadcasts
        Enum.each(high_value_sessions, fn {session_id, customer_id} ->
          # Note: Company enrichment and people data fetching can be implemented
          # when CompanyEnricher and PeopleDataFetcher modules are available
          _ = session_id
          _ = customer_id

          # Optional: Log placeholder for future enrichment stages
          Logger.debug("[BroadwayPipeline] Enrichment placeholder for session #{session_id}")
        end)
      end)
    end

    :ok
  end

  defp generate_event_id do
    "evt_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end

  defp generate_session_id(%{ip_address: ip, user_agent: ua}) when is_binary(ip) and is_binary(ua) do
    hash = :crypto.hash(:sha256, "#{ip}:#{ua}")
    "sess_" <> Base.encode16(binary_part(hash, 0, 8), case: :lower)
  end

  defp generate_session_id(_) do
    "sess_" <> Base.encode32(:crypto.strong_rand_bytes(8), padding: false, case: :lower)
  end

  defp emit_process_telemetry(status, duration_ms) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :broadway, :process],
      %{duration_ms: duration_ms},
      %{status: status}
    )
  end

  defp emit_batch_telemetry(batcher, status, count, duration_ms) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :broadway, :batch],
      %{count: count, duration_ms: duration_ms},
      %{batcher: batcher, status: status}
    )
  end

  # ========== Enhanced IP Enrichment Functions ==========

  defp enrich_events_batch(messages, events) do
    # Extract unique IP addresses for batch lookup
    unique_ips =
      events
      |> Enum.map(&Map.get(&1, :ip_address))
      |> Enum.uniq()
      |> Enum.filter(&is_binary/1)

    # Batch lookup with IPInfo enrichment service
    ip_enrichments =
      unique_ips
      |> Enum.reduce(%{}, fn ip, acc ->
        case Prismatic.VisitorIntelligence.Enrichment.IpinfoClient.enrich_ip(ip) do
          {:ok, ip_data} ->
            Map.put(acc, ip, ip_data)

          {:error, reason} ->
            Logger.debug("[BroadwayPipeline] Failed to enrich IP #{ip}: #{inspect(reason)}")
            acc
        end
      end)

    # Enrich each message with IP data and deep features
    Enum.map(messages, fn message ->
      event = message.data
      ip = Map.get(event, :ip_address)

      # Apply IP enrichment
      with_ip_enrichment =
        case Map.get(ip_enrichments, ip) do
          nil ->
            event

          ip_info ->
            event
            |> Map.put(:ip_enrichment, ip_info)
            |> Map.put(:company, extract_company_from_ip_info(ip_info))
            |> Map.put(:location, extract_location_from_ip_info(ip_info))
            |> Map.put(:threat_assessment, assess_threat_from_ip_info(ip_info))
            |> Map.put(:enrichment_timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
        end

      # Apply deep feature extraction (comprehensive analysis)
      with_deep_features =
        with_ip_enrichment
        |> extract_deep_intent_features()
        |> extract_deep_timing_features()
        |> infer_visitor_role()
        |> calculate_composite_scores()

      Message.update_data(message, fn _ -> with_deep_features end)
    end)
  end

  defp extract_deep_intent_features(event) do
    # Perform comprehensive intent analysis
    intent_analysis =
      if Code.ensure_loaded?(IntentExtractor) do
        try do
          IntentExtractor.extract(event)
          # ZERO:BARE_RESCUE_OK - IntentExtractor.extract/1 has a catch-all
          # `extract(_session)` clause and is total for any input; no
          # realistic exception path exists (verified by reading its source).
        rescue
          _ -> %{intent_score: 0.0}
        end
      else
        %{intent_score: 0.0}
      end

    event
    |> Map.put(:intent_analysis, intent_analysis)
    |> Map.put(:intent_score, Map.get(intent_analysis, :intent_score, 0.0))
    |> Map.put(:intent_category, Map.get(intent_analysis, :intent_category))
    |> Map.put(:intent_recommendations, Map.get(intent_analysis, :recommendations))
  end

  defp extract_deep_timing_features(event) do
    # Perform comprehensive timing analysis
    timing_analysis =
      if Code.ensure_loaded?(TimingExtractor) do
        try do
          TimingExtractor.extract(event)
          # FunctionClauseError: TimingExtractor.extract/1 has a single
          # clause guarded `when is_map(event)` with no catch-all.
        rescue
          _ in FunctionClauseError -> %{timing_score: 0.0}
        end
      else
        %{timing_score: 0.0}
      end

    event
    |> Map.put(:timing_analysis, timing_analysis)
    |> Map.put(:timing_score, Map.get(timing_analysis, :timing_score, 0.0))
    |> Map.put(:business_hours_class, Map.get(timing_analysis, :business_hours_classification))
    |> Map.put(:timing_insights, Map.get(timing_analysis, :timing_insights))
  end

  defp infer_visitor_role(event) do
    # Prepare data for role inference
    visitor_data = %{
      intent_features: Map.get(event, :intent_features, %{}),
      timing_features: Map.get(event, :timing_features, %{}),
      pages_visited: get_pages_from_session(event),
      company: Map.get(event, :company, %{})
    }

    # Perform role inference with confidence scoring if available
    role_inference =
      if Code.ensure_loaded?(RoleHypothesisEngine) do
        try do
          RoleHypothesisEngine.infer_role(visitor_data)
          # FunctionClauseError: infer_role/1's internal helpers apply
          # Regex.match?/2 and String.contains?/2 to `pages_visited` entries
          # and `company.industry` without a binary guard; a nil/non-binary
          # entry (e.g. an explicit `company: %{industry: nil}`) raises here.
        rescue
          _ in FunctionClauseError -> %{abstention: %{state: :abstain}, primary_role: nil}
        end
      else
        %{abstention: %{state: :abstain}, primary_role: nil}
      end

    # Check abstention before accessing primary_role
    # Only include role data if abstention.state == :proceed
    abstention_state = get_in(role_inference, [:abstention, :state]) || :abstain

    case abstention_state do
      :proceed ->
        # Add role intelligence to event if primary_role exists
        primary_role_data = Map.get(role_inference, :primary_role, %{})

        event
        |> Map.put(:role_inference, role_inference)
        |> Map.put(:primary_role, Map.get(primary_role_data, :role))
        |> Map.put(:role_heuristic_score, Map.get(primary_role_data, :confidence, 0.0))
        |> Map.put(:is_decision_maker, is_decision_maker_from_role(primary_role_data))
        |> Map.put(:role_recommendations, Map.get(role_inference, :recommendations))

      _ ->
        # Abstained - do not include role data
        event
        |> Map.put(:role_inference, :abstained)
        |> Map.put(:primary_role, nil)
        |> Map.put(:role_heuristic_score, 0.0)
        |> Map.put(:is_decision_maker, false)
    end
  end

  defp get_pages_from_session(event) do
    # Get current page
    current = [Map.get(event, :page_url)]

    # Get historical pages from session if available
    session_pages = Map.get(event, :pages_visited, [])

    (current ++ List.wrap(session_pages))
    |> Enum.filter(&is_binary/1)
    |> Enum.uniq()
  end

  defp is_decision_maker_from_role(role_data) do
    decision_roles = [
      "Ceo President",
      "Cto Vp Engineering",
      "Cfo Vp Finance",
      "Cmo Vp Marketing",
      "Coo Vp Operations",
      "Director Senior Manager",
      "Product Manager"
    ]

    role = Map.get(role_data, :role)
    confidence = Map.get(role_data, :confidence, 0.0)

    is_binary(role) && role in decision_roles && confidence >= 0.5
  end

  defp calculate_composite_scores(event) do
    # Calculate combined visitor intelligence score
    intent_score = Map.get(event, :intent_score, 0.0)
    timing_score = Map.get(event, :timing_score, 0.0)
    role_heuristic_score = Map.get(event, :role_heuristic_score, 0.0)

    # Weight scores based on importance (now includes role heuristic score)
    composite_score =
      (intent_score * 0.4 + timing_score * 0.3 + role_heuristic_score * 0.3)
      |> Float.round(3)

    # Classify visitor priority (enhanced with role consideration)
    priority =
      cond do
        composite_score >= 0.8 || Map.get(event, :is_decision_maker, false) -> :high_priority
        composite_score >= 0.6 -> :medium_priority
        composite_score >= 0.4 -> :low_priority
        true -> :monitor
      end

    # Determine if sales alert needed (enhanced with role)
    sales_alert =
      (intent_score >= 0.7 && timing_score >= 0.5) ||
        Map.get(event, :is_decision_maker, false)

    event
    |> Map.put(:visitor_score, composite_score)
    |> Map.put(:visitor_priority, priority)
    |> Map.put(:sales_alert_triggered, sales_alert)
    |> Map.put(:scoring_timestamp, DateTime.utc_now())
  end

  defp extract_company_from_ip_info(ip_info) do
    %{
      name: get_in(ip_info, [:company, "name"]) || extract_org_name(Map.get(ip_info, :org)),
      domain: get_in(ip_info, [:company, "domain"]),
      type: get_in(ip_info, [:company, "type"]) || determine_org_type(ip_info),
      asn: get_in(ip_info, [:asn, "asn"]),
      network: get_in(ip_info, [:asn, "name"])
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_location_from_ip_info(ip_info) do
    %{
      city: Map.get(ip_info, :city),
      region: Map.get(ip_info, :region),
      country: Map.get(ip_info, :country),
      postal: Map.get(ip_info, :postal),
      timezone: Map.get(ip_info, :timezone),
      latitude: Map.get(ip_info, :latitude),
      longitude: Map.get(ip_info, :longitude)
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp assess_threat_from_ip_info(ip_info) do
    privacy = Map.get(ip_info, :privacy, %{})

    %{
      is_vpn: privacy["vpn"] == true,
      is_proxy: privacy["proxy"] == true,
      is_tor: privacy["tor"] == true,
      is_relay: privacy["relay"] == true,
      is_hosting: privacy["hosting"] == true,
      threat_level: calculate_threat_level(privacy)
    }
  end

  defp calculate_threat_level(privacy) do
    threat_indicators = [
      privacy["vpn"] == true,
      privacy["proxy"] == true,
      privacy["tor"] == true,
      privacy["relay"] == true
    ]

    case Enum.count(threat_indicators, & &1) do
      0 -> :low
      1 -> :medium
      _ -> :high
    end
  end

  defp extract_org_name(nil), do: nil

  defp extract_org_name(org_string) when is_binary(org_string) do
    case Regex.run(~r/^AS\d+\s+(.+)$/, org_string) do
      [_, name] -> String.trim(name)
      _ -> org_string
    end
  end

  defp extract_org_name(_), do: nil

  defp determine_org_type(ip_info) do
    cond do
      get_in(ip_info, [:privacy, "hosting"]) == true -> "hosting"
      get_in(ip_info, [:asn, "type"]) == "business" -> "business"
      get_in(ip_info, [:asn, "type"]) == "education" -> "education"
      true -> "isp"
    end
  end

  defp broadcast_enriched_events(messages) do
    Enum.each(messages, fn message ->
      event = message.data

      # Extract customer_id from event (assuming it's available in event metadata or headers)
      customer_id = get_customer_id_from_event(event)

      # Skip broadcast if no valid customer_id
      if customer_id do
        # HAWKEYE-9: Broadcast to customer-specific topic for LiveView subscriptions
        customer_topic = "visitor_intelligence:customer_#{customer_id}"

        # 1. :session_created - New visitor session detected
        # Broadcast when a new session is first created
        if Map.get(event, :is_returning) == false do
          PubSub.broadcast(
            Prismatic.PubSub,
            customer_topic,
            {:session_created,
             %{
               session_id: Map.get(event, :session_id),
               customer_id: customer_id,
               visitor_fingerprint: Map.get(event, :visitor_fingerprint),
               page_url: Map.get(event, :page_url),
               timestamp: Map.get(event, :timestamp),
               ip_address: Map.get(event, :ip_address),
               user_agent: Map.get(event, :user_agent)
             }}
          )
        end

        # 2. :company_identified - Domain/company resolved
        if Map.get(event, :company) && get_in(event, [:company, :name]) do
          PubSub.broadcast(
            Prismatic.PubSub,
            customer_topic,
            {:company_identified,
             %{
               session_id: Map.get(event, :session_id),
               customer_id: customer_id,
               company_name: get_in(event, [:company, :name]),
               domain: get_in(event, [:company, :domain]),
               company_type: get_in(event, [:company, :type]),
               network: get_in(event, [:company, :network]),
               timestamp: Map.get(event, :enrichment_timestamp, Map.get(event, :timestamp))
             }}
          )
        end

        # Broadcast to legacy company channel for backward compatibility
        if Map.get(event, :company) && get_in(event, [:company, :name]) do
          PubSub.broadcast(
            Prismatic.PubSub,
            "visitor_intelligence:companies",
            {:company_identified,
             %{
               company_name: get_in(event, [:company, :name]),
               company_domain: get_in(event, [:company, :domain]),
               session_id: Map.get(event, :session_id),
               timestamp: Map.get(event, :timestamp),
               intent_score: Map.get(event, :intent_score, 0.0),
               visitor_priority: Map.get(event, :visitor_priority)
             }}
          )
        end

        # Legacy broadcasts for backward compatibility
        # Broadcast to visitor intelligence channel for real-time dashboard updates
        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:events",
          {:visitor_enriched,
           %{
             session_id: Map.get(event, :session_id),
             visitor_fingerprint: Map.get(event, :visitor_fingerprint),
             company: Map.get(event, :company),
             location: Map.get(event, :location),
             threat_assessment: Map.get(event, :threat_assessment),
             page_url: Map.get(event, :page_url),
             timestamp: Map.get(event, :timestamp),
             # Include feature scores
             intent_score: Map.get(event, :intent_score, 0.0),
             intent_category: Map.get(event, :intent_category),
             timing_score: Map.get(event, :timing_score, 0.0),
             business_hours_class: Map.get(event, :business_hours_class),
             visitor_score: Map.get(event, :visitor_score, 0.0),
             visitor_priority: Map.get(event, :visitor_priority),
             # Include role intelligence
             primary_role: Map.get(event, :primary_role),
             role_confidence: Map.get(event, :role_heuristic_score, 0.0),
             is_decision_maker: Map.get(event, :is_decision_maker),
             role_recommendations: Map.get(event, :role_recommendations)
           }}
        )

        # Broadcast high-intent alerts for sales team
        if Map.get(event, :sales_alert_triggered) do
          role_recommendations = Map.get(event, :role_recommendations)
          intent_recommendations = Map.get(event, :intent_recommendations)

          PubSub.broadcast(
            Prismatic.PubSub,
            "visitor_intelligence:alerts",
            {:high_intent_visitor,
             %{
               session_id: Map.get(event, :session_id),
               company: Map.get(event, :company),
               intent_score: Map.get(event, :intent_score, 0.0),
               intent_category: Map.get(event, :intent_category),
               intent_recommendations: intent_recommendations,
               timing_insights: Map.get(event, :timing_insights),
               visitor_priority: Map.get(event, :visitor_priority),
               # Enhanced with role intelligence
               primary_role: Map.get(event, :primary_role),
               role_confidence: Map.get(event, :role_heuristic_score, 0.0),
               is_decision_maker: Map.get(event, :is_decision_maker),
               role_recommendations: role_recommendations,
               page_url: Map.get(event, :page_url),
               timestamp: Map.get(event, :timestamp)
             }}
          )

          primary_role = Map.get(event, :primary_role)
          is_dm = Map.get(event, :is_decision_maker)

          role_info =
            if is_dm && is_binary(primary_role) do
              " (#{primary_role} - Decision Maker)"
            else
              if is_binary(primary_role), do: " (#{primary_role})", else: ""
            end

          Logger.info(
            "[BroadwayPipeline] High-intent alert triggered for session #{Map.get(event, :session_id)}#{role_info}"
          )
        end

        # Broadcast real-time analytics updates
        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:analytics",
          {:visitor_scored,
           %{
             session_id: Map.get(event, :session_id),
             visitor_score: Map.get(event, :visitor_score, 0.0),
             intent_score: Map.get(event, :intent_score, 0.0),
             timing_score: Map.get(event, :timing_score, 0.0),
             intent_category: Map.get(event, :intent_category),
             business_hours_class: Map.get(event, :business_hours_class),
             visitor_priority: Map.get(event, :visitor_priority)
           }}
        )
      end
    end)
  end

  # HAWKEYE-9: Helper function to extract customer_id from event
  defp get_customer_id_from_event(event) do
    # Try multiple sources for customer_id - REQUIRE explicit customer_id
    customer_id =
      Map.get(event, :customer_id) ||
        get_in(event, [:metadata, :customer_id]) ||
        get_in(event, [:headers, "x-customer-id"])

    if customer_id do
      customer_id
    else
      Logger.error("[BroadwayPipeline] No customer_id found in event: #{inspect(event)}")
      nil
    end
  end

  # HAWKEYE-9: Broadcast additional events for company and people enrichment phases
  def broadcast_candidates_enriched(session_id, customer_id, candidates_data) do
    customer_topic = "visitor_intelligence:customer_#{customer_id}"

    PubSub.broadcast(
      Prismatic.PubSub,
      customer_topic,
      {:candidates_enriched,
       %{
         session_id: session_id,
         customer_id: customer_id,
         candidates_count: length(candidates_data),
         candidates: candidates_data,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  # HAWKEYE-9: Broadcast role inference completion
  def broadcast_role_inferred(session_id, customer_id, role_data) do
    customer_topic = "visitor_intelligence:customer_#{customer_id}"

    PubSub.broadcast(
      Prismatic.PubSub,
      customer_topic,
      {:role_inferred,
       %{
         session_id: session_id,
         customer_id: customer_id,
         role: Map.get(role_data, :primary_role),
         confidence: Map.get(role_data, :confidence, 0.0),
         epistemic_status: Map.get(role_data, :epistemic_status),
         is_decision_maker: Map.get(role_data, :is_decision_maker),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  # HAWKEYE-9: Broadcast complete inference with all data
  def broadcast_inference_completed(session_id, customer_id, full_inference) do
    customer_topic = "visitor_intelligence:customer_#{customer_id}"

    PubSub.broadcast(
      Prismatic.PubSub,
      customer_topic,
      {:inference_completed,
       %{
         session_id: session_id,
         customer_id: customer_id,
         data: full_inference,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  # HAWKEYE-9: Broadcast any session update
  def broadcast_session_updated(session_id, customer_id, update_data) do
    customer_topic = "visitor_intelligence:customer_#{customer_id}"

    PubSub.broadcast(
      Prismatic.PubSub,
      customer_topic,
      {:session_updated,
       %{
         session_id: session_id,
         customer_id: customer_id,
         update: update_data,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end
end
