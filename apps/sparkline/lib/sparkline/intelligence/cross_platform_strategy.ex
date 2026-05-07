defmodule Sparkline.Intelligence.CrossPlatformStrategy do
  @moduledoc """
  Cross-Platform Strategy Engine - Orchestrated Multi-Platform Intelligence

  Provides comprehensive cross-platform content strategies with explicit,
  auditable recommendations for maximizing reach across all platforms.

  ## Core Capabilities

  - Platform synergy analysis
  - Content repurposing strategies
  - Audience overlap detection
  - Posting sequence optimization
  - Resource allocation recommendations
  - ROI projection per platform
  - Competition gap analysis
  """

  alias Sparkline.Intelligence.PlatformIntelligence
  alias Sparkline.Intelligence.PlatformOptimizer
  # alias Sparkline.Core.PlatformGates

  @type platform :: :linkedin | :x | :twitter | :instagram | :tiktok

  @type strategy_result :: %{
          recommended_platforms: list(platform()),
          platform_priorities: map(),
          content_adaptations: map(),
          posting_schedule: list(scheduled_post()),
          resource_allocation: resource_plan(),
          expected_roi: roi_projection(),
          synergy_opportunities: list(synergy()),
          competitive_advantages: map(),
          audit_trail: list(map())
        }

  @type scheduled_post :: %{
          platform: platform(),
          content_variant: String.t(),
          optimal_time: DateTime.t(),
          dependencies: list(platform()),
          expected_reach: integer()
        }

  @type resource_plan :: %{
          time_investment: map(),
          budget_allocation: map(),
          team_requirements: map(),
          tool_recommendations: list(String.t())
        }

  @type roi_projection :: %{
          total_reach: integer(),
          engagement_projection: float(),
          monetization_potential: float(),
          brand_value_impact: String.t(),
          confidence: float()
        }

  @type synergy :: %{
          platforms: list(platform()),
          type: atom(),
          description: String.t(),
          implementation: String.t(),
          impact_multiplier: float()
        }

  # Platform synergy matrix - how platforms complement each other
  @synergy_matrix %{
    {:linkedin, :x} => %{
      strength: 0.85,
      type: :thought_leadership,
      strategy: "Publish full article on LinkedIn, thread key points on X"
    },
    {:instagram, :tiktok} => %{
      strength: 0.95,
      type: :visual_content,
      strategy: "Create TikTok video, repurpose as Reel, post carousel stills"
    },
    {:x, :tiktok} => %{
      strength: 0.75,
      type: :viral_amplification,
      strategy: "TikTok for discovery, X for discussion"
    },
    {:linkedin, :instagram} => %{
      strength: 0.65,
      type: :professional_branding,
      strategy: "Professional insights on LinkedIn, behind-scenes on Instagram"
    }
  }

  # Platform audience overlap estimates
  @audience_overlap %{
    {:linkedin, :x} => 0.45,
    {:instagram, :tiktok} => 0.65,
    {:x, :tiktok} => 0.35,
    {:linkedin, :instagram} => 0.25,
    {:instagram, :x} => 0.40,
    {:linkedin, :tiktok} => 0.15
  }

  @doc """
  Generate comprehensive cross-platform strategy for content.
  """
  @spec generate_strategy(String.t(), keyword()) :: strategy_result()
  def generate_strategy(content, options \\ []) do
    available_platforms = Keyword.get(options, :platforms, [:linkedin, :x, :instagram, :tiktok])
    metadata = Keyword.get(options, :metadata, %{})
    include_audit = Keyword.get(options, :audit, true)

    # Analyze content for each platform
    platform_analysis = analyze_platforms(content, available_platforms, metadata)

    # Determine optimal platform mix
    {recommended_platforms, priorities} = determine_platform_mix(platform_analysis, metadata)

    # Generate content adaptations
    adaptations = generate_adaptations(content, recommended_platforms, platform_analysis)

    # Create posting schedule
    schedule = create_posting_schedule(recommended_platforms, adaptations, metadata)

    # Calculate resource requirements
    resources = calculate_resources(recommended_platforms, adaptations)

    # Project ROI
    roi = project_roi(platform_analysis, recommended_platforms, metadata)

    # Identify synergy opportunities
    synergies = identify_synergies(recommended_platforms, platform_analysis)

    # Analyze competitive advantages
    competitive = analyze_competitive_positioning(platform_analysis, metadata)

    # Build audit trail
    audit_trail =
      if include_audit do
        build_audit_trail(platform_analysis, recommended_platforms, roi)
      else
        []
      end

    %{
      recommended_platforms: recommended_platforms,
      platform_priorities: priorities,
      content_adaptations: adaptations,
      posting_schedule: schedule,
      resource_allocation: resources,
      expected_roi: roi,
      synergy_opportunities: synergies,
      competitive_advantages: competitive,
      execution_plan: generate_execution_plan(schedule, adaptations, resources),
      audit_trail: audit_trail,
      summary: generate_strategic_summary(recommended_platforms, roi, synergies)
    }
  end

  @doc """
  Analyze content repurposing opportunities across platforms.
  """
  @spec analyze_repurposing(String.t(), list(platform())) :: map()
  def analyze_repurposing(content, platforms) do
    base_analysis = analyze_content_components(content)

    repurposing_map =
      platforms
      |> Enum.map(fn platform ->
        {platform, generate_repurposing_plan(base_analysis, platform)}
      end)
      |> Enum.into(%{})

    %{
      source_content: content,
      components: base_analysis,
      platform_variants: repurposing_map,
      production_sequence: determine_production_sequence(repurposing_map),
      asset_requirements: consolidate_asset_requirements(repurposing_map),
      efficiency_score: calculate_repurposing_efficiency(repurposing_map)
    }
  end

  @doc """
  Calculate optimal posting sequence across platforms.
  """
  @spec optimize_posting_sequence(list(platform()), map()) :: list(map())
  def optimize_posting_sequence(platforms, metadata \\ %{}) do
    audience_data = Map.get(metadata, :audience_analytics, %{})

    # Build dependency graph
    dependencies = build_platform_dependencies(platforms)

    # Calculate optimal timing for each platform
    platform_timings =
      platforms
      |> Enum.map(fn platform ->
        %{
          platform: platform,
          optimal_window: get_optimal_window(platform, audience_data),
          dependencies: Map.get(dependencies, platform, []),
          priority: calculate_platform_priority(platform, metadata)
        }
      end)
      |> Enum.sort_by(& &1.priority, :desc)

    # Generate sequence
    generate_posting_sequence(platform_timings)
  end

  @doc """
  Analyze audience overlap and optimize for reach.
  """
  @spec analyze_audience_overlap(list(platform()), map()) :: map()
  def analyze_audience_overlap(platforms, _audience_data \\ %{}) do
    # Calculate pairwise overlaps
    overlaps =
      for p1 <- platforms, p2 <- platforms, p1 != p2 do
        overlap_percentage = get_audience_overlap(p1, p2)
        {p1, p2, overlap_percentage}
      end

    # Find unique reach opportunities
    unique_audiences = calculate_unique_audiences(platforms, overlaps)

    # Generate recommendations
    recommendations = generate_overlap_recommendations(overlaps, unique_audiences)

    %{
      total_unique_reach: calculate_total_unique_reach(platforms, overlaps),
      platform_overlaps: format_overlaps(overlaps),
      unique_audience_by_platform: unique_audiences,
      recommendations: recommendations,
      optimal_platform_combo: find_optimal_combo(platforms, overlaps)
    }
  end

  @doc """
  Generate competitive analysis across platforms.
  """
  @spec analyze_competition(list(platform()), map()) :: map()
  def analyze_competition(platforms, competitor_data \\ %{}) do
    platform_competition =
      platforms
      |> Enum.map(fn platform ->
        {platform, analyze_platform_competition(platform, competitor_data)}
      end)
      |> Enum.into(%{})

    %{
      platform_analysis: platform_competition,
      market_gaps: identify_market_gaps(platform_competition),
      differentiation_opportunities: find_differentiation_opportunities(platform_competition),
      competitive_threats: identify_threats(platform_competition),
      recommended_positioning: generate_positioning_strategy(platform_competition)
    }
  end

  # Private functions

  defp analyze_platforms(content, platforms, metadata) do
    platforms
    |> Enum.map(fn platform ->
      # Get intelligence for each platform
      intelligence = PlatformIntelligence.analyze_for_platform(content, platform, metadata)

      # Get optimization suggestions
      optimization = PlatformOptimizer.optimize_for_platform(content, platform, metadata)

      {platform,
       %{
         intelligence: intelligence,
         optimization: optimization,
         score: calculate_platform_score(intelligence, optimization)
       }}
    end)
    |> Enum.into(%{})
  end

  defp determine_platform_mix(platform_analysis, metadata) do
    budget = Map.get(metadata, :budget, :medium)
    resources = Map.get(metadata, :available_resources, :medium)

    # Score and rank platforms
    scored_platforms =
      platform_analysis
      |> Enum.map(fn {platform, analysis} ->
        {platform, analysis.score}
      end)
      |> Enum.sort_by(&elem(&1, 1), :desc)

    # Select platforms based on resources
    recommended_count =
      case {budget, resources} do
        {:high, :high} -> 4
        {:high, _} -> 3
        {_, :high} -> 3
        {:medium, :medium} -> 2
        _ -> 1
      end

    recommended =
      scored_platforms
      |> Enum.take(recommended_count)
      |> Enum.map(&elem(&1, 0))

    priorities =
      scored_platforms
      |> Enum.with_index(1)
      |> Enum.map(fn {{platform, score}, priority} ->
        {platform,
         %{
           priority: priority,
           score: Float.round(score, 3),
           recommendation: if(platform in recommended, do: "implement", else: "consider")
         }}
      end)
      |> Enum.into(%{})

    {recommended, priorities}
  end

  defp generate_adaptations(content, platforms, platform_analysis) do
    platforms
    |> Enum.map(fn platform ->
      analysis = Map.get(platform_analysis, platform)
      optimization = get_in(analysis, [:optimization, :optimized_content]) || content

      adaptation = %{
        original_content: content,
        adapted_content: optimization,
        key_changes: summarize_changes(content, optimization),
        production_requirements: get_production_requirements(platform),
        estimated_time: estimate_adaptation_time(platform),
        dependencies: get_content_dependencies(platform)
      }

      {platform, adaptation}
    end)
    |> Enum.into(%{})
  end

  defp create_posting_schedule(platforms, adaptations, metadata) do
    timezone = Map.get(metadata, :timezone, "UTC")
    start_date = Map.get(metadata, :start_date, Date.utc_today())

    platforms
    |> Enum.with_index()
    |> Enum.map(fn {platform, index} ->
      %{
        platform: platform,
        content_variant:
          get_in(adaptations, [platform, :adapted_content]) |> String.slice(0, 100),
        optimal_time: calculate_posting_time(platform, index, start_date, timezone),
        dependencies: get_platform_dependencies(platform, platforms),
        expected_reach: estimate_platform_reach(platform, metadata),
        preparation_deadline: calculate_prep_deadline(platform, index, start_date)
      }
    end)
    |> Enum.sort_by(& &1.optimal_time, DateTime)
  end

  defp calculate_resources(platforms, adaptations) do
    # Calculate time investment
    time_investment =
      platforms
      |> Enum.map(fn platform ->
        base_time = get_base_production_time(platform)
        adaptation_time = get_in(adaptations, [platform, :estimated_time]) || 30

        {platform, base_time + adaptation_time}
      end)
      |> Enum.into(%{})

    total_time = time_investment |> Map.values() |> Enum.sum()

    # Calculate budget allocation
    budget_allocation =
      platforms
      |> Enum.map(fn platform ->
        {platform, calculate_platform_budget(platform, map_size(platforms))}
      end)
      |> Enum.into(%{})

    # Team requirements
    team_requirements = determine_team_needs(platforms)

    # Tool recommendations
    tools = recommend_tools(platforms)

    %{
      time_investment: time_investment,
      total_time_hours: Float.round(total_time / 60, 1),
      budget_allocation: budget_allocation,
      total_budget: budget_allocation |> Map.values() |> Enum.sum(),
      team_requirements: team_requirements,
      tool_recommendations: tools,
      complexity_level: assess_complexity(platforms, time_investment)
    }
  end

  defp project_roi(platform_analysis, platforms, metadata) do
    follower_base = Map.get(metadata, :total_followers, 10_000)

    # Calculate reach projections
    platform_projections =
      platforms
      |> Enum.map(fn platform ->
        analysis = Map.get(platform_analysis, platform)
        base_reach = estimate_base_reach(platform, follower_base)

        performance_multiplier = get_in(analysis, [:intelligence, :content_score]) || 0.5
        optimized_reach = base_reach * (1 + performance_multiplier)

        {platform, round(optimized_reach)}
      end)
      |> Enum.into(%{})

    total_reach = Map.values(platform_projections) |> Enum.sum()

    # Calculate engagement projection
    engagement_rate = calculate_blended_engagement_rate(platforms, platform_analysis)

    # Monetization potential
    monetization = calculate_monetization_potential(total_reach, engagement_rate, platforms)

    %{
      total_reach: total_reach,
      platform_breakdown: platform_projections,
      engagement_projection: Float.round(engagement_rate, 3),
      monetization_potential: monetization,
      brand_value_impact: assess_brand_impact(platforms, total_reach),
      time_to_roi: estimate_time_to_roi(platforms),
      confidence: calculate_roi_confidence(platform_analysis)
    }
  end

  defp identify_synergies(platforms, platform_analysis) do
    # Find platform pairs with synergy potential
    platform_pairs = for p1 <- platforms, p2 <- platforms, p1 < p2, do: {p1, p2}

    synergies =
      platform_pairs
      |> Enum.map(fn {p1, p2} ->
        synergy_data = get_synergy_data(p1, p2)

        if synergy_data do
          %{
            platforms: [p1, p2],
            type: synergy_data.type,
            description: synergy_data.strategy,
            implementation: generate_implementation_steps(p1, p2, synergy_data),
            impact_multiplier: synergy_data.strength,
            priority: calculate_synergy_priority(p1, p2, platform_analysis)
          }
        else
          nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.priority, :desc)

    synergies
  end

  defp analyze_competitive_positioning(platform_analysis, metadata) do
    competitors = Map.get(metadata, :competitors, [])

    platform_analysis
    |> Enum.map(fn {platform, analysis} ->
      competitive_score =
        get_in(analysis, [:intelligence, :competitive_advantage, :differentiation_score]) || 0.5

      positioning = %{
        differentiation_level: rate_differentiation(competitive_score),
        unique_value_props: extract_unique_value_props(analysis),
        competitive_gaps: identify_platform_gaps(platform, competitors),
        recommended_tactics: generate_competitive_tactics(platform, competitive_score),
        market_opportunity: assess_market_opportunity(platform, competitive_score)
      }

      {platform, positioning}
    end)
    |> Enum.into(%{})
  end

  # Helper functions

  defp analyze_content_components(content) do
    %{
      main_message: extract_main_message(content),
      supporting_points: extract_supporting_points(content),
      call_to_action: extract_cta(content),
      emotional_hooks: identify_emotional_hooks(content),
      data_points: extract_data_points(content),
      quotable_segments: find_quotable_segments(content)
    }
  end

  defp generate_repurposing_plan(_base_analysis, platform) do
    case platform do
      :linkedin ->
        %{
          format: "long-form article",
          components_used: [:main_message, :supporting_points, :data_points],
          additions_needed: ["professional context", "industry insights"],
          production_effort: :medium
        }

      :x ->
        %{
          format: "thread",
          components_used: [:main_message, :quotable_segments],
          additions_needed: ["thread markers", "engagement hooks"],
          production_effort: :low
        }

      :instagram ->
        %{
          format: "carousel",
          components_used: [:main_message, :supporting_points, :emotional_hooks],
          additions_needed: ["visuals", "design templates"],
          production_effort: :high
        }

      :tiktok ->
        %{
          format: "short video",
          components_used: [:main_message, :emotional_hooks],
          additions_needed: ["video script", "trending audio"],
          production_effort: :high
        }

      _ ->
        %{
          format: "standard post",
          components_used: [:main_message],
          additions_needed: [],
          production_effort: :low
        }
    end
  end

  defp determine_production_sequence(repurposing_map) do
    # Order by production effort (high to low) for efficiency
    repurposing_map
    |> Enum.sort_by(fn {_platform, plan} ->
      case plan.production_effort do
        :high -> 1
        :medium -> 2
        :low -> 3
      end
    end)
    |> Enum.map(fn {platform, plan} ->
      %{
        step: platform,
        effort: plan.production_effort,
        dependencies: plan.additions_needed
      }
    end)
  end

  defp consolidate_asset_requirements(repurposing_map) do
    _all_additions =
      repurposing_map
      |> Enum.flat_map(fn {_platform, plan} -> plan.additions_needed end)
      |> Enum.uniq()
      |> Enum.map(fn addition ->
        %{
          asset: addition,
          platforms: find_platforms_needing_asset(repurposing_map, addition),
          priority: prioritize_asset(addition)
        }
      end)
      |> Enum.sort_by(& &1.priority, :desc)
  end

  defp calculate_repurposing_efficiency(repurposing_map) do
    # Calculate how efficiently content can be repurposed
    total_platforms = map_size(repurposing_map)

    unique_additions =
      repurposing_map
      |> Enum.flat_map(fn {_platform, plan} -> plan.additions_needed end)
      |> Enum.uniq()
      |> Enum.count()

    if total_platforms > 0 do
      efficiency = 1.0 - unique_additions / (total_platforms * 3)
      Float.round(max(efficiency, 0.1), 2)
    else
      0.0
    end
  end

  defp build_platform_dependencies(platforms) do
    # Platforms that should post after others for maximum impact
    %{
      # X can post first (news/announcement)
      x: [],
      # LinkedIn can reference X post
      linkedin: [:x],
      # Visual follow-up
      instagram: [:x, :linkedin],
      # Video version of visual content
      tiktok: [:instagram]
    }
    |> Enum.filter(fn {platform, _deps} -> platform in platforms end)
    |> Enum.into(%{})
  end

  defp get_optimal_window(platform, _audience_data) do
    # Get audience-specific optimal timing
    default_windows = %{
      linkedin: {~T[08:00:00], ~T[10:00:00]},
      x: {~T[09:00:00], ~T[10:00:00]},
      instagram: {~T[18:00:00], ~T[21:00:00]},
      tiktok: {~T[18:00:00], ~T[20:00:00]}
    }

    Map.get(default_windows, platform, {~T[12:00:00], ~T[14:00:00]})
  end

  defp calculate_platform_priority(platform, metadata) do
    base_priority =
      case platform do
        :linkedin -> 0.8
        :x -> 0.9
        :instagram -> 0.7
        :tiktok -> 0.6
        _ -> 0.5
      end

    # Adjust based on metadata
    if Map.get(metadata, :b2b_focus, false) and platform == :linkedin do
      base_priority + 0.2
    else
      base_priority
    end
  end

  defp generate_posting_sequence(platform_timings) do
    platform_timings
    |> Enum.with_index()
    |> Enum.map(fn {timing, index} ->
      delay_hours = calculate_delay(index, timing.dependencies)

      %{
        order: index + 1,
        platform: timing.platform,
        post_after_hours: delay_hours,
        optimal_time: timing.optimal_window,
        wait_for: timing.dependencies,
        rationale: generate_sequence_rationale(timing.platform, index)
      }
    end)
  end

  defp calculate_delay(index, dependencies) do
    # 2 hours between posts minimum
    base_delay = index * 2

    if Enum.empty?(dependencies) do
      # Can post immediately
      0
    else
      # Add hour for each dependency
      base_delay + Enum.count(dependencies)
    end
  end

  defp generate_sequence_rationale(platform, index) do
    case {platform, index} do
      {_, 0} -> "Lead platform - post first for maximum reach"
      {:x, _} -> "Quick news distribution and viral potential"
      {:linkedin, _} -> "Professional audience during work hours"
      {:instagram, _} -> "Visual storytelling in evening hours"
      {:tiktok, _} -> "Capture late evening entertainment seekers"
      _ -> "Standard sequence timing"
    end
  end

  defp get_audience_overlap(platform1, platform2) do
    key = if platform1 < platform2, do: {platform1, platform2}, else: {platform2, platform1}
    # Default 20% overlap
    Map.get(@audience_overlap, key, 0.2)
  end

  defp calculate_unique_audiences(platforms, overlaps) do
    platforms
    |> Enum.map(fn platform ->
      # Calculate unique audience percentage for this platform
      total_overlap =
        overlaps
        |> Enum.filter(fn {p1, p2, _} -> p1 == platform or p2 == platform end)
        |> Enum.map(&elem(&1, 2))
        |> Enum.sum()

      platform_count = Enum.count(platforms)

      avg_overlap =
        if Enum.any?(overlaps) do
          total_overlap / (platform_count - 1)
        else
          0.0
        end

      # At least 30% unique
      unique_percentage = max(1.0 - avg_overlap, 0.3)

      {platform, Float.round(unique_percentage, 2)}
    end)
    |> Enum.into(%{})
  end

  defp generate_overlap_recommendations(overlaps, unique_audiences) do
    recommendations = []

    # Find high overlap pairs
    high_overlaps =
      overlaps
      |> Enum.filter(fn {_p1, _p2, overlap} -> overlap > 0.5 end)
      |> Enum.map(fn {p1, p2, overlap} ->
        "Consider different content strategies for #{p1} and #{p2} (#{round(overlap * 100)}% audience overlap)"
      end)

    recommendations = recommendations ++ high_overlaps

    # Find platforms with high unique audiences
    unique_platforms =
      unique_audiences
      |> Enum.filter(fn {_platform, unique} -> unique > 0.7 end)
      |> Enum.map(fn {platform, unique} ->
        "#{platform} offers #{round(unique * 100)}% unique audience - prioritize for reach"
      end)

    recommendations ++ unique_platforms
  end

  defp calculate_total_unique_reach(platforms, overlaps) do
    # Simplified calculation - would be more complex with real data
    platform_count = Enum.count(platforms)
    base_reach = platform_count * 1000

    # Reduce by average overlap
    overlap_count = Enum.count(overlaps)

    avg_overlap =
      if overlap_count > 0 do
        overlaps
        |> Enum.map(&elem(&1, 2))
        |> Enum.sum()
        |> Kernel./(overlap_count)
      else
        0.0
      end

    unique_reach = base_reach * (1 - avg_overlap * 0.5)
    round(unique_reach)
  end

  defp format_overlaps(overlaps) do
    overlaps
    |> Enum.map(fn {p1, p2, overlap} ->
      %{
        platforms: [p1, p2],
        overlap_percentage: Float.round(overlap * 100, 1),
        recommendation: if(overlap > 0.5, do: "differentiate content", else: "maintain strategy")
      }
    end)
  end

  defp find_optimal_combo(platforms, overlaps) do
    # Find combination with maximum reach (minimum overlap)
    if Enum.count(platforms) <= 2 do
      platforms
    else
      # Simple heuristic: pick platforms with lowest average overlap
      platforms
      |> Enum.map(fn platform ->
        avg_overlap =
          overlaps
          |> Enum.filter(fn {p1, p2, _} -> p1 == platform or p2 == platform end)
          |> Enum.map(&elem(&1, 2))
          |> then(fn overlap_list ->
            if Enum.empty?(overlap_list),
              do: 0.0,
              else: Enum.sum(overlap_list) / Enum.count(overlap_list)
          end)

        {platform, avg_overlap}
      end)
      |> Enum.sort_by(&elem(&1, 1))
      |> Enum.take(2)
      |> Enum.map(&elem(&1, 0))
    end
  end

  defp analyze_platform_competition(platform, competitor_data) do
    competitors = Map.get(competitor_data, platform, [])

    %{
      competitor_count: Enum.count(competitors),
      saturation_level: calculate_saturation(platform, competitors),
      content_gaps: identify_content_gaps(platform, competitors),
      timing_opportunities: find_timing_gaps(platform, competitors),
      format_opportunities: find_format_opportunities(platform, competitors)
    }
  end

  defp calculate_saturation(_platform, competitors) do
    count = Enum.count(competitors)

    cond do
      count > 100 -> :high
      count > 50 -> :medium
      count > 10 -> :low
      true -> :minimal
    end
  end

  defp identify_content_gaps(_platform, _competitors) do
    # Simplified - would analyze actual competitor content
    ["Educational content", "Behind-the-scenes", "User testimonials", "Data-driven insights"]
    |> Enum.shuffle()
    |> Enum.take(2)
  end

  defp find_timing_gaps(_platform, _competitors) do
    # Find times when competitors aren't posting
    ["Early morning (6-7 AM)", "Late evening (9-10 PM)", "Weekend mornings"]
    |> Enum.shuffle()
    |> Enum.take(1)
  end

  defp find_format_opportunities(platform, _competitors) do
    case platform do
      :linkedin -> ["Native video", "Document posts", "Polls"]
      :instagram -> ["Reels", "IGTV", "Guides"]
      :tiktok -> ["Educational content", "Tutorials", "Day-in-life"]
      :x -> ["Spaces", "Long-form threads", "Visual threads"]
      _ -> []
    end
    |> Enum.take(2)
  end

  defp identify_market_gaps(platform_competition) do
    platform_competition
    |> Enum.flat_map(fn {platform, competition} ->
      competition.content_gaps
      |> Enum.map(&%{platform: platform, gap: &1})
    end)
    |> Enum.take(5)
  end

  defp find_differentiation_opportunities(platform_competition) do
    platform_competition
    |> Enum.map(fn {platform, competition} ->
      %{
        platform: platform,
        opportunities: competition.format_opportunities,
        saturation: competition.saturation_level,
        recommended_approach:
          generate_differentiation_approach(platform, competition.saturation_level)
      }
    end)
  end

  defp generate_differentiation_approach(platform, saturation) do
    case {platform, saturation} do
      {_, :high} -> "Focus on unique perspective and premium quality"
      {_, :medium} -> "Consistent posting with distinct visual brand"
      {_, :low} -> "Claim territory with regular valuable content"
      {_, :minimal} -> "First-mover advantage - establish presence quickly"
    end
  end

  defp identify_threats(platform_competition) do
    platform_competition
    |> Enum.filter(fn {_platform, competition} ->
      competition.saturation_level in [:high, :medium]
    end)
    |> Enum.map(fn {platform, competition} ->
      %{
        platform: platform,
        threat_level: competition.saturation_level,
        mitigation: "Focus on #{Enum.join(competition.content_gaps, " and ")}"
      }
    end)
  end

  defp generate_positioning_strategy(platform_competition) do
    platform_competition
    |> Enum.map(fn {platform, _competition} ->
      {platform, get_positioning_strategy(platform)}
    end)
    |> Enum.into(%{})
  end

  defp get_positioning_strategy(platform) do
    case platform do
      :linkedin -> "Thought leader with actionable insights"
      :x -> "Real-time commentator and conversation starter"
      :instagram -> "Visual storyteller with aesthetic consistency"
      :tiktok -> "Entertaining educator with trend awareness"
      _ -> "Consistent value provider"
    end
  end

  defp calculate_platform_score(intelligence, optimization) do
    # Combine various factors for overall platform score
    content_score = intelligence.content_score || 0.5
    audience_alignment = get_in(intelligence, [:audience_alignment, :alignment_score]) || 0.5

    competitive_score =
      get_in(intelligence, [:competitive_advantage, :differentiation_score]) || 0.5

    optimization_impact = Enum.count(optimization[:transformations] || []) * 0.1

    score =
      (content_score * 0.3 +
         audience_alignment * 0.3 +
         competitive_score * 0.2 +
         min(optimization_impact, 0.5) * 0.2)
      |> Float.round(3)

    score
  end

  defp summarize_changes(original, optimized) do
    changes = []

    changes =
      if String.length(optimized) != String.length(original) do
        ["Length adjusted (#{String.length(optimized)} chars)"] ++ changes
      else
        changes
      end

    changes =
      if String.contains?(optimized, "#") and not String.contains?(original, "#") do
        ["Hashtags added"] ++ changes
      else
        changes
      end

    changes =
      if String.contains?(optimized, "?") and not String.contains?(original, "?") do
        ["Question/CTA added"] ++ changes
      else
        changes
      end

    if Enum.empty?(changes), do: ["No changes needed"], else: changes
  end

  defp get_production_requirements(platform) do
    case platform do
      :tiktok -> ["Video recording", "Editing", "Audio selection"]
      :instagram -> ["Image/graphic design", "Caption writing"]
      :linkedin -> ["Formatting", "Professional review"]
      :x -> ["Thread structuring", "Engagement monitoring"]
      _ -> ["Basic formatting"]
    end
  end

  defp estimate_adaptation_time(platform) do
    # Time in minutes
    case platform do
      :tiktok -> 120
      :instagram -> 60
      :linkedin -> 30
      :x -> 20
      _ -> 15
    end
  end

  defp get_content_dependencies(platform) do
    case platform do
      :tiktok -> [:video_script, :trending_audio]
      :instagram -> [:visual_assets, :hashtag_research]
      :linkedin -> [:professional_context]
      :x -> [:thread_structure]
      _ -> []
    end
  end

  defp calculate_posting_time(platform, index, start_date, _timezone) do
    # Calculate specific posting time
    # Spread over days
    days_offset = div(index, 2)

    hour =
      case platform do
        :linkedin -> 9
        :x -> 10
        :instagram -> 19
        :tiktok -> 20
        _ -> 12
      end

    start_date
    |> DateTime.new!(~T[00:00:00])
    |> DateTime.add(days_offset * 86_400 + hour * 3600)
  end

  defp get_platform_dependencies(platform, all_platforms) do
    cond do
      platform == :instagram and :tiktok in all_platforms -> [:tiktok]
      platform == :linkedin and :x in all_platforms -> [:x]
      true -> []
    end
  end

  defp estimate_platform_reach(platform, metadata) do
    followers = Map.get(metadata, :followers, %{})
    platform_followers = Map.get(followers, platform, 1000)

    multiplier =
      case platform do
        :tiktok -> 5.0
        :instagram -> 2.5
        :x -> 2.0
        :linkedin -> 1.5
        _ -> 1.0
      end

    round(platform_followers * multiplier)
  end

  defp calculate_prep_deadline(platform, index, start_date) do
    # Preparation needed before posting
    prep_hours =
      case platform do
        :tiktok -> 24
        :instagram -> 12
        :linkedin -> 6
        :x -> 2
        _ -> 4
      end

    days_offset = div(index, 2)

    start_date
    |> DateTime.new!(~T[00:00:00])
    |> DateTime.add(days_offset * 86_400 - prep_hours * 3600)
  end

  defp get_base_production_time(platform) do
    # Base time in minutes
    case platform do
      :tiktok -> 90
      :instagram -> 45
      :linkedin -> 20
      :x -> 15
      _ -> 10
    end
  end

  defp calculate_platform_budget(platform, total_platforms) do
    # Simple budget allocation
    base_budget = 100 / total_platforms

    multiplier =
      case platform do
        # More expensive (video production)
        :tiktok -> 1.5
        # Visual assets needed
        :instagram -> 1.3
        :linkedin -> 1.0
        # Lower cost
        :x -> 0.8
        _ -> 1.0
      end

    Float.round(base_budget * multiplier, 2)
  end

  defp determine_team_needs(platforms) do
    platform_count = Enum.count(platforms)

    needs = %{
      # Always needed
      copywriter: true,
      designer: Enum.any?(platforms, &(&1 in [:instagram, :tiktok])),
      video_editor: :tiktok in platforms,
      community_manager: platform_count > 2,
      strategist: platform_count > 3
    }

    needs
    |> Enum.filter(fn {_role, needed} -> needed end)
    |> Enum.map(&elem(&1, 0))
  end

  defp recommend_tools(platforms) do
    tools = []

    tools =
      if Enum.any?(platforms, &(&1 in [:instagram, :tiktok])) do
        ["Canva or Adobe Creative Suite"] ++ tools
      else
        tools
      end

    tools =
      if :tiktok in platforms do
        ["CapCut or Adobe Premiere"] ++ tools
      else
        tools
      end

    tools =
      if Enum.count(platforms) > 2 do
        ["Hootsuite or Buffer for scheduling"] ++ tools
      else
        tools
      end

    tools ++ ["Analytics platform for tracking"]
  end

  defp assess_complexity(_platforms, time_investment) do
    total_time = Map.values(time_investment) |> Enum.sum()

    cond do
      total_time > 300 -> :high
      total_time > 150 -> :medium
      true -> :low
    end
  end

  defp estimate_base_reach(platform, follower_base) do
    # Estimate reach based on platform algorithms
    percentage =
      case platform do
        # Can reach 50% non-followers
        :tiktok -> 0.5
        # 15% reach
        :instagram -> 0.15
        # 10% reach
        :x -> 0.10
        # 8% reach
        :linkedin -> 0.08
        _ -> 0.05
      end

    follower_base * percentage
  end

  defp calculate_blended_engagement_rate(platforms, platform_analysis) do
    rates =
      platforms
      |> Enum.map(fn platform ->
        base_rate =
          case platform do
            :tiktok -> 0.05
            :instagram -> 0.03
            :linkedin -> 0.02
            :x -> 0.015
            _ -> 0.01
          end

        # Adjust based on content score
        content_score =
          get_in(platform_analysis, [platform, :intelligence, :content_score]) || 0.5

        base_rate * (1 + content_score)
      end)

    if Enum.empty?(rates) do
      0.02
    else
      Enum.sum(rates) / Enum.count(rates)
    end
  end

  defp calculate_monetization_potential(reach, engagement_rate, platforms) do
    # Simple CPM-based calculation
    avg_cpm =
      platforms
      |> Enum.map(fn platform ->
        case platform do
          :linkedin -> 20.0
          :instagram -> 15.0
          :tiktok -> 10.0
          :x -> 8.0
          _ -> 5.0
        end
      end)
      |> then(fn cpms ->
        if Enum.empty?(cpms), do: 10.0, else: Enum.sum(cpms) / Enum.count(cpms)
      end)

    monthly_impressions = reach * 30 * engagement_rate
    monthly_revenue = monthly_impressions / 1000 * avg_cpm

    Float.round(monthly_revenue, 2)
  end

  defp assess_brand_impact(platforms, reach) do
    cond do
      :linkedin in platforms and reach > 50_000 -> "High professional authority"
      reach > 100_000 -> "Significant brand awareness"
      reach > 50_000 -> "Growing brand presence"
      reach > 10_000 -> "Emerging brand visibility"
      true -> "Foundation building"
    end
  end

  defp estimate_time_to_roi(platforms) do
    # Estimate months to positive ROI
    if :tiktok in platforms or :instagram in platforms do
      "2-3 months"
    else
      "3-6 months"
    end
  end

  defp calculate_roi_confidence(platform_analysis) do
    # Average confidence across all platforms
    confidences =
      platform_analysis
      |> Enum.map(fn {_platform, analysis} ->
        get_in(analysis, [:intelligence, :monetization_potential, :confidence]) || 0.5
      end)

    if Enum.empty?(confidences) do
      0.5
    else
      (Enum.sum(confidences) / Enum.count(confidences)) |> Float.round(3)
    end
  end

  defp get_synergy_data(platform1, platform2) do
    key = if platform1 < platform2, do: {platform1, platform2}, else: {platform2, platform1}
    Map.get(@synergy_matrix, key)
  end

  defp generate_implementation_steps(platform1, platform2, synergy_data) do
    case synergy_data.type do
      :thought_leadership ->
        "1. Publish full article on #{platform1}\n2. Extract key points for #{platform2} thread\n3. Cross-reference between platforms"

      :visual_content ->
        "1. Create video for #{platform1}\n2. Extract stills for #{platform2}\n3. Use consistent hashtags across both"

      :viral_amplification ->
        "1. Test content on #{platform1}\n2. Amplify successful content on #{platform2}\n3. Drive traffic between platforms"

      :professional_branding ->
        "1. Share expertise on #{platform1}\n2. Show personality on #{platform2}\n3. Maintain consistent brand voice"

      _ ->
        "1. Create base content\n2. Adapt for each platform\n3. Cross-promote"
    end
  end

  defp calculate_synergy_priority(platform1, platform2, platform_analysis) do
    # Priority based on platform scores
    score1 = get_in(platform_analysis, [platform1, :score]) || 0.5
    score2 = get_in(platform_analysis, [platform2, :score]) || 0.5

    ((score1 + score2) / 2) |> Float.round(3)
  end

  defp rate_differentiation(score) do
    cond do
      score > 0.8 -> :excellent
      score > 0.6 -> :good
      score > 0.4 -> :moderate
      true -> :low
    end
  end

  defp extract_unique_value_props(analysis) do
    get_in(analysis, [:intelligence, :competitive_advantage, :unique_advantages]) || []
  end

  defp identify_platform_gaps(platform, _competitors) do
    # Simplified gap analysis
    case platform do
      :linkedin -> ["Video content", "Interactive polls"]
      :instagram -> ["Educational carousels", "Behind-the-scenes"]
      :tiktok -> ["Tutorial content", "Series format"]
      :x -> ["Visual threads", "Data visualizations"]
      _ -> []
    end
    |> Enum.take(2)
  end

  defp generate_competitive_tactics(platform, competitive_score) do
    base_tactics =
      case platform do
        :linkedin ->
          ["Publish during off-peak competitor hours", "Focus on unique industry insights"]

        :x ->
          ["Engage in trending conversations first", "Create quotable content"]

        :instagram ->
          ["Develop signature visual style", "Use niche hashtags"]

        :tiktok ->
          ["Jump on trends early", "Create educational series"]

        _ ->
          ["Consistent quality content", "Engage with community"]
      end

    if competitive_score > 0.7 do
      base_tactics ++ ["Leverage unique perspective as differentiator"]
    else
      base_tactics
    end
    |> Enum.take(3)
  end

  defp assess_market_opportunity(_platform, competitive_score) do
    cond do
      competitive_score > 0.7 ->
        "High opportunity - strong differentiation possible"

      competitive_score > 0.5 ->
        "Moderate opportunity - requires consistent execution"

      true ->
        "Challenging - need unique angle"
    end
  end

  defp build_audit_trail(platform_analysis, recommended_platforms, roi) do
    [
      %{
        timestamp: DateTime.utc_now(),
        step: "platform_analysis",
        platforms_analyzed: Map.keys(platform_analysis),
        result: "#{Enum.count(recommended_platforms)} platforms recommended"
      },
      %{
        timestamp: DateTime.utc_now(),
        step: "roi_projection",
        projected_reach: roi.total_reach,
        monetization_potential: roi.monetization_potential
      }
    ]
  end

  defp generate_execution_plan(schedule, adaptations, resources) do
    %{
      phase_1_immediate: generate_immediate_actions(schedule),
      phase_2_production: generate_production_plan(adaptations, resources),
      phase_3_posting: generate_posting_plan(schedule),
      phase_4_optimization: generate_optimization_plan(),
      timeline: generate_timeline(schedule, resources),
      success_metrics: define_success_metrics()
    }
  end

  defp generate_immediate_actions(_schedule) do
    [
      "Set up platform accounts if needed",
      "Install recommended tools",
      "Create content templates",
      "Schedule production time"
    ]
  end

  defp generate_production_plan(adaptations, _resources) do
    adaptations
    |> Enum.map(fn {platform, adaptation} ->
      %{
        platform: platform,
        requirements: adaptation.production_requirements,
        estimated_time: "#{adaptation.estimated_time} minutes",
        dependencies: adaptation.dependencies
      }
    end)
  end

  defp generate_posting_plan(schedule) do
    schedule
    |> Enum.map(fn post ->
      %{
        platform: post.platform,
        time: post.optimal_time,
        preparation: post.preparation_deadline
      }
    end)
  end

  defp generate_optimization_plan() do
    [
      "Monitor engagement metrics after 24 hours",
      "A/B test variations after initial posts",
      "Adjust timing based on performance",
      "Iterate content based on feedback"
    ]
  end

  defp generate_timeline(schedule, resources) do
    total_days =
      if Enum.empty?(schedule) do
        0
      else
        last_post = Enum.max_by(schedule, & &1.optimal_time)
        first_post = Enum.min_by(schedule, & &1.optimal_time)

        DateTime.diff(last_post.optimal_time, first_post.optimal_time, :day)
      end

    %{
      total_days: total_days + 1,
      production_time: resources.total_time_hours,
      posting_window: "#{total_days + 1} days",
      daily_commitment:
        "#{Float.round(resources.total_time_hours / max(total_days, 1), 1)} hours/day"
    }
  end

  defp define_success_metrics() do
    [
      "Total reach across platforms",
      "Engagement rate by platform",
      "Follower growth percentage",
      "Click-through to profile/website",
      "Content saves/shares",
      "Revenue/leads generated"
    ]
  end

  defp generate_strategic_summary(platforms, roi, synergies) do
    %{
      executive_summary: generate_executive_summary(platforms, roi),
      key_recommendations: generate_key_recommendations(platforms, synergies),
      expected_outcomes: summarize_expected_outcomes(roi),
      risk_factors: identify_risks(platforms),
      success_factors: identify_success_factors(platforms, synergies)
    }
  end

  defp generate_executive_summary(platforms, roi) do
    "Recommended #{Enum.count(platforms)}-platform strategy with projected reach of #{roi.total_reach} and #{roi.brand_value_impact}. " <>
      "Expected ROI timeline: #{roi.time_to_roi}. " <>
      "Monthly monetization potential: $#{roi.monetization_potential}."
  end

  defp generate_key_recommendations(platforms, synergies) do
    recs = ["Focus on #{List.first(platforms) || "primary"} platform for initial impact"]

    recs =
      if Enum.any?(synergies) do
        recs ++
          [
            "Leverage synergy between #{synergies |> List.first() |> Map.get(:platforms) |> Enum.join(" and ")}"
          ]
      else
        recs
      end

    recs =
      if Enum.count(platforms) > 2 do
        recs ++ ["Use content repurposing to maximize efficiency"]
      else
        recs
      end

    recs
  end

  defp summarize_expected_outcomes(roi) do
    %{
      month_1: "Foundation building, #{div(roi.total_reach, 3)} reach",
      month_2: "Momentum building, #{div(roi.total_reach * 2, 3)} reach",
      month_3: "Full deployment, #{roi.total_reach} reach, first revenue"
    }
  end

  defp identify_risks(platforms) do
    risks = []
    platform_count = Enum.count(platforms)

    risks =
      if platform_count > 3 do
        ["Resource strain with #{platform_count} platforms"] ++ risks
      else
        risks
      end

    risks =
      if :tiktok in platforms do
        ["High video production requirements"] ++ risks
      else
        risks
      end

    if Enum.empty?(risks), do: ["Minimal risks identified"], else: risks
  end

  defp identify_success_factors(platforms, synergies) do
    factors = ["Consistent posting schedule", "Quality content production"]

    factors =
      if Enum.any?(synergies) do
        factors ++ ["Effective cross-platform promotion"]
      else
        factors
      end

    factors =
      if :linkedin in platforms do
        factors ++ ["Professional thought leadership"]
      else
        factors
      end

    factors
  end

  defp extract_main_message(content) do
    # Take first sentence or first 100 characters
    content
    |> String.split(~r/[.!?]/)
    |> List.first()
    |> Kernel.||("")
    |> String.trim()
  end

  defp extract_supporting_points(content) do
    # Find numbered points or bullet points
    content
    |> String.split(~r/\n/)
    |> Enum.filter(&Regex.match?(~r/^\s*[\d•\-*]/, &1))
    |> Enum.take(5)
  end

  defp extract_cta(content) do
    # Look for call-to-action patterns
    cond do
      String.contains?(content, "?") ->
        content |> String.split("?") |> List.last() |> String.split(".") |> List.first()

      Regex.match?(~r/\b(click|visit|share|comment|follow)\b/i, content) ->
        "Engagement requested"

      true ->
        nil
    end
  end

  defp identify_emotional_hooks(content) do
    emotion_words = ~w(amazing incredible shocking surprising unbelievable exciting)

    emotion_words
    |> Enum.filter(&String.contains?(String.downcase(content), &1))
  end

  defp extract_data_points(content) do
    # Find numbers and percentages
    Regex.scan(~r/\d+\.?\d*%?/, content)
    |> List.flatten()
    |> Enum.uniq()
  end

  defp find_quotable_segments(content) do
    # Find short, impactful sentences
    content
    |> String.split(~r/[.!?]/)
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(String.length(&1) > 20 and String.length(&1) < 100))
    |> Enum.take(3)
  end

  defp find_platforms_needing_asset(repurposing_map, asset) do
    repurposing_map
    |> Enum.filter(fn {_platform, plan} ->
      asset in plan.additions_needed
    end)
    |> Enum.map(&elem(&1, 0))
  end

  defp prioritize_asset(asset) do
    case asset do
      "visuals" -> 3
      "video script" -> 3
      "design templates" -> 2
      "trending audio" -> 2
      _ -> 1
    end
  end
end
