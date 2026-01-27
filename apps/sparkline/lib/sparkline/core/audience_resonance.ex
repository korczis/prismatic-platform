defmodule Sparkline.Core.AudienceResonance do
  @moduledoc """
  Audience Resonance Modeling - Abstract Behavioral Archetypes

  Models audience response using abstract behavioral patterns (NOT real users).
  Calculates resonance scores based on content features and archetype characteristics.

  ## Archetypes

  Four primary behavioral archetypes model different engagement patterns:

  - **Builders**: Active creators who engage deeply with how-to and educational content
  - **Managers**: Decision-makers focused on ROI, efficiency, and strategic insights
  - **Skeptics**: Critical thinkers who value evidence, data, and thorough analysis
  - **Lurkers**: Passive consumers with low engagement but high potential reach

  ## Cognitive Science Foundation

  Based on established behavioral psychology principles:
  - Dual-process theory (System 1 vs System 2 thinking)
  - Social proof and conformity biases
  - Information processing capacity limits
  - Attention economy dynamics

  Performance target: < 50ms per analysis
  """

  require Logger

  @performance_budget_ms 50

  # Archetype definitions with cognitive characteristics
  @archetypes %{
    "builders" => %{
      name: "Builders",
      description: "Active creators and makers who build things",
      traits: %{
        # High baseline engagement
        engagement_baseline: 0.35,
        # Can focus on detailed content
        attention_span: :long,
        # Prefer comprehensive content
        preferred_depth: :deep,
        # Very action-oriented
        action_orientation: 0.9,
        # Moderate sharing
        social_sharing: 0.6,
        # High comment engagement
        comment_likelihood: 0.7,
        # Save for reference
        save_rate: 0.8
      },
      content_preferences: %{
        # Strong preference
        "how_to" => 1.5,
        "technical" => 1.3,
        "case_study" => 1.2,
        "tools" => 1.4,
        # Lower interest
        "inspirational" => 0.7,
        "news" => 0.8
      },
      # Deliberate, analytical thinking
      cognitive_mode: :system2,
      time_of_day_activity: %{
        # Active in morning
        morning: 1.2,
        afternoon: 1.0,
        evening: 1.1,
        night: 0.8
      }
    },
    "managers" => %{
      name: "Managers",
      description: "Decision-makers and leaders focused on outcomes",
      traits: %{
        # Selective engagement
        engagement_baseline: 0.20,
        # Time-constrained
        attention_span: :medium,
        # Want key insights quickly
        preferred_depth: :summary,
        # Delegate actions
        action_orientation: 0.6,
        # Selective sharing
        social_sharing: 0.4,
        # Less commenting
        comment_likelihood: 0.3,
        # Save strategic content
        save_rate: 0.5
      },
      content_preferences: %{
        # Strong ROI focus
        "roi" => 1.6,
        "efficiency" => 1.5,
        "strategy" => 1.4,
        "leadership" => 1.3,
        # Delegate details
        "detailed_technical" => 0.6,
        "how_to" => 0.7
      },
      # Quick decision heuristics
      cognitive_mode: :heuristic,
      time_of_day_activity: %{
        # Early morning activity
        morning: 1.3,
        afternoon: 0.9,
        evening: 0.7,
        night: 0.5
      }
    },
    "skeptics" => %{
      name: "Skeptics",
      description: "Critical thinkers who value evidence and analysis",
      traits: %{
        # Very selective
        engagement_baseline: 0.15,
        # Depends on quality
        attention_span: :variable,
        # Need proof
        preferred_depth: :evidence,
        # Cautious about action
        action_orientation: 0.3,
        # Share only verified content
        social_sharing: 0.3,
        # Engage in debates
        comment_likelihood: 0.5,
        # Research reference
        save_rate: 0.6
      },
      content_preferences: %{
        # Highest preference
        "data_driven" => 1.7,
        "research" => 1.6,
        "analysis" => 1.5,
        "evidence_based" => 1.8,
        # Low trust in opinions
        "opinion" => 0.4,
        "inspirational" => 0.3
      },
      # Critical evaluation mode
      cognitive_mode: :critical,
      time_of_day_activity: %{
        morning: 0.9,
        afternoon: 1.1,
        # More evening activity
        evening: 1.2,
        night: 1.0
      }
    },
    "lurkers" => %{
      name: "Lurkers",
      description: "Passive consumers who observe but rarely engage",
      traits: %{
        # Very low engagement
        engagement_baseline: 0.05,
        # Quick consumption
        attention_span: :short,
        # Skim content
        preferred_depth: :surface,
        # Rarely take action
        action_orientation: 0.1,
        # Almost never share
        social_sharing: 0.1,
        # Extremely rare comments
        comment_likelihood: 0.02,
        # Occasionally save
        save_rate: 0.2
      },
      content_preferences: %{
        # Entertainment focus
        "entertaining" => 1.4,
        "visual" => 1.5,
        "quick_tips" => 1.3,
        "news" => 1.2,
        # Avoid long content
        "detailed" => 0.5,
        "technical" => 0.4
      },
      # Fast, automatic processing
      cognitive_mode: :system1,
      time_of_day_activity: %{
        morning: 0.7,
        afternoon: 1.0,
        # Peak evening
        evening: 1.3,
        night: 1.1
      }
    }
  }

  @doc """
  Analyze audience resonance for given content.

  ## Parameters
  - content: Text content to analyze
  - platform: Target platform
  - options: Analysis options
    - target_archetypes: Specific archetypes to model (default: all)
    - time_of_day: Current time context (morning/afternoon/evening/night)
    - content_type: Type hint for content classification

  ## Returns
  Map with archetype scores and overall resonance metrics.
  """
  @spec analyze(String.t(), String.t(), keyword()) :: map()
  def analyze(content, platform, options \\ []) do
    start_time = System.monotonic_time(:millisecond)

    # Extract content features
    content_features = extract_content_features(content)

    # Get target archetypes
    target_archetypes = Keyword.get(options, :target_archetypes, Map.keys(@archetypes))
    time_of_day = Keyword.get(options, :time_of_day, :afternoon)
    content_type = detect_content_type(content, Keyword.get(options, :content_type))

    # Calculate resonance for each archetype
    archetype_scores =
      calculate_archetype_scores(
        content_features,
        content_type,
        platform,
        time_of_day,
        target_archetypes
      )

    # Calculate weighted overall resonance
    overall_resonance = calculate_overall_resonance(archetype_scores, platform)

    # Determine primary archetype
    primary_archetype = find_primary_archetype(archetype_scores)

    # Generate resonance factors
    resonance_factors =
      generate_resonance_factors(
        content_features,
        primary_archetype,
        archetype_scores
      )

    # Cultural and generational signals
    cultural_signals = detect_cultural_signals(content)
    generational_alignment = calculate_generational_alignment(content_features, archetype_scores)

    # Engagement predictions by archetype
    engagement_predictions =
      predict_engagement_by_archetype(
        archetype_scores,
        platform,
        time_of_day
      )

    processing_time = System.monotonic_time(:millisecond) - start_time

    if processing_time > @performance_budget_ms do
      Logger.warning("Audience resonance exceeded budget: #{processing_time}ms")
    end

    %{
      primary_archetype: primary_archetype,
      archetype_scores: archetype_scores,
      overall_resonance_score: overall_resonance,
      resonance_factors: resonance_factors,
      cultural_signals: cultural_signals,
      generational_alignment: generational_alignment,
      engagement_predictions: engagement_predictions,
      content_classification: %{
        type: content_type,
        features: content_features,
        platform_fit: calculate_platform_fit(content_features, platform)
      },
      recommendations:
        generate_recommendations(
          archetype_scores,
          content_features,
          platform
        ),
      metadata: %{
        processing_time_ms: processing_time,
        archetypes_analyzed: Enum.count(target_archetypes),
        cognitive_model_version: "1.0.0"
      }
    }
  end

  # Extract cognitive and structural features from content
  defp extract_content_features(content) do
    %{
      technical_depth: calculate_technical_depth(content),
      actionability: calculate_actionability(content),
      evidence_presence: calculate_evidence_presence(content),
      readability: calculate_readability(content),
      visual_elements: detect_visual_elements(content),
      emotional_appeal: calculate_emotional_appeal(content),
      data_density: calculate_data_density(content),
      practical_value: calculate_practical_value(content),
      content_length: String.length(content),
      sentence_count: count_sentences(content),
      question_count: count_questions(content),
      imperative_count: count_imperatives(content)
    }
  end

  # Calculate technical depth score (0-1)
  defp calculate_technical_depth(content) do
    # Technical indicators
    technical_terms =
      ~r/\b(algorithm|framework|implementation|architecture|protocol|api|sdk|optimization|latency|throughput)\b/i

    code_patterns = ~r/(\{|\}|\[|\]|->|=>|\|\>|def |class |function |const |var |let )/

    term_count = Regex.scan(technical_terms, content) |> Enum.count()
    code_count = Regex.scan(code_patterns, content) |> Enum.count()

    # Normalize by content length (per 1000 chars)
    normalized_length = max(String.length(content) / 1000, 1)

    technical_score =
      term_count / normalized_length * 0.1 +
        code_count / normalized_length * 0.15

    min(technical_score, 1.0)
  end

  # Calculate actionability score
  defp calculate_actionability(content) do
    # Action-oriented patterns
    action_patterns =
      ~r/\b(step \d|first|then|next|follow|do|create|build|implement|execute|start|begin)\b/i

    how_to_patterns = ~r/\b(how to|guide|tutorial|walkthrough|instructions)\b/i

    action_count = Regex.scan(action_patterns, content) |> Enum.count()
    how_to_count = Regex.scan(how_to_patterns, content) |> Enum.count()

    imperatives = count_imperatives(content)

    # Combine signals
    actionability =
      action_count * 0.05 +
        how_to_count * 0.15 +
        imperatives * 0.03

    min(actionability, 1.0)
  end

  # Calculate evidence presence
  defp calculate_evidence_presence(content) do
    # Evidence indicators
    data_patterns =
      ~r/\b(\d+%|\d+x|study|research|survey|analysis|report|findings|results|data)\b/i

    citation_patterns = ~r/\b(source|according to|study by|research from)\b/i

    data_count = Regex.scan(data_patterns, content) |> Enum.count()
    citation_count = Regex.scan(citation_patterns, content) |> Enum.count()

    # Look for numbers as evidence
    number_count = Regex.scan(~r/\b\d+\b/, content) |> Enum.count()

    evidence_score =
      data_count * 0.1 +
        citation_count * 0.15 +
        number_count * 0.02

    min(evidence_score, 1.0)
  end

  # Calculate readability (simplified Flesch-like score)
  defp calculate_readability(content) do
    sentences = String.split(content, ~r/[.!?]+/) |> Enum.reject(&(&1 == ""))
    words = String.split(content, ~r/\s+/)
    sentence_count = Enum.count(sentences)
    word_count = Enum.count(words)

    if sentence_count == 0 or word_count == 0 do
      # Default medium readability
      0.5
    else
      avg_sentence_length = word_count / sentence_count

      # Calculate average word length
      total_word_length = words |> Enum.map(&String.length/1) |> Enum.sum()
      avg_word_length = total_word_length / word_count

      # Inverse relationship - shorter = more readable
      readability = 1.0 - min((avg_sentence_length / 30 + avg_word_length / 10) / 2, 1.0)

      readability
    end
  end

  # Detect visual elements mentioned
  defp detect_visual_elements(content) do
    visual_patterns =
      ~r/\b(image|photo|video|chart|graph|diagram|infographic|screenshot|gif|emoji)\b/i

    visual_count = Regex.scan(visual_patterns, content) |> Enum.count()

    min(visual_count * 0.2, 1.0)
  end

  # Calculate emotional appeal
  defp calculate_emotional_appeal(content) do
    # Emotional language patterns
    emotion_patterns =
      ~r/\b(amazing|incredible|shocking|unbelievable|exciting|passionate|love|hate|fear|joy|surprise|angry)\b/i

    exclamation_count = Regex.scan(~r/!/, content) |> Enum.count()

    emotion_count = Regex.scan(emotion_patterns, content) |> Enum.count()

    emotional_score = emotion_count * 0.1 + exclamation_count * 0.05

    min(emotional_score, 1.0)
  end

  # Calculate data density
  defp calculate_data_density(content) do
    numbers = Regex.scan(~r/\b\d+\.?\d*\b/, content) |> Enum.count()
    percentages = Regex.scan(~r/\d+%/, content) |> Enum.count()

    word_count = Enum.count(String.split(content, ~r/\s+/))

    if word_count == 0 do
      0.0
    else
      density = (numbers + percentages * 2) / word_count
      # Scale up as data is typically sparse
      min(density * 5, 1.0)
    end
  end

  # Calculate practical value
  defp calculate_practical_value(content) do
    practical_patterns =
      ~r/\b(tip|trick|hack|advice|suggestion|recommendation|solution|solve|fix|improve|optimize)\b/i

    tool_patterns = ~r/\b(tool|app|software|platform|service|resource)\b/i

    practical_count = Regex.scan(practical_patterns, content) |> Enum.count()
    tool_count = Regex.scan(tool_patterns, content) |> Enum.count()

    value_score = practical_count * 0.1 + tool_count * 0.08

    min(value_score, 1.0)
  end

  # Detect content type from features and hints
  defp detect_content_type(content, hint) do
    hint || auto_detect_content_type(content)
  end

  defp auto_detect_content_type(content) do
    content_lower = String.downcase(content)

    cond do
      String.contains?(content_lower, ["how to", "guide", "tutorial"]) -> "how_to"
      String.contains?(content_lower, ["research", "study", "analysis"]) -> "research"
      String.contains?(content_lower, ["roi", "revenue", "profit"]) -> "roi"
      String.contains?(content_lower, ["opinion", "think", "believe"]) -> "opinion"
      String.contains?(content_lower, ["news", "announce", "launch"]) -> "news"
      String.contains?(content_lower, ["tip", "trick", "hack"]) -> "quick_tips"
      true -> "general"
    end
  end

  # Count sentences
  defp count_sentences(content) do
    String.split(content, ~r/[.!?]+/)
    |> Enum.reject(&(&1 == ""))
    |> Enum.count()
  end

  # Count questions
  defp count_questions(content) do
    Regex.scan(~r/\?/, content) |> Enum.count()
  end

  # Count imperatives (simplified)
  defp count_imperatives(content) do
    imperative_patterns =
      ~r/^(do|don't|create|build|make|use|try|avoid|consider|remember|follow|start|stop)\b/im

    content
    |> String.split(~r/[.!?]+/)
    |> Enum.count(fn sentence ->
      sentence |> String.trim() |> String.match?(imperative_patterns)
    end)
  end

  # Calculate scores for each archetype
  defp calculate_archetype_scores(
         features,
         content_type,
         platform,
         time_of_day,
         target_archetypes
       ) do
    target_archetypes
    |> Enum.map(fn archetype_key ->
      archetype = Map.get(@archetypes, archetype_key)

      if archetype do
        score =
          calculate_single_archetype_score(
            archetype,
            features,
            content_type,
            platform,
            time_of_day
          )

        {archetype_key, score}
      else
        {archetype_key, 0.0}
      end
    end)
    |> Enum.into(%{})
  end

  # Calculate score for a single archetype
  defp calculate_single_archetype_score(archetype, features, content_type, platform, time_of_day) do
    # Base engagement from archetype
    base_score = archetype.traits.engagement_baseline

    # Content preference modifier
    content_pref = Map.get(archetype.content_preferences, content_type, 1.0)

    # Feature alignment score
    feature_score = calculate_feature_alignment(archetype, features)

    # Time of day modifier
    time_modifier = Map.get(archetype.time_of_day_activity, time_of_day, 1.0)

    # Platform modifier (some archetypes prefer certain platforms)
    platform_modifier = calculate_platform_modifier(archetype, platform)

    # Cognitive load match
    cognitive_match = calculate_cognitive_match(archetype, features)

    # Calculate final score
    final_score =
      base_score * content_pref * feature_score * time_modifier * platform_modifier *
        cognitive_match

    # Normalize to 0-1 range
    min(max(final_score, 0.0), 1.0)
  end

  # Calculate how well features align with archetype preferences
  defp calculate_feature_alignment(archetype, features) do
    initial_scores = []

    # Technical depth alignment
    scores_after_depth =
      case archetype.traits.preferred_depth do
        :deep -> [features.technical_depth * 1.5 | initial_scores]
        :evidence -> [features.evidence_presence * 1.5 | initial_scores]
        :summary -> [(1 - features.technical_depth) * 1.2 | initial_scores]
        _ -> [0.5 | initial_scores]
      end

    # Action orientation alignment
    scores_after_action =
      if archetype.traits.action_orientation > 0.7 do
        [features.actionability * 1.3 | scores_after_depth]
      else
        scores_after_depth
      end

    # Evidence requirement for skeptics
    scores_after_evidence =
      if archetype.cognitive_mode == :critical do
        [features.evidence_presence * 2.0 | scores_after_action]
      else
        scores_after_action
      end

    # Readability for time-constrained
    final_scores =
      if archetype.traits.attention_span == :short do
        [features.readability * 1.5 | scores_after_evidence]
      else
        scores_after_evidence
      end

    # Average alignment
    if Enum.empty?(final_scores) do
      1.0
    else
      Enum.sum(final_scores) / Enum.count(final_scores)
    end
  end

  # Platform-specific modifiers for archetypes
  defp calculate_platform_modifier(archetype, platform) do
    case {archetype.name, platform} do
      {"Builders", "linkedin"} -> 1.3
      {"Builders", "twitter"} -> 1.1
      {"Managers", "linkedin"} -> 1.4
      {"Managers", "twitter"} -> 0.9
      {"Skeptics", "twitter"} -> 1.2
      {"Lurkers", "tiktok"} -> 1.3
      {"Lurkers", "instagram"} -> 1.2
      _ -> 1.0
    end
  end

  # Match cognitive processing requirements
  defp calculate_cognitive_match(archetype, features) do
    case archetype.cognitive_mode do
      :system1 ->
        # Fast processing prefers simple content
        if features.readability > 0.7 and features.content_length < 500 do
          1.3
        else
          0.8
        end

      :system2 ->
        # Deliberate processing can handle complexity
        if features.technical_depth > 0.5 or features.evidence_presence > 0.5 do
          1.4
        else
          0.9
        end

      :critical ->
        # Critical evaluation needs evidence
        if features.evidence_presence > 0.6 do
          1.5
        else
          0.6
        end

      :heuristic ->
        # Quick decisions need clear value
        if features.practical_value > 0.5 and features.readability > 0.6 do
          1.3
        else
          0.9
        end

      _ ->
        1.0
    end
  end

  # Calculate weighted overall resonance
  defp calculate_overall_resonance(archetype_scores, platform) do
    # Platform-specific audience distribution weights
    weights =
      case platform do
        "linkedin" ->
          %{"builders" => 0.25, "managers" => 0.40, "skeptics" => 0.20, "lurkers" => 0.15}

        platform when platform in ["x", "twitter"] ->
          %{"builders" => 0.30, "managers" => 0.15, "skeptics" => 0.25, "lurkers" => 0.30}

        "instagram" ->
          %{"builders" => 0.20, "managers" => 0.10, "skeptics" => 0.10, "lurkers" => 0.60}

        "tiktok" ->
          %{"builders" => 0.15, "managers" => 0.05, "skeptics" => 0.05, "lurkers" => 0.75}

        _ ->
          # Equal weights as default
          %{"builders" => 0.25, "managers" => 0.25, "skeptics" => 0.25, "lurkers" => 0.25}
      end

    # Calculate weighted sum
    weighted_sum =
      Enum.reduce(archetype_scores, 0.0, fn {archetype, score}, acc ->
        weight = Map.get(weights, archetype, 0.25)
        acc + score * weight
      end)

    Float.round(weighted_sum, 3)
  end

  # Find the archetype with highest resonance
  defp find_primary_archetype(archetype_scores) do
    if Enum.empty?(archetype_scores) do
      "general"
    else
      {archetype, _score} = Enum.max_by(archetype_scores, fn {_k, v} -> v end)
      archetype
    end
  end

  # Generate human-readable resonance factors
  defp generate_resonance_factors(features, primary_archetype, _scores) do
    factors = []

    # Add factors based on primary archetype
    primary_data = Map.get(@archetypes, primary_archetype)

    factors =
      if primary_data do
        case primary_archetype do
          "builders" ->
            factors ++
              [
                "High actionability appeals to builder mindset",
                "Technical depth matches maker preferences"
              ]

          "managers" ->
            factors ++
              [
                "Clear ROI focus for decision-makers",
                "Concise format respects time constraints"
              ]

          "skeptics" ->
            factors ++
              [
                "Evidence-based approach builds trust",
                "Data supports critical evaluation"
              ]

          "lurkers" ->
            factors ++
              [
                "Quick consumption format",
                "Visual elements enhance passive engagement"
              ]

          _ ->
            factors
        end
      else
        factors
      end

    # Add feature-based factors
    factors =
      factors ++
        if(features.evidence_presence > 0.7, do: ["Strong evidence presence"], else: []) ++
        if(features.actionability > 0.7, do: ["Clear action steps provided"], else: []) ++
        if(features.readability > 0.8, do: ["Highly accessible writing style"], else: []) ++
        if(features.emotional_appeal > 0.6, do: ["Emotional hooks increase engagement"], else: [])

    # Limit to top 5 factors
    Enum.take(factors, 5)
  end

  # Detect cultural signals in content
  defp detect_cultural_signals(content) do
    signals = []

    content_lower = String.downcase(content)

    signals =
      signals ++
        if(String.contains?(content_lower, ["trend", "viral", "popular"]),
          do: ["References current trends"],
          else: []
        ) ++
        if(String.contains?(content_lower, ["community", "together", "we"]),
          do: ["Community-oriented language"],
          else: []
        ) ++
        if(String.contains?(content_lower, ["innovate", "disrupt", "transform"]),
          do: ["Innovation-focused messaging"],
          else: []
        ) ++
        if(String.contains?(content_lower, ["sustainable", "ethical", "responsible"]),
          do: ["Values-driven content"],
          else: []
        )

    Enum.take(signals, 3)
  end

  # Calculate generational alignment scores
  defp calculate_generational_alignment(features, archetype_scores) do
    %{
      "gen_z" => calculate_gen_z_alignment(features, archetype_scores),
      "millennials" => calculate_millennial_alignment(features, archetype_scores),
      "gen_x" => calculate_gen_x_alignment(features, archetype_scores),
      "boomers" => calculate_boomer_alignment(features, archetype_scores)
    }
  end

  defp calculate_gen_z_alignment(features, _scores) do
    # Gen Z prefers visual, quick, authentic content
    score =
      features.visual_elements * 0.3 +
        features.readability * 0.3 +
        (1 - features.technical_depth) * 0.2 +
        features.emotional_appeal * 0.2

    Float.round(score, 2)
  end

  defp calculate_millennial_alignment(features, scores) do
    # Millennials balance practicality with values
    builder_score = Map.get(scores, "builders", 0.0)

    score =
      features.practical_value * 0.3 +
        builder_score * 0.3 +
        features.evidence_presence * 0.2 +
        features.actionability * 0.2

    Float.round(score, 2)
  end

  defp calculate_gen_x_alignment(features, scores) do
    # Gen X values efficiency and skepticism
    skeptic_score = Map.get(scores, "skeptics", 0.0)
    manager_score = Map.get(scores, "managers", 0.0)

    score =
      (skeptic_score + manager_score) / 2 * 0.4 +
        features.evidence_presence * 0.3 +
        features.practical_value * 0.3

    Float.round(score, 2)
  end

  defp calculate_boomer_alignment(features, _scores) do
    # Boomers prefer detailed, authoritative content
    score =
      features.evidence_presence * 0.3 +
        features.technical_depth * 0.2 +
        features.readability * 0.3 +
        (1 - features.emotional_appeal) * 0.2

    Float.round(score, 2)
  end

  # Predict engagement rates by archetype
  defp predict_engagement_by_archetype(archetype_scores, platform, time_of_day) do
    Enum.map(archetype_scores, fn {archetype_key, resonance_score} ->
      archetype = Map.get(@archetypes, archetype_key)

      if archetype do
        # Base engagement from traits
        base_engagement = archetype.traits.engagement_baseline

        # Adjust by resonance score
        adjusted_engagement = base_engagement * resonance_score

        # Platform-specific adjustments
        platform_factor = calculate_platform_engagement_factor(archetype_key, platform)

        # Time of day adjustment
        time_factor = Map.get(archetype.time_of_day_activity, time_of_day, 1.0)

        # Calculate specific engagement types
        predicted_rates = %{
          overall: Float.round(adjusted_engagement * platform_factor * time_factor, 3),
          likes: Float.round(adjusted_engagement * platform_factor * time_factor, 3),
          comments:
            Float.round(
              adjusted_engagement * archetype.traits.comment_likelihood * resonance_score,
              3
            ),
          shares:
            Float.round(
              adjusted_engagement * archetype.traits.social_sharing * resonance_score,
              3
            ),
          saves:
            Float.round(adjusted_engagement * archetype.traits.save_rate * resonance_score, 3)
        }

        {archetype_key, predicted_rates}
      else
        {archetype_key, %{overall: 0.0}}
      end
    end)
    |> Enum.into(%{})
  end

  # Platform-specific engagement factors
  defp calculate_platform_engagement_factor(archetype, platform) do
    case {archetype, platform} do
      # Lurkers more active on TikTok
      {"lurkers", "tiktok"} -> 1.5
      {"lurkers", "instagram"} -> 1.3
      {"builders", "linkedin"} -> 1.4
      {"managers", "linkedin"} -> 1.5
      {"skeptics", platform} when platform in ["x", "twitter"] -> 1.3
      _ -> 1.0
    end
  end

  # Calculate platform fit score
  defp calculate_platform_fit(features, platform) do
    fit_score =
      case platform do
        "linkedin" ->
          # LinkedIn favors professional, detailed content
          features.technical_depth * 0.3 +
            features.evidence_presence * 0.3 +
            features.practical_value * 0.4

        platform when platform in ["x", "twitter"] ->
          # Twitter favors concise, engaging content
          features.readability * 0.4 +
            features.emotional_appeal * 0.3 +
            if features.content_length < 280, do: 0.3, else: 0.0

        "instagram" ->
          # Instagram favors visual, emotional content
          features.visual_elements * 0.4 +
            features.emotional_appeal * 0.3 +
            features.readability * 0.3

        "tiktok" ->
          # TikTok favors quick, entertaining content
          features.readability * 0.3 +
            features.emotional_appeal * 0.3 +
            features.visual_elements * 0.4

        _ ->
          0.5
      end

    Float.round(fit_score, 2)
  end

  # Generate recommendations based on analysis
  defp generate_recommendations(archetype_scores, features, platform) do
    primary_archetype = find_primary_archetype(archetype_scores)
    primary_score = Map.get(archetype_scores, primary_archetype, 0.0)

    recommendations = []

    # Low resonance recommendations
    recommendations =
      if primary_score < 0.3 do
        recommendations ++
          [
            "Content has low resonance with all archetypes",
            "Consider adding more actionable elements",
            "Increase evidence and data to build trust"
          ]
      else
        recommendations
      end

    # Archetype-specific recommendations
    recommendations =
      case primary_archetype do
        "builders" ->
          if features.actionability < 0.5 do
            recommendations ++ ["Add clear action steps and how-to elements"]
          else
            recommendations ++ ["Strong builder appeal - maintain action focus"]
          end

        "managers" ->
          if features.practical_value < 0.5 do
            recommendations ++ ["Emphasize ROI and business outcomes"]
          else
            recommendations ++ ["Good manager alignment - keep concise"]
          end

        "skeptics" ->
          if features.evidence_presence < 0.5 do
            recommendations ++ ["Add more data, citations, and evidence"]
          else
            recommendations ++ ["Strong evidence base appeals to skeptics"]
          end

        "lurkers" ->
          if features.readability < 0.7 do
            recommendations ++ ["Simplify language for passive consumption"]
          else
            recommendations ++ ["Accessible format suits lurker preferences"]
          end

        _ ->
          recommendations
      end

    # Platform optimization recommendations
    recommendations =
      case platform do
        "linkedin" ->
          if features.technical_depth < 0.3 do
            recommendations ++ ["Add more professional depth for LinkedIn"]
          else
            recommendations
          end

        platform when platform in ["x", "twitter"] ->
          if features.content_length > 280 do
            recommendations ++ ["Consider thread format for Twitter"]
          else
            recommendations
          end

        _ ->
          recommendations
      end

    Enum.take(recommendations, 5)
  end

  @doc """
  Get archetype definitions for documentation.
  """
  def get_archetype_definitions do
    @archetypes
  end

  @doc """
  Validate analysis parameters.
  """
  def validate_params(content, platform, options) do
    with :ok <- validate_content(content),
         :ok <- validate_platform(platform),
         :ok <- validate_options(options) do
      :ok
    end
  end

  defp validate_content(content) when is_binary(content) and byte_size(content) > 0, do: :ok
  defp validate_content(_), do: {:error, "Content must be non-empty string"}

  defp validate_platform(platform)
       when platform in ["x", "twitter", "linkedin", "instagram", "tiktok", "threads", "facebook"],
       do: :ok

  defp validate_platform(_), do: {:error, "Invalid platform"}

  defp validate_options(options) when is_list(options) do
    Enum.reduce_while(options, :ok, fn
      {:target_archetypes, archetypes}, :ok when is_list(archetypes) ->
        if Enum.all?(archetypes, &(&1 in Map.keys(@archetypes))) do
          {:cont, :ok}
        else
          {:halt, {:error, "Invalid archetype in target_archetypes"}}
        end

      {:time_of_day, time}, :ok when time in [:morning, :afternoon, :evening, :night] ->
        {:cont, :ok}

      {:content_type, _type}, :ok ->
        {:cont, :ok}

      {key, _}, :ok when key in [:target_archetypes, :time_of_day, :content_type] ->
        {:halt, {:error, "Invalid value for option: #{key}"}}

      {key, _}, :ok ->
        {:halt, {:error, "Unknown option: #{key}"}}
    end)
  end

  defp validate_options(_), do: {:error, "Options must be a keyword list"}
end
