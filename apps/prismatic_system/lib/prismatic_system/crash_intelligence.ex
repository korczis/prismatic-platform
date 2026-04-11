defmodule PrismaticSystem.CrashIntelligence do
  @moduledoc """
  Advanced classification and analysis engine for system crashes and failures.

  The CrashIntelligence module provides sophisticated pattern recognition and
  classification for OTP crashes, supervisor failures, and system errors. It
  builds knowledge over time to improve classification accuracy and provides
  actionable insights for manual recovery operations.

  Features:
  - Pattern-based classification using rule engine
  - Learning from historical patterns
  - Recovery action suggestions
  - Integration with AutoHeal system
  - Trend analysis and anomaly detection
  - Root cause analysis

  Classification Categories:
  - :child_start_failure - Failed to start child processes
  - :logic_error - Code logic errors (badmatch, badarg, etc.)
  - :network_error - Network connectivity issues
  - :resource_exhaustion - Memory, file handles, ports exhaustion
  - :timeout_error - Operation timeouts
  - :supervisor_failure - Supervisor tree failures
  - :process_not_found - Process already terminated
  - :unknown - Unclassified events
  """

  use GenServer
  require Logger

  alias PrismaticSystem.Events.SystemEvent

  @classification_rules_table :prismatic_crash_classification_rules
  @pattern_history_table :prismatic_crash_pattern_history
  # 24 hours in milliseconds
  @default_learning_window 86_400_000

  @type classification_rule :: %{
          id: String.t(),
          name: String.t(),
          pattern: term(),
          classification: SystemEvent.classification(),
          confidence: float(),
          action_suggestions: list(String.t()),
          created_at: integer(),
          match_count: integer()
        }

  @type pattern_match :: %{
          rule_id: String.t(),
          confidence: float(),
          matched_fields: list(atom()),
          suggestions: list(String.t())
        }

  @type state :: %{
          learning_window: integer(),
          rules_table: atom(),
          history_table: atom(),
          stats: map()
        }

  # Public API

  @doc """
  Starts the CrashIntelligence GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Classifies a system event and returns enhanced event with classification.
  """
  @spec classify(SystemEvent.t()) :: SystemEvent.t()
  def classify(%SystemEvent{} = event) do
    GenServer.call(__MODULE__, {:classify_event, event}, 15_000)
  end

  @doc """
  Analyzes an event and provides recovery suggestions without modifying the event.
  """
  @spec analyze(SystemEvent.t()) :: pattern_match() | nil
  def analyze(%SystemEvent{} = event) do
    GenServer.call(__MODULE__, {:analyze_event, event}, 15_000)
  end

  @doc """
  Gets recovery suggestions for a specific event ID.
  """
  @spec get_recovery_suggestions(String.t()) :: list(String.t())
  def get_recovery_suggestions(event_id) do
    GenServer.call(__MODULE__, {:get_recovery_suggestions, event_id}, 15_000)
  end

  @doc """
  Adds a new classification rule to the engine.
  """
  @spec add_rule(String.t(), term(), SystemEvent.classification(), float(), list(String.t())) ::
          :ok
  def add_rule(name, pattern, classification, confidence, suggestions \\ []) do
    GenServer.call(
      __MODULE__,
      {:add_rule, name, pattern, classification, confidence, suggestions},
      15_000
    )
  end

  @doc """
  Gets all classification rules.
  """
  @spec get_rules() :: list(classification_rule())
  def get_rules do
    GenServer.call(__MODULE__, :get_rules, 15_000)
  end

  @doc """
  Removes a classification rule by ID.
  """
  @spec remove_rule(String.t()) :: :ok | {:error, :not_found}
  def remove_rule(rule_id) do
    GenServer.call(__MODULE__, {:remove_rule, rule_id}, 15_000)
  end

  @doc """
  Gets classification statistics and trends.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Gets trending patterns in the last N hours.
  """
  @spec get_trending_patterns(integer()) :: list(map())
  def get_trending_patterns(hours \\ 24) do
    GenServer.call(__MODULE__, {:get_trending_patterns, hours}, 15_000)
  end

  @doc """
  Performs root cause analysis on related events.
  """
  @spec root_cause_analysis(String.t()) :: map()
  def root_cause_analysis(event_id) do
    GenServer.call(__MODULE__, {:root_cause_analysis, event_id}, 15_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    learning_window = Keyword.get(opts, :learning_window, @default_learning_window)

    # Initialize ETS tables for rules and pattern history
    rules_table =
      :ets.new(@classification_rules_table, [
        :set,
        :public,
        :named_table,
        {:read_concurrency, true}
      ])

    history_table =
      :ets.new(@pattern_history_table, [
        :ordered_set,
        :public,
        :named_table,
        {:read_concurrency, true}
      ])

    # Load default classification rules
    load_default_rules(rules_table)

    # Start pattern analysis timer
    # 5 minutes
    :timer.send_interval(300_000, :analyze_patterns)

    state = %{
      learning_window: learning_window,
      rules_table: rules_table,
      history_table: history_table,
      stats: %{
        events_classified: 0,
        rules_matched: 0,
        patterns_learned: 0,
        last_analysis: System.system_time(:millisecond),
        classification_breakdown: %{}
      }
    }

    Logger.info("CrashIntelligence started with #{:ets.info(rules_table, :size)} rules")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:classify_event, event}, _from, state) do
    {classified_event, pattern_match} = do_classify_event(event, state)
    new_state = record_classification(classified_event, pattern_match, state)

    {:reply, classified_event, new_state}
  end

  @impl GenServer
  def handle_call({:analyze_event, event}, _from, state) do
    {_classified_event, pattern_match} = do_classify_event(event, state)
    {:reply, pattern_match, state}
  end

  @impl GenServer
  def handle_call({:get_recovery_suggestions, event_id}, _from, state) do
    suggestions = do_get_recovery_suggestions(event_id, state)
    {:reply, suggestions, state}
  end

  @impl GenServer
  def handle_call(
        {:add_rule, name, pattern, classification, confidence, suggestions},
        _from,
        state
      ) do
    rule_id = do_add_rule(name, pattern, classification, confidence, suggestions, state)
    {:reply, rule_id, state}
  end

  @impl GenServer
  def handle_call(:get_rules, _from, state) do
    rules = do_get_rules(state)
    {:reply, rules, state}
  end

  @impl GenServer
  def handle_call({:remove_rule, rule_id}, _from, state) do
    result = do_remove_rule(rule_id, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    enhanced_stats = enhance_stats(state)
    {:reply, enhanced_stats, state}
  end

  @impl GenServer
  def handle_call({:get_trending_patterns, hours}, _from, state) do
    patterns = do_get_trending_patterns(hours, state)
    {:reply, patterns, state}
  end

  @impl GenServer
  def handle_call({:root_cause_analysis, event_id}, _from, state) do
    analysis = do_root_cause_analysis(event_id, state)
    {:reply, analysis, state}
  end

  @impl GenServer
  def handle_info(:analyze_patterns, state) do
    new_state = do_analyze_patterns(state)
    {:noreply, new_state}
  end

  # Private Implementation

  defp do_classify_event(event, state) do
    # Find matching rules
    pattern_match = find_best_pattern_match(event, state)

    # Apply classification
    classified_event =
      if pattern_match do
        %{event | classification: pattern_match.classification}
      else
        # Fallback to built-in classification
        SystemEvent.classify(event)
      end

    {classified_event, pattern_match}
  end

  defp find_best_pattern_match(event, state) do
    rules = :ets.tab2list(state.rules_table)

    matches =
      Enum.reduce(rules, [], fn {_id, rule}, acc ->
        case match_rule_pattern(event, rule) do
          {:match, confidence, matched_fields} ->
            pattern_match = %{
              rule_id: rule.id,
              classification: rule.classification,
              confidence: confidence,
              matched_fields: matched_fields,
              suggestions: rule.action_suggestions
            }

            [pattern_match | acc]

          :no_match ->
            acc
        end
      end)

    # Return highest confidence match
    case matches do
      [] -> nil
      matches -> Enum.max_by(matches, & &1.confidence)
    end
  end

  defp match_rule_pattern(event, rule) do
    try do
      case apply_pattern_match(event, rule.pattern) do
        {:match, matched_fields} ->
          # Calculate confidence based on match quality
          base_confidence = rule.confidence
          match_confidence = calculate_match_confidence(matched_fields, event)
          final_confidence = base_confidence * match_confidence

          {:match, final_confidence, matched_fields}

        :no_match ->
          :no_match
      end
    rescue
      _ -> :no_match
    end
  end

  defp apply_pattern_match(event, pattern) do
    matched_fields = []

    # Match on reason patterns
    matched_fields =
      if match_reason_pattern?(event.reason, Map.get(pattern, :reason)) do
        [:reason | matched_fields]
      else
        matched_fields
      end

    # Match on source patterns
    matched_fields =
      if match_source_pattern?(event.source, Map.get(pattern, :source)) do
        [:source | matched_fields]
      else
        matched_fields
      end

    # Match on message patterns
    matched_fields =
      if match_message_pattern?(event.message, Map.get(pattern, :message)) do
        [:message | matched_fields]
      else
        matched_fields
      end

    # Match on kind and level
    matched_fields =
      if Map.get(pattern, :kind) && event.kind == Map.get(pattern, :kind) do
        [:kind | matched_fields]
      else
        matched_fields
      end

    matched_fields =
      if Map.get(pattern, :level) && event.level == Map.get(pattern, :level) do
        [:level | matched_fields]
      else
        matched_fields
      end

    # If any required field doesn't match, it's not a match
    required_fields = Map.get(pattern, :required_fields, [])

    if Enum.all?(required_fields, fn field -> field in matched_fields end) do
      {:match, matched_fields}
    else
      :no_match
    end
  end

  defp match_reason_pattern?(_reason, nil), do: false
  defp match_reason_pattern?(reason, pattern) when is_function(pattern), do: pattern.(reason)

  defp match_reason_pattern?(reason, pattern) when is_tuple(pattern) do
    case {reason, pattern} do
      {{:shutdown, {:failed_to_start_child, _, _}}, {:shutdown, {:failed_to_start_child, :_, :_}}} ->
        true

      {{tag, _}, {tag, :_}} ->
        true

      {same, same} ->
        true

      _ ->
        false
    end
  end

  defp match_reason_pattern?(reason, pattern), do: reason == pattern

  defp match_source_pattern?(_source, nil), do: false
  defp match_source_pattern?(source, pattern) when is_function(pattern), do: pattern.(source)

  defp match_source_pattern?(source, pattern) when is_binary(pattern) do
    source_str = to_string(source)
    String.contains?(source_str, pattern)
  end

  defp match_source_pattern?(source, pattern), do: source == pattern

  defp match_message_pattern?(_message, nil), do: false
  defp match_message_pattern?(message, pattern) when is_function(pattern), do: pattern.(message)

  defp match_message_pattern?(message, pattern) when is_binary(pattern) do
    String.contains?(message, pattern)
  end

  defp match_message_pattern?(message, %Regex{} = pattern) do
    Regex.match?(pattern, message)
  end

  defp match_message_pattern?(message, pattern), do: message == pattern

  defp calculate_match_confidence(matched_fields, _event) do
    # More matched fields = higher confidence
    # Normalize to 0-1 range
    base_score = length(matched_fields) / 5.0
    min(base_score, 1.0)
  end

  defp record_classification(event, pattern_match, state) do
    # Record in pattern history
    history_key = {event.ts, event.id}

    history_entry = %{
      event_id: event.id,
      classification: event.classification,
      pattern_match: pattern_match,
      timestamp: event.ts,
      recorded_at: System.system_time(:millisecond)
    }

    :ets.insert(state.history_table, {history_key, history_entry})

    # Update rule match count
    if pattern_match do
      case :ets.lookup(state.rules_table, pattern_match.rule_id) do
        [{rule_id, rule}] ->
          updated_rule = %{rule | match_count: rule.match_count + 1}
          :ets.insert(state.rules_table, {rule_id, updated_rule})

        _ ->
          :ok
      end
    end

    # Update statistics
    new_stats =
      state.stats
      |> increment_stat(:events_classified)
      |> (fn stats ->
            if pattern_match, do: increment_stat(stats, :rules_matched), else: stats
          end).()
      |> update_classification_breakdown(event.classification)

    %{state | stats: new_stats}
  end

  defp do_get_recovery_suggestions(event_id, state) do
    case :ets.lookup(state.history_table, event_id) do
      [{^event_id, history_entry}] ->
        if history_entry.pattern_match do
          history_entry.pattern_match.suggestions
        else
          get_default_suggestions_for_classification(history_entry.classification)
        end

      _ ->
        []
    end
  end

  defp do_add_rule(name, pattern, classification, confidence, suggestions, state) do
    rule_id = UUID.uuid4()

    rule = %{
      id: rule_id,
      name: name,
      pattern: pattern,
      classification: classification,
      confidence: confidence,
      action_suggestions: suggestions,
      created_at: System.system_time(:millisecond),
      match_count: 0
    }

    :ets.insert(state.rules_table, {rule_id, rule})
    Logger.info("Added classification rule: #{name} (#{rule_id})")

    rule_id
  end

  defp do_get_rules(state) do
    :ets.tab2list(state.rules_table)
    |> Enum.map(fn {_id, rule} -> rule end)
    |> Enum.sort_by(& &1.created_at, :desc)
  end

  defp do_remove_rule(rule_id, state) do
    case :ets.lookup(state.rules_table, rule_id) do
      [{^rule_id, _rule}] ->
        :ets.delete(state.rules_table, rule_id)
        Logger.info("Removed classification rule: #{rule_id}")
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  defp do_get_trending_patterns(hours, state) do
    cutoff = System.system_time(:millisecond) - hours * 3_600_000

    :ets.tab2list(state.history_table)
    |> Enum.filter(fn {_key, entry} -> entry.timestamp >= cutoff end)
    |> Enum.map(fn {_key, entry} -> entry end)
    |> Enum.group_by(& &1.classification)
    |> Enum.map(fn {classification, entries} ->
      %{
        classification: classification,
        count: length(entries),
        trend: calculate_trend(entries),
        recent_examples: Enum.take(entries, 3)
      }
    end)
    |> Enum.sort_by(& &1.count, :desc)
  end

  defp do_root_cause_analysis(event_id, state) do
    # Find the target event
    case :ets.lookup(state.history_table, event_id) do
      [{^event_id, target_event}] ->
        # Look for related events in time window
        # 5 minutes
        time_window = 300_000
        window_start = target_event.timestamp - time_window
        window_end = target_event.timestamp + time_window

        related_events =
          :ets.tab2list(state.history_table)
          |> Enum.filter(fn {_key, entry} ->
            entry.timestamp >= window_start and
              entry.timestamp <= window_end and
              entry.event_id != event_id
          end)
          |> Enum.map(fn {_key, entry} -> entry end)

        %{
          target_event: target_event,
          related_events: related_events,
          timeline: build_event_timeline(target_event, related_events),
          potential_causes: identify_potential_causes(target_event, related_events),
          recommendations: generate_root_cause_recommendations(target_event, related_events)
        }

      _ ->
        %{error: "Event not found"}
    end
  end

  defp do_analyze_patterns(state) do
    # This could implement machine learning pattern recognition
    # For now, just update statistics
    new_stats = Map.put(state.stats, :last_analysis, System.system_time(:millisecond))
    %{state | stats: new_stats}
  end

  defp load_default_rules(rules_table) do
    default_rules = [
      {
        "Child Start Failure",
        %{
          reason: {:shutdown, {:failed_to_start_child, :_, :_}},
          required_fields: [:reason]
        },
        :child_start_failure,
        0.9,
        [
          "Check application dependencies",
          "Verify configuration parameters",
          "Restart supervisor subtree",
          "Check resource availability"
        ]
      },
      {
        "Logic Error - Bad Match",
        %{
          reason: fn reason -> match?({:badmatch, _}, reason) end,
          required_fields: [:reason]
        },
        :logic_error,
        0.95,
        [
          "Review recent code changes",
          "Check function return values",
          "Verify data structures match expectations"
        ]
      },
      {
        "Network Error",
        %{
          message: fn msg ->
            String.contains?(msg, "connection") or String.contains?(msg, "network")
          end,
          required_fields: [:message]
        },
        :network_error,
        0.8,
        [
          "Check network connectivity",
          "Verify DNS resolution",
          "Check firewall rules",
          "Test external service availability"
        ]
      },
      {
        "Resource Exhaustion",
        %{
          reason: fn reason -> match?({:system_limit, _}, reason) end,
          message: fn msg -> String.contains?(msg, "memory") or String.contains?(msg, "limit") end
        },
        :resource_exhaustion,
        0.85,
        [
          "Check memory usage",
          "Monitor system resources",
          "Scale up resources",
          "Implement backpressure"
        ]
      }
    ]

    Enum.each(default_rules, fn {name, pattern, classification, confidence, suggestions} ->
      rule_id = UUID.uuid4()

      rule = %{
        id: rule_id,
        name: name,
        pattern: pattern,
        classification: classification,
        confidence: confidence,
        action_suggestions: suggestions,
        created_at: System.system_time(:millisecond),
        match_count: 0
      }

      :ets.insert(rules_table, {rule_id, rule})
    end)
  end

  defp enhance_stats(state) do
    Map.merge(state.stats, %{
      total_rules: :ets.info(state.rules_table, :size),
      history_size: :ets.info(state.history_table, :size),
      learning_window_hours: state.learning_window / 3_600_000
    })
  end

  defp calculate_trend(entries) do
    # Simple trend calculation - more sophisticated analysis could be added
    if length(entries) < 2 do
      :stable
    else
      sorted = Enum.sort_by(entries, & &1.timestamp)
      first_half = Enum.take(sorted, div(length(sorted), 2))
      second_half = Enum.drop(sorted, div(length(sorted), 2))

      cond do
        length(second_half) > length(first_half) * 1.5 -> :increasing
        length(second_half) < length(first_half) * 0.5 -> :decreasing
        true -> :stable
      end
    end
  end

  defp build_event_timeline(target_event, related_events) do
    all_events =
      [target_event | related_events]
      |> Enum.sort_by(& &1.timestamp)

    Enum.map(all_events, fn event ->
      %{
        event_id: event.event_id,
        timestamp: event.timestamp,
        classification: event.classification,
        is_target: event.event_id == target_event.event_id,
        time_offset: event.timestamp - target_event.timestamp
      }
    end)
  end

  defp identify_potential_causes(target_event, related_events) do
    # Look for events that happened before the target event
    preceding_events =
      Enum.filter(related_events, fn event ->
        event.timestamp < target_event.timestamp
      end)

    # Classify potential causes
    Enum.map(preceding_events, fn event ->
      %{
        event_id: event.event_id,
        classification: event.classification,
        time_before: target_event.timestamp - event.timestamp,
        likelihood: calculate_causality_likelihood(event, target_event)
      }
    end)
    |> Enum.sort_by(& &1.likelihood, :desc)
    |> Enum.take(3)
  end

  defp calculate_causality_likelihood(cause_event, target_event) do
    # Simple heuristic - more sophisticated analysis could use ML
    time_diff = target_event.timestamp - cause_event.timestamp

    base_likelihood =
      case {cause_event.classification, target_event.classification} do
        {:resource_exhaustion, :child_start_failure} -> 0.8
        {:supervisor_failure, :child_start_failure} -> 0.7
        {:logic_error, _} -> 0.6
        {_, _} -> 0.3
      end

    # Decrease likelihood as time increases
    # Max 50% penalty over 5 minutes
    time_penalty = min(time_diff / 300_000, 0.5)
    base_likelihood * (1.0 - time_penalty)
  end

  defp generate_root_cause_recommendations(target_event, related_events) do
    base_suggestions = get_default_suggestions_for_classification(target_event.classification)

    # Add contextual suggestions based on related events
    classifications = Enum.map(related_events, & &1.classification)

    contextual_suggestions =
      cond do
        :resource_exhaustion in classifications ->
          ["Consider scaling resources before addressing specific failures"]

        :network_error in classifications ->
          ["Check network stability as root cause"]

        true ->
          []
      end

    base_suggestions ++ contextual_suggestions
  end

  defp get_default_suggestions_for_classification(:child_start_failure) do
    ["Restart child process", "Check supervisor configuration", "Verify dependencies"]
  end

  defp get_default_suggestions_for_classification(:logic_error) do
    ["Review code logic", "Check data validation", "Verify function contracts"]
  end

  defp get_default_suggestions_for_classification(:network_error) do
    ["Check connectivity", "Verify DNS", "Test external services"]
  end

  defp get_default_suggestions_for_classification(:resource_exhaustion) do
    ["Monitor resources", "Scale up", "Implement backpressure"]
  end

  defp get_default_suggestions_for_classification(:supervisor_failure) do
    ["Restart supervisor", "Check child specifications", "Review restart strategy"]
  end

  defp get_default_suggestions_for_classification(_) do
    ["Investigate logs", "Check system health", "Review recent changes"]
  end

  defp increment_stat(stats, key, amount \\ 1) do
    Map.update!(stats, key, &(&1 + amount))
  end

  defp update_classification_breakdown(stats, classification) do
    update_in(stats, [:classification_breakdown], fn breakdown ->
      Map.update(breakdown, classification, 1, &(&1 + 1))
    end)
  end
end
