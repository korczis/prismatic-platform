# Counterfactual Implementation Plan
**Quick-Win Expansion from 9 to 20+ Types**
**Timeline**: 2 weeks for Phase 1, 4-6 weeks for complete implementation
**Priority**: HIGH - Direct user value creation

## Phase 1: Immediate Expansion (Week 1)

### Step 1: Remove Artificial Constraints
```elixir
# 1. Fix ResponseFormatter to expose all counterfactuals
# File: lib/sparkline/analysis/response_formatter.ex
defp format_counterfactuals(result) do
  scenarios = get_in(result, [:counterfactuals, :scenarios]) || []

  # Remove the Enum.take(3) limit
  Enum.map(scenarios, fn scenario ->
    %{
      change: scenario[:modification_type] || scenario[:description],
      delta: Float.round(Map.get(scenario, :predicted_improvement, 0), 2),
      explanation: generate_counterfactual_explanation(scenario),
      confidence: Map.get(scenario, :confidence, 0.7),
      effort: Map.get(scenario, :effort_level, "medium"),
      category: Map.get(scenario, :category, "optimization")
    }
  end)
end

# 2. Increase CounterfactualEngine limit from 5 to 10
# File: lib/sparkline/core/counterfactual_engine.ex, line 326
|> Enum.take(10)  # Increased from 5
```

### Step 2: Add Psychological Triggers (NEW)
```elixir
# Add to CounterfactualEngine

@psychological_triggers %{
  "fomo" => %{
    multiplier: 1.35,
    confidence: 0.82,
    effort: "low",
    keywords: ["missing out", "limited", "exclusive", "only"],
    example: "Only 24 hours left to..."
  },
  "social_proof" => %{
    multiplier: 1.28,
    confidence: 0.85,
    effort: "low",
    keywords: ["everyone", "thousand", "popular", "trending"],
    example: "Join 10,000+ professionals who..."
  },
  "curiosity_gap" => %{
    multiplier: 1.42,
    confidence: 0.78,
    effort: "medium",
    keywords: ["secret", "revealed", "discover", "hidden"],
    example: "The hidden strategy that..."
  },
  "authority" => %{
    multiplier: 1.20,
    confidence: 0.83,
    effort: "low",
    keywords: ["expert", "proven", "research", "study"],
    example: "Harvard study reveals..."
  },
  "urgency" => %{
    multiplier: 1.25,
    confidence: 0.80,
    effort: "low",
    keywords: ["now", "today", "immediately", "quick"],
    example: "Act now before..."
  }
}

defp generate_psychological_counterfactual(base_distribution, content_features) do
  content = content_features[:content] || ""

  missing_triggers = detect_missing_psychological_triggers(content)

  Enum.map(missing_triggers, fn {trigger_type, data} ->
    create_counterfactual(
      "psychological_#{trigger_type}",
      "Add #{humanize_trigger(trigger_type)} element",
      data.multiplier,
      data.confidence,
      data.effort,
      %{
        before: "Current content lacks psychological triggers",
        after: "Add: #{data.example}",
        implementation: generate_trigger_implementation(trigger_type, content),
        effort: data.effort,
        cost: "$0"
      },
      base_distribution
    )
  end)
end
```

### Step 3: Add Visual Optimization (NEW)
```elixir
@visual_optimizations %{
  "thumbnail_optimization" => %{
    multiplier: 1.40,
    confidence: 0.85,
    effort: "medium",
    description: "Create eye-catching thumbnail"
  },
  "color_psychology" => %{
    multiplier: 1.22,
    confidence: 0.78,
    effort: "low",
    description: "Use high-contrast colors"
  },
  "face_in_thumbnail" => %{
    multiplier: 1.35,
    confidence: 0.88,
    effort: "medium",
    description: "Add human face to thumbnail"
  },
  "text_overlay" => %{
    multiplier: 1.18,
    confidence: 0.82,
    effort: "low",
    description: "Add bold text overlay"
  },
  "infographic_format" => %{
    multiplier: 1.30,
    confidence: 0.81,
    effort: "high",
    description: "Convert to infographic"
  }
}

defp generate_visual_counterfactual(base_distribution, content_features, platform) do
  # Detect if content has images
  has_images = content_features[:has_images] || false

  applicable_optimizations =
    if has_images do
      # Suggest improvements to existing images
      ["thumbnail_optimization", "color_psychology", "text_overlay"]
    else
      # Suggest adding visual elements
      ["infographic_format", "face_in_thumbnail"]
    end

  Enum.map(applicable_optimizations, fn opt_type ->
    data = @visual_optimizations[opt_type]
    create_counterfactual(
      "visual_#{opt_type}",
      data.description,
      data.multiplier,
      data.confidence,
      data.effort,
      generate_visual_implementation(opt_type, platform),
      base_distribution
    )
  end)
end
```

