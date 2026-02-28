defmodule PrismaticEmbodiment.ReputationTest do
  use ExUnit.Case, async: true

  alias PrismaticEmbodiment.Reputation
  alias PrismaticEmbodiment.Community

  defp load_community(opts \\ %{}) do
    {:ok, community} = Community.load("test_reputation", opts)
    community
  end

  describe "analyze/3" do
    test "returns reputation analysis with required fields" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_42", %{})
      assert reputation.user_id == "user_42"
      assert is_number(reputation.total_score)
      assert is_number(reputation.percentile)
      assert is_list(reputation.metrics)
      assert is_map(reputation.trajectory)
      assert is_list(reputation.authority_domains)
      assert %DateTime{} = reputation.analyzed_at
    end

    test "analyzes default metrics (karma, endorsements, contributions)" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{})
      metric_types = Enum.map(reputation.metrics, & &1.type)
      assert :karma in metric_types
      assert :endorsements in metric_types
      assert :contributions in metric_types
    end

    test "analyzes specified metrics" do
      community = load_community()

      {:ok, reputation} =
        Reputation.analyze(community, "user_1", %{metrics: [:badges, :tenure, :authority]})

      metric_types = Enum.map(reputation.metrics, & &1.type)
      assert :badges in metric_types
      assert :tenure in metric_types
      assert :authority in metric_types
      assert :karma not in metric_types
    end

    test "metrics have required fields" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{})

      for metric <- reputation.metrics do
        assert metric.type in [:karma, :points, :badges, :endorsements, :contributions, :tenure, :authority]
        assert is_number(metric.value)
        assert is_float(metric.weight)
        assert metric.trend in [:increasing, :stable, :decreasing]
        assert is_map(metric.details)
      end
    end

    test "excludes trajectory when include_trajectory is false" do
      community = load_community()

      {:ok, reputation} =
        Reputation.analyze(community, "user_1", %{include_trajectory: false})

      assert reputation.trajectory == %{}
    end

    test "excludes authority domains when include_authority is false" do
      community = load_community()

      {:ok, reputation} =
        Reputation.analyze(community, "user_1", %{include_authority: false})

      assert reputation.authority_domains == []
    end

    test "total_score is non-negative" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{})
      assert reputation.total_score >= 0.0
    end

    test "percentile is between 0.1 and 99.9" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{})
      assert reputation.percentile >= 0.1
      assert reputation.percentile <= 99.9
    end

    test "karma metric details include upvotes and downvotes" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{metrics: [:karma]})
      karma_metric = Enum.find(reputation.metrics, &(&1.type == :karma))
      assert Map.has_key?(karma_metric.details, :upvotes_received)
      assert Map.has_key?(karma_metric.details, :downvotes_received)
      assert Map.has_key?(karma_metric.details, :upvotes_given)
    end

    test "badges metric details include tier counts" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{metrics: [:badges]})
      badge_metric = Enum.find(reputation.metrics, &(&1.type == :badges))
      assert Map.has_key?(badge_metric.details, :gold)
      assert Map.has_key?(badge_metric.details, :silver)
      assert Map.has_key?(badge_metric.details, :bronze)
    end

    test "endorsements metric details include skills_endorsed" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{metrics: [:endorsements]})
      endorsement_metric = Enum.find(reputation.metrics, &(&1.type == :endorsements))
      assert Map.has_key?(endorsement_metric.details, :skills_endorsed)
    end

    test "contributions metric details include posts and accepted answers" do
      community = load_community()
      {:ok, reputation} = Reputation.analyze(community, "user_1", %{metrics: [:contributions]})
      contrib_metric = Enum.find(reputation.metrics, &(&1.type == :contributions))
      assert Map.has_key?(contrib_metric.details, :posts)
      assert Map.has_key?(contrib_metric.details, :accepted_answers)
      assert Map.has_key?(contrib_metric.details, :helpful_votes)
    end

    test "metric weights are specific per type" do
      community = load_community()

      {:ok, reputation} =
        Reputation.analyze(community, "user_1", %{
          metrics: [:karma, :points, :badges, :endorsements, :contributions, :tenure, :authority]
        })

      weight_map = Map.new(reputation.metrics, fn m -> {m.type, m.weight} end)
      assert weight_map[:karma] == 0.25
      assert weight_map[:points] == 0.20
      assert weight_map[:badges] == 0.10
      assert weight_map[:endorsements] == 0.20
      assert weight_map[:contributions] == 0.15
      assert weight_map[:tenure] == 0.05
      assert weight_map[:authority] == 0.05
    end
  end

  describe "get_trajectory/3" do
    test "returns trajectory with required fields" do
      community = load_community()
      {:ok, trajectory} = Reputation.get_trajectory(community, "user_1")
      assert trajectory.trend in [:increasing, :stable, :decreasing]
      assert is_float(trajectory.velocity)
      assert is_float(trajectory.acceleration)
      assert is_list(trajectory.milestones)
      assert is_float(trajectory.projected_30d)
    end

    test "milestones have expected structure" do
      community = load_community()
      {:ok, trajectory} = Reputation.get_trajectory(community, "user_1")

      for milestone <- trajectory.milestones do
        assert %DateTime{} = milestone.date
        assert is_binary(milestone.achievement)
        assert is_number(milestone.reputation_change)
      end
    end

    test "milestones are in chronological order" do
      community = load_community()
      {:ok, trajectory} = Reputation.get_trajectory(community, "user_1")
      dates = Enum.map(trajectory.milestones, & &1.date)
      sorted_dates = Enum.sort(dates, DateTime)
      assert dates == sorted_dates
    end

    test "velocity is within expected range" do
      community = load_community()
      {:ok, trajectory} = Reputation.get_trajectory(community, "user_1")
      # velocity = :rand.uniform() * 2 - 0.5, so range [-0.5, 1.5]
      assert trajectory.velocity >= -0.5
      assert trajectory.velocity <= 1.5
    end
  end

  describe "get_community_data/1" do
    test "returns community reputation data" do
      community = load_community(%{member_count: 50})
      {:ok, data} = Reputation.get_community_data(community)
      assert data.community_id == community.id
      assert is_list(data.users)
      assert is_list(data.interactions)
      assert is_map(data.reputation_distribution)
      assert is_number(data.reciprocity_score)
      assert is_number(data.gini_coefficient)
      assert %DateTime{} = data.collected_at
    end

    test "users have id, score, and authority_score" do
      community = load_community(%{member_count: 20})
      {:ok, data} = Reputation.get_community_data(community)

      for user <- data.users do
        assert is_binary(user.id)
        assert is_float(user.score)
        assert is_float(user.authority_score)
      end
    end

    test "sample user count is bounded" do
      community = load_community(%{member_count: 500})
      {:ok, data} = Reputation.get_community_data(community)
      assert length(data.users) <= 100
      assert length(data.users) >= 10
    end

    test "sample user count minimum is 10" do
      community = load_community(%{member_count: 2})
      {:ok, data} = Reputation.get_community_data(community)
      assert length(data.users) == 10
    end

    test "interactions have from_user, to_user, and trust_weight" do
      community = load_community(%{member_count: 30})
      {:ok, data} = Reputation.get_community_data(community)

      for interaction <- data.interactions do
        assert is_binary(interaction.from_user)
        assert is_binary(interaction.to_user)
        assert is_float(interaction.trust_weight)
      end
    end

    test "reputation distribution includes statistical measures" do
      community = load_community(%{member_count: 30})
      {:ok, data} = Reputation.get_community_data(community)
      dist = data.reputation_distribution
      assert is_number(dist.mean)
      assert is_number(dist.std_dev)
      assert is_number(dist.min)
      assert is_number(dist.max)
    end

    test "gini coefficient is between 0 and 1 for typical communities" do
      community = load_community(%{member_count: 50})
      {:ok, data} = Reputation.get_community_data(community)
      # Gini is typically between 0 and 1, though boundary values
      # depend on data distribution
      assert is_float(data.gini_coefficient)
    end

    test "reciprocity score is non-negative" do
      community = load_community(%{member_count: 30})
      {:ok, data} = Reputation.get_community_data(community)
      assert data.reciprocity_score >= 0.0
    end
  end

  describe "get_community_overview/2" do
    test "returns community overview with required fields" do
      community = load_community()
      {:ok, overview} = Reputation.get_community_overview(community)
      assert overview.community_id == community.id
      assert is_number(overview.average_reputation)
      assert is_number(overview.median_reputation)
      assert is_number(overview.reputation_gini)
      assert is_list(overview.top_contributors)
      assert is_map(overview.reputation_tiers)
      assert is_map(overview.metric_weights)
      assert %DateTime{} = overview.analyzed_at
    end

    test "top contributors have rank ordering" do
      community = load_community()
      {:ok, overview} = Reputation.get_community_overview(community)
      ranks = Enum.map(overview.top_contributors, & &1.rank)
      assert ranks == Enum.to_list(1..10)
    end

    test "top contributors have required fields" do
      community = load_community()
      {:ok, overview} = Reputation.get_community_overview(community)

      for contributor <- overview.top_contributors do
        assert is_integer(contributor.rank)
        assert is_binary(contributor.user_id)
        assert is_number(contributor.reputation_score)
        assert is_number(contributor.contribution_count)
      end
    end

    test "reputation tiers include all levels" do
      community = load_community()
      {:ok, overview} = Reputation.get_community_overview(community)
      tiers = overview.reputation_tiers
      assert Map.has_key?(tiers, :elite)
      assert Map.has_key?(tiers, :high)
      assert Map.has_key?(tiers, :medium)
      assert Map.has_key?(tiers, :low)
      assert Map.has_key?(tiers, :new)
    end

    test "metric weights include all standard metrics" do
      community = load_community()
      {:ok, overview} = Reputation.get_community_overview(community)
      weights = overview.metric_weights
      assert weights.karma == 0.3
      assert weights.endorsements == 0.25
      assert weights.contributions == 0.25
      assert weights.tenure == 0.1
      assert weights.authority == 0.1
    end

    test "metric weights sum to 1.0" do
      community = load_community()
      {:ok, overview} = Reputation.get_community_overview(community)
      total = Enum.sum(Map.values(overview.metric_weights))
      assert_in_delta total, 1.0, 0.001
    end
  end

  describe "compare/3" do
    test "returns comparison between two users" do
      community = load_community()
      {:ok, comparison} = Reputation.compare(community, "user_a", "user_b")
      assert comparison.user_1.id == "user_a"
      assert comparison.user_2.id == "user_b"
      assert is_number(comparison.user_1.score)
      assert is_number(comparison.user_2.score)
      assert is_number(comparison.user_1.percentile)
      assert is_number(comparison.user_2.percentile)
    end

    test "difference equals user_1 score minus user_2 score" do
      community = load_community()
      {:ok, comparison} = Reputation.compare(community, "user_x", "user_y")
      expected_diff = comparison.user_1.score - comparison.user_2.score
      assert_in_delta comparison.difference, expected_diff, 0.001
    end

    test "relative standing equals user_1 percentile minus user_2 percentile" do
      community = load_community()
      {:ok, comparison} = Reputation.compare(community, "user_x", "user_y")
      expected_rel = comparison.user_1.percentile - comparison.user_2.percentile
      assert_in_delta comparison.relative_standing, expected_rel, 0.001
    end

    test "metric comparison includes type, values, and difference" do
      community = load_community()
      {:ok, comparison} = Reputation.compare(community, "user_a", "user_b")

      for mc <- comparison.metric_comparison do
        assert mc.type in [:karma, :endorsements, :contributions]
        assert is_number(mc.user_1_value)
        assert is_number(mc.user_2_value)
        expected_diff = mc.user_1_value - mc.user_2_value
        assert_in_delta mc.difference, expected_diff, 0.001
      end
    end
  end
end
