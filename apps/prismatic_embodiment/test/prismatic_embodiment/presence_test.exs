defmodule PrismaticEmbodiment.PresenceTest do
  use ExUnit.Case, async: true

  alias PrismaticEmbodiment.Presence
  alias PrismaticEmbodiment.Community

  defp load_community(opts \\ %{}) do
    {:ok, community} = Community.load("test_presence", opts)
    community
  end

  describe "analyze/2" do
    test "returns presence analysis with default options" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{})
      assert is_list(presence.activity_patterns)
      assert is_map(presence.engagement_metrics)
      assert is_map(presence.temporal_patterns)
      assert is_float(presence.consistency_score)
      assert is_float(presence.presence_strength)
      assert %DateTime{} = presence.analyzed_at
    end

    test "returns all activity types when activity_type is :all" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{activity_type: :all})
      types = Enum.map(presence.activity_patterns, & &1.type)
      assert :posting in types
      assert :commenting in types
      assert :reactions in types
      assert :mentions in types
    end

    test "returns single activity type when specified" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{activity_type: :posting})
      assert length(presence.activity_patterns) == 1
      assert hd(presence.activity_patterns).type == :posting
    end

    test "activity patterns have required fields" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{})

      for pattern <- presence.activity_patterns do
        assert pattern.type in [:posting, :commenting, :reactions, :mentions]
        assert is_float(pattern.frequency)
        assert is_integer(pattern.volume)
        assert is_map(pattern.distribution)
        assert Map.has_key?(pattern.distribution, :morning)
        assert Map.has_key?(pattern.distribution, :afternoon)
        assert Map.has_key?(pattern.distribution, :evening)
      end
    end

    test "excludes engagement metrics when include_engagement is false" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{include_engagement: false})
      assert presence.engagement_metrics == %{}
    end

    test "excludes temporal patterns when include_temporal is false" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{include_temporal: false})
      assert presence.temporal_patterns == %{}
    end

    test "engagement metrics have required fields" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{})
      metrics = presence.engagement_metrics
      assert is_float(metrics.response_rate)
      assert is_float(metrics.interaction_depth)
      assert is_float(metrics.reciprocity)
      assert is_float(metrics.influence_reach)
    end

    test "temporal patterns have required fields" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{})
      temporal = presence.temporal_patterns
      assert is_list(temporal.peak_hours)
      assert is_list(temporal.peak_days)
      assert is_float(temporal.consistency)
      assert is_list(temporal.burst_patterns)
    end

    test "consistency score is between 0 and 1" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{})
      assert presence.consistency_score >= 0.0
      assert presence.consistency_score <= 1.0
    end

    test "presence strength is between 0 and 1" do
      community = load_community()
      {:ok, presence} = Presence.analyze(community, %{})
      assert presence.presence_strength >= 0.0
      assert presence.presence_strength <= 1.0
    end
  end

  describe "get_user_profile/3" do
    test "returns user profile with required fields" do
      community = load_community()
      {:ok, profile} = Presence.get_user_profile(community, "user_42")
      assert profile.user_id == "user_42"
      assert profile.community_id == community.id
      assert is_map(profile.activity_summary)
      assert is_map(profile.engagement_profile)
      assert is_map(profile.presence_indicators)
      assert is_list(profile.topic_focus)
      assert is_map(profile.communication_style)
      assert %DateTime{} = profile.analyzed_at
    end

    test "activity summary includes post and comment counts" do
      community = load_community()
      {:ok, profile} = Presence.get_user_profile(community, "user_1")
      summary = profile.activity_summary
      assert is_integer(summary.total_posts)
      assert is_integer(summary.total_comments)
      assert is_integer(summary.total_reactions_given)
      assert is_integer(summary.total_reactions_received)
      assert is_integer(summary.threads_started)
      assert is_integer(summary.average_post_length)
    end

    test "engagement profile includes response metrics" do
      community = load_community()
      {:ok, profile} = Presence.get_user_profile(community, "user_1")
      engagement = profile.engagement_profile
      assert is_float(engagement.response_rate)
      assert is_integer(engagement.average_response_time_hours)
      assert is_integer(engagement.conversation_depth)
      assert is_float(engagement.mention_frequency)
    end

    test "presence indicators include visibility and consistency" do
      community = load_community()
      {:ok, profile} = Presence.get_user_profile(community, "user_1")
      indicators = profile.presence_indicators
      assert is_float(indicators.visibility)
      assert is_float(indicators.consistency)
      assert is_float(indicators.longevity)
      assert is_float(indicators.recognition)
    end

    test "topic focus is derived from community topics" do
      community = load_community(%{topics: ["elixir", "erlang", "otp"]})
      {:ok, profile} = Presence.get_user_profile(community, "user_1")
      assert length(profile.topic_focus) == 3
      topic_names = Enum.map(profile.topic_focus, & &1.topic)
      assert "elixir" in topic_names
      assert "erlang" in topic_names
      assert "otp" in topic_names
    end

    test "topic focus limited to 5 topics" do
      topics = Enum.map(1..10, fn i -> "topic_#{i}" end)
      community = load_community(%{topics: topics})
      {:ok, profile} = Presence.get_user_profile(community, "user_1")
      assert length(profile.topic_focus) <= 5
    end

    test "communication style includes expected dimensions" do
      community = load_community()
      {:ok, profile} = Presence.get_user_profile(community, "user_1")
      style = profile.communication_style
      assert is_float(style.formality)
      assert is_float(style.verbosity)
      assert is_float(style.technical_depth)
      assert is_float(style.emotional_tone)
      assert is_float(style.question_ratio)
      assert is_float(style.assertion_ratio)
    end
  end

  describe "analyze_temporal_patterns/2" do
    test "returns temporal pattern analysis" do
      community = load_community()
      {:ok, patterns} = Presence.analyze_temporal_patterns(community)
      assert is_list(patterns.peak_hours)
      assert is_list(patterns.peak_days)
      assert is_float(patterns.consistency)
      assert is_list(patterns.burst_patterns)
    end

    test "peak hours contains valid hour values" do
      community = load_community()
      {:ok, patterns} = Presence.analyze_temporal_patterns(community)

      for hour <- patterns.peak_hours do
        assert hour >= 0 and hour <= 23
      end
    end

    test "peak days contains valid day atoms" do
      community = load_community()
      {:ok, patterns} = Presence.analyze_temporal_patterns(community)
      valid_days = [:monday, :tuesday, :wednesday, :thursday, :friday, :saturday, :sunday]

      for day <- patterns.peak_days do
        assert day in valid_days
      end
    end

    test "burst patterns have expected structure" do
      community = load_community()
      {:ok, patterns} = Presence.analyze_temporal_patterns(community)

      for burst <- patterns.burst_patterns do
        assert Map.has_key?(burst, :type)
        assert Map.has_key?(burst, :day)
        assert Map.has_key?(burst, :magnitude)
      end
    end
  end

  describe "get_community_data/1" do
    test "returns community-wide presence data" do
      community = load_community()
      {:ok, data} = Presence.get_community_data(community)
      assert data.community_id == community.id
      assert is_map(data.user_presence)
      assert is_map(data.activity_distribution)
      assert is_float(data.consistency_score)
      assert is_map(data.engagement_overview)
      assert %DateTime{} = data.collected_at
    end

    test "user presence aggregation includes totals" do
      community = load_community()
      {:ok, data} = Presence.get_community_data(community)
      user_presence = data.user_presence
      assert is_integer(user_presence.total_active_users)
      assert is_float(user_presence.average_presence_strength)
      assert is_map(user_presence.presence_distribution)
    end

    test "activity distribution includes activity types" do
      community = load_community()
      {:ok, data} = Presence.get_community_data(community)
      distribution = data.activity_distribution
      assert Map.has_key?(distribution, :posting)
      assert Map.has_key?(distribution, :commenting)
      assert Map.has_key?(distribution, :reactions)
      assert Map.has_key?(distribution, :lurking)
    end

    test "engagement overview includes trend" do
      community = load_community()
      {:ok, data} = Presence.get_community_data(community)
      overview = data.engagement_overview
      assert is_float(overview.average_engagement_rate)
      assert overview.engagement_trend in [:increasing, :stable, :decreasing]
      assert is_list(overview.top_engagement_drivers)
    end
  end

  describe "calculate_strength/2" do
    test "returns community-wide strength with no user_id" do
      community = load_community(%{member_count: 5000})
      {:ok, strength} = Presence.calculate_strength(community)
      assert is_float(strength)
      assert strength >= 0.0
      assert strength <= 1.0
    end

    test "returns user-specific strength with user_id" do
      community = load_community()
      {:ok, strength} = Presence.calculate_strength(community, "user_42")
      assert is_float(strength)
      assert strength >= 0.0
      assert strength <= 1.0
    end

    test "community with zero members has lower base strength" do
      community = load_community(%{member_count: 0})
      {:ok, strength} = Presence.calculate_strength(community)
      # base_strength = min(1.0, 0/10000) = 0.0
      # result = rand * 0.3 + 0.0 * 0.7, so max 0.3
      assert strength <= 0.4
    end

    test "community with large member count approaches higher strength" do
      community = load_community(%{member_count: 100_000})
      {:ok, strength} = Presence.calculate_strength(community)
      # base_strength = min(1.0, 100000/10000) = 1.0
      # result = rand * 0.3 + 1.0 * 0.7, so min 0.7
      assert strength >= 0.7
    end
  end
end