### Step 4: Add Engagement Mechanics (NEW)
```elixir
@engagement_mechanics %{
  "poll_integration" => %{
    multiplier: 1.18,
    confidence: 0.85,
    effort: "low",
    platforms: ["linkedin", "x", "instagram"],
    example: "What's your take? A) Option 1 B) Option 2"
  },
  "question_ending" => %{
    multiplier: 1.22,
    confidence: 0.87,
    effort: "low",
    platforms: ["all"],
    example: "What's your experience with this?"
  },
  "challenge_creation" => %{
    multiplier: 1.35,
    confidence: 0.75,
    effort: "medium",
    platforms: ["tiktok", "instagram"],
    example: "Try this for 7 days and share results"
  },
  "reply_bait" => %{
    multiplier: 1.20,
    confidence: 0.80,
    effort: "low",
    platforms: ["x", "threads"],
    example: "Wrong answers only 👇"
  },
  "share_trigger" => %{
    multiplier: 1.25,
    confidence: 0.78,
    effort: "low",
    platforms: ["all"],
    example: "Tag someone who needs to see this"
  }
}

defp generate_engagement_counterfactual(base_distribution, content_features, platform) do
  applicable_mechanics =
    @engagement_mechanics
    |> Enum.filter(fn {_, data} ->
      platform in data.platforms or "all" in data.platforms
    end)
    |> Enum.reject(fn {type, _} ->
      already_has_mechanic?(content_features, type)
    end)
    |> Enum.take(3)

  Enum.map(applicable_mechanics, fn {mechanic_type, data} ->
    create_counterfactual(
      "engagement_#{mechanic_type}",
      "Add #{humanize_mechanic(mechanic_type)}",
      data.multiplier,
      data.confidence,
      data.effort,
      %{
        before: "No interactive elements",
        after: data.example,
        platform_specific: platform,
        effort: data.effort
      },
      base_distribution
    )
  end)
end
```

### Step 5: Enhanced Platform-Specific (EXPAND EXISTING)
```elixir
# Add to existing platform optimizations

@platform_specific_features %{
  "linkedin" => %{
    "document_post" => %{multiplier: 1.30, confidence: 0.85, effort: "medium"},
    "native_video" => %{multiplier: 1.25, confidence: 0.82, effort: "high"},
    "newsletter_mention" => %{multiplier: 1.20, confidence: 0.78, effort: "low"},
    "employee_advocacy" => %{multiplier: 1.18, confidence: 0.80, effort: "medium"}
  },
  "instagram" => %{
    "reels_format" => %{multiplier: 1.45, confidence: 0.85, effort: "high"},
    "collab_post" => %{multiplier: 1.25, confidence: 0.82, effort: "medium"},
    "location_tag" => %{multiplier: 1.18, confidence: 0.88, effort: "low"},
    "story_teaser" => %{multiplier: 1.15, confidence: 0.80, effort: "low"}
  },
  "tiktok" => %{
    "trending_sound" => %{multiplier: 1.38, confidence: 0.82, effort: "low"},
    "duet_opportunity" => %{multiplier: 1.30, confidence: 0.78, effort: "medium"},
    "effect_usage" => %{multiplier: 1.20, confidence: 0.75, effort: "low"},
    "hook_optimization" => %{multiplier: 1.45, confidence: 0.85, effort: "medium"}
  },
  "x" => %{
    "thread_format" => %{multiplier: 1.25, confidence: 0.85, effort: "medium"},
    "quote_tweet" => %{multiplier: 1.15, confidence: 0.80, effort: "low"},
    "spaces_promotion" => %{multiplier: 1.18, confidence: 0.75, effort: "medium"},
    "community_notes" => %{multiplier: 1.12, confidence: 0.70, effort: "low"}
  }
}

defp generate_enhanced_platform_counterfactual(base_distribution, content_features, platform) do
  platform_features = @platform_specific_features[platform] || %{}

  applicable_features =
    platform_features
    |> Enum.reject(fn {feature, _} ->
      already_using_feature?(content_features, feature)
    end)
    |> Enum.sort_by(fn {_, data} -> data.multiplier end, :desc)
    |> Enum.take(3)

  Enum.map(applicable_features, fn {feature, data} ->
    create_counterfactual(
      "platform_#{platform}_#{feature}",
      "Use #{platform}'s #{humanize_feature(feature)}",
      data.multiplier,
      data.confidence,
      data.effort,
      generate_platform_feature_guide(platform, feature),
      base_distribution
    )
  end)
end
```

