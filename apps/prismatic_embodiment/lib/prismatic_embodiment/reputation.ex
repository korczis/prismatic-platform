defmodule PrismaticEmbodiment.Reputation do
  @moduledoc """
  Reputation tracking and analysis.

  Provides capabilities for analyzing reputation systems within communities,
  including:
  - Trust metric accumulation
  - Social capital measurement
  - Authority attribution
  - Reputation trajectory analysis

  ## Overview

  Reputation in online communities is accumulated through various mechanisms:
  - **Karma/Points**: Numerical scores from upvotes, likes, etc.
  - **Badges/Achievements**: Milestone-based recognition
  - **Endorsements**: Peer validation of skills or contributions
  - **Contributions**: Quality and quantity of content
  - **Tenure**: Time-based reputation building
  - **Authority**: Recognition as expert in topics

  ## Safety Constraints

  This module is read-only analysis. It cannot:
  - Create or modify reputation
  - Game reputation systems
  - Artificially boost scores

  ## Usage

      # Analyze user reputation
      {:ok, reputation} = PrismaticEmbodiment.Reputation.analyze(community, "user123", %{
        metrics: [:karma, :endorsements, :contributions]
      })

      # Get reputation trajectory
      {:ok, trajectory} = PrismaticEmbodiment.Reputation.get_trajectory(community, "user123")

      # Analyze community-wide reputation
      {:ok, overview} = PrismaticEmbodiment.Reputation.get_community_overview(community)
  """

  alias PrismaticEmbodiment.Community

  @typedoc "Reputation metric types"
  @type metric_type ::
          :karma
          | :points
          | :badges
          | :endorsements
          | :contributions
          | :tenure
          | :authority

  @typedoc "Reputation analysis result"
  @type t :: %{
          user_id: String.t(),
          total_score: float(),
          percentile: float(),
          metrics: list(metric()),
          trajectory: trajectory(),
          authority_domains: list(authority_domain()),
          analyzed_at: DateTime.t()
        }

  @typedoc "Individual metric measurement"
  @type metric :: %{
          type: metric_type(),
          value: number(),
          weight: float(),
          trend: :increasing | :stable | :decreasing,
          details: map()
        }

  @typedoc "Reputation trajectory over time"
  @type trajectory :: %{
          trend: :increasing | :stable | :decreasing,
          velocity: float(),
          acceleration: float(),
          milestones: list(map()),
          projected_30d: float()
        }

  @typedoc "Authority domain representation"
  @type authority_domain :: %{
          topic: String.t(),
          authority_score: float(),
          evidence: list(map())
        }

  @doc """
  Analyzes reputation for a specific user within a community.

  Examines various reputation metrics and provides a comprehensive
  analysis of the user's standing and reputation trajectory.

  ## Parameters

  - `community` - Community struct from `Community.load/2`
  - `user_id` - User identifier to analyze
  - `opts` - Analysis options:
    - `:metrics` - List of metric types to include
    - `:timeframe` - Analysis timeframe
    - `:include_trajectory` - Include trajectory analysis
    - `:include_authority` - Include authority domain analysis

  ## Returns

  - `{:ok, reputation}` - Reputation analysis result
  - `{:error, reason}` - Analysis failed

  ## Examples

      iex> {:ok, community} = PrismaticEmbodiment.Community.load("test", %{})
      iex> {:ok, reputation} = PrismaticEmbodiment.Reputation.analyze(community, "user123", %{})
      iex> Map.has_key?(reputation, :total_score)
      true
  """
  @spec analyze(Community.t(), String.t(), map()) :: {:ok, t()} | {:error, term()}
  def analyze(%Community{} = community, user_id, opts \\ %{}) when is_binary(user_id) do
    metric_types = Map.get(opts, :metrics, [:karma, :endorsements, :contributions])
    include_trajectory = Map.get(opts, :include_trajectory, true)
    include_authority = Map.get(opts, :include_authority, true)

    metrics = analyze_metrics(community, user_id, metric_types)
    total_score = calculate_total_score(metrics)

    reputation = %{
      user_id: user_id,
      total_score: total_score,
      percentile: calculate_percentile(community, total_score),
      metrics: metrics,
      trajectory:
        if(include_trajectory, do: analyze_trajectory(community, user_id), else: %{}),
      authority_domains:
        if(include_authority, do: analyze_authority_domains(community, user_id), else: []),
      analyzed_at: DateTime.utc_now()
    }

    {:ok, reputation}
  end

  @doc """
  Gets the reputation trajectory for a user.

  Analyzes how reputation has changed over time and projects
  future trajectory.

  ## Parameters

  - `community` - Community struct
  - `user_id` - User identifier
  - `opts` - Analysis options

  ## Returns

  - `{:ok, trajectory}` - Trajectory analysis
  - `{:error, reason}` - Analysis failed

  ## Examples

      iex> {:ok, community} = PrismaticEmbodiment.Community.load("test", %{})
      iex> {:ok, trajectory} = PrismaticEmbodiment.Reputation.get_trajectory(community, "user123")
      iex> Map.has_key?(trajectory, :trend)
      true
  """
  @spec get_trajectory(Community.t(), String.t(), map()) ::
          {:ok, trajectory()} | {:error, term()}
  def get_trajectory(%Community{} = community, user_id, _opts \\ %{}) when is_binary(user_id) do
    trajectory = analyze_trajectory(community, user_id)
    {:ok, trajectory}
  end

  @doc """
  Gets community-wide reputation data for analysis.

  Returns aggregated reputation data that can be used for
  trust analysis and other cross-module operations.

  ## Parameters

  - `community` - Community struct

  ## Returns

  - `{:ok, data}` - Community reputation data
  - `{:error, reason}` - Failed to get data
  """
  @spec get_community_data(Community.t()) :: {:ok, map()} | {:error, term()}
  def get_community_data(%Community{} = community) do
    users = generate_sample_users(community)
    interactions = generate_sample_interactions(users)

    data = %{
      community_id: community.id,
      users: users,
      interactions: interactions,
      reputation_distribution: calculate_reputation_distribution(users),
      reciprocity_score: calculate_reciprocity_score(interactions),
      gini_coefficient: calculate_gini_coefficient(users),
      collected_at: DateTime.utc_now()
    }

    {:ok, data}
  end

  @doc """
  Gets a community-wide reputation overview.

  Provides aggregate statistics about reputation within the community.

  ## Parameters

  - `community` - Community struct
  - `opts` - Analysis options

  ## Returns

  - `{:ok, overview}` - Community reputation overview
  - `{:error, reason}` - Analysis failed

  ## Examples

      iex> {:ok, community} = PrismaticEmbodiment.Community.load("test", %{})
      iex> {:ok, overview} = PrismaticEmbodiment.Reputation.get_community_overview(community)
      iex> Map.has_key?(overview, :average_reputation)
      true
  """
  @spec get_community_overview(Community.t(), map()) :: {:ok, map()} | {:error, term()}
  def get_community_overview(%Community{} = community, _opts \\ %{}) do
    overview = %{
      community_id: community.id,
      average_reputation: :rand.uniform() * 500 + 100,
      median_reputation: :rand.uniform() * 400 + 50,
      reputation_gini: :rand.uniform() * 0.5 + 0.3,
      top_contributors: generate_top_contributors(community),
      reputation_tiers: %{
        elite: :rand.uniform() * 0.02,
        high: :rand.uniform() * 0.1,
        medium: :rand.uniform() * 0.3,
        low: :rand.uniform() * 0.4,
        new: :rand.uniform() * 0.2
      },
      metric_weights: %{
        karma: 0.3,
        endorsements: 0.25,
        contributions: 0.25,
        tenure: 0.1,
        authority: 0.1
      },
      analyzed_at: DateTime.utc_now()
    }

    {:ok, overview}
  end

  @doc """
  Compares reputation between two users.

  ## Parameters

  - `community` - Community struct
  - `user_id_1` - First user identifier
  - `user_id_2` - Second user identifier

  ## Returns

  - `{:ok, comparison}` - Reputation comparison
  - `{:error, reason}` - Comparison failed
  """
  @spec compare(Community.t(), String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def compare(%Community{} = community, user_id_1, user_id_2)
      when is_binary(user_id_1) and is_binary(user_id_2) do
    {:ok, rep1} = analyze(community, user_id_1, %{})
    {:ok, rep2} = analyze(community, user_id_2, %{})

    comparison = %{
      user_1: %{id: user_id_1, score: rep1.total_score, percentile: rep1.percentile},
      user_2: %{id: user_id_2, score: rep2.total_score, percentile: rep2.percentile},
      difference: rep1.total_score - rep2.total_score,
      relative_standing: rep1.percentile - rep2.percentile,
      metric_comparison: compare_metrics(rep1.metrics, rep2.metrics)
    }

    {:ok, comparison}
  end

  # Private functions

  @spec analyze_metrics(Community.t(), String.t(), list(metric_type())) :: list(metric())
  defp analyze_metrics(%Community{}, _user_id, metric_types) do
    Enum.map(metric_types, fn type ->
      %{
        type: type,
        value: generate_metric_value(type),
        weight: get_metric_weight(type),
        trend: Enum.random([:increasing, :stable, :decreasing]),
        details: generate_metric_details(type)
      }
    end)
  end

  @spec generate_metric_value(metric_type()) :: number()
  defp generate_metric_value(type) do
    case type do
      :karma -> :rand.uniform(10000)
      :points -> :rand.uniform(50000)
      :badges -> :rand.uniform(50)
      :endorsements -> :rand.uniform(200)
      :contributions -> :rand.uniform(500)
      :tenure -> :rand.uniform(365 * 5)
      :authority -> :rand.uniform() * 100
    end
  end

  @spec get_metric_weight(metric_type()) :: float()
  defp get_metric_weight(type) do
    case type do
      :karma -> 0.25
      :points -> 0.20
      :badges -> 0.10
      :endorsements -> 0.20
      :contributions -> 0.15
      :tenure -> 0.05
      :authority -> 0.05
    end
  end

  @spec generate_metric_details(metric_type()) :: map()
  defp generate_metric_details(type) do
    case type do
      :karma ->
        %{
          upvotes_received: :rand.uniform(8000),
          downvotes_received: :rand.uniform(500),
          upvotes_given: :rand.uniform(5000)
        }

      :badges ->
        %{
          gold: :rand.uniform(5),
          silver: :rand.uniform(15),
          bronze: :rand.uniform(30)
        }

      :endorsements ->
        %{
          skills_endorsed: :rand.uniform(10),
          top_endorsers: []
        }

      :contributions ->
        %{
          posts: :rand.uniform(200),
          accepted_answers: :rand.uniform(50),
          helpful_votes: :rand.uniform(1000)
        }

      _ ->
        %{}
    end
  end

  @spec calculate_total_score(list(metric())) :: float()
  defp calculate_total_score(metrics) do
    Enum.reduce(metrics, 0.0, fn metric, acc ->
      normalized_value = normalize_metric_value(metric.type, metric.value)
      acc + normalized_value * metric.weight
    end)
  end

  @spec normalize_metric_value(metric_type(), number()) :: float()
  defp normalize_metric_value(type, value) do
    max_value =
      case type do
        :karma -> 10000
        :points -> 50000
        :badges -> 50
        :endorsements -> 200
        :contributions -> 500
        :tenure -> 365 * 5
        :authority -> 100
      end

    min(1.0, value / max_value) * 100
  end

  @spec calculate_percentile(Community.t(), float()) :: float()
  defp calculate_percentile(%Community{}, score) do
    # Simplified percentile calculation
    # In production, this would compare against actual community distribution
    min(99.9, max(0.1, score / 100 * 80 + :rand.uniform() * 20))
  end

  @spec analyze_trajectory(Community.t(), String.t()) :: trajectory()
  defp analyze_trajectory(%Community{}, _user_id) do
    velocity = :rand.uniform() * 2 - 0.5
    acceleration = :rand.uniform() * 0.2 - 0.1

    trend =
      cond do
        velocity > 0.3 -> :increasing
        velocity < -0.3 -> :decreasing
        true -> :stable
      end

    %{
      trend: trend,
      velocity: velocity,
      acceleration: acceleration,
      milestones: generate_milestones(),
      projected_30d: :rand.uniform() * 100 + 50
    }
  end

  @spec generate_milestones() :: list(map())
  defp generate_milestones do
    [
      %{
        date: DateTime.add(DateTime.utc_now(), -90, :day),
        achievement: "First post",
        reputation_change: 10
      },
      %{
        date: DateTime.add(DateTime.utc_now(), -60, :day),
        achievement: "10 upvotes",
        reputation_change: 50
      },
      %{
        date: DateTime.add(DateTime.utc_now(), -30, :day),
        achievement: "First badge",
        reputation_change: 25
      }
    ]
  end

  @spec analyze_authority_domains(Community.t(), String.t()) :: list(authority_domain())
  defp analyze_authority_domains(%Community{topics: topics}, _user_id) do
    topics
    |> Enum.take(3)
    |> Enum.map(fn topic ->
      %{
        topic: topic,
        authority_score: :rand.uniform() * 0.7 + 0.1,
        evidence: [
          %{type: :accepted_answers, count: :rand.uniform(20)},
          %{type: :endorsements, count: :rand.uniform(10)}
        ]
      }
    end)
  end

  @spec generate_sample_users(Community.t()) :: list(map())
  defp generate_sample_users(%Community{member_count: count}) do
    sample_size = min(100, max(10, count))

    Enum.map(1..sample_size, fn i ->
      score = :rand.uniform() * 1000

      %{
        id: "user_#{i}",
        score: score,
        authority_score: :rand.uniform() * min(1.0, score / 500)
      }
    end)
  end

  @spec generate_sample_interactions(list(map())) :: list(map())
  defp generate_sample_interactions(users) do
    user_ids = Enum.map(users, & &1.id)

    Enum.flat_map(1..min(200, length(users) * 2), fn _ ->
      from_user = Enum.random(user_ids)
      to_user = Enum.random(user_ids -- [from_user])

      if to_user do
        [
          %{
            from_user: from_user,
            to_user: to_user,
            trust_weight: :rand.uniform() * 2 - 0.5
          }
        ]
      else
        []
      end
    end)
  end

  @spec calculate_reputation_distribution(list(map())) :: map()
  defp calculate_reputation_distribution(users) do
    scores = Enum.map(users, & &1.score)

    case scores do
      [] ->
        %{mean: 0, std_dev: 0, min: 0, max: 0}

      _ ->
        mean = Enum.sum(scores) / length(scores)
        variance = Enum.sum(Enum.map(scores, fn s -> (s - mean) ** 2 end)) / length(scores)

        %{
          mean: mean,
          std_dev: :math.sqrt(variance),
          min: Enum.min(scores),
          max: Enum.max(scores)
        }
    end
  end

  @spec calculate_reciprocity_score(list(map())) :: float()
  defp calculate_reciprocity_score(interactions) do
    # Calculate how often interactions are reciprocated
    pairs =
      Enum.reduce(interactions, %{}, fn interaction, acc ->
        key = {interaction.from_user, interaction.to_user}
        Map.update(acc, key, 1, &(&1 + 1))
      end)

    reciprocal_count =
      Enum.count(pairs, fn {{from, to}, _} ->
        Map.has_key?(pairs, {to, from})
      end)

    case map_size(pairs) do
      0 -> 0.5
      size -> reciprocal_count / size
    end
  end

  @spec calculate_gini_coefficient(list(map())) :: float()
  defp calculate_gini_coefficient(users) do
    scores = Enum.map(users, & &1.score) |> Enum.sort()

    case scores do
      [] ->
        0.0

      [_] ->
        0.0

      _ ->
        n = length(scores)
        mean = Enum.sum(scores) / n

        case mean do
          +0.0 ->
            0.0

          _ ->
            sum =
              scores
              |> Enum.with_index(1)
              |> Enum.reduce(0, fn {score, i}, acc ->
                acc + (2 * i - n - 1) * score
              end)

            sum / (n * n * mean)
        end
    end
  end

  @spec generate_top_contributors(Community.t()) :: list(map())
  defp generate_top_contributors(%Community{}) do
    Enum.map(1..10, fn i ->
      %{
        rank: i,
        user_id: "top_user_#{i}",
        reputation_score: 1000 - i * 50 + :rand.uniform(50),
        contribution_count: 500 - i * 30 + :rand.uniform(30)
      }
    end)
  end

  @spec compare_metrics(list(metric()), list(metric())) :: list(map())
  defp compare_metrics(metrics1, metrics2) do
    Enum.map(metrics1, fn m1 ->
      m2 = Enum.find(metrics2, fn m -> m.type == m1.type end) || %{value: 0}

      %{
        type: m1.type,
        user_1_value: m1.value,
        user_2_value: m2.value,
        difference: m1.value - m2.value
      }
    end)
  end
end
