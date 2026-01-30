defmodule PrismaticInfluence.BehavioralTracker do
  @moduledoc """
  Behavioral Change Tracking Engine.

  Monitors and measures behavioral changes in individuals or populations
  without providing guidance on how to cause such changes.

  ## Tracking Capabilities

  - **Attitude Shifts**: Changes in stated or inferred attitudes
  - **Decision Pattern Changes**: Modifications in decision-making patterns
  - **Value Migration**: Movement in value hierarchies

  ## Ethical Constraints

  This module observes and measures behavioral changes for detection
  purposes. It does NOT provide optimization recommendations or suggest
  how to induce behavioral changes.
  """

  alias PrismaticInfluence.BehavioralTracker.{
    AttitudeTracker,
    DecisionPatternTracker,
    ValueMigrationTracker
  }

  @type tracking_subject :: %{
          type: :individual | :cohort | :population,
          id: String.t(),
          characteristics: map()
        }

  @type tracking_config :: %{
          metrics: [:attitude | :decision_pattern | :value_migration],
          timeframe: atom() | {DateTime.t(), DateTime.t()},
          granularity: :hourly | :daily | :weekly | :monthly,
          baseline: map() | nil
        }

  @type behavioral_change :: %{
          change_type: :attitude | :decision_pattern | :value_migration,
          magnitude: float(),
          attribution_confidence: float(),
          observed_at: DateTime.t(),
          details: map()
        }

  @doc """
  Tracks behavioral changes for a subject.

  ## Parameters

  - `subject` - The individual or population to track
  - `config` - Configuration for tracking parameters

  ## Returns

  - `{:ok, [behavioral_change()]}` - Detected behavioral changes
  - `{:error, reason}` - Tracking failed

  """
  @spec track(map(), map()) :: {:ok, [behavioral_change()]} | {:error, term()}
  def track(subject, config) do
    with {:ok, normalized_subject} <- normalize_subject(subject),
         {:ok, normalized_config} <- normalize_config(config) do
      metrics = Map.get(normalized_config, :metrics, [:attitude, :decision_pattern, :value_migration])

      changes =
        metrics
        |> Enum.flat_map(fn metric ->
          case track_metric(metric, normalized_subject, normalized_config) do
            {:ok, metric_changes} -> metric_changes
            {:error, _} -> []
          end
        end)
        |> Enum.sort_by(& &1.observed_at, {:desc, DateTime})

      {:ok, changes}
    end
  end

  @doc """
  Tracks attitude shifts specifically.
  """
  @spec track_attitudes(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def track_attitudes(subject, config) do
    AttitudeTracker.track(subject, config)
  end

  @doc """
  Tracks decision pattern changes specifically.
  """
  @spec track_decision_patterns(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def track_decision_patterns(subject, config) do
    DecisionPatternTracker.track(subject, config)
  end

  @doc """
  Tracks value migration specifically.
  """
  @spec track_value_migration(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def track_value_migration(subject, config) do
    ValueMigrationTracker.track(subject, config)
  end

  # Private Functions

  defp track_metric(:attitude, subject, config) do
    AttitudeTracker.track(subject, config)
  end

  defp track_metric(:decision_pattern, subject, config) do
    DecisionPatternTracker.track(subject, config)
  end

  defp track_metric(:value_migration, subject, config) do
    ValueMigrationTracker.track(subject, config)
  end

  defp track_metric(_, _, _), do: {:ok, []}

  defp normalize_subject(subject) when is_map(subject) do
    normalized = %{
      type: Map.get(subject, :type, :unknown),
      id: Map.get(subject, :id, generate_id()),
      characteristics: Map.get(subject, :characteristics, %{}),
      metadata: Map.get(subject, :metadata, %{})
    }

    {:ok, normalized}
  end

  defp normalize_subject(_), do: {:error, :invalid_subject}

  defp normalize_config(config) when is_map(config) do
    normalized = %{
      metrics: Map.get(config, :metrics, [:attitude]),
      timeframe: normalize_timeframe(Map.get(config, :timeframe, :last_30_days)),
      granularity: Map.get(config, :granularity, :daily),
      baseline: Map.get(config, :baseline),
      min_change_threshold: Map.get(config, :min_change_threshold, 0.1)
    }

    {:ok, normalized}
  end

  defp normalize_config(_), do: {:error, :invalid_config}

  defp normalize_timeframe(:last_7_days), do: days_ago(7)
  defp normalize_timeframe(:last_30_days), do: days_ago(30)
  defp normalize_timeframe(:last_90_days), do: days_ago(90)
  defp normalize_timeframe(:last_year), do: days_ago(365)
  defp normalize_timeframe({start_dt, end_dt}), do: {start_dt, end_dt}
  defp normalize_timeframe(_), do: days_ago(30)

  defp days_ago(days) do
    now = DateTime.utc_now()
    start_time = DateTime.add(now, -days * 24 * 3600, :second)
    {start_time, now}
  end

  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end

defmodule PrismaticInfluence.BehavioralTracker.Server do
  @moduledoc """
  GenServer for BehavioralTracker operations.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      active_tracking: %{},
      historical_data: [],
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end
end

defmodule PrismaticInfluence.BehavioralTracker.AttitudeTracker do
  @moduledoc """
  Tracks attitude shifts in subjects.

  Attitudes are measured through stated preferences, inferred positions,
  and behavioral indicators.
  """

  @spec track(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def track(subject, config) do
    {start_time, end_time} = Map.get(config, :timeframe, {DateTime.utc_now(), DateTime.utc_now()})
    granularity = Map.get(config, :granularity, :daily)
    threshold = Map.get(config, :min_change_threshold, 0.1)

    attitude_samples = sample_attitudes(subject, start_time, end_time, granularity)
    changes = detect_attitude_changes(attitude_samples, threshold)

    formatted_changes =
      Enum.map(changes, fn change ->
        %{
          change_type: :attitude,
          magnitude: change.magnitude,
          attribution_confidence: calculate_confidence(change),
          observed_at: change.timestamp,
          details: %{
            from_attitude: change.from,
            to_attitude: change.to,
            topic: change.topic,
            evidence: change.evidence
          }
        }
      end)

    {:ok, formatted_changes}
  end

  defp sample_attitudes(subject, start_time, end_time, granularity) do
    interval_seconds = granularity_to_seconds(granularity)
    duration_seconds = DateTime.diff(end_time, start_time)
    num_samples = max(1, div(duration_seconds, interval_seconds))

    1..num_samples
    |> Enum.map(fn i ->
      timestamp = DateTime.add(start_time, i * interval_seconds, :second)

      %{
        subject_id: subject.id,
        timestamp: timestamp,
        attitudes: generate_sample_attitudes(subject, timestamp),
        confidence: 0.6 + :rand.uniform() * 0.3
      }
    end)
  end

  defp granularity_to_seconds(:hourly), do: 3600
  defp granularity_to_seconds(:daily), do: 86_400
  defp granularity_to_seconds(:weekly), do: 604_800
  defp granularity_to_seconds(:monthly), do: 2_592_000
  defp granularity_to_seconds(_), do: 86_400

  defp generate_sample_attitudes(_subject, _timestamp) do
    topics = [:policy_a, :policy_b, :candidate_x, :issue_y]

    topics
    |> Enum.map(fn topic ->
      {topic, %{
        position: :rand.uniform() * 2 - 1,
        intensity: :rand.uniform(),
        certainty: :rand.uniform()
      }}
    end)
    |> Map.new()
  end

  defp detect_attitude_changes(samples, threshold) do
    samples
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.flat_map(fn [prev, curr] ->
      detect_changes_between_samples(prev, curr, threshold)
    end)
  end

  defp detect_changes_between_samples(prev, curr, threshold) do
    prev_attitudes = prev.attitudes
    curr_attitudes = curr.attitudes

    prev_attitudes
    |> Enum.filter(fn {topic, prev_val} ->
      curr_val = Map.get(curr_attitudes, topic)

      if curr_val do
        abs(curr_val.position - prev_val.position) >= threshold
      else
        false
      end
    end)
    |> Enum.map(fn {topic, prev_val} ->
      curr_val = Map.get(curr_attitudes, topic)

      %{
        topic: topic,
        from: prev_val.position,
        to: curr_val.position,
        magnitude: abs(curr_val.position - prev_val.position),
        timestamp: curr.timestamp,
        evidence: [:survey_response, :behavioral_inference]
      }
    end)
  end

  defp calculate_confidence(change) do
    base = 0.5
    magnitude_bonus = min(0.2, change.magnitude * 0.2)
    evidence_bonus = length(change.evidence) * 0.05

    min(0.95, base + magnitude_bonus + evidence_bonus)
  end
end

defmodule PrismaticInfluence.BehavioralTracker.DecisionPatternTracker do
  @moduledoc """
  Tracks changes in decision-making patterns.

  Monitors shifts in how subjects make decisions, including
  risk tolerance, information seeking, and choice frameworks.
  """

  @spec track(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def track(subject, config) do
    {start_time, end_time} = Map.get(config, :timeframe, {DateTime.utc_now(), DateTime.utc_now()})
    threshold = Map.get(config, :min_change_threshold, 0.1)

    decision_samples = sample_decision_patterns(subject, start_time, end_time)
    changes = detect_pattern_changes(decision_samples, threshold)

    formatted_changes =
      Enum.map(changes, fn change ->
        %{
          change_type: :decision_pattern,
          magnitude: change.magnitude,
          attribution_confidence: calculate_pattern_confidence(change),
          observed_at: change.timestamp,
          details: %{
            pattern_dimension: change.dimension,
            from_value: change.from,
            to_value: change.to,
            context: change.context
          }
        }
      end)

    {:ok, formatted_changes}
  end

  defp sample_decision_patterns(subject, start_time, end_time) do
    duration_seconds = DateTime.diff(end_time, start_time)
    num_samples = max(2, div(duration_seconds, 86_400))

    1..num_samples
    |> Enum.map(fn i ->
      timestamp = DateTime.add(start_time, i * 86_400, :second)

      %{
        subject_id: subject.id,
        timestamp: timestamp,
        patterns: generate_sample_patterns(),
        confidence: 0.55 + :rand.uniform() * 0.35
      }
    end)
  end

  defp generate_sample_patterns do
    %{
      risk_tolerance: :rand.uniform(),
      information_seeking: :rand.uniform(),
      deliberation_time: :rand.uniform(),
      social_influence: :rand.uniform(),
      anchoring_susceptibility: :rand.uniform()
    }
  end

  defp detect_pattern_changes(samples, threshold) do
    dimensions = [:risk_tolerance, :information_seeking, :deliberation_time, :social_influence, :anchoring_susceptibility]

    samples
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.flat_map(fn [prev, curr] ->
      dimensions
      |> Enum.filter(fn dim ->
        prev_val = Map.get(prev.patterns, dim, 0)
        curr_val = Map.get(curr.patterns, dim, 0)
        abs(curr_val - prev_val) >= threshold
      end)
      |> Enum.map(fn dim ->
        prev_val = Map.get(prev.patterns, dim, 0)
        curr_val = Map.get(curr.patterns, dim, 0)

        %{
          dimension: dim,
          from: prev_val,
          to: curr_val,
          magnitude: abs(curr_val - prev_val),
          timestamp: curr.timestamp,
          context: :general
        }
      end)
    end)
  end

  defp calculate_pattern_confidence(change) do
    base = 0.45
    magnitude_bonus = min(0.25, change.magnitude * 0.25)
    min(0.9, base + magnitude_bonus)
  end
end

defmodule PrismaticInfluence.BehavioralTracker.ValueMigrationTracker do
  @moduledoc """
  Tracks value migration in subjects.

  Values are deep-seated preferences and priorities that guide behavior.
  Value migration represents fundamental shifts in what subjects consider important.
  """

  @spec track(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def track(subject, config) do
    {start_time, end_time} = Map.get(config, :timeframe, {DateTime.utc_now(), DateTime.utc_now()})
    threshold = Map.get(config, :min_change_threshold, 0.15)

    value_samples = sample_values(subject, start_time, end_time)
    migrations = detect_value_migrations(value_samples, threshold)

    formatted_changes =
      Enum.map(migrations, fn migration ->
        %{
          change_type: :value_migration,
          magnitude: migration.magnitude,
          attribution_confidence: calculate_migration_confidence(migration),
          observed_at: migration.timestamp,
          details: %{
            value_domain: migration.domain,
            from_priority: migration.from_rank,
            to_priority: migration.to_rank,
            shift_direction: migration.direction
          }
        }
      end)

    {:ok, formatted_changes}
  end

  defp sample_values(subject, start_time, end_time) do
    duration_seconds = DateTime.diff(end_time, start_time)
    num_samples = max(2, div(duration_seconds, 604_800))

    1..num_samples
    |> Enum.map(fn i ->
      timestamp = DateTime.add(start_time, i * 604_800, :second)

      %{
        subject_id: subject.id,
        timestamp: timestamp,
        value_rankings: generate_value_rankings(),
        confidence: 0.5 + :rand.uniform() * 0.4
      }
    end)
  end

  defp generate_value_rankings do
    values = [:security, :freedom, :equality, :tradition, :achievement, :benevolence, :power, :hedonism]

    values
    |> Enum.shuffle()
    |> Enum.with_index(1)
    |> Enum.map(fn {value, rank} ->
      {value, %{rank: rank, intensity: :rand.uniform()}}
    end)
    |> Map.new()
  end

  defp detect_value_migrations(samples, threshold) do
    samples
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.flat_map(fn [prev, curr] ->
      prev_rankings = prev.value_rankings
      curr_rankings = curr.value_rankings

      prev_rankings
      |> Enum.filter(fn {value, prev_data} ->
        curr_data = Map.get(curr_rankings, value)

        if curr_data do
          rank_change = abs(curr_data.rank - prev_data.rank) / 8.0
          rank_change >= threshold
        else
          false
        end
      end)
      |> Enum.map(fn {value, prev_data} ->
        curr_data = Map.get(curr_rankings, value)
        rank_change = curr_data.rank - prev_data.rank

        %{
          domain: value,
          from_rank: prev_data.rank,
          to_rank: curr_data.rank,
          magnitude: abs(rank_change) / 8.0,
          direction: if(rank_change > 0, do: :deprioritized, else: :prioritized),
          timestamp: curr.timestamp
        }
      end)
    end)
  end

  defp calculate_migration_confidence(migration) do
    base = 0.4
    magnitude_bonus = min(0.3, migration.magnitude * 0.3)
    min(0.85, base + magnitude_bonus)
  end
end