### Step 6: Add Trending & Timing Intelligence (NEW)
```elixir
@trending_strategies %{
  "newsjacking" => %{
    multiplier: 1.35,
    confidence: 0.75,
    effort: "medium",
    description: "Tie content to breaking news"
  },
  "seasonal_alignment" => %{
    multiplier: 1.20,
    confidence: 0.82,
    effort: "low",
    description: "Align with seasonal trends"
  },
  "meme_integration" => %{
    multiplier: 1.28,
    confidence: 0.70,
    effort: "medium",
    description: "Incorporate trending meme format"
  },
  "event_tie_in" => %{
    multiplier: 1.25,
    confidence: 0.78,
    effort: "low",
    description: "Connect to upcoming event"
  },
  "trend_participation" => %{
    multiplier: 1.40,
    confidence: 0.73,
    effort: "low",
    description: "Join trending conversation"
  }
}

defp generate_trending_counterfactual(base_distribution, content_features, platform) do
  # In production, this would call external trend API
  current_trends = detect_current_trends(platform)

  applicable_trends =
    current_trends
    |> Enum.filter(fn trend ->
      content_could_align(content_features, trend)
    end)
    |> Enum.take(2)

  Enum.map(applicable_trends, fn trend ->
    strategy = determine_trend_strategy(trend)
    data = @trending_strategies[strategy]

    create_counterfactual(
      "trending_#{strategy}",
      "#{data.description}: #{trend.name}",
      data.multiplier,
      data.confidence,
      data.effort,
      %{
        before: "No trend alignment",
        after: "Reference: #{trend.example}",
        trending_until: trend.expires_at,
        search_volume: trend.volume
      },
      base_distribution
    )
  end)
end
```

## Phase 2: Integration Updates (Week 2)

### Update Main Analysis Pipeline
```elixir
# lib/sparkline/analysis/core_engine.ex
def generate_all_scenarios(base_distribution, content_features, platform, current_time) do
  [
    # Existing (keep all 9)
    generate_headline_counterfactual(base_distribution, content_features),
    generate_timing_counterfactual(base_distribution, platform, current_time),
    generate_platform_counterfactual(base_distribution, content_features, platform),
    generate_hashtag_counterfactual(base_distribution, content_features, platform),
    generate_format_counterfactual(base_distribution, content_features, platform),
    generate_tone_counterfactual(base_distribution, content_features, platform),
    generate_cta_counterfactual(base_distribution, content_features),
    generate_structure_counterfactual(base_distribution, content_features, platform),
    generate_audience_counterfactual(base_distribution, content_features, platform),

    # New additions (11 new types)
    generate_psychological_counterfactual(base_distribution, content_features),
    generate_visual_counterfactual(base_distribution, content_features, platform),
    generate_engagement_counterfactual(base_distribution, content_features, platform),
    generate_enhanced_platform_counterfactual(base_distribution, content_features, platform),
    generate_trending_counterfactual(base_distribution, content_features, platform),
    generate_seo_counterfactual(base_distribution, content_features),
    generate_storytelling_counterfactual(base_distribution, content_features),
    generate_data_integration_counterfactual(base_distribution, content_features),
    generate_community_counterfactual(base_distribution, content_features, platform),
    generate_amplification_counterfactual(base_distribution, platform),
    generate_accessibility_counterfactual(base_distribution, content_features)
  ]
  |> List.flatten()
  |> Enum.reject(&is_nil/1)
  |> apply_intelligent_filtering()  # New: Smart filtering
  |> Enum.take(15)  # Increased from 5 to 15
end

# New: Intelligent filtering to ensure diversity
defp apply_intelligent_filtering(counterfactuals) do
  counterfactuals
  |> group_by_category()
  |> ensure_category_diversity()  # Max 3 per category
  |> balance_effort_levels()       # Mix of low/medium/high
  |> prioritize_by_impact()
  |> add_dependency_ordering()     # Some depend on others
end
```

