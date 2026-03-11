defmodule Sparkline.Analysis.PlatformAdapter do
  @moduledoc """
  Adapts analysis results to platform-specific requirements and best practices.
  """

  alias Sparkline.Core.PlatformLimits

  @doc """
  Adapts analysis results to a specific platform's requirements.
  """
  def adapt(platform, epistemic_result, content) do
    # Normalize platform (threads -> facebook)
    platform_key =
      platform
      |> String.downcase()
      |> PlatformLimits.normalize_platform()

    limits = PlatformLimits.get_limits(platform_key) || %{}

    # Convert new format to old format for compatibility
    limits = convert_limits_format(limits)

    %{
      platform: platform,
      limits: limits,
      optimization_suggestions:
        get_optimization_suggestions(platform_key, content, epistemic_result),
      content_edits: suggest_edits(platform_key, content, limits),
      best_practices: get_best_practices(platform_key),
      predicted_performance: predict_platform_performance(platform_key, epistemic_result)
    }
  end

  defp get_optimization_suggestions("x", content, epistemic_result) do
    suggestions = []

    # Character count optimization
    char_count = String.length(content)
    char_limit = PlatformLimits.get_character_limit(:x)

    suggestions =
      if char_count > char_limit do
        suggestions ++ ["Shorten content to fit #{char_limit} character limit"]
      else
        suggestions
      end

    # Thread suggestion
    suggestions =
      if char_count > 500 do
        suggestions ++ ["Consider breaking into a thread for better engagement"]
      else
        suggestions
      end

    # Media suggestion
    suggestions =
      if epistemic_result.confidence < 0.7 do
        suggestions ++ ["Add an image or video to increase engagement by 30-50%"]
      else
        suggestions
      end

    # Timing
    suggestions ++ ["Post during peak hours (9-10am or 7-9pm local time)"]
  end

  defp get_optimization_suggestions("twitter", content, epistemic_result) do
    get_optimization_suggestions("x", content, epistemic_result)
  end

  defp get_optimization_suggestions("instagram", content, _epistemic_result) do
    suggestions = []

    # Hashtag optimization
    hashtag_count = Enum.count(Regex.scan(~r/#\w+/, content))

    suggestions =
      cond do
        hashtag_count < 5 ->
          # Wave 4 fix: Adjusted hashtag recommendation
          suggestions ++ ["Add 5-8 relevant hashtags for better discovery"]

        hashtag_count > 30 ->
          suggestions ++ ["Reduce hashtags to 30 or fewer"]

        true ->
          suggestions
      end

    # Caption structure
    suggestions =
      if not String.contains?(content, "\n") do
        suggestions ++ ["Add line breaks for better readability"]
      else
        suggestions
      end

    # Call-to-action
    suggestions =
      if not Regex.match?(~r/\b(link|bio|comment|share|save|follow)\b/i, content) do
        suggestions ++ ["Add a clear call-to-action"]
      else
        suggestions
      end

    # Carousel suggestion
    suggestions ++ ["Consider carousel posts for 3x higher engagement"]
  end

  defp get_optimization_suggestions("tiktok", content, epistemic_result) do
    suggestions = []

    # Hook optimization
    suggestions = suggestions ++ ["Place your hook in the first 3 seconds"]

    # Trend participation
    suggestions =
      if epistemic_result.signals_strength != :strong do
        suggestions ++ ["Participate in trending sounds or challenges"]
      else
        suggestions
      end

    # Caption brevity
    suggestions =
      if String.length(content) > 150 do
        suggestions ++ ["Keep caption brief - let the video tell the story"]
      else
        suggestions
      end

    suggestions ++ ["Use trending audio for 20% more reach"]
  end

  defp get_optimization_suggestions("linkedin", content, _epistemic_result) do
    suggestions = []

    # Professional tone
    suggestions =
      if not Regex.match?(~r/\b(professional|industry|business|career)\b/i, content) do
        suggestions ++ ["Add professional context or industry insights"]
      else
        suggestions
      end

    # Format suggestion
    suggestions =
      if String.length(content) > 500 do
        suggestions ++ ["Break into paragraphs with clear headers"]
      else
        suggestions
      end

    # Engagement prompt
    suggestions =
      if not String.contains?(content, "?") do
        suggestions ++ ["End with a question to encourage discussion"]
      else
        suggestions
      end

    suggestions ++ ["Post Tuesday-Thursday for highest B2B engagement"]
  end

  defp get_optimization_suggestions("facebook", content, epistemic_result) do
    suggestions = []

    # Media suggestion for Facebook
    suggestions =
      if epistemic_result.confidence < 0.8 do
        suggestions ++ ["Add images or video for higher Facebook engagement"]
      else
        suggestions
      end

    # Call-to-action
    suggestions =
      if not Regex.match?(~r/\b(share|comment|like|react)\b/i, content) do
        suggestions ++ ["Include engagement prompts for Facebook interactions"]
      else
        suggestions
      end

    # Optimal length for Facebook
    suggestions =
      if String.length(content) < 100 or String.length(content) > 500 do
        suggestions ++ ["Aim for 100-500 characters for optimal Facebook engagement"]
      else
        suggestions
      end

    suggestions ++ ["Post during peak hours (1-3pm weekdays) for Facebook reach"]
  end

  defp get_optimization_suggestions(_, _content, _epistemic_result) do
    ["Optimize content for your target platform"]
  end

  # Convert PlatformLimits format to legacy format for backward compatibility
  defp convert_limits_format(limits) do
    %{
      char_limit: Map.get(limits, :characters, 5000),
      hashtag_limit: Map.get(limits, :hashtags, 10),
      media_recommended: Map.get(limits, :media_recommended, false),
      media_required: Map.get(limits, :media_required, false),
      video_required: Map.get(limits, :video_required, false),
      professional_tone: Map.get(limits, :professional_tone, false)
    }
  end

  defp suggest_edits(_platform, content, limits) do
    edits = []

    # Character limit check
    char_limit = Map.get(limits, :char_limit, 5000)

    edits =
      if String.length(content) > char_limit do
        edits ++
          [
            %{
              type: :trim,
              reason: "Exceeds platform character limit",
              suggestion: "Trim to #{char_limit} characters",
              preview: String.slice(content, 0, char_limit - 3) <> "..."
            }
          ]
      else
        edits
      end

    # Hashtag optimization
    hashtag_limit = Map.get(limits, :hashtag_limit, 30)
    hashtags = Regex.scan(~r/#\w+/, content) |> List.flatten()
    hashtag_count = Enum.count(hashtags)

    if hashtag_count > hashtag_limit do
      edits ++
        [
          %{
            type: :hashtags,
            reason: "Too many hashtags",
            suggestion: "Reduce to #{hashtag_limit} most relevant hashtags",
            current_count: hashtag_count
          }
        ]
    else
      edits
    end
  end

  defp get_best_practices("x") do
    [
      "Use 1-2 hashtags maximum for optimal reach",
      "Include media (images/videos) for 30-50% more engagement",
      "Post threads for complex topics",
      "Engage with replies within first hour",
      "Optimal posting times: 9-10am, 7-9pm"
    ]
  end

  defp get_best_practices("instagram") do
    [
      "Use 8-15 relevant hashtags",
      "Write engaging captions with clear CTAs",
      "Post Reels for 67% more engagement",
      "Use Stories to maintain daily presence",
      "Optimal posting times: 11am-1pm, 7-9pm"
    ]
  end

  defp get_best_practices("tiktok") do
    [
      "Hook viewers in first 3 seconds",
      "Use trending sounds and effects",
      "Keep videos under 30 seconds for completion rate",
      "Post 1-4 times daily for growth",
      "Optimal posting times: 3-5pm, 6-10pm"
    ]
  end

  defp get_best_practices("linkedin") do
    [
      "Share industry insights and thought leadership",
      "Use 3-5 professional hashtags",
      "Include data and statistics",
      "Post on weekday mornings",
      "Optimal posting times: Tuesday-Thursday, 8-10am"
    ]
  end

  defp get_best_practices("facebook") do
    [
      "Use visual content (images/videos) for higher reach",
      "Keep posts concise (100-500 characters optimal)",
      "Encourage shares and reactions",
      "Post during peak hours (1-3pm weekdays)",
      "Use Facebook Live for 6x more engagement"
    ]
  end

  defp get_best_practices(_) do
    ["Know your audience", "Post consistently", "Engage authentically"]
  end

  defp predict_platform_performance(platform, epistemic_result) do
    base_score = epistemic_result.confidence

    # Platform-specific adjustments
    platform_multiplier =
      case platform do
        "instagram" when epistemic_result.signals_strength == :strong -> 1.2
        "tiktok" when epistemic_result.signals_strength == :strong -> 1.3
        "facebook" when epistemic_result.signals_strength == :strong -> 1.15
        "linkedin" when epistemic_result.confidence > 0.7 -> 1.1
        _ -> 1.0
      end

    performance_score = (base_score * platform_multiplier) |> min(1.0)

    %{
      score: performance_score,
      level: categorize_performance(performance_score),
      expected_reach: estimate_reach(performance_score),
      engagement_prediction: estimate_engagement(performance_score)
    }
  end

  defp categorize_performance(score) do
    cond do
      score >= 0.8 -> :excellent
      score >= 0.6 -> :good
      score >= 0.4 -> :moderate
      true -> :low
    end
  end

  defp estimate_reach(score) do
    cond do
      score >= 0.8 -> "High (top 10% of content)"
      score >= 0.6 -> "Above average"
      score >= 0.4 -> "Average"
      true -> "Below average"
    end
  end

  defp estimate_engagement(score) do
    # 3% average engagement rate
    base_rate = 3.0

    engagement_rate = base_rate * (0.5 + score)
    "~#{Float.round(engagement_rate, 1)}% engagement rate"
  end
end
