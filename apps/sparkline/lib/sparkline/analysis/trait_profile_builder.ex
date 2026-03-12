defmodule Sparkline.Analysis.TraitProfileBuilder do
  @moduledoc """
  Builds trait profiles from content features and weak signals for virality prediction.

  Converts content analysis data into personality trait scores (0.0-1.0) that can be
  used with PrismaticModalities.Manager.from_traits/2 to predict behavioral expressions.

  This module implements deterministic, pure functions for trait extraction.
  """

  @trait_profile_version "1.0.0"

  @doc """
  Builds a trait profile from features and weak signals.

  Returns a map of trait atoms to float values (0.0-1.0).
  """
  @spec build(map(), list(map()) | nil) :: map()
  def build(features, weak_signals) do
    # Normalize inputs to ensure type safety
    normalized_features = normalize_features(features)
    normalized_signals = normalize_weak_signals(weak_signals)

    %{
      # Core personality traits
      openness: calculate_openness(normalized_features, normalized_signals),
      conscientiousness: calculate_conscientiousness(normalized_features, normalized_signals),
      extraversion: calculate_extraversion(normalized_features, normalized_signals),
      agreeableness: calculate_agreeableness(normalized_features, normalized_signals),
      neuroticism: calculate_neuroticism(normalized_features, normalized_signals),

      # Communication traits
      assertiveness: calculate_assertiveness(normalized_features, normalized_signals),
      enthusiasm: calculate_enthusiasm(normalized_features, normalized_signals),
      warmth: calculate_warmth(normalized_features, normalized_signals),

      # Cognitive traits
      analytical_thinking: calculate_analytical_thinking(normalized_features, normalized_signals),
      creativity: calculate_creativity(normalized_features, normalized_signals),
      curiosity: calculate_curiosity(normalized_features, normalized_signals),

      # Social traits
      social_confidence: calculate_social_confidence(normalized_features, normalized_signals),
      empathy: calculate_empathy(normalized_features, normalized_signals),
      leadership: calculate_leadership(normalized_features, normalized_signals),

      # Task traits
      achievement_orientation:
        calculate_achievement_orientation(normalized_features, normalized_signals),
      persistence: calculate_persistence(normalized_features, normalized_signals),
      risk_taking: calculate_risk_taking(normalized_features, normalized_signals),

      # Meta information
      _version: @trait_profile_version,
      _timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # Normalization helpers to ensure type safety
  defp normalize_features(nil), do: %{}
  defp normalize_features(features) when is_map(features), do: features
  defp normalize_features(_), do: %{}

  defp normalize_weak_signals(nil), do: []
  defp normalize_weak_signals(signals) when is_list(signals), do: signals
  defp normalize_weak_signals(_), do: []

  # Openness: Creative, imaginative, open to new experiences
  defp calculate_openness(features, weak_signals) do
    base = 0.5

    # Hashtag variety suggests openness to trends
    hashtag_bonus = min(Enum.count(features[:hashtags] || []) * 0.05, 0.2)

    # Emoji usage indicates expressiveness
    emoji_bonus = min(Enum.count(features[:emojis] || []) * 0.03, 0.15)

    # Questions suggest curiosity
    question_bonus = if :question in (features[:engagement_triggers] || []), do: 0.1, else: 0

    # Trend signals indicate openness
    trend_bonus =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :trend))
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.1))
      |> Enum.sum()
      |> min(0.15)

    clamp(base + hashtag_bonus + emoji_bonus + question_bonus + trend_bonus)
  end

  # Conscientiousness: Organized, thorough, reliable
  defp calculate_conscientiousness(features, weak_signals) do
    base = 0.5

    # Structured content (lists, numbered points)
    format_signals =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :format and
            String.contains?(Map.get(&1, :description, ""), "list"))
      )

    structure_bonus = if Enum.any?(format_signals), do: 0.2, else: 0

    # Longer, well-thought content
    word_count = Map.get(features, :word_count, 0)

    length_bonus =
      cond do
        word_count > 200 -> 0.15
        word_count > 100 -> 0.1
        true -> 0
      end

    # Multiple sentences suggest organization
    sentence_bonus = if Map.get(features, :sentences, 0) > 3, do: 0.1, else: 0

    clamp(base + structure_bonus + length_bonus + sentence_bonus)
  end

  # Extraversion: Outgoing, energetic, talkative
  defp calculate_extraversion(features, weak_signals) do
    base = 0.5

    # Mentions indicate social engagement
    mention_bonus = min(Enum.count(features[:mentions] || []) * 0.1, 0.3)

    # Exclamation marks suggest energy
    energy_bonus = if String.contains?(features[:content] || "", "!"), do: 0.15, else: 0

    # Community language
    community_signals =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :network))
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.1))
      |> Enum.sum()
      |> min(0.2)

    # Positive sentiment indicates extraversion
    sentiment = Map.get(features, :sentiment_indicators, %{})
    positivity_bonus = min(Map.get(sentiment, :positive_count, 0) * 0.05, 0.15)

    clamp(base + mention_bonus + energy_bonus + community_signals + positivity_bonus)
  end

  # Agreeableness: Cooperative, trusting, helpful
  defp calculate_agreeableness(features, weak_signals) do
    base = 0.5

    # Community-focused language
    community_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :network and
            String.contains?(Map.get(&1, :description, ""), "community"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.2, else: 0 end)

    # Positive but not aggressive sentiment
    sentiment = Map.get(features, :sentiment_indicators, %{})
    pos_count = Map.get(sentiment, :positive_count, 0)
    neg_count = Map.get(sentiment, :negative_count, 0)

    sentiment_bonus =
      cond do
        pos_count > neg_count * 2 -> 0.15
        pos_count > neg_count -> 0.1
        true -> 0
      end

    # Warmth indicators (emojis, personal stories)
    warmth_signals =
      weak_signals
      |> Enum.filter(fn signal ->
        Map.get(signal, :type) == :emotional and
          String.contains?(Map.get(signal, :description, ""), "personal")
      end)
      |> Enum.any?()

    warmth_bonus = if warmth_signals, do: 0.15, else: 0

    clamp(base + community_bonus + sentiment_bonus + warmth_bonus)
  end

  # Neuroticism: Emotional instability, anxiety, moodiness
  defp calculate_neuroticism(features, weak_signals) do
    # Lower base for neuroticism
    base = 0.3

    # Urgency and time-sensitive content
    urgency_bonus = if :urgency in (features[:engagement_triggers] || []), do: 0.2, else: 0

    # Timing signals (breaking news, urgent)
    timing_bonus =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :timing))
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.15))
      |> Enum.sum()
      |> min(0.2)

    # High emotional intensity
    emotional_intensity =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :emotional and
            String.contains?(Map.get(&1, :description, ""), "intensity"))
      )
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.1))
      |> Enum.sum()
      |> min(0.15)

    # Negative sentiment
    sentiment = Map.get(features, :sentiment_indicators, %{})
    negativity_bonus = min(Map.get(sentiment, :negative_count, 0) * 0.05, 0.15)

    clamp(base + urgency_bonus + timing_bonus + emotional_intensity + negativity_bonus)
  end

  # Assertiveness: Direct, confident communication
  defp calculate_assertiveness(features, weak_signals) do
    base = 0.5

    # Call to action suggests assertiveness
    cta_bonus = if :call_to_action in (features[:engagement_triggers] || []), do: 0.2, else: 0

    # Direct, imperative language (simplified check)
    imperative_bonus =
      if Map.get(features, :word_count, 0) < 50 and Map.get(features, :sentences, 0) == 1,
        do: 0.15,
        else: 0

    # Strong opening hook
    hook_signals =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :format and
            String.contains?(Map.get(&1, :description, ""), "hook"))
      )
      |> Enum.any?()

    hook_bonus = if hook_signals, do: 0.15, else: 0

    clamp(base + cta_bonus + imperative_bonus + hook_bonus)
  end

  # Enthusiasm: Excitement, passion, energy
  defp calculate_enthusiasm(features, weak_signals) do
    base = 0.5

    # Exclamation marks and caps
    excitement_bonus =
      if String.contains?(features[:content] || "", ["!", "!!"]), do: 0.2, else: 0

    # Multiple emojis
    emoji_bonus = min(Enum.count(features[:emojis] || []) * 0.05, 0.25)

    # Positive emotional signals
    emotional_signals =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :emotional and Map.get(&1, :impact, :neutral) == :positive)
      )
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.1))
      |> Enum.sum()
      |> min(0.2)

    # Positive words
    sentiment = Map.get(features, :sentiment_indicators, %{})
    positivity_bonus = min(Map.get(sentiment, :positive_count, 0) * 0.05, 0.15)

    clamp(base + excitement_bonus + emoji_bonus + emotional_signals + positivity_bonus)
  end

  # Warmth: Friendly, caring, approachable
  defp calculate_warmth(features, weak_signals) do
    base = 0.5

    # Personal narrative
    personal_signals =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :emotional and
            String.contains?(Map.get(&1, :description, ""), "personal"))
      )
      |> Enum.any?()

    personal_bonus = if personal_signals, do: 0.2, else: 0

    # Community language
    community_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :network and
            String.contains?(Map.get(&1, :description, ""), "community"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.15, else: 0 end)

    # Warm emojis (hearts, smiles) - handle nil emojis list
    warm_emoji_bonus =
      (features[:emojis] || [])
      |> Enum.any?(fn emoji -> String.contains?(emoji, ["❤", "😊", "🤗", "💕"]) end)
      |> then(fn found -> if found, do: 0.15, else: 0 end)

    clamp(base + personal_bonus + community_bonus + warm_emoji_bonus)
  end

  # Analytical thinking: Logical, data-driven, systematic
  defp calculate_analytical_thinking(features, weak_signals) do
    base = 0.4

    # Structured format (lists, numbers)
    structure_bonus =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :format))
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.2, else: 0 end)

    # Longer, detailed content
    word_count = Map.get(features, :word_count, 0)

    detail_bonus =
      cond do
        word_count > 300 -> 0.2
        word_count > 150 -> 0.1
        true -> 0
      end

    # Multiple sentences suggest analytical breakdown
    sentence_bonus = min(Map.get(features, :sentences, 0) * 0.02, 0.2)

    clamp(base + structure_bonus + detail_bonus + sentence_bonus)
  end

  # Creativity: Original, imaginative, innovative
  defp calculate_creativity(features, weak_signals) do
    base = 0.5

    # Diverse emoji usage
    emoji_diversity = Enum.count(features[:emojis] || []) |> min(5)
    emoji_bonus = emoji_diversity * 0.08

    # Hashtag creativity
    hashtag_bonus = min(Enum.count(features[:hashtags] || []) * 0.04, 0.2)

    # Trend participation
    trend_bonus =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :trend))
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.15, else: 0 end)

    clamp(base + emoji_bonus + hashtag_bonus + trend_bonus)
  end

  # Curiosity: Inquisitive, exploratory
  defp calculate_curiosity(features, _weak_signals) do
    base = 0.5

    # Questions indicate curiosity
    question_bonus = if :question in (features[:engagement_triggers] || []), do: 0.3, else: 0

    # URLs suggest sharing information
    url_bonus = min(Enum.count(features[:urls] || []) * 0.1, 0.2)

    clamp(base + question_bonus + url_bonus)
  end

  # Social confidence: Comfortable in social situations
  defp calculate_social_confidence(features, weak_signals) do
    base = 0.5

    # Multiple mentions show social engagement
    mention_bonus = min(Enum.count(features[:mentions] || []) * 0.08, 0.25)

    # Network effect signals
    network_bonus =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :network))
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.1))
      |> Enum.sum()
      |> min(0.25)

    clamp(base + mention_bonus + network_bonus)
  end

  # Empathy: Understanding others' feelings
  defp calculate_empathy(features, weak_signals) do
    base = 0.5

    # Personal narratives suggest empathy
    personal_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :emotional and
            String.contains?(Map.get(&1, :description, ""), "personal"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.2, else: 0 end)

    # Community focus
    community_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :network and
            String.contains?(Map.get(&1, :description, ""), "community"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.2, else: 0 end)

    # Questions about others
    question_bonus = if :question in (features[:engagement_triggers] || []), do: 0.1, else: 0

    clamp(base + personal_bonus + community_bonus + question_bonus)
  end

  # Leadership: Taking charge, directing others
  defp calculate_leadership(features, weak_signals) do
    base = 0.4

    # Call to action
    cta_bonus = if :call_to_action in (features[:engagement_triggers] || []), do: 0.25, else: 0

    # Thread format suggests thought leadership
    thread_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :format and
            String.contains?(Map.get(&1, :description, ""), "thread"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.2, else: 0 end)

    # Assertive language
    assertive_bonus =
      if Map.get(features, :sentences, 0) > 2 and Map.get(features, :word_count, 0) > 50,
        do: 0.15,
        else: 0

    clamp(base + cta_bonus + thread_bonus + assertive_bonus)
  end

  # Achievement orientation: Goal-focused, success-driven
  defp calculate_achievement_orientation(features, weak_signals) do
    base = 0.5

    # Social proof mentions
    social_proof_bonus =
      if :social_proof in (features[:engagement_triggers] || []), do: 0.2, else: 0

    # Structured content suggests goal orientation
    structure_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :format and
            String.contains?(Map.get(&1, :description, ""), "list"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.15, else: 0 end)

    # Platform optimization signals
    platform_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :platform and
            String.contains?(Map.get(&1, :description, ""), "optimized"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.15, else: 0 end)

    clamp(base + social_proof_bonus + structure_bonus + platform_bonus)
  end

  # Persistence: Determination, follow-through
  defp calculate_persistence(features, weak_signals) do
    base = 0.5

    # Longer content shows persistence
    word_count = Map.get(features, :word_count, 0)

    length_bonus =
      cond do
        word_count > 300 -> 0.25
        word_count > 150 -> 0.15
        word_count > 75 -> 0.1
        true -> 0
      end

    # Thread format shows commitment
    thread_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :format and
            String.contains?(Map.get(&1, :description, ""), "thread"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.2, else: 0 end)

    clamp(base + length_bonus + thread_bonus)
  end

  # Risk taking: Willingness to try new things
  defp calculate_risk_taking(_features, weak_signals) do
    base = 0.4

    # Trending content participation
    trend_bonus =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :trend))
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.2))
      |> Enum.sum()
      |> min(0.3)

    # Breaking/urgent content
    timing_bonus =
      weak_signals
      |> Enum.filter(&(Map.get(&1, :type) == :timing))
      |> Enum.map(&(Map.get(&1, :confidence, 0.5) * 0.15))
      |> Enum.sum()
      |> min(0.2)

    # Bold claims (high emotional intensity)
    emotional_bonus =
      weak_signals
      |> Enum.filter(
        &(Map.get(&1, :type) == :emotional and
            String.contains?(Map.get(&1, :description, ""), "intensity"))
      )
      |> Enum.any?()
      |> then(fn found -> if found, do: 0.1, else: 0 end)

    clamp(base + trend_bonus + timing_bonus + emotional_bonus)
  end

  # Helper to clamp values between 0.0 and 1.0
  defp clamp(value) when value < 0.0, do: 0.0
  defp clamp(value) when value > 1.0, do: 1.0
  defp clamp(value), do: Float.round(value, 3)
end
