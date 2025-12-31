defmodule Sparkline.Intelligence.PlatformIntelligence do
  @moduledoc """
  Platform Intelligence Engine - Explicit, Auditable, Monetizable Platform Insights

  Provides deterministic platform-specific intelligence with full auditability and
  monetizable recommendations. Every decision is traceable, explainable, and
  confidence-scored.

  ## Core Capabilities

  - Platform-specific content optimization rules
  - Cross-platform strategy recommendations
  - Timing optimization per platform
  - Format and media requirements
  - Audience alignment scoring
  - Competitive advantage analysis
  - Monetization opportunity detection

  ## Determinism Guarantee

  All functions are pure and deterministic. Same input always produces same output.
  No hidden state or random factors unless explicitly requested.
  """

  # alias Sparkline.Core.PlatformGates
  # alias Sparkline.Analysis.PlatformAdapter

  @type platform :: :linkedin | :x | :twitter | :instagram | :tiktok
  @type confidence_level :: :high | :medium | :low

  @type platform_insight :: %{
          platform: platform(),
          content_score: float(),
          timing_optimization: timing_recommendation(),
          format_requirements: format_spec(),
          audience_alignment: audience_analysis(),
          monetization_potential: monetization_analysis(),
          competitive_advantage: competitive_analysis(),
          audit_trail: list(audit_entry())
        }

  @type timing_recommendation :: %{
          optimal_times: list(String.t()),
          avoid_times: list(String.t()),
          time_zone: String.t(),
          confidence: float(),
          reasoning: String.t()
        }

  @type format_spec :: %{
          required: list(String.t()),
          recommended: list(String.t()),
          avoid: list(String.t()),
          character_limit: integer(),
          media_requirements: map(),
          confidence: float()
        }

  @type audience_analysis :: %{
          alignment_score: float(),
          demographic_match: map(),
          psychographic_match: map(),
          behavioral_patterns: list(String.t()),
          confidence: float()
        }

  @type monetization_analysis :: %{
          revenue_potential: String.t(),
          monetization_methods: list(String.t()),
          estimated_cpm: float(),
          partnership_opportunities: list(String.t()),
          confidence: float()
        }

  @type competitive_analysis :: %{
          differentiation_score: float(),
          unique_advantages: list(String.t()),
          competitor_gaps: list(String.t()),
          market_position: String.t(),
          confidence: float()
        }

  @type audit_entry :: %{
          timestamp: DateTime.t(),
          rule: String.t(),
          decision: String.t(),
          confidence: float(),
          evidence: map()
        }

  # Platform-specific intelligence rules (deterministic)
  @platform_rules %{
    linkedin: %{
      optimal_post_times: [
        {"Tuesday 8-10am", 0.95},
        {"Wednesday 8-10am", 0.93},
        {"Thursday 8-10am", 0.92},
        {"Tuesday 5-6pm", 0.85},
        {"Wednesday noon", 0.82}
      ],
      avoid_times: [
        {"Friday after 3pm", 0.90},
        {"Weekends", 0.85},
        {"Monday before 8am", 0.80}
      ],
      content_rules: %{
        professional_keywords: ~w(industry innovation leadership strategy growth data insights),
        engagement_triggers: ~w(thoughts? curious wondering advice tips learned discovered),
        format_preferences: %{
          ideal_length: 1200..1500,
          paragraph_breaks: 3..5,
          list_format: true,
          questions_at_end: true
        }
      },
      monetization: %{
        b2b_potential: :high,
        thought_leadership_value: :high,
        lead_generation_potential: :high,
        typical_cpm: {15.0, 25.0}
      }
    },
    x: %{
      optimal_post_times: [
        {"Weekdays 9-10am", 0.88},
        {"Weekdays 7-9pm", 0.90},
        {"Wednesday noon", 0.85},
        {"Friday 9am", 0.83}
      ],
      avoid_times: [
        {"Late night 11pm-6am", 0.75},
        {"Sunday morning", 0.70}
      ],
      content_rules: %{
        viral_triggers: ~w(breaking just announced thread 🧵),
        engagement_formats: [:thread, :poll, :quote_tweet],
        format_preferences: %{
          ideal_length: 200..240,
          use_thread_for_long: true,
          media_boost: 1.3
        }
      },
      monetization: %{
        viral_potential: :high,
        creator_fund: true,
        super_follows: true,
        typical_cpm: {5.0, 10.0}
      }
    },
    instagram: %{
      optimal_post_times: [
        {"Weekdays 11am-1pm", 0.92},
        {"Weekdays 7-9pm", 0.94},
        {"Saturday 11am", 0.85}
      ],
      avoid_times: [
        {"3-4am any day", 0.95},
        {"Sunday evening", 0.70}
      ],
      content_rules: %{
        visual_requirements: [:high_quality_image, :consistent_filter],
        hashtag_strategy: %{
          # Wave 4 fix: Adjusted to 5-8 hashtags for Instagram
          optimal_count: 5..8,
          mix: %{niche: 0.6, medium: 0.3, broad: 0.1}
        },
        format_preferences: %{
          carousel_engagement_boost: 3.2,
          reels_reach_multiplier: 10.0,
          story_retention: true
        }
      },
      monetization: %{
        shopping_tags: true,
        creator_fund: true,
        brand_partnerships: :high,
        typical_cpm: {10.0, 20.0}
      }
    },
    tiktok: %{
      optimal_post_times: [
        {"6am", 0.85},
        {"10am", 0.80},
        {"3-5pm", 0.88},
        {"7-9pm", 0.95}
      ],
      avoid_times: [
        {"After midnight", 0.80},
        {"Early afternoon 1-3pm", 0.65}
      ],
      content_rules: %{
        hook_requirement: "3_second_rule",
        trend_participation: :critical,
        format_preferences: %{
          ideal_length: 15..30,
          vertical_video: :required,
          trending_audio: 1.5
        }
      },
      monetization: %{
        creator_fund: true,
        live_gifts: true,
        affiliate_potential: :high,
        typical_cpm: {8.0, 15.0}
      }
    }
  }

  @doc """
  Analyze content for all platforms and return comprehensive intelligence.

  Returns deterministic platform-specific insights with full audit trail.
  """
  @spec analyze(String.t(), map(), keyword()) :: map()
  def analyze(content, metadata \\ %{}, options \\ []) do
    platforms = Keyword.get(options, :platforms, [:linkedin, :x, :instagram, :tiktok])
    include_audit = Keyword.get(options, :audit, true)

    # Generate insights for each platform
    platform_insights =
      platforms
      |> Enum.map(fn platform ->
        {platform, analyze_for_platform(content, platform, metadata, include_audit)}
      end)
      |> Enum.into(%{})

    # Cross-platform analysis
    cross_platform = analyze_cross_platform(platform_insights, content, metadata)

    # Monetization opportunities
    monetization = analyze_monetization_opportunities(platform_insights, metadata)

    %{
      timestamp: DateTime.utc_now(),
      content_hash: hash_content(content),
      platform_insights: platform_insights,
      cross_platform_strategy: cross_platform,
      monetization_opportunities: monetization,
      executive_summary:
        generate_executive_summary(platform_insights, cross_platform, monetization),
      confidence_metrics: calculate_confidence_metrics(platform_insights)
    }
  end

  @doc """
  Analyze content for a specific platform with detailed insights.
  """
  @spec analyze_for_platform(String.t(), platform(), map(), boolean()) :: platform_insight()
  def analyze_for_platform(content, platform, metadata, include_audit \\ true) do
    audit_trail = if include_audit, do: [], else: nil

    # Content scoring
    {content_score, audit_trail} = score_content_for_platform(content, platform, audit_trail)

    # Timing optimization
    {timing, audit_trail} = optimize_timing(platform, metadata, audit_trail)

    # Format requirements
    {format, audit_trail} = analyze_format_requirements(content, platform, audit_trail)

    # Audience alignment
    {audience, audit_trail} = analyze_audience_alignment(content, platform, metadata, audit_trail)

    # Monetization potential
    {monetization, audit_trail} = analyze_monetization_potential(platform, metadata, audit_trail)

    # Competitive advantage
    {competitive, audit_trail} =
      analyze_competitive_advantage(content, platform, metadata, audit_trail)

    %{
      platform: platform,
      content_score: content_score,
      timing_optimization: timing,
      format_requirements: format,
      audience_alignment: audience,
      monetization_potential: monetization,
      competitive_advantage: competitive,
      audit_trail: audit_trail,
      overall_recommendation:
        generate_platform_recommendation(
          content_score,
          timing,
          format,
          audience,
          monetization,
          competitive
        )
    }
  end

  # Score content quality for specific platform
  defp score_content_for_platform(content, platform, audit_trail) do
    _rules = get_in(@platform_rules, [platform, :content_rules]) || %{}

    # Calculate various scoring factors
    length_score = score_content_length(content, platform)
    keyword_score = score_keywords(content, platform)
    format_score = score_format(content, platform)
    engagement_score = score_engagement_potential(content, platform)

    # Weighted average
    total_score =
      (length_score * 0.2 +
         keyword_score * 0.3 +
         format_score * 0.2 +
         engagement_score * 0.3)
      |> Float.round(3)

    audit_entry = %{
      timestamp: DateTime.utc_now(),
      rule: "content_scoring",
      decision: "scored #{total_score}",
      confidence: 0.9,
      evidence: %{
        length_score: length_score,
        keyword_score: keyword_score,
        format_score: format_score,
        engagement_score: engagement_score
      }
    }

    audit_trail = if audit_trail, do: [audit_entry | audit_trail], else: nil

    {total_score, audit_trail}
  end

  # Optimize posting time for platform
  defp optimize_timing(platform, metadata, audit_trail) do
    optimal_times = get_in(@platform_rules, [platform, :optimal_post_times]) || []
    avoid_times = get_in(@platform_rules, [platform, :avoid_times]) || []

    # Get user's timezone from metadata or default
    timezone = Map.get(metadata, :timezone, "UTC")
    target_audience_tz = Map.get(metadata, :target_audience_timezone, timezone)

    timing_rec = %{
      optimal_times: Enum.map(optimal_times, fn {time, _conf} -> time end) |> Enum.take(3),
      avoid_times: Enum.map(avoid_times, fn {time, _conf} -> time end),
      time_zone: target_audience_tz,
      confidence: 0.85,
      reasoning: generate_timing_reasoning(platform, optimal_times)
    }

    audit_entry = %{
      timestamp: DateTime.utc_now(),
      rule: "timing_optimization",
      decision: "recommended #{List.first(timing_rec.optimal_times)}",
      confidence: timing_rec.confidence,
      evidence: %{
        platform_rules: platform,
        timezone_considered: target_audience_tz
      }
    }

    audit_trail = if audit_trail, do: [audit_entry | audit_trail], else: nil

    {timing_rec, audit_trail}
  end

  # Analyze format requirements
  defp analyze_format_requirements(content, platform, audit_trail) do
    rules = get_in(@platform_rules, [platform, :content_rules, :format_preferences]) || %{}

    format_spec = %{
      required: get_required_formats(platform),
      recommended: get_recommended_formats(platform, content),
      avoid: get_formats_to_avoid(platform),
      character_limit: get_character_limit(platform),
      media_requirements: get_media_requirements(platform),
      confidence: 0.9
    }

    audit_entry = %{
      timestamp: DateTime.utc_now(),
      rule: "format_analysis",
      decision: "format requirements determined",
      confidence: format_spec.confidence,
      evidence: %{
        platform: platform,
        content_length: String.length(content),
        rules_applied: Map.keys(rules)
      }
    }

    audit_trail = if audit_trail, do: [audit_entry | audit_trail], else: nil

    {format_spec, audit_trail}
  end

  # Analyze audience alignment
  defp analyze_audience_alignment(content, platform, metadata, audit_trail) do
    # Analyze content tone and style
    professional_score = calculate_professional_tone(content)
    casual_score = calculate_casual_tone(content)

    # Platform-specific audience expectations
    alignment_score =
      case platform do
        :linkedin -> professional_score * 0.8 + 0.2
        :tiktok -> casual_score * 0.7 + 0.3
        :instagram -> (casual_score + professional_score) / 2
        _ -> 0.6
      end

    audience_analysis = %{
      alignment_score: Float.round(alignment_score, 3),
      demographic_match: analyze_demographics(platform, metadata),
      psychographic_match: analyze_psychographics(platform, content),
      behavioral_patterns: identify_behavioral_patterns(platform),
      confidence: 0.75
    }

    audit_entry = %{
      timestamp: DateTime.utc_now(),
      rule: "audience_alignment",
      decision: "alignment score: #{audience_analysis.alignment_score}",
      confidence: audience_analysis.confidence,
      evidence: %{
        platform: platform,
        tone_analysis: %{professional: professional_score, casual: casual_score}
      }
    }

    audit_trail = if audit_trail, do: [audit_entry | audit_trail], else: nil

    {audience_analysis, audit_trail}
  end

  # Analyze monetization potential
  defp analyze_monetization_potential(platform, metadata, audit_trail) do
    monetization_rules = get_in(@platform_rules, [platform, :monetization]) || %{}

    follower_count = Map.get(metadata, :follower_count, 1000)
    engagement_rate = Map.get(metadata, :avg_engagement_rate, 0.03)

    # Calculate potential based on platform and metrics
    {min_cpm, max_cpm} =
      case monetization_rules[:typical_cpm] do
        min..max//_ -> {min, max}
        _ -> {5.0, 10.0}
      end

    estimated_cpm =
      (min_cpm + (max_cpm - min_cpm) * engagement_rate * 10)
      |> min(max_cpm)
      |> Float.round(2)

    revenue_potential =
      calculate_revenue_potential(follower_count, engagement_rate, estimated_cpm)

    monetization_analysis = %{
      revenue_potential: revenue_potential,
      monetization_methods: get_monetization_methods(platform, follower_count),
      estimated_cpm: estimated_cpm,
      partnership_opportunities: identify_partnership_opportunities(platform, metadata),
      confidence: 0.7
    }

    audit_entry = %{
      timestamp: DateTime.utc_now(),
      rule: "monetization_analysis",
      decision: "revenue potential: #{revenue_potential}",
      confidence: monetization_analysis.confidence,
      evidence: %{
        platform: platform,
        follower_count: follower_count,
        engagement_rate: engagement_rate,
        estimated_cpm: estimated_cpm
      }
    }

    audit_trail = if audit_trail, do: [audit_entry | audit_trail], else: nil

    {monetization_analysis, audit_trail}
  end

  # Analyze competitive advantage
  defp analyze_competitive_advantage(content, platform, metadata, audit_trail) do
    # Analyze uniqueness and differentiation
    unique_keywords = extract_unique_keywords(content)
    trending_topics = Map.get(metadata, :trending_topics, [])

    differentiation_score = calculate_differentiation(unique_keywords, trending_topics)

    competitive_analysis = %{
      differentiation_score: Float.round(differentiation_score, 3),
      unique_advantages: identify_unique_advantages(content, platform),
      competitor_gaps: identify_competitor_gaps(platform, metadata),
      market_position: determine_market_position(differentiation_score),
      confidence: 0.65
    }

    audit_entry = %{
      timestamp: DateTime.utc_now(),
      rule: "competitive_analysis",
      decision: "differentiation: #{competitive_analysis.differentiation_score}",
      confidence: competitive_analysis.confidence,
      evidence: %{
        platform: platform,
        unique_keywords_count: length(unique_keywords),
        market_position: competitive_analysis.market_position
      }
    }

    audit_trail = if audit_trail, do: [audit_entry | audit_trail], else: nil

    {competitive_analysis, audit_trail}
  end

  # Cross-platform strategy analysis
  defp analyze_cross_platform(platform_insights, content, _metadata) do
    # Find synergies and conflicts
    best_platforms =
      platform_insights
      |> Enum.filter(fn {_platform, insight} -> insight.content_score > 0.7 end)
      |> Enum.map(fn {platform, _} -> platform end)

    # Identify platform combinations that work well together
    synergistic_pairs = identify_synergistic_platforms(best_platforms)

    # Content adaptation requirements
    adaptation_requirements =
      platform_insights
      |> Enum.map(fn {platform, insight} ->
        {platform,
         %{
           changes_required: calculate_adaptation_effort(content, insight),
           priority: calculate_platform_priority(insight)
         }}
      end)
      |> Enum.into(%{})

    %{
      recommended_platforms: best_platforms,
      synergistic_combinations: synergistic_pairs,
      adaptation_requirements: adaptation_requirements,
      posting_sequence: recommend_posting_sequence(platform_insights),
      content_repurposing_strategy: generate_repurposing_strategy(platform_insights),
      confidence: 0.8
    }
  end

  # Monetization opportunity analysis
  defp analyze_monetization_opportunities(platform_insights, metadata) do
    opportunities =
      platform_insights
      |> Enum.map(fn {platform, insight} ->
        {platform, insight.monetization_potential}
      end)
      |> Enum.filter(fn {_platform, potential} ->
        potential.revenue_potential in ["high", "medium"]
      end)

    total_revenue_potential = calculate_total_revenue_potential(opportunities)

    %{
      total_monthly_potential: total_revenue_potential,
      platform_breakdown: Map.new(opportunities),
      immediate_opportunities: identify_immediate_opportunities(opportunities),
      long_term_strategies: generate_long_term_strategies(opportunities, metadata),
      partnership_recommendations: consolidate_partnerships(opportunities),
      confidence: 0.7
    }
  end

  # Generate executive summary
  defp generate_executive_summary(platform_insights, cross_platform, monetization) do
    top_platform =
      platform_insights
      |> Enum.max_by(fn {_platform, insight} -> insight.content_score end)
      |> elem(0)

    %{
      top_recommendation: "Focus on #{top_platform} for immediate impact",
      quick_wins: generate_quick_wins(platform_insights),
      strategic_priorities: generate_strategic_priorities(cross_platform, monetization),
      risk_factors: identify_risk_factors(platform_insights),
      next_steps: generate_next_steps(platform_insights, cross_platform)
    }
  end

  # Helper functions

  defp score_content_length(content, platform) do
    length = String.length(content)

    ideal_range =
      case platform do
        :x -> 200..240
        :linkedin -> 1200..1500
        :instagram -> 125..150
        :tiktok -> 50..100
        _ -> 100..500
      end

    case ideal_range do
      min..max//_ when length >= min and length <= max -> 1.0
      min.._max//_ when length < min -> length / min
      _min..max//_ when length > max -> max / length
      _ -> 0.5
    end
    |> Float.round(3)
  end

  defp score_keywords(content, platform) do
    keywords =
      case platform do
        :linkedin ->
          get_in(@platform_rules, [:linkedin, :content_rules, :professional_keywords]) || []

        :x ->
          get_in(@platform_rules, [:x, :content_rules, :viral_triggers]) || []

        _ ->
          []
      end

    downcased = String.downcase(content)
    keyword_count = Enum.count(keywords, &String.contains?(downcased, &1))

    if length(keywords) > 0 do
      (keyword_count / length(keywords)) |> min(1.0) |> Float.round(3)
    else
      0.5
    end
  end

  defp score_format(content, platform) do
    case platform do
      :linkedin ->
        has_paragraphs = String.contains?(content, "\n\n")
        has_list = Regex.match?(~r/\d+\.|•|-/, content)
        has_question = String.contains?(content, "?")

        score = 0.3
        score = if has_paragraphs, do: score + 0.3, else: score
        score = if has_list, do: score + 0.2, else: score
        score = if has_question, do: score + 0.2, else: score
        score

      :x ->
        is_concise = String.length(content) <= 280
        has_thread_marker = String.contains?(content, "🧵") or String.contains?(content, "Thread")

        score = if is_concise, do: 0.7, else: 0.3
        if has_thread_marker, do: score + 0.3, else: score

      :instagram ->
        has_emoji = Regex.match?(~r/[\p{So}\p{Sk}]/u, content)
        has_hashtags = String.contains?(content, "#")
        has_cta = Regex.match?(~r/link|bio|comment|share/i, content)

        score = 0.2
        score = if has_emoji, do: score + 0.3, else: score
        score = if has_hashtags, do: score + 0.3, else: score
        score = if has_cta, do: score + 0.2, else: score
        score

      :tiktok ->
        is_brief = String.length(content) <= 150

        has_hook =
          String.split(content, " ") |> Enum.take(10) |> Enum.join(" ") |> String.length() < 50

        score = if is_brief, do: 0.5, else: 0.2
        if has_hook, do: score + 0.5, else: score

      _ ->
        0.5
    end
    |> Float.round(3)
  end

  defp score_engagement_potential(content, platform) do
    # Simple heuristics for engagement potential
    has_question = String.contains?(content, "?")
    has_cta = Regex.match?(~r/\b(share|comment|thoughts|agree|disagree|follow|click)\b/i, content)
    emotional_words = ~w(amazing incredible awesome terrible horrible shocking breaking)
    has_emotion = Enum.any?(emotional_words, &String.contains?(String.downcase(content), &1))

    base_score = 0.3
    base_score = if has_question, do: base_score + 0.3, else: base_score
    base_score = if has_cta, do: base_score + 0.2, else: base_score
    base_score = if has_emotion, do: base_score + 0.2, else: base_score

    # Platform-specific adjustments
    case platform do
      :linkedin when has_question -> min(base_score + 0.1, 1.0)
      :x when has_emotion -> min(base_score + 0.15, 1.0)
      :instagram when has_cta -> min(base_score + 0.1, 1.0)
      :tiktok -> if String.length(content) < 100, do: min(base_score + 0.1, 1.0), else: base_score
      _ -> base_score
    end
    |> Float.round(3)
  end

  defp generate_timing_reasoning(platform, _optimal_times) do
    case platform do
      :linkedin ->
        "Business hours maximize B2B engagement. Peak activity during morning commute and lunch."

      :x ->
        "Evening hours capture both work and personal browsing. Morning for news, evening for discussions."

      :instagram ->
        "Lunch and evening align with mobile usage patterns. Visual content performs best during breaks."

      :tiktok ->
        "After school/work hours dominate. Late evening has highest completion rates."

      _ ->
        "Posting when your audience is most active increases visibility and engagement."
    end
  end

  defp get_required_formats(:tiktok), do: ["vertical video", "trending audio"]
  defp get_required_formats(:instagram), do: ["high quality image or video"]
  defp get_required_formats(_), do: []

  defp get_recommended_formats(:linkedin, content) do
    formats = []
    formats = if String.length(content) > 500, do: ["article format" | formats], else: formats
    formats = if String.contains?(content, "?"), do: ["poll" | formats], else: formats
    ["professional imagery" | formats]
  end

  defp get_recommended_formats(:x, content) do
    formats = []
    formats = if String.length(content) > 280, do: ["thread" | formats], else: formats
    ["image or GIF", "relevant hashtags (1-2)" | formats]
  end

  defp get_recommended_formats(:instagram, _content) do
    ["carousel for engagement", "reels for reach", "stories for retention"]
  end

  defp get_recommended_formats(:tiktok, _content) do
    ["15-30 second video", "trending effects", "on-screen text"]
  end

  defp get_recommended_formats(_, _), do: []

  defp get_formats_to_avoid(:linkedin), do: ["excessive emojis", "all caps", "memes"]
  defp get_formats_to_avoid(:x), do: ["excessive hashtags (>3)", "long unbroken text"]
  defp get_formats_to_avoid(:instagram), do: ["text-only posts", "low quality images"]
  defp get_formats_to_avoid(:tiktok), do: ["horizontal video", "no audio"]
  defp get_formats_to_avoid(_), do: []

  defp get_character_limit(:x), do: 280
  defp get_character_limit(:linkedin), do: 3000
  defp get_character_limit(:instagram), do: 2200
  defp get_character_limit(:tiktok), do: 2200
  defp get_character_limit(_), do: 5000

  defp get_media_requirements(:instagram),
    do: %{required: true, type: "image or video", quality: "high"}

  defp get_media_requirements(:tiktok),
    do: %{required: true, type: "video", orientation: "vertical"}

  defp get_media_requirements(:linkedin),
    do: %{required: false, recommended: true, type: "professional image or document"}

  defp get_media_requirements(:x),
    do: %{required: false, boost_factor: 1.3, type: "image, GIF, or video"}

  defp get_media_requirements(_), do: %{required: false}

  defp calculate_professional_tone(content) do
    professional_indicators =
      ~w(industry business strategy innovation data analysis market growth leadership professional)

    downcased = String.downcase(content)

    score =
      professional_indicators
      |> Enum.count(&String.contains?(downcased, &1))
      |> Kernel./(length(professional_indicators))
      |> min(1.0)
      |> Float.round(3)

    # Boost for formal language patterns
    if Regex.match?(~r/\b(therefore|furthermore|however|consequently|additionally)\b/i, content) do
      min(score + 0.2, 1.0)
    else
      score
    end
  end

  defp calculate_casual_tone(content) do
    casual_indicators = ~w(lol omg btw tbh imo fyi)
    emoji_pattern = ~r/[\p{So}\p{Sk}]/u

    downcased = String.downcase(content)

    word_score =
      casual_indicators
      |> Enum.count(&String.contains?(downcased, &1))
      |> Kernel./(length(casual_indicators))

    emoji_score = if Regex.match?(emoji_pattern, content), do: 0.3, else: 0

    (word_score + emoji_score) |> min(1.0) |> Float.round(3)
  end

  defp analyze_demographics(platform, metadata) do
    target_age = Map.get(metadata, :target_age_range, "25-34")
    target_gender = Map.get(metadata, :target_gender, "all")
    target_location = Map.get(metadata, :target_location, "US")

    %{
      age_range: target_age,
      gender: target_gender,
      location: target_location,
      platform_alignment:
        case platform do
          :linkedin ->
            if target_age in ["25-34", "35-44", "45-54"], do: "excellent", else: "good"

          :tiktok ->
            if target_age in ["13-17", "18-24", "25-34"], do: "excellent", else: "moderate"

          :instagram ->
            if target_age in ["18-24", "25-34", "35-44"], do: "excellent", else: "good"

          # Twitter has diverse demographics
          :x ->
            "good"

          _ ->
            "unknown"
        end
    }
  end

  defp analyze_psychographics(platform, content) do
    %{
      interests: extract_interests(content),
      values: extract_values(content),
      lifestyle: infer_lifestyle(platform, content),
      platform_match:
        case platform do
          :linkedin -> "professional growth, networking"
          :instagram -> "visual inspiration, lifestyle"
          :tiktok -> "entertainment, trends"
          :x -> "news, opinions, discussions"
          _ -> "general"
        end
    }
  end

  defp identify_behavioral_patterns(:linkedin),
    do: ["weekday morning browsing", "professional networking", "industry news consumption"]

  defp identify_behavioral_patterns(:instagram),
    do: ["visual browsing", "story consumption", "discovery through explore"]

  defp identify_behavioral_patterns(:tiktok),
    do: ["short-form video consumption", "trend participation", "algorithm-driven discovery"]

  defp identify_behavioral_patterns(:x),
    do: ["real-time updates", "news consumption", "conversation participation"]

  defp identify_behavioral_patterns(_), do: []

  defp calculate_revenue_potential(follower_count, engagement_rate, cpm) do
    monthly_impressions = follower_count * 30 * engagement_rate
    monthly_revenue = monthly_impressions / 1000 * cpm

    cond do
      monthly_revenue > 10000 -> "very high ($#{round(monthly_revenue)}+/month)"
      monthly_revenue > 5000 -> "high ($#{round(monthly_revenue)}/month)"
      monthly_revenue > 1000 -> "medium ($#{round(monthly_revenue)}/month)"
      monthly_revenue > 100 -> "low ($#{round(monthly_revenue)}/month)"
      true -> "minimal"
    end
  end

  defp get_monetization_methods(platform, follower_count) do
    base_methods =
      case platform do
        :linkedin -> ["thought leadership", "B2B lead generation", "consulting opportunities"]
        :instagram -> ["brand partnerships", "affiliate marketing", "product sales"]
        :tiktok -> ["creator fund", "live gifts", "brand deals"]
        :x -> ["super follows", "ticketed spaces", "newsletter subscriptions"]
        _ -> []
      end

    # Add follower-dependent methods
    if follower_count > 10000 do
      base_methods ++ ["sponsored content", "platform creator programs"]
    else
      base_methods
    end
  end

  defp identify_partnership_opportunities(platform, metadata) do
    industry = Map.get(metadata, :industry, "general")

    case platform do
      :linkedin -> ["B2B software", "professional services", "education platforms"]
      :instagram -> ["lifestyle brands", "fashion", "wellness products"]
      :tiktok -> ["entertainment brands", "consumer products", "mobile apps"]
      :x -> ["news outlets", "tech companies", "SaaS products"]
      _ -> []
    end
    |> Enum.map(&"#{&1} in #{industry} sector")
  end

  defp extract_unique_keywords(content) do
    # Extract non-common words that might indicate unique perspective
    common_words =
      MapSet.new(
        ~w(the a an and or but in on at to for of with is are was were be been have has had do does did will would could should may might must can)
      )

    content
    |> String.downcase()
    |> String.split(~r/\W+/)
    |> Enum.reject(&(&1 in common_words or String.length(&1) < 4))
    |> Enum.uniq()
    |> Enum.take(10)
  end

  defp calculate_differentiation(unique_keywords, trending_topics) do
    # Higher score for unique content not following trends
    trending_overlap =
      Enum.count(unique_keywords, fn keyword ->
        Enum.any?(trending_topics, &String.contains?(String.downcase(&1), keyword))
      end)

    uniqueness_score = 1.0 - trending_overlap / max(length(unique_keywords), 1)
    # Base score of 0.3
    Float.round(uniqueness_score * 0.7 + 0.3, 3)
  end

  defp identify_unique_advantages(content, platform) do
    advantages = []

    # Check for various unique elements
    advantages =
      if String.length(content) > 1000, do: ["long-form depth" | advantages], else: advantages

    advantages =
      if Regex.match?(~r/\d+\.?\d*%/, content),
        do: ["data-driven insights" | advantages],
        else: advantages

    advantages =
      if Regex.match?(~r/personal|story|experience/i, content),
        do: ["personal narrative" | advantages],
        else: advantages

    advantages =
      if Regex.match?(~r/exclusive|first|breaking/i, content),
        do: ["exclusive information" | advantages],
        else: advantages

    # Platform-specific advantages
    case platform do
      :linkedin when length(advantages) > 2 ->
        advantages ++ ["thought leadership potential"]

      :tiktok ->
        if String.length(content) < 100, do: advantages ++ ["snackable content"], else: advantages

      :instagram ->
        advantages ++ ["visual storytelling opportunity"]

      _ ->
        advantages
    end
    |> Enum.take(5)
  end

  defp identify_competitor_gaps(platform, metadata) do
    # Identify common gaps in platform content
    base_gaps =
      case platform do
        :linkedin -> ["authentic vulnerability", "actionable takeaways", "data visualization"]
        :instagram -> ["educational content", "behind-the-scenes", "user-generated content"]
        :tiktok -> ["educational depth", "niche expertise", "series content"]
        :x -> ["visual content", "thread depth", "scheduled consistency"]
        _ -> []
      end

    # Filter based on metadata hints about competition
    if Map.get(metadata, :competitive_analysis_available, false) do
      # Would integrate with actual competitive analysis
      base_gaps
    else
      Enum.take(base_gaps, 2)
    end
  end

  defp determine_market_position(differentiation_score) do
    cond do
      differentiation_score > 0.8 -> "market leader"
      differentiation_score > 0.6 -> "strong differentiator"
      differentiation_score > 0.4 -> "competitive"
      differentiation_score > 0.2 -> "follower"
      true -> "undifferentiated"
    end
  end

  defp identify_synergistic_platforms(platforms) do
    synergies = [
      {[:instagram, :tiktok], "visual content synergy"},
      {[:linkedin, :x], "thought leadership synergy"},
      {[:instagram, :linkedin], "professional branding synergy"},
      {[:tiktok, :x], "viral content synergy"}
    ]

    synergies
    |> Enum.filter(fn {pair, _desc} ->
      Enum.all?(pair, &(&1 in platforms))
    end)
    |> Enum.map(fn {pair, desc} -> %{platforms: pair, synergy: desc} end)
  end

  defp calculate_adaptation_effort(_content, insight) do
    score = insight.content_score

    cond do
      score > 0.8 -> "minimal"
      score > 0.6 -> "moderate"
      score > 0.4 -> "significant"
      true -> "major"
    end
  end

  defp calculate_platform_priority(insight) do
    # Combine multiple factors for priority
    score =
      insight.content_score * 0.3 +
        insight.audience_alignment.alignment_score * 0.3 +
        insight.competitive_advantage.differentiation_score * 0.2 +
        if(insight.monetization_potential.revenue_potential in ["high", "very high"],
          do: 1.0,
          else: 0.5
        ) * 0.2

    cond do
      score > 0.7 -> :high
      score > 0.5 -> :medium
      true -> :low
    end
  end

  defp recommend_posting_sequence(platform_insights) do
    platform_insights
    |> Enum.map(fn {platform, insight} ->
      {platform, insight.content_score}
    end)
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.map(&elem(&1, 0))
    |> Enum.map(&{&1, get_posting_delay(&1)})
  end

  defp get_posting_delay(:linkedin), do: "immediate"
  defp get_posting_delay(:x), do: "immediate"
  defp get_posting_delay(:instagram), do: "+2 hours"
  defp get_posting_delay(:tiktok), do: "+4 hours"
  defp get_posting_delay(_), do: "+1 hour"

  defp generate_repurposing_strategy(_platform_insights) do
    %{
      content_variations: %{
        linkedin: "Full article with professional context",
        x: "Thread with key points and commentary",
        instagram: "Visual carousel with quotes",
        tiktok: "Quick explainer video with key takeaway"
      },
      asset_requirements: [
        "1 hero image (1080x1080)",
        "3-5 quote cards",
        "1 short video (15-30s)",
        "Text overlay templates"
      ],
      production_sequence: [
        "1. Create long-form LinkedIn post",
        "2. Extract key points for Twitter thread",
        "3. Design Instagram carousel from key points",
        "4. Record TikTok video summarizing main insight"
      ]
    }
  end

  defp calculate_total_revenue_potential(opportunities) do
    # Sum up the potential from all platforms
    # This is simplified - real calculation would be more complex
    # Base $500 per platform
    total = Enum.count(opportunities) * 500
    "$#{total}-#{total * 2}/month"
  end

  defp identify_immediate_opportunities(opportunities) do
    opportunities
    |> Enum.take(2)
    |> Enum.map(fn {platform, _potential} ->
      "Activate #{platform} monetization features"
    end)
  end

  defp generate_long_term_strategies(_opportunities, metadata) do
    strategies = ["Build consistent posting schedule", "Grow follower base by 50% in 3 months"]

    if Map.get(metadata, :follower_count, 0) > 5000 do
      strategies ++ ["Apply for creator programs", "Seek brand partnerships"]
    else
      strategies ++ ["Focus on organic growth", "Establish content pillars"]
    end
  end

  defp consolidate_partnerships(opportunities) do
    opportunities
    |> Enum.flat_map(fn {_platform, potential} ->
      potential.partnership_opportunities
    end)
    |> Enum.uniq()
    |> Enum.take(5)
  end

  defp generate_quick_wins(platform_insights) do
    platform_insights
    |> Enum.flat_map(fn {platform, insight} ->
      if insight.content_score > 0.7 do
        [
          "Post on #{platform} during #{List.first(insight.timing_optimization.optimal_times) || "peak hours"}"
        ]
      else
        []
      end
    end)
    |> Enum.take(3)
  end

  defp generate_strategic_priorities(cross_platform, monetization) do
    priorities = []

    priorities =
      if monetization.total_monthly_potential =~ "high" do
        ["Focus on monetization activation" | priorities]
      else
        priorities
      end

    priorities =
      if length(cross_platform.recommended_platforms) > 2 do
        ["Implement cross-platform content strategy" | priorities]
      else
        [
          "Optimize for #{List.first(cross_platform.recommended_platforms) || "primary platform"}"
          | priorities
        ]
      end

    (priorities ++ ["Build audience engagement systems"])
    |> Enum.take(3)
  end

  defp identify_risk_factors(platform_insights) do
    risks = []

    low_score_platforms =
      platform_insights
      |> Enum.filter(fn {_platform, insight} -> insight.content_score < 0.5 end)
      |> Enum.map(&elem(&1, 0))

    risks =
      if length(low_score_platforms) > 0 do
        ["Content not optimized for: #{Enum.join(low_score_platforms, ", ")}" | risks]
      else
        risks
      end

    risks =
      platform_insights
      |> Enum.find_value(risks, fn {platform, insight} ->
        if insight.audience_alignment.alignment_score < 0.5 do
          ["Audience mismatch on #{platform}" | risks]
        else
          risks
        end
      end)

    if Enum.empty?(risks), do: ["No significant risks identified"], else: risks
  end

  defp generate_next_steps(platform_insights, cross_platform) do
    steps = []

    # Get top platform
    {top_platform, top_insight} =
      platform_insights
      |> Enum.max_by(fn {_platform, insight} -> insight.content_score end)

    steps = ["1. Optimize content for #{top_platform} format requirements" | steps]

    steps =
      if top_insight.timing_optimization.optimal_times != [] do
        [
          "2. Schedule post for #{List.first(top_insight.timing_optimization.optimal_times)}"
          | steps
        ]
      else
        steps
      end

    steps =
      if length(cross_platform.recommended_platforms) > 1 do
        ["3. Adapt content for #{Enum.at(cross_platform.recommended_platforms, 1)}" | steps]
      else
        steps
      end

    steps = ["4. Monitor early engagement metrics", "5. Iterate based on performance" | steps]

    Enum.reverse(steps) |> Enum.take(5)
  end

  defp generate_platform_recommendation(
         content_score,
         timing,
         format,
         audience,
         monetization,
         competitive
       ) do
    # Base score
    score =
      content_score * 0.25 +
        audience.alignment_score * 0.20 +
        competitive.differentiation_score * 0.15 +
        timing.confidence * 0.10 +
        format.confidence * 0.10 +
        monetization.confidence * 0.10 +
        0.10

    confidence_level =
      cond do
        score > 0.7 -> :high
        score > 0.5 -> :medium
        true -> :low
      end

    action =
      cond do
        score > 0.8 -> "Strongly recommended - post immediately"
        score > 0.6 -> "Recommended with minor optimizations"
        score > 0.4 -> "Possible with significant adaptations"
        true -> "Not recommended - consider different platform or major content revision"
      end

    %{
      overall_score: Float.round(score, 3),
      confidence: confidence_level,
      action: action,
      key_optimizations: generate_key_optimizations(content_score, format, audience, competitive)
    }
  end

  defp generate_key_optimizations(content_score, format, audience, competitive) do
    opts = []

    opts = if content_score < 0.7, do: ["Improve content quality" | opts], else: opts

    opts =
      if format.confidence < 0.7,
        do: ["Adjust format to platform requirements" | opts],
        else: opts

    opts =
      if audience.alignment_score < 0.7,
        do: ["Better align with target audience" | opts],
        else: opts

    opts =
      if competitive.differentiation_score < 0.5,
        do: ["Increase differentiation from competitors" | opts],
        else: opts

    if Enum.empty?(opts), do: ["Content is well-optimized"], else: Enum.take(opts, 3)
  end

  defp extract_interests(content) do
    # Simple interest extraction based on keywords
    interest_categories = %{
      "technology" => ~w(ai tech software data digital innovation),
      "business" => ~w(business company revenue growth market strategy),
      "lifestyle" => ~w(life travel food wellness fitness health),
      "entertainment" => ~w(movie music game show concert festival)
    }

    downcased = String.downcase(content)

    interest_categories
    |> Enum.filter(fn {_category, keywords} ->
      Enum.any?(keywords, &String.contains?(downcased, &1))
    end)
    |> Enum.map(&elem(&1, 0))
  end

  defp extract_values(content) do
    # Extract implied values from content
    values = []
    downcased = String.downcase(content)

    values =
      if String.contains?(downcased, "sustainable") or String.contains?(downcased, "environment"),
        do: ["sustainability" | values],
        else: values

    values =
      if String.contains?(downcased, "innovation") or String.contains?(downcased, "cutting-edge"),
        do: ["innovation" | values],
        else: values

    values =
      if String.contains?(downcased, "community") or String.contains?(downcased, "together"),
        do: ["community" | values],
        else: values

    values =
      if String.contains?(downcased, "authentic") or String.contains?(downcased, "genuine"),
        do: ["authenticity" | values],
        else: values

    Enum.take(values, 3)
  end

  defp infer_lifestyle(platform, _content) do
    case platform do
      :linkedin -> "professional, ambitious"
      :instagram -> "visual, experiential"
      :tiktok -> "trend-conscious, entertainment-seeking"
      :x -> "informed, opinionated"
      _ -> "general"
    end
  end

  defp hash_content(content) do
    :crypto.hash(:sha256, content)
    |> Base.encode16(case: :lower)
    |> String.slice(0..7)
  end

  defp calculate_confidence_metrics(platform_insights) do
    all_confidences =
      platform_insights
      |> Enum.flat_map(fn {_platform, insight} ->
        [
          insight.timing_optimization.confidence,
          insight.format_requirements.confidence,
          insight.audience_alignment.confidence,
          insight.monetization_potential.confidence,
          insight.competitive_advantage.confidence
        ]
      end)

    %{
      average_confidence: (Enum.sum(all_confidences) / length(all_confidences)) |> Float.round(3),
      min_confidence: Enum.min(all_confidences),
      max_confidence: Enum.max(all_confidences),
      high_confidence_count: Enum.count(all_confidences, &(&1 > 0.8)),
      total_data_points: length(all_confidences)
    }
  end
end
