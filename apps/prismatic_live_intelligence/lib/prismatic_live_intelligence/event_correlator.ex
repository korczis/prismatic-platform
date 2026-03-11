defmodule PrismaticLiveIntelligence.EventCorrelator do
  @moduledoc """
  Cross-system event correlation and pattern detection with ETS-backed fast lookups.

  Features:
  - Real-time event correlation across OSINT/DD/Academy/Security/Market streams
  - Pattern detection using configurable correlation rules
  - Confidence scoring with temporal decay
  - ETS tables for sub-millisecond lookups
  - Event replay and historical analysis
  """

  use GenServer, restart: :permanent
  require Logger

  @correlation_window_ms 300_000  # 5 minutes
  @pattern_confidence_threshold 0.7

  defstruct [
    :correlation_rules,
    :start_time,
    :events_processed,
    :correlations_found,
    :patterns_detected
  ]

  ## Public API

  @doc """
  Start event correlator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process new event for correlation analysis.
  """
  @spec process_event(String.t(), map()) :: :ok
  def process_event(session_id, event) do
    GenServer.cast(__MODULE__, {:process_event, session_id, event})
  end

  @doc """
  Get correlations for session.
  """
  @spec get_correlations(String.t()) :: {:ok, list(map())} | {:error, term()}
  def get_correlations(session_id) do
    GenServer.call(__MODULE__, {:get_correlations, session_id})
  end

  @doc """
  Get event history for session.
  """
  @spec get_event_history(String.t(), non_neg_integer(), integer() | nil) ::
    {:ok, list(map())} | {:error, term()}
  def get_event_history(session_id, limit, from_timestamp) do
    GenServer.call(__MODULE__, {:get_event_history, session_id, limit, from_timestamp})
  end

  @doc """
  Cleanup session data.
  """
  @spec cleanup_session(String.t()) :: :ok
  def cleanup_session(session_id) do
    GenServer.cast(__MODULE__, {:cleanup_session, session_id})
  end

  @doc """
  Get correlator statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables for fast lookups
    :ets.new(:live_events, [:named_table, :bag, :public, read_concurrency: true])
    :ets.new(:live_correlations, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(:live_patterns, [:named_table, :bag, :public, read_concurrency: true])
    :ets.new(:live_session_stats, [:named_table, :set, :public, read_concurrency: true])

    # Initialize correlation rules
    correlation_rules = initialize_correlation_rules()

    Logger.info("Event Correlator started with #{length(correlation_rules)} correlation rules")

    state = %__MODULE__{
      correlation_rules: correlation_rules,
      start_time: System.system_time(:millisecond),
      events_processed: 0,
      correlations_found: 0,
      patterns_detected: 0
    }

    # Start periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_cast({:process_event, session_id, event}, state) do
    # Store event in ETS
    timestamp = System.system_time(:millisecond)
    event_with_meta = Map.merge(event, %{
      correlation_timestamp: timestamp,
      session_id: session_id
    })

    :ets.insert(:live_events, {session_id, timestamp, event_with_meta})

    # Find correlations
    correlations = find_correlations(session_id, event_with_meta, state.correlation_rules)

    # Store correlations
    Enum.each(correlations, fn correlation ->
      correlation_id = generate_correlation_id()
      :ets.insert(:live_correlations, {session_id, correlation_id, correlation})

      # Publish correlation event
      publish_correlation_event(session_id, correlation)
    end)

    # Detect patterns
    patterns = detect_patterns(session_id, event_with_meta, state.correlation_rules)

    # Store patterns
    Enum.each(patterns, fn pattern ->
      :ets.insert(:live_patterns, {session_id, timestamp, pattern})

      # Publish pattern detection
      publish_pattern_event(session_id, pattern)
    end)

    # Update session statistics
    update_session_stats(session_id, 1, length(correlations), length(patterns))

    new_state = %{
      state |
      events_processed: Map.get(state, :events_processed, 0) + 1,
      correlations_found: Map.get(state, :correlations_found, 0) + length(correlations),
      patterns_detected: Map.get(state, :patterns_detected, 0) + length(patterns)
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:cleanup_session, session_id}, state) do
    # Remove all session data from ETS tables
    :ets.match_delete(:live_events, {session_id, :_, :_})
    :ets.delete(:live_correlations, session_id)
    :ets.match_delete(:live_patterns, {session_id, :_, :_})
    :ets.delete(:live_session_stats, session_id)

    Logger.debug("Cleaned up correlation data for session: #{session_id}")

    {:noreply, state}
  end

  @impl true
  def handle_call({:get_correlations, session_id}, _from, state) do
    correlations = case :ets.lookup(:live_correlations, session_id) do
      [] -> []
      results -> Enum.map(results, fn {_, correlation_id, correlation} ->
        Map.put(correlation, :correlation_id, correlation_id)
      end)
    end

    {:reply, {:ok, correlations}, state}
  end

  @impl true
  def handle_call({:get_event_history, session_id, limit, from_timestamp}, _from, state) do
    # Get events for session
    events = :ets.lookup(:live_events, session_id)

    # Filter by timestamp if provided
    filtered_events = if from_timestamp do
      Enum.filter(events, fn {_, timestamp, _} -> timestamp >= from_timestamp end)
    else
      events
    end

    # Sort by timestamp (newest first) and limit
    sorted_events = filtered_events
    |> Enum.sort_by(fn {_, timestamp, _} -> timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {_, timestamp, event} -> Map.put(event, :timestamp, timestamp) end)

    {:reply, {:ok, sorted_events}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    total_sessions = length(:ets.tab2list(:live_session_stats))
    total_events = :ets.info(:live_events, :size) || 0
    total_correlations = :ets.info(:live_correlations, :size) || 0
    total_patterns = :ets.info(:live_patterns, :size) || 0

    stats = %{
      events_processed: Map.get(state, :events_processed, 0),
      correlations_found: Map.get(state, :correlations_found, 0),
      patterns_detected: Map.get(state, :patterns_detected, 0),
      active_sessions: total_sessions,
      total_events_stored: total_events,
      total_correlations_stored: total_correlations,
      total_patterns_stored: total_patterns,
      correlation_rules: length(Map.get(state, :correlation_rules, [])),
      uptime_ms: System.system_time(:millisecond) - Map.get(state, :start_time, 0),
      correlation_rate: if(Map.get(state, :events_processed, 0) > 0,
        do: Map.get(state, :correlations_found, 0) / Map.get(state, :events_processed, 1),
        else: 0.0),
      pattern_detection_rate: if(Map.get(state, :events_processed, 0) > 0,
        do: Map.get(state, :patterns_detected, 0) / Map.get(state, :events_processed, 1),
        else: 0.0)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:cleanup_old_data, state) do
    # Remove events older than correlation window
    current_time = System.system_time(:millisecond)
    cutoff_time = current_time - @correlation_window_ms

    # Clean old events
    all_events = :ets.tab2list(:live_events)
    old_events = Enum.filter(all_events, fn {_, timestamp, _} -> timestamp < cutoff_time end)

    Enum.each(old_events, fn event_tuple ->
      :ets.delete_object(:live_events, event_tuple)
    end)

    # Clean old patterns
    all_patterns = :ets.tab2list(:live_patterns)
    old_patterns = Enum.filter(all_patterns, fn {_, timestamp, _} -> timestamp < cutoff_time end)

    Enum.each(old_patterns, fn pattern_tuple ->
      :ets.delete_object(:live_patterns, pattern_tuple)
    end)

    Logger.debug("Cleaned #{length(old_events)} old events and #{length(old_patterns)} old patterns")

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, state}
  end

  ## Private Functions

  defp initialize_correlation_rules do
    [
      # OSINT + DD Correlation
      %{
        name: "osint_dd_entity_match",
        description: "Entity appears in both OSINT and DD systems",
        pattern: [:osint_tool_completed, :dd_entity_created],
        window_ms: 60_000,  # 1 minute
        confidence_base: 0.8,
        matcher: &osint_dd_entity_matcher/2
      },

      # Security + OSINT Correlation
      %{
        name: "security_osint_threat",
        description: "Security threat correlates with OSINT findings",
        pattern: [:security_threat_detected, :osint_tool_completed],
        window_ms: 120_000,  # 2 minutes
        confidence_base: 0.9,
        matcher: &security_osint_matcher/2
      },

      # Market + DD Correlation
      %{
        name: "market_dd_impact",
        description: "Market events impact DD entity assessment",
        pattern: [:market_intelligence, :dd_entity_updated],
        window_ms: 300_000,  # 5 minutes
        confidence_base: 0.7,
        matcher: &market_dd_matcher/2
      },

      # Cross-system sanctions alert
      %{
        name: "sanctions_cross_system",
        description: "Entity flagged across multiple systems",
        pattern: [:sanctions_alert, :osint_tool_completed, :dd_entity_created],
        window_ms: 180_000,  # 3 minutes
        confidence_base: 0.95,
        matcher: &sanctions_cross_system_matcher/2
      },

      # Academy learning correlation
      %{
        name: "academy_case_correlation",
        description: "Academy case generated from live intelligence",
        pattern: [:academy_case_generated, :intelligence_fusion_completed],
        window_ms: 60_000,  # 1 minute
        confidence_base: 0.8,
        matcher: &academy_correlation_matcher/2
      },

      # Multi-stream entity pattern
      %{
        name: "multi_stream_entity",
        description: "Entity appears across multiple intelligence streams",
        pattern: [:osint_stream_event, :dd_stream_event, :security_stream_event],
        window_ms: 240_000,  # 4 minutes
        confidence_base: 0.85,
        matcher: &multi_stream_entity_matcher/2
      }
    ]
  end

  defp find_correlations(session_id, event, correlation_rules) do
    current_time = System.system_time(:millisecond)

    Enum.flat_map(correlation_rules, fn rule ->
      # Get recent events within correlation window
      window_start = current_time - Map.get(rule, :window_ms, 300_000)
      recent_events = get_recent_events(session_id, window_start)

      # Check if this event matches any pattern in the rule
      if event_matches_pattern?(event, Map.get(rule, :pattern, [])) do
        # Find correlating events
        correlating_events = find_correlating_events(event, recent_events, rule)

        if length(correlating_events) > 0 do
          # Calculate correlation confidence
          confidence = calculate_correlation_confidence(event, correlating_events, rule)

          if confidence >= @pattern_confidence_threshold do
            [%{
              rule_name: Map.get(rule, :name, "unknown"),
              description: Map.get(rule, :description, ""),
              trigger_event: event,
              correlating_events: correlating_events,
              confidence: confidence,
              correlation_window_ms: Map.get(rule, :window_ms, 300_000),
              detected_at: current_time
            }]
          else
            []
          end
        else
          []
        end
      else
        []
      end
    end)
  end

  defp detect_patterns(session_id, event, correlation_rules) do
    current_time = System.system_time(:millisecond)

    Enum.flat_map(correlation_rules, fn rule ->
      # Check for sequential patterns across time
      if length(Map.get(rule, :pattern, [])) > 1 do
        # Get events for pattern detection
        window_start = current_time - Map.get(rule, :window_ms, 300_000) * 2  # Longer window for patterns
        events = get_recent_events(session_id, window_start)

        # Check for pattern completion
        if pattern_completed?(events ++ [event], Map.get(rule, :pattern, [])) do
          confidence = calculate_pattern_confidence(events ++ [event], rule)

          if confidence >= @pattern_confidence_threshold do
            [%{
              pattern_name: Map.get(rule, :name, "unknown"),
              description: Map.get(rule, :description, ""),
              pattern_events: extract_pattern_events(events ++ [event], Map.get(rule, :pattern, [])),
              confidence: confidence,
              completion_event: event,
              detected_at: current_time,
              pattern_duration_ms: calculate_pattern_duration(events ++ [event], Map.get(rule, :pattern, []))
            }]
          else
            []
          end
        else
          []
        end
      else
        []
      end
    end)
  end

  defp get_recent_events(session_id, window_start) do
    :ets.lookup(:live_events, session_id)
    |> Enum.filter(fn {_, timestamp, _} -> timestamp >= window_start end)
    |> Enum.map(fn {_, _, event} -> event end)
  end

  defp event_matches_pattern?(event, pattern) do
    event_type = Map.get(event, :type, :unknown)
    Enum.member?(pattern, event_type)
  end

  defp find_correlating_events(trigger_event, recent_events, rule) do
    Enum.filter(recent_events, fn other_event ->
      other_event != trigger_event and
      event_matches_pattern?(other_event, Map.get(rule, :pattern, [])) and
      Map.get(rule, :matcher, fn _, _ -> false end).(trigger_event, other_event)
    end)
  end

  defp calculate_correlation_confidence(trigger_event, correlating_events, rule) do
    base_confidence = Map.get(rule, :confidence_base, 0.7)

    # Adjust confidence based on number of correlating events
    count_bonus = min(length(correlating_events) * 0.1, 0.2)

    # Adjust for temporal proximity
    temporal_bonus = calculate_temporal_bonus(trigger_event, correlating_events)

    # Adjust for entity matching strength
    entity_bonus = calculate_entity_matching_bonus(trigger_event, correlating_events)

    min(base_confidence + count_bonus + temporal_bonus + entity_bonus, 1.0)
  end

  defp pattern_completed?(events, pattern) do
    # Check if all pattern events are present in sequence
    pattern_types = MapSet.new(pattern)
    event_types = MapSet.new(Enum.map(events, &(&1[:type] || :unknown)))

    MapSet.subset?(pattern_types, event_types)
  end

  defp calculate_pattern_confidence(events, rule) do
    base_confidence = Map.get(rule, :confidence_base, 0.7)

    # Adjust for pattern completeness
    pattern_events = extract_pattern_events(events, Map.get(rule, :pattern, []))
    rule_pattern_length = length(Map.get(rule, :pattern, []))
    completeness = if rule_pattern_length > 0, do: length(pattern_events) / rule_pattern_length, else: 0.0

    # Adjust for temporal ordering
    temporal_score = calculate_temporal_ordering_score(pattern_events)

    min(base_confidence * completeness * temporal_score, 1.0)
  end

  defp extract_pattern_events(events, pattern) do
    pattern_set = MapSet.new(pattern)

    Enum.filter(events, fn event ->
      event_type = Map.get(event, :type, :unknown)
      MapSet.member?(pattern_set, event_type)
    end)
  end

  defp calculate_pattern_duration(events, pattern) do
    pattern_events = extract_pattern_events(events, pattern)

    if length(pattern_events) >= 2 do
      timestamps = Enum.map(pattern_events, &(&1[:correlation_timestamp] || 0))
      Enum.max(timestamps) - Enum.min(timestamps)
    else
      0
    end
  end

  defp calculate_temporal_bonus(trigger_event, correlating_events) do
    trigger_time = Map.get(trigger_event, :correlation_timestamp, 0)

    if length(correlating_events) > 0 do
      avg_time_diff = correlating_events
      |> Enum.map(fn event -> abs((Map.get(event, :correlation_timestamp, 0)) - trigger_time) end)
      |> Enum.sum()
      |> Kernel./(length(correlating_events))

      # Closer in time = higher bonus (max 0.1)
      max(0.1 - (avg_time_diff / 60_000 * 0.05), 0.0)
    else
      0.0
    end
  end

  defp calculate_entity_matching_bonus(trigger_event, correlating_events) do
    trigger_entity = extract_entity_identifier(trigger_event)

    if trigger_entity do
      matching_count = Enum.count(correlating_events, fn event ->
        event_entity = extract_entity_identifier(event)
        event_entity && entities_match?(trigger_entity, event_entity)
      end)

      if length(correlating_events) > 0 do
        min(matching_count / length(correlating_events) * 0.15, 0.15)
      else
        0.0
      end
    else
      0.0
    end
  end

  defp calculate_temporal_ordering_score(pattern_events) do
    if length(pattern_events) < 2 do
      1.0
    else
      # Check if events are in reasonable temporal order
      sorted_events = Enum.sort_by(pattern_events, &(&1[:correlation_timestamp] || 0))

      # For now, just check if timestamps are increasing
      timestamps = Enum.map(sorted_events, &(&1[:correlation_timestamp] || 0))
      is_ordered = timestamps == Enum.sort(timestamps)

      if is_ordered, do: 1.0, else: 0.8
    end
  end

  defp extract_entity_identifier(event) do
    cond do
      event[:entity] && event[:entity][:identifier] -> Map.get(Map.get(event, :entity, %{}), :identifier)
      event[:result] && event[:result][:query] -> Map.get(Map.get(event, :result, %{}), :query)
      event[:data] && event[:data][:entity] -> Map.get(Map.get(event, :data, %{}), :entity)
      true -> nil
    end
  end

  defp entities_match?(entity1, entity2) do
    # Simple string matching - in reality would use fuzzy matching
    String.downcase(to_string(entity1)) == String.downcase(to_string(entity2))
  end

  defp update_session_stats(session_id, events_delta, correlations_delta, patterns_delta) do
    current_stats = case :ets.lookup(:live_session_stats, session_id) do
      [] -> %{events: 0, correlations: 0, patterns: 0, last_activity: System.system_time(:millisecond)}
      [{_, stats}] -> stats
    end

    new_stats = %{
      current_stats |
      events: Map.get(current_stats, :events, 0) + events_delta,
      correlations: Map.get(current_stats, :correlations, 0) + correlations_delta,
      patterns: Map.get(current_stats, :patterns, 0) + patterns_delta,
      last_activity: System.system_time(:millisecond)
    }

    :ets.insert(:live_session_stats, {session_id, new_stats})
  end

  defp publish_correlation_event(session_id, correlation) do
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:session:#{session_id}",
      {:correlation_detected, correlation}
    )

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:correlations",
      {:correlation_detected, session_id, correlation}
    )
  end

  defp publish_pattern_event(session_id, pattern) do
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:session:#{session_id}",
      {:pattern_detected, pattern}
    )

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:patterns",
      {:pattern_detected, session_id, pattern}
    )
  end

  defp generate_correlation_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_old_data, @correlation_window_ms)
  end

  # Correlation matcher functions
  defp osint_dd_entity_matcher(event1, event2) do
    entity1 = extract_entity_identifier(event1)
    entity2 = extract_entity_identifier(event2)

    entity1 && entity2 && entities_match?(entity1, entity2)
  end

  defp security_osint_matcher(event1, event2) do
    # Check if security threat relates to OSINT finding
    cond do
      Map.get(event1, :type) == :security_threat_detected && Map.get(event2, :type) == :osint_tool_completed ->
        security_threat_relates_to_osint?(event1, event2)

      Map.get(event1, :type) == :osint_tool_completed && Map.get(event2, :type) == :security_threat_detected ->
        security_threat_relates_to_osint?(event2, event1)

      true ->
        false
    end
  end

  defp market_dd_matcher(event1, event2) do
    # Market events that could impact DD assessments
    entity1 = extract_entity_identifier(event1)
    entity2 = extract_entity_identifier(event2)

    entity1 && entity2 && entities_match?(entity1, entity2) &&
    (Map.get(event1, :stream_type) == :market || Map.get(event2, :stream_type) == :market) &&
    (Map.get(event1, :stream_type) == :dd || Map.get(event2, :stream_type) == :dd)
  end

  defp sanctions_cross_system_matcher(event1, event2) do
    # Sanctions-related events across systems
    has_sanctions_content = fn event ->
      event_str = inspect(event) |> String.downcase()
      String.contains?(event_str, "sanction") ||
      String.contains?(event_str, "embargo") ||
      String.contains?(event_str, "blacklist")
    end

    has_sanctions_content.(event1) || has_sanctions_content.(event2)
  end

  defp academy_correlation_matcher(event1, event2) do
    # Academy cases generated from intelligence activities
    (Map.get(event1, :type) == :academy_case_generated || Map.get(event2, :type) == :academy_case_generated) &&
    (Map.get(event1, :session_id) == Map.get(event2, :session_id))
  end

  defp multi_stream_entity_matcher(event1, event2) do
    # Events from different streams about same entity
    entity1 = extract_entity_identifier(event1)
    entity2 = extract_entity_identifier(event2)

    entity1 && entity2 && entities_match?(entity1, entity2) &&
    Map.get(event1, :stream_type) != Map.get(event2, :stream_type)
  end

  defp security_threat_relates_to_osint?(security_event, osint_event) do
    # Check if security threat mentions entities found in OSINT
    threat_data = Map.get(security_event, :threat_data) || %{}
    osint_result = Map.get(osint_event, :result) || %{}

    # Simple keyword matching - in reality would use NLP
    threat_text = inspect(threat_data) |> String.downcase()
    osint_text = inspect(osint_result) |> String.downcase()

    entity1 = extract_entity_identifier(security_event)
    entity2 = extract_entity_identifier(osint_event)

    (entity1 && entity2 && entities_match?(entity1, entity2)) ||
    (String.length(threat_text) > 10 && String.length(osint_text) > 10 &&
     String.jaro_distance(threat_text, osint_text) > 0.7)
  end
end