### Update API Response Schema
```elixir
# lib/sparkline_web/schemas/sparkline_analyze_api.ex
defmodule SparklineWeb.Schemas.CounterfactualResponse do
  require OpenApiSpex
  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "CounterfactualResponse",
    description: "Comprehensive counterfactual recommendations",
    type: :object,
    properties: %{
      summary: %Schema{
        type: :object,
        properties: %{
          total_generated: %Schema{type: :integer},
          categories_covered: %Schema{
            type: :array,
            items: %Schema{type: :string}
          },
          estimated_impact: %Schema{type: :string},
          implementation_time: %Schema{type: :string}
        }
      },
      recommendations: %Schema{
        type: :object,
        properties: %{
          immediate: %Schema{
            type: :array,
            items: CounterfactualScenario,
            description: "Quick wins (< 5 min)"
          },
          short_term: %Schema{
            type: :array,
            items: CounterfactualScenario,
            description: "Today's improvements"
          },
          strategic: %Schema{
            type: :array,
            items: CounterfactualScenario,
            description: "Long-term optimizations"
          }
        }
      },
      by_category: %Schema{
        type: :object,
        additionalProperties: %Schema{
          type: :array,
          items: CounterfactualScenario
        }
      }
    }
  })
end
```

## Testing Strategy

### Unit Tests for New Counterfactuals
```elixir
# test/sparkline/core/counterfactual_engine_expanded_test.exs
defmodule Sparkline.Core.CounterfactualEngineExpandedTest do
  use ExUnit.Case
  alias Sparkline.Core.CounterfactualEngine

  describe "psychological triggers" do
    test "detects missing FOMO elements" do
      content_features = %{content: "New product launch"}
      result = CounterfactualEngine.generate_psychological_counterfactual(
        %{}, content_features
      )

      assert Enum.any?(result, fn c ->
        c.change == "psychological_fomo"
      end)
    end

    test "suggests social proof when lacking" do
      content_features = %{content: "Try our service"}
      result = CounterfactualEngine.generate_psychological_counterfactual(
        %{}, content_features
      )

      assert Enum.any?(result, fn c ->
        c.change == "psychological_social_proof"
      end)
    end
  end

  describe "visual optimizations" do
    test "suggests thumbnail for image posts" do
      content_features = %{has_images: true}
      result = CounterfactualEngine.generate_visual_counterfactual(
        %{}, content_features, "instagram"
      )

      assert Enum.any?(result, fn c ->
        String.starts_with?(c.change, "visual_")
      end)
    end
  end

  describe "diversity and filtering" do
    test "returns diverse categories" do
      # Test that we don't get all recommendations from one category
      result = CounterfactualEngine.analyze(
        base_distribution(),
        rich_content_features(),
        "linkedin"
      )

      categories =
        result.counterfactuals
        |> Enum.map(fn c -> extract_category(c.change) end)
        |> Enum.uniq()

      assert length(categories) >= 4
    end

    test "balances effort levels" do
      result = CounterfactualEngine.analyze(
        base_distribution(),
        rich_content_features(),
        "x"
      )

      effort_distribution =
        result.counterfactuals
        |> Enum.group_by(fn c -> c.effort_level end)

      assert Map.has_key?(effort_distribution, "low")
      assert Map.has_key?(effort_distribution, "medium")
    end
  end
end
```

## Rollout Plan

### Week 1: Foundation
- [ ] Remove ResponseFormatter cap (1 hour)
- [ ] Increase CounterfactualEngine limit (1 hour)
- [ ] Add psychological triggers (1 day)
- [ ] Add visual optimizations (1 day)
- [ ] Add engagement mechanics (1 day)
- [ ] Test & QA (1 day)

### Week 2: Enhancement
- [ ] Enhanced platform features (2 days)
- [ ] Trending integration (1 day)
- [ ] Intelligent filtering (1 day)
- [ ] API response updates (1 day)

### Success Metrics
- **Week 1**: 10 counterfactuals available (from 3)
- **Week 2**: 15 counterfactuals with smart filtering
- **Engagement lift**: Target +40% (from +20%)
- **User feedback**: "Much more valuable" responses

## Configuration Flags
```elixir
# config/config.exs
config :sparkline, :counterfactuals,
  max_recommendations: System.get_env("MAX_COUNTERFACTUALS", "15"),
  enable_psychological: true,
  enable_visual: true,
  enable_trending: System.get_env("ENABLE_TRENDING", "false"),
  diversity_enforcement: true,
  min_confidence: 0.70
```

## Backward Compatibility
The implementation maintains full backward compatibility:
- Existing API consumers still work
- Default response structure preserved
- New fields are additive only
- Feature flags for gradual rollout

## Next Steps
1. Review and approve implementation plan
2. Create feature branch: `feature/expanded-counterfactuals`
3. Implement Phase 1 (Week 1 items)
4. Deploy to staging for testing
5. A/B test with subset of users
6. Full rollout based on metrics

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
