defmodule Prismatic.Intelligence.Fusion.CEPProcessor do
  @moduledoc """
  Complex Event Processing Engine for Intelligence Fusion

  Implements sophisticated pattern detection across event streams using:
  - Temporal pattern matching (sequences, gaps, overlaps)
  - State machine-based event processing
  - Sliding and tumbling window semantics
  - Negation patterns (absence of events)
  - Aggregation patterns (count, sum, avg over windows)

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                    CEP PROCESSOR ENGINE                           |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Pattern Registry  |    | Event Router      |                   |
  |  | (Active Patterns) |    | (Stream Dispatch) |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Pattern Matcher Engine           |                    |
  |  |   (NFA-based, Multi-Pattern Matching)     |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Window Manager    |    | State Machine     |                   |
  |  | (Sliding/Tumbling)|    | (Pattern States)  |                   |
  |  +-------------------+    +-------------------+                   |
  |            |                       |                              |
  |            v                       v                              |
  |  +-------------------------------------------+                    |
  |  |          Action Executor                  |                    |
  |  |   (Callbacks, Notifications, Triggers)    |                    |
  |  +-------------------------------------------+                    |
  +------------------------------------------------------------------+
  ```

  ## Pattern Types

  1. **Sequence Patterns** - Events occurring in specific order
  2. **Conjunction Patterns** - Multiple events occurring within window
  3. **Negation Patterns** - Absence of expected events
  4. **Aggregation Patterns** - Statistical conditions over windows
  5. **Temporal Patterns** - Time-based constraints

  ## Usage

  ```elixir
  # Define a sequence pattern
  pattern = %{
    name: "breach_detection",
    type: :sequence,
    events: [
      %{source_type: :osint, condition: &(&1.data.type == "breach")},
      %{source_type: :metrics, condition: &(&1.data.error_rate > 0.1)}
    ],
    window_ms: 60_000,
    action: :alert
  }

  {:ok, pattern_id} = CEPProcessor.register_pattern(pattern)

  # Process events
  CEPProcessor.process_event(event)

  # Check for matches
  {:ok, matches} = CEPProcessor.get_matches()
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @default_window_ms 60_000
  @max_patterns 1_000
  # Reserved for future use in state management
  # @max_pending_states 10_000
  @cleanup_interval_ms 30_000

  defstruct [
    :processor_id,
    :started_at,
    :patterns,
    :pattern_states,
    :windows,
    :event_buffer,
    :metrics
  ]

  @type pattern_type :: :sequence | :conjunction | :negation | :aggregation | :temporal

  @type pattern_spec :: %{
          id: String.t(),
          name: String.t(),
          type: pattern_type(),
          events: [event_condition()],
          window_ms: pos_integer(),
          action: atom() | function(),
          priority: atom(),
          enabled: boolean()
        }

  @type event_condition :: %{
          source_type: atom() | :any,
          condition: (map() -> boolean()) | nil,
          label: String.t() | nil
        }

  @type pattern_match :: %{
          pattern_id: String.t(),
          pattern_name: String.t(),
          matched_events: [map()],
          match_timestamp: DateTime.t(),
          window_start: DateTime.t(),
          confidence: float()
        }

  @type window :: %{
          id: String.t(),
          type: :sliding | :tumbling,
          size_ms: pos_integer(),
          events: [map()],
          created_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the CEP Processor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new pattern for detection.

  ## Parameters

  - `pattern_spec` - Pattern specification map

  ## Returns

  - `{:ok, pattern_id}` - Pattern registered
  """
  @spec register_pattern(map()) :: {:ok, String.t()} | {:error, term()}
  def register_pattern(pattern_spec) do
    GenServer.call(__MODULE__, {:register_pattern, pattern_spec}, 10_000)
  end

  @doc """
  Unregister a pattern.
  """
  @spec unregister_pattern(String.t()) :: :ok | {:error, term()}
  def unregister_pattern(pattern_id) do
    GenServer.call(__MODULE__, {:unregister_pattern, pattern_id}, 5_000)
  end

  @doc """
  Enable or disable a pattern.
  """
  @spec set_pattern_enabled(String.t(), boolean()) :: :ok | {:error, term()}
  def set_pattern_enabled(pattern_id, enabled) do
    GenServer.call(__MODULE__, {:set_pattern_enabled, pattern_id, enabled}, 5_000)
  end

  @doc """
  Process an event through the CEP engine.

  ## Parameters

  - `event` - Event to process

  ## Returns

  - `{:ok, matches}` - List of pattern matches triggered by this event
  """
  @spec process_event(map()) :: {:ok, [pattern_match()]}
  def process_event(event) do
    GenServer.call(__MODULE__, {:process_event, event}, 10_000)
  end

  @doc """
  Process a batch of events.
  """
  @spec process_events([map()]) :: {:ok, [pattern_match()]}
  def process_events(events) when is_list(events) do
    GenServer.call(__MODULE__, {:process_events, events}, 30_000)
  end

  @doc """
  Get all recent pattern matches.
  """
  @spec get_matches(keyword()) :: {:ok, [pattern_match()]}
  def get_matches(opts \\ []) do
    GenServer.call(__MODULE__, {:get_matches, opts}, 10_000)
  end

  @doc """
  Get all registered patterns.
  """
  @spec get_patterns() :: {:ok, [pattern_spec()]}
  def get_patterns do
    GenServer.call(__MODULE__, :get_patterns, 5_000)
  end

  @doc """
  Get processor statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Clear all pattern states (reset).
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 10_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    processor_id = "cep-processor-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      processor_id: processor_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      patterns: %{},
      pattern_states: %{},
      windows: %{},
      event_buffer: :queue.new(),
      metrics: %{
        events_processed: 0,
        patterns_registered: 0,
        matches_found: 0,
        state_transitions: 0,
        windows_created: 0
      }
    }

    Logger.info("[CEPProcessor] Initialized: #{processor_id}")

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call({:register_pattern, pattern_spec}, _from, state) do
    if map_size(state.patterns) >= @max_patterns do
      {:reply, {:error, :max_patterns_reached}, state}
    else
      pattern_id = generate_pattern_id()

      pattern = %{
        id: pattern_id,
        name: Map.get(pattern_spec, :name, "unnamed"),
        type: Map.get(pattern_spec, :type, :sequence),
        events: Map.get(pattern_spec, :events, []),
        window_ms: Map.get(pattern_spec, :window_ms, @default_window_ms),
        action: Map.get(pattern_spec, :action, :notify),
        priority: Map.get(pattern_spec, :priority, :normal),
        enabled: Map.get(pattern_spec, :enabled, true),
        registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Initialize pattern state machine
      initial_state = initialize_pattern_state(pattern)

      new_patterns = Map.put(state.patterns, pattern_id, pattern)
      new_states = Map.put(state.pattern_states, pattern_id, initial_state)

      new_metrics = %{state.metrics | patterns_registered: state.metrics.patterns_registered + 1}

      Logger.info(
        "[CEPProcessor] Registered pattern: #{pattern_id} (#{pattern.name}, type: #{pattern.type})"
      )

      {:reply, {:ok, pattern_id},
       %{state | patterns: new_patterns, pattern_states: new_states, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:unregister_pattern, pattern_id}, _from, state) do
    if Map.has_key?(state.patterns, pattern_id) do
      new_patterns = Map.delete(state.patterns, pattern_id)
      new_states = Map.delete(state.pattern_states, pattern_id)
      {:reply, :ok, %{state | patterns: new_patterns, pattern_states: new_states}}
    else
      {:reply, {:error, :pattern_not_found}, state}
    end
  end

  @impl true
  def handle_call({:set_pattern_enabled, pattern_id, enabled}, _from, state) do
    case Map.get(state.patterns, pattern_id) do
      nil ->
        {:reply, {:error, :pattern_not_found}, state}

      pattern ->
        updated_pattern = %{pattern | enabled: enabled}
        new_patterns = Map.put(state.patterns, pattern_id, updated_pattern)
        {:reply, :ok, %{state | patterns: new_patterns}}
    end
  end

  @impl true
  def handle_call({:process_event, event}, _from, state) do
    {matches, new_state} = do_process_event(event, state)
    {:reply, {:ok, matches}, new_state}
  end

  @impl true
  def handle_call({:process_events, events}, _from, state) do
    {all_matches, final_state} =
      Enum.reduce(events, {[], state}, fn event, {matches, s} ->
        {new_matches, new_s} = do_process_event(event, s)
        {matches ++ new_matches, new_s}
      end)

    {:reply, {:ok, all_matches}, final_state}
  end

  @impl true
  def handle_call({:get_matches, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    matches = collect_recent_matches(state, limit, since)
    {:reply, {:ok, matches}, state}
  end

  @impl true
  def handle_call(:get_patterns, _from, state) do
    patterns = Map.values(state.patterns)
    {:reply, {:ok, patterns}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      processor_id: state.processor_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      patterns_count: map_size(state.patterns),
      active_states: map_size(state.pattern_states),
      windows_count: map_size(state.windows),
      buffer_size: :queue.len(state.event_buffer),
      metrics: state.metrics,
      throughput: calculate_throughput(state)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_pattern_states =
      state.patterns
      |> Enum.map(fn {id, pattern} -> {id, initialize_pattern_state(pattern)} end)
      |> Map.new()

    new_state = %{
      state
      | pattern_states: new_pattern_states,
        windows: %{},
        event_buffer: :queue.new()
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_expired_states(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp do_process_event(event, state) do
    # Add event to buffer
    new_buffer = :queue.in(event, state.event_buffer)
    trimmed_buffer = trim_buffer(new_buffer, 10_000)

    # Process event against all enabled patterns
    {matches, new_states} =
      state.patterns
      |> Enum.filter(fn {_, pattern} -> pattern.enabled end)
      |> Enum.reduce({[], state.pattern_states}, fn {pattern_id, pattern},
                                                    {matches_acc, states_acc} ->
        current_state = Map.get(states_acc, pattern_id)

        {new_matches, new_pattern_state} = process_pattern(pattern, event, current_state)

        new_states = Map.put(states_acc, pattern_id, new_pattern_state)

        {matches_acc ++ new_matches, new_states}
      end)

    new_metrics = %{
      state.metrics
      | events_processed: state.metrics.events_processed + 1,
        matches_found: state.metrics.matches_found + length(matches)
    }

    new_state = %{
      state
      | event_buffer: trimmed_buffer,
        pattern_states: new_states,
        metrics: new_metrics
    }

    {matches, new_state}
  end

  defp process_pattern(pattern, event, pattern_state) do
    case pattern.type do
      :sequence -> process_sequence_pattern(pattern, event, pattern_state)
      :conjunction -> process_conjunction_pattern(pattern, event, pattern_state)
      :negation -> process_negation_pattern(pattern, event, pattern_state)
      :aggregation -> process_aggregation_pattern(pattern, event, pattern_state)
      :temporal -> process_temporal_pattern(pattern, event, pattern_state)
      _ -> {[], pattern_state}
    end
  end

  defp process_sequence_pattern(pattern, event, state) do
    current_position = Map.get(state, :position, 0)
    matched_events = Map.get(state, :matched_events, [])
    window_start = Map.get(state, :window_start)

    # Get expected event condition at current position
    expected = Enum.at(pattern.events, current_position)

    if expected && matches_condition?(event, expected) do
      # Check window validity
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      window_start = window_start || now

      if DateTime.diff(now, window_start, :millisecond) <= pattern.window_ms do
        new_matched = matched_events ++ [event]

        if current_position + 1 >= length(pattern.events) do
          # Complete match!
          match = %{
            pattern_id: pattern.id,
            pattern_name: pattern.name,
            matched_events: new_matched,
            match_timestamp: now,
            window_start: window_start,
            confidence: 1.0
          }

          # Reset state
          new_state = initialize_pattern_state(pattern)
          {[match], new_state}
        else
          # Advance to next position
          new_state = %{
            position: current_position + 1,
            matched_events: new_matched,
            window_start: window_start
          }

          {[], new_state}
        end
      else
        # Window expired, reset with current event as potential start
        if matches_condition?(event, Enum.at(pattern.events, 0)) do
          new_state = %{position: 1, matched_events: [event], window_start: now}
          {[], new_state}
        else
          {[], initialize_pattern_state(pattern)}
        end
      end
    else
      # Check if event matches first condition (restart sequence)
      first_condition = Enum.at(pattern.events, 0)

      if first_condition && matches_condition?(event, first_condition) do
        new_state = %{
          position: 1,
          matched_events: [event],
          window_start: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {[], new_state}
      else
        # Non-matching event interrupts the sequence - reset state
        # This ensures strict sequence matching: any unrelated event breaks the sequence
        {[], initialize_pattern_state(pattern)}
      end
    end
  end

  defp process_conjunction_pattern(pattern, event, state) do
    matched_conditions = Map.get(state, :matched_conditions, %{})
    window_start = Map.get(state, :window_start)

    # Check which conditions this event matches
    matching_indices =
      pattern.events
      |> Enum.with_index()
      |> Enum.filter(fn {condition, _idx} -> matches_condition?(event, condition) end)
      |> Enum.map(fn {_, idx} -> idx end)

    if matching_indices != [] do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      window_start = window_start || now

      if DateTime.diff(now, window_start, :millisecond) <= pattern.window_ms do
        # Update matched conditions
        new_matched =
          Enum.reduce(matching_indices, matched_conditions, fn idx, acc ->
            Map.put(acc, idx, event)
          end)

        if map_size(new_matched) >= Enum.count(pattern.events) do
          # All conditions matched!
          match = %{
            pattern_id: pattern.id,
            pattern_name: pattern.name,
            matched_events: Map.values(new_matched),
            match_timestamp: now,
            window_start: window_start,
            confidence: 1.0
          }

          {[match], initialize_pattern_state(pattern)}
        else
          new_state = %{matched_conditions: new_matched, window_start: window_start}
          {[], new_state}
        end
      else
        # Window expired, restart
        new_matched =
          Enum.reduce(matching_indices, %{}, fn idx, acc ->
            Map.put(acc, idx, event)
          end)

        new_state = %{matched_conditions: new_matched, window_start: now}
        {[], new_state}
      end
    else
      {[], state}
    end
  end

  defp process_negation_pattern(pattern, event, state) do
    # Negation: pattern matches if expected events do NOT occur within window
    window_start = Map.get(state, :window_start)
    events_seen = Map.get(state, :events_seen, [])

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    if window_start do
      if DateTime.diff(now, window_start, :millisecond) > pattern.window_ms do
        # Window completed - check if any expected events were seen
        any_matched =
          Enum.any?(pattern.events, fn condition ->
            Enum.any?(events_seen, &matches_condition?(&1, condition))
          end)

        if not any_matched do
          # Negation pattern matched (events were absent)
          match = %{
            pattern_id: pattern.id,
            pattern_name: pattern.name,
            matched_events: [],
            match_timestamp: now,
            window_start: window_start,
            confidence: 1.0
          }

          {[match], %{window_start: now, events_seen: [event]}}
        else
          {[], %{window_start: now, events_seen: [event]}}
        end
      else
        # Still in window, accumulate events
        new_events = [event | Enum.take(events_seen, 999)]
        {[], %{state | events_seen: new_events}}
      end
    else
      # Start new window
      {[], %{window_start: now, events_seen: [event]}}
    end
  end

  defp process_aggregation_pattern(pattern, event, state) do
    window_start = Map.get(state, :window_start)
    aggregated_values = Map.get(state, :aggregated_values, [])

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    window_start = window_start || now

    # Extract value to aggregate (from first condition's field)
    value =
      case Enum.at(pattern.events, 0) do
        %{field: field} -> get_in(event.data, List.wrap(field))
        _ -> nil
      end

    if value && is_number(value) do
      if DateTime.diff(now, window_start, :millisecond) > pattern.window_ms do
        # Window complete, check aggregation condition
        aggregation_type = Map.get(pattern, :aggregation, :count)
        threshold = Map.get(pattern, :threshold, 0)

        agg_result = calculate_aggregation(aggregation_type, aggregated_values)

        if meets_threshold?(agg_result, threshold, Map.get(pattern, :comparison, :gt)) do
          match = %{
            pattern_id: pattern.id,
            pattern_name: pattern.name,
            matched_events: [],
            match_timestamp: now,
            window_start: window_start,
            confidence: 1.0,
            aggregation_result: agg_result
          }

          {[match], %{window_start: now, aggregated_values: [value]}}
        else
          {[], %{window_start: now, aggregated_values: [value]}}
        end
      else
        # Still in window, accumulate
        new_values = [value | Enum.take(aggregated_values, 9999)]
        {[], %{window_start: window_start, aggregated_values: new_values}}
      end
    else
      {[], state}
    end
  end

  defp process_temporal_pattern(pattern, event, state) do
    # Temporal patterns with specific time constraints
    last_event_time = Map.get(state, :last_event_time)
    matched_events = Map.get(state, :matched_events, [])

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    first_condition = Enum.at(pattern.events, 0)

    if matches_condition?(event, first_condition) do
      if last_event_time do
        time_diff = DateTime.diff(now, last_event_time, :millisecond)
        min_gap = Map.get(pattern, :min_gap_ms, 0)
        max_gap = Map.get(pattern, :max_gap_ms, pattern.window_ms)

        if time_diff >= min_gap and time_diff <= max_gap do
          new_matched = matched_events ++ [event]

          if length(new_matched) >= length(pattern.events) do
            match = %{
              pattern_id: pattern.id,
              pattern_name: pattern.name,
              matched_events: new_matched,
              match_timestamp: now,
              window_start: hd(new_matched).timestamp,
              confidence: 1.0
            }

            {[match], initialize_pattern_state(pattern)}
          else
            new_state = %{last_event_time: now, matched_events: new_matched}
            {[], new_state}
          end
        else
          # Gap constraint not met, restart
          {[], %{last_event_time: now, matched_events: [event]}}
        end
      else
        {[], %{last_event_time: now, matched_events: [event]}}
      end
    else
      {[], state}
    end
  end

  defp matches_condition?(event, condition) do
    source_matches =
      case Map.get(condition, :source_type) do
        nil -> true
        :any -> true
        expected -> event.source_type == expected
      end

    custom_condition = Map.get(condition, :condition)

    condition_matches =
      if is_function(custom_condition, 1) do
        try do
          custom_condition.(event)
        rescue
          _ -> false
        end
      else
        true
      end

    source_matches and condition_matches
  end

  defp calculate_aggregation(:count, values), do: Enum.count(values)
  defp calculate_aggregation(:sum, values), do: Enum.sum(values)

  defp calculate_aggregation(:avg, values) when values != [] do
    count = Enum.count(values)
    if count > 0, do: Enum.sum(values) / count, else: 0
  end

  defp calculate_aggregation(:avg, []), do: 0
  defp calculate_aggregation(:min, values) when values != [], do: Enum.min(values)
  defp calculate_aggregation(:min, []), do: 0
  defp calculate_aggregation(:max, values) when values != [], do: Enum.max(values)
  defp calculate_aggregation(:max, []), do: 0
  defp calculate_aggregation(_, _), do: 0

  defp meets_threshold?(value, threshold, :gt), do: value > threshold
  defp meets_threshold?(value, threshold, :gte), do: value >= threshold
  defp meets_threshold?(value, threshold, :lt), do: value < threshold
  defp meets_threshold?(value, threshold, :lte), do: value <= threshold
  defp meets_threshold?(value, threshold, :eq), do: value == threshold
  defp meets_threshold?(_, _, _), do: false

  defp initialize_pattern_state(_pattern) do
    %{
      position: 0,
      matched_events: [],
      window_start: nil,
      matched_conditions: %{},
      events_seen: [],
      aggregated_values: [],
      last_event_time: nil
    }
  end

  defp trim_buffer(buffer, max_size) do
    if :queue.len(buffer) > max_size do
      {_, smaller_buffer} = :queue.out(buffer)
      trim_buffer(smaller_buffer, max_size)
    else
      buffer
    end
  end

  defp collect_recent_matches(state, limit, since) do
    # Collect matches from pattern states
    state.pattern_states
    |> Enum.flat_map(fn {_id, pattern_state} ->
      Map.get(pattern_state, :recent_matches, [])
    end)
    |> Enum.filter(fn match ->
      if since do
        DateTime.compare(match.match_timestamp, since) == :gt
      else
        true
      end
    end)
    |> Enum.sort_by(& &1.match_timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  defp cleanup_expired_states(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    new_pattern_states =
      state.pattern_states
      |> Enum.map(fn {pattern_id, pattern_state} ->
        pattern = Map.get(state.patterns, pattern_id)
        window_ms = if pattern, do: pattern.window_ms, else: @default_window_ms
        window_start = Map.get(pattern_state, :window_start)

        if window_start && DateTime.diff(now, window_start, :millisecond) > window_ms * 2 do
          # State is stale, reset it
          {pattern_id, initialize_pattern_state(pattern)}
        else
          {pattern_id, pattern_state}
        end
      end)
      |> Map.new()

    %{state | pattern_states: new_pattern_states}
  end

  defp calculate_throughput(state) do
    uptime_seconds =
      DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        state.started_at,
        :second
      )

    if uptime_seconds > 0 do
      state.metrics.events_processed / uptime_seconds
    else
      0.0
    end
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval_ms)
  end

  defp generate_pattern_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "pat-#{timestamp}-#{random}"
  end
end
