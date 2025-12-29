defmodule Sparkline.Analysis.WeakSignalDetector do
  @moduledoc """
  Detects weak signals and emerging patterns in content that may indicate
  viral potential or engagement issues.
  """

  @doc """
  Detects weak signals in content based on features.
  """
  def detect(content, features) do
    signals = []

    # Timing signals
    signals = signals ++ detect_timing_signals(content)

    # Emotional signals
    signals = signals ++ detect_emotional_signals(content, features)

    # Trend signals
    signals = signals ++ detect_trend_signals(content, features)

    # Format signals
    signals = signals ++ detect_format_signals(content, features)

    # Network effect signals
    signals = signals ++ detect_network_signals(content, features)

    # Platform-specific signals
    signals = signals ++ detect_platform_signals(content, features)

    # Sort by confidence and return top signals
    signals
    |> Enum.sort_by(& &1.confidence, :desc)
    |> Enum.take(10)
  end

  defp detect_timing_signals(content) do
    signals = []

    # Check for time-sensitive content
    if Regex.match?(~r/\b(breaking|just|now|happening|urgent|update)\b/i, content) do
      signals ++ [%{
        type: :timing,
        impact: :positive,
        confidence: 0.7,
        description: "Time-sensitive content may drive immediate engagement"
      }]
    else
      signals
    end
  end

  defp detect_emotional_signals(content, _features) do
    signals = []

    # Emotional intensity
    emotional_words = ~r/\b(amazing|incredible|shocking|unbelievable|mind-blowing|heartbreaking|inspiring)\b/i
    matches = Regex.scan(emotional_words, content) |> length()

    signals = if matches > 2 do
      signals ++ [%{
        type: :emotional,
        impact: :positive,
        confidence: min(0.4 + matches * 0.1, 0.9),
        description: "High emotional intensity detected"
      }]
    else
      signals
    end

    # Check for personal story indicators
    if Regex.match?(~r/\b(my|I|me|personally|story|journey|experience)\b/i, content) do
      signals ++ [%{
        type: :emotional,
        impact: :positive,
        confidence: 0.6,
        description: "Personal narrative increases relatability"
      }]
    else
      signals
    end
  end

  defp detect_trend_signals(content, _features) do
    signals = []

    # Check for trending topics (simplified - would connect to trend API in production)
    trending_indicators = ~r/\b(viral|trending|challenge|trend)\b/i

    if Regex.match?(trending_indicators, content) do
      signals ++ [%{
        type: :trend,
        impact: :positive,
        confidence: 0.65,
        description: "References trending topics or challenges"
      }]
    else
      signals
    end
  end

  defp detect_format_signals(content, _features) do
    signals = []

    # List format detection
    signals = if Regex.match?(~r/\d+\.|•|→|✓|📌/m, content) do
      signals ++ [%{
        type: :format,
        impact: :positive,
        confidence: 0.7,
        description: "List format improves readability and engagement"
      }]
    else
      signals
    end

    # Hook detection (strong opening)
    first_sentence = content |> String.split(~r/[.!?]/) |> List.first() || ""

    signals = if String.length(first_sentence) < 100 and Regex.match?(~r/\?|!/, first_sentence) do
      signals ++ [%{
        type: :format,
        impact: :positive,
        confidence: 0.75,
        description: "Strong hook in opening sentence"
      }]
    else
      signals
    end

    # Thread potential
    if String.contains?(content, "Thread:") or String.contains?(content, "1/") do
      signals ++ [%{
        type: :format,
        impact: :positive,
        confidence: 0.8,
        description: "Thread format encourages continued reading"
      }]
    else
      signals
    end
  end

  defp detect_network_signals(content, features) do
    signals = []

    # Collaboration mentions
    mention_count = length(features.mentions || [])

    signals = if mention_count > 2 do
      signals ++ [%{
        type: :network,
        impact: :positive,
        confidence: min(0.5 + mention_count * 0.1, 0.85),
        description: "Multiple mentions may trigger network effects"
      }]
    else
      signals
    end

    # Community references
    if Regex.match?(~r/\b(community|together|join|we|us|our)\b/i, content) do
      signals ++ [%{
        type: :network,
        impact: :positive,
        confidence: 0.6,
        description: "Community-building language detected"
      }]
    else
      signals
    end
  end

  defp detect_platform_signals(content, features) do
    signals = []

    # Instagram-specific
    signals = if String.contains?(content, "Link in bio") or String.contains?(content, "Swipe up") do
      signals ++ [%{
        type: :platform,
        impact: :positive,
        confidence: 0.7,
        description: "Instagram-optimized call-to-action"
      }]
    else
      signals
    end

    # X/Twitter-specific
    signals = if String.length(content) <= 280 and features.hashtags != [] do
      signals ++ [%{
        type: :platform,
        impact: :positive,
        confidence: 0.75,
        description: "Optimized for X/Twitter format"
      }]
    else
      signals
    end

    # TikTok-specific
    signals = if Regex.match?(~r/\b(POV|storytime|sound|audio|trend)\b/i, content) do
      signals ++ [%{
        type: :platform,
        impact: :positive,
        confidence: 0.7,
        description: "TikTok-native content indicators"
      }]
    else
      signals
    end

    # LinkedIn-specific
    if Regex.match?(~r/\b(professional|career|leadership|business|industry)\b/i, content) do
      signals ++ [%{
        type: :platform,
        impact: :positive,
        confidence: 0.65,
        description: "Professional tone suitable for LinkedIn"
      }]
    else
      signals
    end
  end
end