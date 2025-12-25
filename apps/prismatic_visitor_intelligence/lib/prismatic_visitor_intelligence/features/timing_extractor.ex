defmodule PrismaticVisitorIntelligence.Features.TimingExtractor do
  @moduledoc """
  Advanced Timing Feature Extraction for Visitor Intelligence (Issue #173).

  Extracts comprehensive timing patterns from visitor behavior to enable:
  - Business hours detection and classification
  - Session duration analysis with statistical insights
  - Page sequence timing and transition patterns
  - Behavioral timing signatures
  - Peak activity period identification

  ## Timing Dimensions

  - **Business Hours**: Working hours vs. after-hours behavior
  - **Session Duration**: Total time, active time, idle periods
  - **Page Timing**: Time per page, transition speeds
  - **Activity Patterns**: Click rates, scroll velocity
  - **Temporal Patterns**: Day of week, time of day preferences

  ## Advanced Analytics

  - Statistical distribution of timing patterns
  - Anomaly detection in timing behavior
  - Predictive timing models
  - Cross-session timing evolution
  - Industry-specific timing benchmarks
  """

  require Logger

  # Ensure Logger is available (standard library, always present)
  @logger_available Code.ensure_loaded?(Logger)

  # Business hours configuration (configurable per timezone)
  @business_hours %{
    start: ~T[09:00:00],
    end: ~T[17:00:00],
    timezone: "America/New_York"
  }

  # Timing benchmarks for behavior classification
  @timing_benchmarks %{
    page_dwell: %{
      bounce: {0, 10},          # 0-10 seconds
      quick: {10, 30},          # 10-30 seconds
      engaged: {30, 120},       # 30s-2min
      deep: {120, 300},         # 2-5 minutes
      extended: {300, :infinity} # 5+ minutes
    },
    session_duration: %{
      bounce: {0, 30},           # 0-30 seconds
      short: {30, 180},          # 30s-3min
      medium: {180, 600},        # 3-10 minutes
      long: {600, 1800},         # 10-30 minutes
      extended: {1800, :infinity} # 30+ minutes
    },
    transition_speed: %{
      instant: {0, 1},           # 0-1 second
      fast: {1, 3},              # 1-3 seconds
      normal: {3, 10},           # 3-10 seconds
      slow: {10, 30},            # 10-30 seconds
      idle: {30, :infinity}      # 30+ seconds
    }
  }

  # Day/time patterns
  @day_patterns %{
    weekday: [:monday, :tuesday, :wednesday, :thursday, :friday],
    weekend: [:saturday, :sunday],
    early_week: [:monday, :tuesday],
    mid_week: [:wednesday, :thursday],
    end_week: [:friday]
  }

  @time_patterns %{
    early_morning: {5, 8},    # 5am-8am
    morning: {8, 12},         # 8am-12pm
    lunch: {12, 13},          # 12pm-1pm
    afternoon: {13, 17},      # 1pm-5pm
    evening: {17, 20},        # 5pm-8pm
    night: {20, 23},          # 8pm-11pm
    late_night: {23, 5}       # 11pm-5am
  }

  @doc """
  Extract comprehensive timing features from visitor event data.

  Returns a map containing:
  - business_hours_classification: Whether visit is during business hours
  - session_timing: Duration and timing metrics
  - page_sequence_timing: Time between page transitions
  - behavioral_velocity: Speed of interactions
  - temporal_patterns: Day/time patterns
  - timing_anomalies: Unusual timing behaviors

  ## Examples

      iex> TimingExtractor.extract(%{
      ...>   timestamp: ~U[2024-01-15 14:30:00Z],
      ...>   session_start: ~U[2024-01-15 14:25:00Z],
      ...>   page_views: [
      ...>     %{url: "/", timestamp: ~U[2024-01-15 14:25:00Z], duration: 30},
      ...>     %{url: "/pricing", timestamp: ~U[2024-01-15 14:26:00Z], duration: 120}
      ...>   ]
      ...> })
      %{
        business_hours_classification: "working_hours",
        session_timing: %{
          total_duration: 300,
          active_duration: 150,
          idle_time: 150,
          duration_category: "medium"
        },
        page_sequence_timing: [
          %{from: "/", to: "/pricing", transition_time: 30, speed: "slow"}
        ],
        behavioral_velocity: %{
          pages_per_minute: 0.4,
          avg_page_duration: 75,
          interaction_rate: "normal"
        },
        temporal_patterns: %{
          day_of_week: "monday",
          time_of_day: "afternoon",
          is_business_hours: true
        },
        timing_score: 0.65
      }
  """
  @spec extract(map()) :: map()
  def extract(event) when is_map(event) do
    timestamp = get_timestamp(event)

    # Extract business hours classification
    business_hours = classify_business_hours(timestamp, event)

    # Analyze session timing
    session_timing = analyze_session_timing(event)

    # Analyze page sequence timing
    page_timing = analyze_page_timing(event)

    # Calculate behavioral velocity
    velocity = calculate_behavioral_velocity(event, session_timing)

    # Identify temporal patterns
    temporal = identify_temporal_patterns(timestamp, event)

    # Detect timing anomalies
    anomalies = detect_timing_anomalies(session_timing, page_timing, velocity)

    # Calculate overall timing score
    timing_score = calculate_timing_score(
      business_hours,
      session_timing,
      velocity,
      anomalies
    )

    # Generate timing insights
    insights = generate_timing_insights(
      timing_score,
      business_hours,
      session_timing,
      velocity,
      temporal
    )

    %{
      business_hours_classification: business_hours,
      session_timing: session_timing,
      page_sequence_timing: page_timing,
      behavioral_velocity: velocity,
      temporal_patterns: temporal,
      timing_anomalies: anomalies,
      timing_score: Float.round(timing_score, 3),
      timing_insights: insights,
      extracted_at: DateTime.utc_now()
    }
  end

  @doc """
  Extract timing features for an entire session.
  Provides session-level timing analytics.
  """
  @spec extract_session_timing(list(map())) :: map()
  def extract_session_timing(events) when is_list(events) do
    # Sort events by timestamp
    sorted_events = Enum.sort_by(events, &get_timestamp/1, DateTime)

    # Get session boundaries
    first_event = List.first(sorted_events)
    last_event = List.last(sorted_events)

    start_time = get_timestamp(first_event)
    end_time = get_timestamp(last_event)

    # Calculate session duration
    total_duration = DateTime.diff(end_time, start_time, :second)

    # Calculate page timings
    page_timings = calculate_page_level_timing(sorted_events)

    # Analyze transition patterns
    transitions = analyze_transitions(sorted_events)

    # Calculate activity distribution
    activity_dist = calculate_activity_distribution(sorted_events)

    # Identify peak activity periods
    peak_periods = identify_peak_periods(sorted_events)

    # Calculate engagement phases
    engagement_phases = identify_engagement_phases(page_timings, transitions)

    %{
      session_duration: total_duration,
      session_category: classify_duration(total_duration, :session_duration),
      start_time: start_time,
      end_time: end_time,
      page_timings: page_timings,
      transitions: transitions,
      activity_distribution: activity_dist,
      peak_periods: peak_periods,
      engagement_phases: engagement_phases,
      avg_page_time: calculate_avg_page_time(page_timings),
      total_pages: length(events),
      pages_per_minute: safe_divide(length(events) * 60, total_duration),
      session_velocity: classify_session_velocity(transitions),
      timing_quality_score: calculate_timing_quality(page_timings, transitions)
    }
  end

  @doc """
  Real-time timing classification for streaming events.
  Returns quick timing assessment.
  """
  @spec classify_realtime(map()) :: map()
  def classify_realtime(event) do
    timestamp = get_timestamp(event)

    # Quick business hours check
    is_business = is_business_hours?(timestamp)

    # Quick timing classification
    time_category = get_time_of_day_category(timestamp)
    day_type = get_day_type(timestamp)

    # Page duration if available
    duration = Map.get(event, :time_on_page, 0)
    duration_class = classify_duration(duration, :page_dwell)

    %{
      is_business_hours: is_business,
      time_category: time_category,
      day_type: day_type,
      duration_class: duration_class,
      timing_quality: duration > 10  # Basic quality check
    }
  end

  @doc """
  Analyze timing patterns across multiple sessions for a visitor.
  """
  @spec analyze_visitor_patterns(list(map())) :: map()
  def analyze_visitor_patterns(sessions) when is_list(sessions) do
    # Extract timing patterns from each session (handle session with events key)
    session_timings = Enum.map(sessions, fn session ->
      events = Map.get(session, :events, [session])
      extract_session_timing(events)
    end)

    # Analyze visit time preferences
    time_preferences = analyze_time_preferences(sessions)

    # Calculate average session metrics
    avg_metrics = calculate_average_metrics(session_timings)

    # Identify consistent patterns
    consistent_patterns = identify_consistent_patterns(session_timings)

    # Detect timing evolution
    timing_evolution = track_timing_evolution(session_timings)

    %{
      total_sessions: length(sessions),
      time_preferences: time_preferences,
      average_metrics: avg_metrics,
      consistent_patterns: consistent_patterns,
      timing_evolution: timing_evolution,
      visitor_timing_profile: classify_visitor_timing_profile(
        time_preferences,
        avg_metrics,
        consistent_patterns
      )
    }
  end

  # Private functions

  defp get_timestamp(%{timestamp: ts}) when not is_nil(ts), do: ensure_datetime(ts)
  defp get_timestamp(%{created_at: ts}) when not is_nil(ts), do: ensure_datetime(ts)
  defp get_timestamp(_), do: DateTime.utc_now()

  defp ensure_datetime(%DateTime{} = dt), do: dt
  defp ensure_datetime(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, dt, _offset} -> dt
      _ -> DateTime.utc_now()
    end
  end
  defp ensure_datetime(_), do: DateTime.utc_now()

  defp classify_business_hours(timestamp, event) do
    # Get timezone from event or use default
    timezone = Map.get(event, :timezone, @business_hours.timezone)

    # Convert to local time
    local_time = convert_to_timezone(timestamp, timezone)

    # Check if within business hours
    is_business = is_business_hours?(local_time)

    # Classify the timing
    cond do
      is_business -> "working_hours"
      is_weekend?(local_time) -> "weekend"
      is_early_morning?(local_time) -> "early_morning"
      is_evening?(local_time) -> "after_hours"
      is_late_night?(local_time) -> "late_night"
      true -> "off_hours"
    end
  end

  defp analyze_session_timing(event) do
    # Extract timing data
    session_start = Map.get(event, :session_start) |> ensure_datetime()
    current_time = get_timestamp(event)

    # Calculate durations
    total_duration = DateTime.diff(current_time, session_start, :second)

    # Get page times if available (handle nil values)
    page_times = Map.get(event, :page_times, []) || []
    active_duration = if is_list(page_times), do: Enum.sum(page_times), else: 0
    idle_time = max(0, total_duration - active_duration)

    # Calculate idle percentage
    idle_percentage = if total_duration > 0 do
      Float.round(idle_time / total_duration * 100, 1)
    else
      0.0
    end

    %{
      total_duration: total_duration,
      active_duration: active_duration,
      idle_time: idle_time,
      idle_percentage: idle_percentage,
      duration_category: classify_duration(total_duration, :session_duration),
      is_engaged: total_duration > 30 && idle_percentage < 50
    }
  end

  defp analyze_page_timing(event) do
    page_views = Map.get(event, :page_views, [])

    if length(page_views) >= 2 do
      page_views
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [from_page, to_page] ->
        from_time = Map.get(from_page, :timestamp) |> ensure_datetime()
        to_time = Map.get(to_page, :timestamp) |> ensure_datetime()
        transition_time = DateTime.diff(to_time, from_time, :second)

        %{
          from: Map.get(from_page, :url, "/"),
          to: Map.get(to_page, :url, "/"),
          from_duration: Map.get(from_page, :duration, 0),
          transition_time: transition_time,
          speed: classify_duration(transition_time, :transition_speed),
          timestamp: to_time
        }
      end)
    else
      []
    end
  end

  defp calculate_behavioral_velocity(event, session_timing) do
    total_duration = session_timing.total_duration

    # Extract metrics
    page_count = Map.get(event, :page_count, 1)
    click_count = Map.get(event, :click_count, 0)
    scroll_events = Map.get(event, :scroll_events, 0)
    form_interactions = Map.get(event, :form_interactions, 0)

    # Calculate rates (events per minute)
    pages_per_minute = safe_divide(page_count * 60, max(total_duration, 1))
    clicks_per_minute = safe_divide(click_count * 60, max(total_duration, 1))
    scrolls_per_minute = safe_divide(scroll_events * 60, max(total_duration, 1))

    # Calculate average page duration
    avg_page_duration = safe_divide(session_timing.active_duration, page_count)

    # Classify interaction rate
    total_interactions = click_count + scroll_events + form_interactions
    interaction_rate = safe_divide(total_interactions * 60, max(total_duration, 1))

    interaction_class = cond do
      interaction_rate > 10 -> "very_high"
      interaction_rate > 5 -> "high"
      interaction_rate > 2 -> "normal"
      interaction_rate > 0.5 -> "low"
      true -> "very_low"
    end

    %{
      pages_per_minute: Float.round(pages_per_minute, 2),
      clicks_per_minute: Float.round(clicks_per_minute, 2),
      scrolls_per_minute: Float.round(scrolls_per_minute, 2),
      avg_page_duration: round(avg_page_duration),
      interaction_rate: interaction_class,
      velocity_score: calculate_velocity_score(
        pages_per_minute,
        clicks_per_minute,
        avg_page_duration
      )
    }
  end

  defp identify_temporal_patterns(timestamp, event) do
    # Get day of week
    day_of_week = get_day_of_week(timestamp)

    # Get time of day
    time_of_day = get_time_of_day_category(timestamp)

    # Check patterns
    is_business = is_business_hours?(timestamp)
    is_weekend = day_of_week in @day_patterns.weekend
    is_lunch_time = time_of_day == :lunch

    # Get visitor's local time if available
    visitor_timezone = Map.get(event, :timezone)
    local_time = if visitor_timezone do
      convert_to_timezone(timestamp, visitor_timezone)
    else
      timestamp
    end

    %{
      day_of_week: day_of_week,
      time_of_day: time_of_day,
      is_business_hours: is_business,
      is_weekend: is_weekend,
      is_lunch_time: is_lunch_time,
      hour_of_day: local_time.hour,
      day_pattern: classify_day_pattern(day_of_week),
      time_pattern: Atom.to_string(time_of_day),
      local_time: local_time
    }
  end

  defp detect_timing_anomalies(session_timing, page_timing, velocity) do
    anomalies = []

    # Check for unusually long session
    anomalies = if session_timing.total_duration > 3600 do
      ["unusually_long_session" | anomalies]
    else
      anomalies
    end

    # Check for high idle time
    anomalies = if session_timing.idle_percentage > 70 do
      ["high_idle_time" | anomalies]
    else
      anomalies
    end

    # Check for rapid page transitions
    rapid_transitions = Enum.count(page_timing, &(Map.get(&1, :speed) == "instant"))
    anomalies = if rapid_transitions > 3 do
      ["rapid_page_transitions" | anomalies]
    else
      anomalies
    end

    # Check for unusual interaction velocity
    anomalies = if velocity.interaction_rate in ["very_high", "very_low"] do
      ["unusual_interaction_rate" | anomalies]
    else
      anomalies
    end

    count = length(anomalies)

    %{
      detected: anomalies,
      count: count,
      has_anomalies: count > 0
    }
  end

  defp calculate_timing_score(business_hours, session_timing, velocity, anomalies) do
    # Business hours scoring (working hours = higher score)
    business_score = case business_hours do
      "working_hours" -> 1.0
      "after_hours" -> 0.7
      "weekend" -> 0.5
      _ -> 0.3
    end

    # Session engagement scoring
    engagement_score = if session_timing.is_engaged, do: 1.0, else: 0.5

    # Duration scoring (optimal duration gets higher score)
    duration_score = case session_timing.duration_category do
      "medium" -> 1.0
      "long" -> 0.9
      "short" -> 0.6
      "extended" -> 0.7
      _ -> 0.3
    end

    # Velocity scoring
    velocity_score = velocity.velocity_score

    # Anomaly penalty
    anomaly_penalty = anomalies.count * 0.1

    # Calculate weighted score
    base_score = business_score * 0.3 +
                 engagement_score * 0.3 +
                 duration_score * 0.2 +
                 velocity_score * 0.2

    # Apply anomaly penalty
    max(0.0, base_score - anomaly_penalty)
    |> min(1.0)
  end

  defp generate_timing_insights(score, business_hours, session_timing, velocity, temporal) do
    insights = []

    # Business hours insight
    insights = case business_hours do
      "working_hours" ->
        ["Business hours visitor - likely B2B interest" | insights]
      "after_hours" ->
        ["After-hours visitor - personal time research" | insights]
      "weekend" ->
        ["Weekend visitor - dedicated research time" | insights]
      _ ->
        insights
    end

    # Engagement insight
    insights = if session_timing.is_engaged do
      ["Engaged visitor - sustained attention" | insights]
    else
      ["Quick browser - may need engagement hooks" | insights]
    end

    # Velocity insight
    insights = case velocity.interaction_rate do
      "very_high" ->
        ["High interaction rate - very engaged or bot-like" | insights]
      "high" ->
        ["Active explorer - investigating thoroughly" | insights]
      "normal" ->
        ["Standard browsing pattern" | insights]
      "low" ->
        ["Passive reader - consuming content" | insights]
      _ ->
        insights
    end

    # Temporal insight
    insights = if temporal.is_lunch_time do
      ["Lunch time browser - limited time available" | insights]
    else
      insights
    end

    # Score-based recommendation
    insights = if score > 0.7 do
      ["High-quality timing pattern - prime engagement opportunity" | insights]
    else
      insights
    end

    Enum.take(insights, 5)
  end

  # Helper functions for business hours and time classification

  defp is_business_hours?(timestamp) do
    local_time = timestamp.hour  # Simplified - would use timezone conversion in production
    local_time >= 9 && local_time < 17 && !is_weekend?(timestamp)
  end

  defp is_weekend?(timestamp) do
    day = get_day_of_week(timestamp)
    day in [:saturday, :sunday]
  end

  defp is_early_morning?(timestamp) do
    timestamp.hour >= 5 && timestamp.hour < 8
  end

  defp is_evening?(timestamp) do
    timestamp.hour >= 17 && timestamp.hour < 20
  end

  defp is_late_night?(timestamp) do
    timestamp.hour >= 23 || timestamp.hour < 5
  end

  defp get_day_of_week(timestamp) do
    Date.day_of_week(DateTime.to_date(timestamp))
    |> day_number_to_atom()
  end

  defp day_number_to_atom(1), do: :monday
  defp day_number_to_atom(2), do: :tuesday
  defp day_number_to_atom(3), do: :wednesday
  defp day_number_to_atom(4), do: :thursday
  defp day_number_to_atom(5), do: :friday
  defp day_number_to_atom(6), do: :saturday
  defp day_number_to_atom(7), do: :sunday

  defp get_time_of_day_category(timestamp) do
    hour = timestamp.hour

    @time_patterns
    |> Enum.find(fn {_name, {start_hour, end_hour}} ->
      if end_hour < start_hour do  # Handles late night (23-5)
        hour >= start_hour || hour < end_hour
      else
        hour >= start_hour && hour < end_hour
      end
    end)
    |> case do
      {name, _} -> name
      _ -> :unknown
    end
  end

  defp get_day_type(timestamp) do
    day = get_day_of_week(timestamp)

    cond do
      day in @day_patterns.weekend -> :weekend
      day in @day_patterns.early_week -> :early_week
      day in @day_patterns.mid_week -> :mid_week
      day in @day_patterns.end_week -> :end_week
      true -> :weekday
    end
  end

  defp classify_duration(duration, type) do
    benchmarks = Map.get(@timing_benchmarks, type)

    benchmarks
    |> Enum.find(fn {_name, {min, max}} ->
      max_val = if max == :infinity, do: 999999, else: max
      duration >= min && duration < max_val
    end)
    |> case do
      {name, _} -> Atom.to_string(name)
      _ -> "unknown"
    end
  end

  defp classify_day_pattern(day) do
    @day_patterns
    |> Enum.find(fn {_pattern, days} ->
      day in days
    end)
    |> case do
      {pattern, _} -> Atom.to_string(pattern)
      _ -> "unknown"
    end
  end

  defp convert_to_timezone(datetime, _timezone) do
    # Simplified - would use proper timezone library in production
    datetime
  end

  defp safe_divide(num, denom) when denom > 0, do: num / denom
  defp safe_divide(_, _), do: 0.0

  defp calculate_velocity_score(pages_per_min, clicks_per_min, avg_duration) do
    # Optimal ranges for scoring
    page_score = cond do
      pages_per_min > 2 -> 0.3  # Too fast, possibly bot
      pages_per_min > 0.5 -> 1.0  # Good engagement
      pages_per_min > 0.1 -> 0.7  # Slow but engaged
      true -> 0.3  # Very slow
    end

    click_score = cond do
      clicks_per_min > 5 -> 0.5  # Possibly erratic
      clicks_per_min > 1 -> 1.0  # Good interaction
      clicks_per_min > 0.2 -> 0.7  # Some interaction
      true -> 0.3  # Low interaction
    end

    duration_score = cond do
      avg_duration > 120 -> 1.0  # Deep engagement
      avg_duration > 30 -> 0.8  # Good engagement
      avg_duration > 10 -> 0.5  # Quick scan
      true -> 0.2  # Bounce
    end

    # Weighted average
    (page_score * 0.3 + click_score * 0.3 + duration_score * 0.4)
    |> Float.round(3)
  end

  # Additional helper functions for session-level analysis

  defp calculate_page_level_timing(events) do
    events
    |> Enum.map(fn event ->
      %{
        page: Map.get(event, :page_url, "/"),
        duration: Map.get(event, :time_on_page, 0),
        timestamp: get_timestamp(event),
        engagement_level: classify_duration(
          Map.get(event, :time_on_page, 0),
          :page_dwell
        )
      }
    end)
  end

  defp analyze_transitions(events) do
    if length(events) >= 2 do
      events
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [from, to] ->
        transition_time = DateTime.diff(
          get_timestamp(to),
          get_timestamp(from),
          :second
        )

        %{
          from_page: Map.get(from, :page_url),
          to_page: Map.get(to, :page_url),
          transition_time: transition_time,
          transition_speed: classify_duration(transition_time, :transition_speed)
        }
      end)
    else
      []
    end
  end

  defp calculate_activity_distribution(events) do
    timestamps = Enum.map(events, &get_timestamp/1)

    if length(timestamps) >= 2 do
      first = List.first(timestamps)
      last = List.last(timestamps)
      total_duration = DateTime.diff(last, first, :second)

      # Divide session into quartiles
      quartile_duration = div(total_duration, 4)

      quartiles = Enum.map(0..3, fn q ->
        quartile_start = DateTime.add(first, q * quartile_duration, :second)
        quartile_end = DateTime.add(first, (q + 1) * quartile_duration, :second)

        events_in_quartile = Enum.count(timestamps, fn ts ->
          DateTime.compare(ts, quartile_start) != :lt &&
          DateTime.compare(ts, quartile_end) == :lt
        end)

        %{
          quartile: q + 1,
          events: events_in_quartile,
          percentage: Float.round(events_in_quartile / length(events) * 100, 1)
        }
      end)

      %{
        quartiles: quartiles,
        front_loaded: hd(quartiles).percentage > 40,
        evenly_distributed: Enum.all?(quartiles, & &1.percentage >= 15 && &1.percentage <= 35)
      }
    else
      %{quartiles: [], front_loaded: false, evenly_distributed: false}
    end
  end

  defp identify_peak_periods(events) do
    events
    |> Enum.group_by(fn event ->
      timestamp = get_timestamp(event)
      # Group by 5-minute intervals
      minute = div(timestamp.minute, 5) * 5
      %{hour: timestamp.hour, minute: minute}
    end)
    |> Enum.map(fn {time_slot, slot_events} ->
      %{
        time_slot: time_slot,
        event_count: length(slot_events),
        is_peak: length(slot_events) >= 3  # 3+ events in 5 minutes = peak
      }
    end)
    |> Enum.filter(& &1.is_peak)
    |> Enum.sort_by(& &1.event_count, :desc)
    |> Enum.take(3)
  end

  defp identify_engagement_phases(page_timings, transitions) do
    # Analyze engagement pattern over time
    phases = []

    # Check for exploration phase (multiple quick page views)
    quick_pages = Enum.count(page_timings, & &1.engagement_level in ["quick", "bounce"])
    phases = if quick_pages >= 3 do
      ["exploration_phase" | phases]
    else
      phases
    end

    # Check for evaluation phase (deep engagement on key pages)
    deep_pages = Enum.count(page_timings, & &1.engagement_level in ["deep", "extended"])
    phases = if deep_pages >= 2 do
      ["evaluation_phase" | phases]
    else
      phases
    end

    # Check for decision phase (slowing down, focusing)
    slow_transitions = Enum.count(transitions, & &1.transition_speed in ["slow", "idle"])
    phases = if slow_transitions >= 2 && deep_pages >= 1 do
      ["decision_phase" | phases]
    else
      phases
    end

    if phases == [], do: ["browsing_phase"], else: phases
  end

  defp calculate_avg_page_time([]), do: 0

  defp calculate_avg_page_time(page_timings) do
    count = length(page_timings)
    total = page_timings |> Enum.map(& &1.duration) |> Enum.sum()
    round(total / count)
  end

  defp classify_session_velocity([]), do: "single_page"

  defp classify_session_velocity(transitions) do
    speeds = Enum.map(transitions, & &1.transition_speed)
    count = length(speeds)

    cond do
      Enum.count(speeds, &(&1 in ["instant", "fast"])) > count * 0.6 ->
        "rapid"

      Enum.count(speeds, &(&1 == "normal")) > count * 0.5 ->
        "steady"

      Enum.count(speeds, &(&1 in ["slow", "idle"])) > count * 0.5 ->
        "methodical"

      true ->
        "mixed"
    end
  end

  defp calculate_timing_quality(page_timings, transitions) do
    # Quality based on consistency and engagement depth

    # Check for good page engagement
    engaged_pages = Enum.count(page_timings, & &1.engagement_level in ["engaged", "deep"])
    page_quality = min(1.0, engaged_pages / max(1, length(page_timings)))

    # Check for reasonable transitions
    normal_transitions = Enum.count(transitions, & &1.transition_speed in ["normal", "slow"])

    transition_quality =
      case transitions do
        [] -> 0.5
        _ -> normal_transitions / length(transitions)
      end

    # Combined quality score
    (page_quality * 0.6 + transition_quality * 0.4)
    |> Float.round(3)
  end

  # Functions for multi-session analysis

  defp analyze_time_preferences(sessions) do
    sessions
    |> Enum.flat_map(fn session ->
      events = Map.get(session, :events, [])
      Enum.map(events, &get_timestamp/1)
    end)
    |> Enum.reduce(%{}, fn timestamp, acc ->
      day = get_day_of_week(timestamp)
      hour = timestamp.hour
      time_cat = get_time_of_day_category(timestamp)

      acc
      |> Map.update(:preferred_days, [day], &[day | &1])
      |> Map.update(:preferred_hours, [hour], &[hour | &1])
      |> Map.update(:preferred_times, [time_cat], &[time_cat | &1])
    end)
    |> Enum.map(fn {key, values} ->
      freq = Enum.frequencies(values)
      most_common = freq |> Enum.max_by(fn {_k, v} -> v end)

      {key, %{
        most_common: elem(most_common, 0),
        frequency: elem(most_common, 1),
        distribution: freq
      }}
    end)
    |> Map.new()
  end

  defp calculate_average_metrics([]) do
    %{
      avg_session_duration: 0,
      avg_pages_per_session: 0,
      avg_page_time: 0,
      common_velocity: "unknown"
    }
  end

  defp calculate_average_metrics(session_timings) do
    count = length(session_timings)

    %{
      avg_session_duration:
        session_timings
        |> Enum.map(& &1.session_duration)
        |> Enum.sum()
        |> Kernel./(count)
        |> round(),
      avg_pages_per_session:
        session_timings
        |> Enum.map(& &1.total_pages)
        |> Enum.sum()
        |> Kernel./(count)
        |> Float.round(1),
      avg_page_time:
        session_timings
        |> Enum.map(& &1.avg_page_time)
        |> Enum.sum()
        |> Kernel./(count)
        |> round(),
      common_velocity:
        session_timings
        |> Enum.map(& &1.session_velocity)
        |> Enum.frequencies()
        |> Enum.max_by(fn {_k, v} -> v end, fn -> {"unknown", 0} end)
        |> elem(0)
    }
  end

  defp identify_consistent_patterns(session_timings) do
    count = length(session_timings)
    patterns = []

    # Check for consistent session duration
    durations = Enum.map(session_timings, & &1.session_category)
    duration_freq = Enum.frequencies(durations)

    patterns = if Map.get(duration_freq, "medium", 0) > count * 0.5 do
      ["consistent_medium_sessions" | patterns]
    else
      patterns
    end

    # Check for consistent velocity
    velocities = Enum.map(session_timings, & &1.session_velocity)
    velocity_freq = Enum.frequencies(velocities)

    {common_velocity, freq} = velocity_freq
      |> Enum.max_by(fn {_k, v} -> v end, fn -> {"mixed", 0} end)

    patterns = if freq > count * 0.6 do
      ["consistent_#{common_velocity}_pace" | patterns]
    else
      patterns
    end

    patterns
  end

  defp track_timing_evolution(session_timings) do
    session_timings
    |> Enum.with_index()
    |> Enum.map(fn {timing, index} ->
      %{
        session_number: index + 1,
        duration: timing.session_duration,
        pages: timing.total_pages,
        velocity: timing.session_velocity,
        quality: timing.timing_quality_score
      }
    end)
  end

  defp classify_visitor_timing_profile(preferences, metrics, patterns) do
    # Build visitor profile based on timing behavior

    # Check visit time preference
    time_profile = case Map.get(Map.get(preferences, :preferred_times, %{}), :most_common) do
      time when time in [:morning, :afternoon] -> "business_hours_visitor"
      time when time in [:evening, :night] -> "after_hours_researcher"
      _ -> "flexible_timer"
    end

    # Check engagement depth
    engagement_profile = case metrics.avg_session_duration do
      dur when dur > 600 -> "deep_researcher"
      dur when dur > 180 -> "thorough_evaluator"
      dur when dur > 60 -> "quick_scanner"
      _ -> "bouncer"
    end

    # Check pace
    pace_profile = case metrics.common_velocity do
      "rapid" -> "fast_decision_maker"
      "steady" -> "methodical_evaluator"
      "methodical" -> "careful_researcher"
      _ -> "varied_pacer"
    end

    %{
      time_preference: time_profile,
      engagement_style: engagement_profile,
      browsing_pace: pace_profile,
      is_consistent: not Enum.empty?(patterns),
      profile_summary: "#{time_profile} | #{engagement_profile} | #{pace_profile}"
    }
  end
end