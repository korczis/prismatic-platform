defmodule Sparkline.Core.PlatformGates do
  @moduledoc """
  Platform Decision Gates - Algorithmic Threshold Modeling

  Models algorithmic decision gates for major social media platforms based on
  public research and observed threshold patterns. These are approximations of
  platform behaviors, not official thresholds.

  ## Platforms Modeled

  - **LinkedIn**: Professional engagement threshold focusing on meaningful interactions
  - **X/Twitter**: Virality velocity threshold for rapid amplification
  - **Instagram**: Early engagement window critical for feed distribution
  - **TikTok**: First hour performance determines For You Page eligibility

  ## Gate Types

  Each platform implements different gate mechanics:
  - Threshold gates: Must exceed specific metric
  - Ratio gates: Engagement quality relative to audience
  - Velocity gates: Rate of change matters more than absolute numbers
  - Window gates: Performance within specific time frames

  ## Integration

  Works with DistributionSimulator results to predict platform-specific
  algorithmic boost probability.

  Performance target: < 1ms per gate evaluation
  """

  require Logger

  # Platform-specific gate configurations (based on public research)
  @linkedin_gates %{
    # LinkedIn values meaningful engagement over passive consumption
    primary_gate: :engagement_ratio,
    # 2% engagement rate (comments/views)
    threshold: 0.02,
    # First hour critical
    time_window: 3600,
    boost_factors: %{
      # Comments worth 3x likes
      comments_over_likes: 3.0,
      # Time spent reading matters
      dwell_time_weight: 2.0,
      # Industry-specific boost
      professional_relevance: 1.5
    },
    documentation:
      "LinkedIn algorithm prioritizes 'dwell time' and meaningful engagement. Comments are weighted much higher than reactions. Research suggests 2% engagement rate triggers distribution boost."
  }

  @twitter_gates %{
    # X/Twitter focuses on velocity and viral potential
    primary_gate: :retweet_velocity,
    # 1% of followers retweeting in first hour
    threshold: 0.01,
    # First hour is crucial
    time_window: 3600,
    secondary_thresholds: %{
      # 0.5% replies
      reply_ratio: 0.005,
      # 0.3% quote tweets
      quote_tweet_ratio: 0.003,
      # 0.2% bookmarks (private signal)
      bookmark_ratio: 0.002
    },
    boost_factors: %{
      # Blue check boost
      verified_account: 1.3,
      # Images/video boost
      media_present: 1.2,
      # Thread engagement boost
      thread_continuation: 1.5
    },
    documentation:
      "X algorithm heavily weights retweet velocity in first hour. 1% RT rate from followers typically triggers broader distribution. Verified accounts receive ~30% boost."
  }

  @instagram_gates %{
    # Instagram uses early engagement window for Explore/Discovery
    primary_gate: :early_engagement,
    # 5% of followers engaging in 30 min
    threshold: 0.05,
    # 30 minute window
    time_window: 1800,
    engagement_types: %{
      likes: 1.0,
      comments: 2.5,
      shares: 3.0,
      # Saves are strongest signal
      saves: 4.0
    },
    # 10% engagement for Explore page
    explore_threshold: 0.10,
    boost_factors: %{
      hashtag_relevance: 1.2,
      location_tag: 1.1,
      user_tag_engagement: 1.3,
      story_reshare: 2.0
    },
    documentation:
      "Instagram algorithm evaluates posts in 30-minute windows. 5% follower engagement triggers expanded reach, 10% can reach Explore. Saves are the strongest positive signal."
  }

  @tiktok_gates %{
    # TikTok uses completion rate and replay as primary signals
    primary_gate: :performance_score,
    # 1000 views in first hour
    view_threshold: 1000,
    # First hour determines FYP eligibility
    time_window: 3600,
    key_metrics: %{
      # 60% watch completion
      completion_rate: 0.60,
      # 15% replay
      replay_rate: 0.15,
      # 3% share rate
      share_rate: 0.03,
      # 2% comment rate
      comment_rate: 0.02
    },
    # Combined score for For You Page
    fyp_score_threshold: 0.70,
    boost_factors: %{
      trending_audio: 1.4,
      trending_effect: 1.3,
      duet_stitch: 1.5,
      creator_fund_member: 1.1
    },
    documentation:
      "TikTok's algorithm focuses on completion rate and replay rate. 1000+ views in first hour with 60%+ completion typically triggers FYP testing. Algorithm runs in waves - can go viral days later."
  }

  @facebook_gates %{
    # Facebook prioritizes "meaningful social interactions" - conversations over passive consumption
    primary_gate: :meaningful_interaction,
    # 3% engagement rate with heavy comment/share weighting
    threshold: 0.03,
    # 2-hour evaluation window
    time_window: 7200,
    engagement_types: %{
      likes: 1.0,
      # Comments are critical for Facebook
      comments: 3.5,
      # Shares extend reach significantly
      shares: 4.0,
      # Reactions (love, wow, etc.) signal quality
      reactions: 1.5
    },
    boost_factors: %{
      # Groups get priority
      group_post: 2.0,
      # Friends/family content prioritized
      personal_connection: 1.8,
      # Video completion matters
      video_watch_time: 1.4,
      # Profile visits indicate strong interest
      profile_clicks: 1.3
    },
    documentation:
      "Facebook algorithm prioritizes 'meaningful social interactions' - posts that spark conversations. Comments and shares weighted 3-4x more than likes. 3% engagement rate with meaningful interactions triggers broader News Feed distribution."
  }

  @doc """
  Evaluate platform gates for given engagement metrics.

  Takes simulation results and returns gate pass probabilities for each platform.

  ## Parameters
  - simulation_results: Output from DistributionSimulator
  - options: Additional context (follower_count, platform_specific_metrics)

  ## Returns
  Map with gate evaluation results for each platform.
  """
  @spec evaluate_gates(map(), keyword()) :: map()
  def evaluate_gates(simulation_results, options \\ []) do
    start_time = System.monotonic_time(:microsecond)

    # Extract key metrics from simulation
    confidence = get_in(simulation_results, [:confidence_factors, :base_confidence]) || 0.5
    p50_engagement = get_in(simulation_results, [:engagement_distribution, :p50]) || 100
    early_performance = get_in(simulation_results, [:early_hours_performance]) || %{}
    viral_probability = get_in(simulation_results, [:viral_probability]) || 0.0

    # Get follower count from options (default 1000 for calculations)
    follower_count = Keyword.get(options, :follower_count, 1000)

    # Evaluate each platform's gates
    linkedin_result =
      evaluate_linkedin_gate(
        p50_engagement,
        follower_count,
        confidence,
        early_performance
      )

    twitter_result =
      evaluate_twitter_gate(
        p50_engagement,
        follower_count,
        confidence,
        early_performance,
        viral_probability
      )

    instagram_result =
      evaluate_instagram_gate(
        p50_engagement,
        follower_count,
        confidence,
        early_performance
      )

    tiktok_result =
      evaluate_tiktok_gate(
        p50_engagement,
        follower_count,
        confidence,
        early_performance,
        viral_probability
      )

    facebook_result =
      evaluate_facebook_gate(
        p50_engagement,
        follower_count,
        confidence,
        early_performance
      )

    # Calculate aggregate metrics
    avg_gate_probability =
      calculate_average_probability([
        linkedin_result.gate_pass_probability,
        twitter_result.gate_pass_probability,
        instagram_result.gate_pass_probability,
        tiktok_result.gate_pass_probability,
        facebook_result.gate_pass_probability
      ])

    best_platform =
      find_best_platform([
        {:linkedin, linkedin_result},
        {:x, twitter_result},
        {:instagram, instagram_result},
        {:tiktok, tiktok_result},
        {:facebook, facebook_result}
      ])

    processing_time_us = System.monotonic_time(:microsecond) - start_time

    %{
      platforms: %{
        linkedin: linkedin_result,
        x: twitter_result,
        instagram: instagram_result,
        tiktok: tiktok_result,
        facebook: facebook_result
      },
      summary: %{
        average_gate_probability: Float.round(avg_gate_probability, 3),
        best_platform: best_platform.platform,
        best_platform_probability: best_platform.probability,
        viral_potential_detected: viral_probability > 0.1,
        recommended_platforms:
          recommend_platforms([
            {:linkedin, linkedin_result},
            {:x, twitter_result},
            {:instagram, instagram_result},
            {:tiktok, tiktok_result},
            {:facebook, facebook_result}
          ])
      },
      metadata: %{
        processing_time_us: processing_time_us,
        gate_models_version: "1.0.0",
        assumptions_documented: true
      }
    }
  end

  # LinkedIn Gate: Professional engagement ratio
  defp evaluate_linkedin_gate(engagement, followers, confidence, early_perf) do
    # Estimate engagement rate (using comments as proxy for quality)
    # LinkedIn weights comments heavily - estimate 10% of engagements are comments
    estimated_comments = engagement * 0.10
    # LinkedIn typically shows to ~10x follower count initially (protect against zero)
    estimated_views = if followers > 0, do: followers * 10, else: 100

    engagement_rate = estimated_comments / estimated_views

    # Check if passes primary gate
    passes_gate = engagement_rate >= @linkedin_gates.threshold

    # Calculate probability based on how close to threshold
    base_probability = min(engagement_rate / @linkedin_gates.threshold, 1.0)

    # Apply confidence and early performance modifiers
    early_boost = if Map.get(early_perf, :hour_0_1, 0) > engagement * 0.3, do: 1.2, else: 1.0

    final_probability =
      (base_probability * confidence * early_boost)
      |> min(1.0)
      |> Float.round(3)

    %{
      gate_type: :engagement_ratio,
      threshold: @linkedin_gates.threshold,
      measured_value: Float.round(engagement_rate, 4),
      passes_gate: passes_gate,
      gate_pass_probability: final_probability,
      boost_eligible: passes_gate and confidence > 0.7,
      expected_reach_multiplier: if(passes_gate, do: 2.5, else: 1.0),
      notes: @linkedin_gates.documentation
    }
  end

  # X/Twitter Gate: Retweet velocity
  defp evaluate_twitter_gate(engagement, followers, confidence, early_perf, viral_prob) do
    # Estimate retweets (typically 20% of total engagement)
    _estimated_retweets = engagement * 0.20
    first_hour_retweets = Map.get(early_perf, :hour_0_1, engagement * 0.4) * 0.20

    # Calculate RT velocity (protect against zero followers)
    rt_velocity =
      if followers > 0 do
        first_hour_retweets / followers
      else
        0.0
      end

    # Check primary gate
    passes_gate = rt_velocity >= @twitter_gates.threshold

    # Calculate probability with viral bonus
    base_probability = min(rt_velocity / @twitter_gates.threshold, 1.0)
    # Viral probability adds up to 30% boost
    viral_bonus = viral_prob * 0.3

    final_probability =
      ((base_probability + viral_bonus) * confidence)
      |> min(1.0)
      |> Float.round(3)

    %{
      gate_type: :retweet_velocity,
      threshold: @twitter_gates.threshold,
      measured_value: Float.round(rt_velocity, 4),
      passes_gate: passes_gate,
      gate_pass_probability: final_probability,
      viral_amplification_likely: viral_prob > 0.2,
      expected_reach_multiplier: calculate_twitter_reach(passes_gate, viral_prob),
      notes: @twitter_gates.documentation
    }
  end

  # Instagram Gate: Early engagement window
  defp evaluate_instagram_gate(engagement, followers, confidence, early_perf) do
    # Get 30-minute performance (approximate from hour 0-1 data)
    thirty_min_engagement = Map.get(early_perf, :hour_0_1, engagement * 0.4) * 0.5

    # Calculate early engagement rate (protect against zero followers)
    early_rate =
      if followers > 0 do
        thirty_min_engagement / followers
      else
        0.0
      end

    # Check both regular and Explore thresholds
    passes_regular = early_rate >= @instagram_gates.threshold
    passes_explore = early_rate >= @instagram_gates.explore_threshold

    # Calculate save rate bonus (saves are critical on Instagram)
    save_bonus = if confidence > 0.8, do: 1.3, else: 1.0

    base_probability = min(early_rate / @instagram_gates.threshold, 1.0)

    final_probability =
      (base_probability * confidence * save_bonus)
      |> min(1.0)
      |> Float.round(3)

    %{
      gate_type: :early_engagement_window,
      threshold: @instagram_gates.threshold,
      explore_threshold: @instagram_gates.explore_threshold,
      measured_value: Float.round(early_rate, 4),
      passes_gate: passes_regular,
      explore_eligible: passes_explore,
      gate_pass_probability: final_probability,
      expected_reach_multiplier: calculate_instagram_reach(passes_regular, passes_explore),
      notes: @instagram_gates.documentation
    }
  end

  # TikTok Gate: First hour performance score
  defp evaluate_tiktok_gate(engagement, _followers, confidence, early_perf, viral_prob) do
    # Get first hour views (TikTok can show to non-followers immediately)
    # TikTok multiplier
    first_hour_views = Map.get(early_perf, :hour_0_1, engagement * 0.4) * 5

    # Check view threshold
    passes_view_gate = first_hour_views >= @tiktok_gates.view_threshold

    # Calculate composite performance score
    # Using confidence as proxy for content quality metrics
    # High confidence -> good completion
    completion_score = confidence * 0.8
    replay_score = if(confidence > 0.8, do: 0.15, else: 0.05)
    # Viral probability indicates share-worthy
    share_score = viral_prob * 0.10

    # Weighted performance score
    performance_score =
      completion_score * 0.4 +
        replay_score * 0.3 +
        share_score * 0.2 +
        confidence * 0.1

    passes_fyp = performance_score >= @tiktok_gates.fyp_score_threshold

    # TikTok can go viral even with initial poor performance
    # 50% of viral probability for TikTok
    delayed_viral_chance = viral_prob * 0.5

    final_probability =
      if passes_view_gate do
        min(performance_score + delayed_viral_chance, 1.0)
      else
        # Still has chance if content is good
        delayed_viral_chance
      end
      |> Float.round(3)

    %{
      gate_type: :performance_score,
      view_threshold: @tiktok_gates.view_threshold,
      measured_views: round(first_hour_views),
      performance_score: Float.round(performance_score, 3),
      passes_view_gate: passes_view_gate,
      fyp_eligible: passes_fyp,
      gate_pass_probability: final_probability,
      delayed_viral_potential: delayed_viral_chance > 0.1,
      expected_reach_multiplier: calculate_tiktok_reach(passes_view_gate, passes_fyp, viral_prob),
      notes: @tiktok_gates.documentation
    }
  end

  # Facebook Gate: Meaningful social interactions (comments + shares)
  defp evaluate_facebook_gate(engagement, followers, confidence, early_perf) do
    # Get 2-hour performance window (Facebook evaluates over longer period than Instagram)
    two_hour_engagement = Map.get(early_perf, :hour_0_1, engagement * 0.4) +
                          Map.get(early_perf, :hour_1_2, engagement * 0.3)

    # Calculate engagement rate (protect against zero followers)
    engagement_rate =
      if followers > 0 do
        two_hour_engagement / followers
      else
        0.0
      end

    # Facebook heavily weights "meaningful interactions" - estimate comments/shares
    # Assume 20% of engagements are comments/shares (higher quality than Instagram)
    meaningful_interaction_rate = engagement_rate * 0.20

    # Check threshold for meaningful interactions
    passes_gate = meaningful_interaction_rate >= (@facebook_gates.threshold * 0.33)

    # Meaningful interaction bonus (Facebook's core metric)
    meaningful_bonus = if confidence > 0.75, do: 1.4, else: 1.0

    base_probability = min(engagement_rate / @facebook_gates.threshold, 1.0)

    final_probability =
      (base_probability * confidence * meaningful_bonus)
      |> min(1.0)
      |> Float.round(3)

    %{
      gate_type: :meaningful_interaction,
      threshold: @facebook_gates.threshold,
      measured_value: Float.round(engagement_rate, 4),
      meaningful_interaction_rate: Float.round(meaningful_interaction_rate, 4),
      passes_gate: passes_gate,
      gate_pass_probability: final_probability,
      expected_reach_multiplier: calculate_facebook_reach(passes_gate, meaningful_interaction_rate),
      notes: @facebook_gates.documentation
    }
  end

  # Calculate Twitter reach multiplier
  defp calculate_twitter_reach(passes_gate, viral_prob) do
    cond do
      viral_prob > 0.3 -> 10.0
      passes_gate and viral_prob > 0.1 -> 5.0
      passes_gate -> 2.5
      true -> 1.0
    end
  end

  # Calculate Instagram reach multiplier
  defp calculate_instagram_reach(passes_regular, passes_explore) do
    cond do
      passes_explore -> 10.0
      passes_regular -> 3.0
      true -> 1.0
    end
  end

  # Calculate TikTok reach multiplier
  defp calculate_tiktok_reach(passes_view, passes_fyp, viral_prob) do
    cond do
      # TikTok viral can be massive
      passes_fyp and viral_prob > 0.2 -> 100.0
      # High viral probability always gets boost
      viral_prob > 0.3 -> 10.0
      passes_fyp -> 20.0
      passes_view -> 5.0
      true -> 1.0
    end
  end

  # Calculate Facebook reach multiplier
  defp calculate_facebook_reach(passes_gate, meaningful_rate) do
    cond do
      # High meaningful interaction rate = News Feed priority
      meaningful_rate > 0.015 -> 5.0
      # Passes meaningful interaction gate
      passes_gate -> 3.0
      # Base reach (friends only)
      true -> 1.5
    end
  end

  # Calculate average probability
  defp calculate_average_probability(probabilities) do
    if Enum.empty?(probabilities) do
      0.0
    else
      Enum.sum(probabilities) / length(probabilities)
    end
  end

  # Find best platform based on probability
  defp find_best_platform(platform_results) do
    {platform, result} =
      Enum.max_by(platform_results, fn {_platform, result} ->
        result.gate_pass_probability
      end)

    %{
      platform: platform,
      probability: result.gate_pass_probability
    }
  end

  # Recommend platforms based on thresholds
  defp recommend_platforms(platform_results) do
    platform_results
    |> Enum.filter(fn {_platform, result} ->
      # 50% or higher probability
      result.gate_pass_probability >= 0.5
    end)
    |> Enum.map(fn {platform, _result} -> platform end)
    |> case do
      # No platforms meet threshold
      [] -> [:none]
      platforms -> platforms
    end
  end

  @doc """
  Get detailed gate documentation for a specific platform.
  """
  @spec get_gate_documentation(atom()) :: map() | nil
  def get_gate_documentation(:linkedin), do: @linkedin_gates
  def get_gate_documentation(:x), do: @twitter_gates
  def get_gate_documentation(:twitter), do: @twitter_gates
  def get_gate_documentation(:instagram), do: @instagram_gates
  def get_gate_documentation(:tiktok), do: @tiktok_gates
  def get_gate_documentation(_), do: nil

  @doc """
  Calculate optimal posting strategy based on gate analysis.
  """
  @spec suggest_posting_strategy(map()) :: map()
  def suggest_posting_strategy(gate_results) do
    platforms = Map.get(gate_results, :platforms, %{})

    strategies =
      Enum.map(platforms, fn {platform, result} ->
        strategy =
          case platform do
            :linkedin ->
              if result.gate_pass_probability > 0.7 do
                "Post during business hours (9am-5pm). Focus on thought leadership and industry insights. Encourage comments with questions."
              else
                "Improve content quality. Add more context and professional insights. Consider adding a poll or question."
              end

            :x ->
              if result.gate_pass_probability > 0.7 do
                "Post when followers are most active. Use 1-2 relevant hashtags. Consider creating a thread for more engagement."
              else
                "Optimize for retweets: concise message, compelling hook, add media if possible."
              end

            :instagram ->
              if result.explore_eligible do
                # Wave 4 fix: Adjusted hashtag recommendation
                "Content is Explore-ready! Use 5-8 relevant hashtags. Post when audience is most active."
              else
                "Focus on first 30 minutes: notify close connections, use Stories to drive traffic, encourage saves."
              end

            :tiktok ->
              if result.fyp_eligible do
                "FYP potential detected! Use trending audio/effects. Post at peak times (6-9pm)."
              else
                "Improve completion rate: stronger hook in first 3 seconds, optimal video length (15-30s)."
              end
          end

        {platform, strategy}
      end)
      |> Enum.into(%{})

    %{
      platform_strategies: strategies,
      general_recommendations: generate_general_recommendations(gate_results),
      priority_platforms: Map.get(gate_results.summary, :recommended_platforms, [])
    }
  end

  # Generate general recommendations based on overall analysis
  defp generate_general_recommendations(gate_results) do
    summary = Map.get(gate_results, :summary, %{})
    avg_prob = Map.get(summary, :average_gate_probability, 0)

    cond do
      avg_prob > 0.8 ->
        [
          "Content has high viral potential across platforms",
          "Consider cross-posting with platform-specific optimizations",
          "Monitor early engagement closely for boost opportunities"
        ]

      avg_prob > 0.5 ->
        [
          "Content shows good potential on select platforms",
          "Focus efforts on recommended platforms: #{inspect(summary[:recommended_platforms])}",
          "Optimize content format for each platform's preferences"
        ]

      true ->
        [
          "Content may need quality improvements for algorithmic distribution",
          "Consider A/B testing different hooks and formats",
          "Focus on organic engagement from existing followers first"
        ]
    end
  end
end
