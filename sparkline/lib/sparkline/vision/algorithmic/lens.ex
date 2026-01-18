defmodule Sparkline.Vision.Algorithmic.Lens do
  @moduledoc """
  Educational analysis of platform amplification signals.

  ⚠️ IMPORTANT DISCLAIMER:
  This module provides EDUCATIONAL ANALYSIS ONLY. We explain what platform
  algorithms might favor to help users understand viral content dynamics.
  We DO NOT provide optimization strategies or encourage gaming of algorithms.

  Using insights from this analysis to manipulate platform algorithms may:
  - Violate platform terms of service
  - Result in shadowbanning or account penalties
  - Undermine authentic content creation
  - Reduce long-term audience trust

  ## Purpose

  This lens helps content creators and consumers understand:
  - Why certain content gains wider reach
  - What signals platforms use to determine distribution
  - How algorithmic amplification affects information spread
  - The difference between organic engagement and algorithmic boosting

  ## Ethical Guidelines

  1. **Education Over Optimization**: We explain but don't optimize
  2. **Transparency**: Clear about what we detect and why
  3. **No Gaming**: Never provide tactics to exploit algorithms
  4. **Creator Empowerment**: Help creators make informed decisions
  5. **Consumer Awareness**: Help viewers understand what they see

  ## Platform Amplification Signals

  Modern platforms use complex signals including:
  - Visual engagement triggers (faces, emotions, colors)
  - Content quality indicators (resolution, composition)
  - Accessibility features (captions, mobile optimization)
  - Trending patterns (meme formats, current aesthetics)
  - Authority markers (verification, branding)
  """

  require Logger

  # Educational analysis categories
  @amplification_categories %{
    engagement_triggers: %{
      name: "Engagement Triggers",
      description: "Visual elements that naturally draw attention",
      educational_value: "Understanding what captures human attention"
    },
    authority_signals: %{
      name: "Authority Indicators",
      description: "Elements suggesting credibility or expertise",
      educational_value: "How platforms assess content credibility"
    },
    viral_patterns: %{
      name: "Viral Content Patterns",
      description: "Formats commonly associated with wide distribution",
      educational_value: "Recognizing viral content structures"
    },
    accessibility_features: %{
      name: "Accessibility & Reach",
      description: "Features that make content accessible to more users",
      educational_value: "How inclusivity affects distribution"
    },
    platform_optimization: %{
      name: "Platform Compatibility",
      description: "Technical factors affecting platform display",
      educational_value: "Technical requirements for proper display"
    }
  }

  # Detailed signal definitions with educational context
  @signal_definitions %{
    # Engagement Triggers
    human_faces: %{
      category: :engagement_triggers,
      description: "Human faces detected in image",
      educational_note: "Faces naturally draw human attention and increase engagement",
      weight: 0.15
    },
    eye_contact: %{
      category: :engagement_triggers,
      description: "Direct eye contact with viewer",
      educational_note: "Eye contact creates psychological connection with viewers",
      weight: 0.12
    },
    emotional_expression: %{
      category: :engagement_triggers,
      description: "Clear emotional expressions visible",
      educational_note: "Emotions trigger mirror neurons and empathetic responses",
      weight: 0.10
    },
    bright_colors: %{
      category: :engagement_triggers,
      description: "High saturation and contrast colors",
      educational_note: "Bright colors stand out in crowded feeds",
      weight: 0.08
    },
    motion_blur: %{
      category: :engagement_triggers,
      description: "Suggestion of movement or action",
      educational_note: "Motion implies dynamic content worth watching",
      weight: 0.06
    },

    # Authority Signals
    professional_quality: %{
      category: :authority_signals,
      description: "High resolution and professional composition",
      educational_note: "Quality signals expertise and trustworthiness",
      weight: 0.12
    },
    branding_elements: %{
      category: :authority_signals,
      description: "Consistent branding or logo presence",
      educational_note: "Branding suggests established creator or organization",
      weight: 0.08
    },
    data_visualization: %{
      category: :authority_signals,
      description: "Charts, graphs, or infographics",
      educational_note: "Data visualization implies research and authority",
      weight: 0.10
    },

    # Viral Patterns
    meme_format: %{
      category: :viral_patterns,
      description: "Recognizable meme template or format",
      educational_note: "Familiar formats reduce cognitive load and increase shares",
      weight: 0.15
    },
    text_overlay: %{
      category: :viral_patterns,
      description: "Readable text overlaid on image",
      educational_note: "Text makes content shareable without context",
      weight: 0.12
    },
    trending_aesthetic: %{
      category: :viral_patterns,
      description: "Current visual trends or styles",
      educational_note: "Trending aesthetics signal cultural relevance",
      weight: 0.08
    },
    controversial_elements: %{
      category: :viral_patterns,
      description: "Potentially polarizing content",
      educational_note: "Controversy drives engagement through comments and shares",
      weight: 0.06,
      warning: "Controversial content may have negative consequences"
    },

    # Accessibility Features
    mobile_optimized: %{
      category: :accessibility_features,
      description: "Optimized for mobile viewing",
      educational_note: "Most social media consumption happens on mobile devices",
      weight: 0.15
    },
    clear_text: %{
      category: :accessibility_features,
      description: "Large, readable text",
      educational_note: "Readable text improves accessibility and engagement",
      weight: 0.10
    },
    simple_composition: %{
      category: :accessibility_features,
      description: "Clear, uncluttered composition",
      educational_note: "Simple layouts work better on small screens",
      weight: 0.08
    },
    quick_comprehension: %{
      category: :accessibility_features,
      description: "Message clear within 3 seconds",
      educational_note: "Fast comprehension crucial for scroll-based consumption",
      weight: 0.12
    },

    # Platform Optimization
    aspect_ratio: %{
      category: :platform_optimization,
      description: "Platform-appropriate aspect ratio",
      educational_note: "Correct ratios prevent cropping and improve display",
      weight: 0.08
    },
    file_optimization: %{
      category: :platform_optimization,
      description: "Appropriate file size and format",
      educational_note: "Optimized files load faster and display better",
      weight: 0.05
    }
  }

  @typedoc """
  Educational analysis result structure.
  """
  @type analysis_result :: %{
          disclaimer: String.t(),
          detected_signals: map(),
          category_scores: map(),
          amplification_potential: float(),
          educational_insights: list(String.t()),
          recommendations: map(),
          warnings: list(String.t()),
          metadata: map()
        }

  @doc """
  Analyze image for platform amplification signals (educational only).

  This function provides educational analysis of what signals might affect
  platform distribution. It does NOT provide optimization strategies.

  ## Parameters

    - `perception_result` - Result from vision perception analysis
    - `opts` - Analysis options:
      - `:platform` - Target platform context (:instagram, :twitter, :linkedin, etc.)
      - `:include_warnings` - Include ethical warnings (default: true)
      - `:verbose` - Include detailed explanations (default: false)

  ## Returns

  Educational analysis with clear disclaimers and explanations.

  ## Example

      iex> Lens.analyze_amplification(perception_result, platform: :instagram)
      %{
        disclaimer: "EDUCATIONAL ANALYSIS ONLY...",
        detected_signals: %{...},
        amplification_potential: 0.65,
        educational_insights: [...]
      }
  """
  @spec analyze_amplification(map(), keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze_amplification(perception_result, opts \\ []) do
    platform = Keyword.get(opts, :platform, :general)
    verbose = Keyword.get(opts, :verbose, false)
    include_warnings = Keyword.get(opts, :include_warnings, true)

    with {:ok, detected_signals} <- detect_signals(perception_result),
         {:ok, scored_signals} <- score_signals(detected_signals, platform),
         {:ok, categories} <- calculate_category_scores(scored_signals),
         {:ok, potential} <- calculate_amplification_potential(scored_signals, categories),
         {:ok, insights} <- generate_educational_insights(scored_signals, categories, verbose),
         {:ok, recommendations} <- generate_educational_recommendations(categories, platform) do
      warnings =
        if include_warnings do
          generate_ethical_warnings(scored_signals, potential)
        else
          []
        end

      {:ok,
       %{
         disclaimer: build_disclaimer(),
         detected_signals: scored_signals,
         category_scores: categories,
         amplification_potential: potential,
         educational_insights: insights,
         recommendations: recommendations,
         warnings: warnings,
         metadata: %{
           platform: platform,
           analysis_version: "1.0.0",
           timestamp: DateTime.utc_now(),
           educational_only: true
         }
       }}
    else
      {:error, reason} = error ->
        Logger.error("Algorithmic lens analysis failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Generate educational report from analysis result.

  Formats the analysis into a human-readable educational report with
  clear disclaimers and explanations.
  """
  @spec generate_report(analysis_result()) :: String.t()
  def generate_report(analysis) do
    """
    #{String.duplicate("=", 60)}
    📊 ALGORITHMIC AMPLIFICATION ANALYSIS (EDUCATIONAL)
    #{String.duplicate("=", 60)}

    #{analysis.disclaimer}

    #{format_detected_signals(analysis.detected_signals)}

    #{format_category_analysis(analysis.category_scores)}

    #{format_amplification_potential(analysis.amplification_potential)}

    #{format_educational_insights(analysis.educational_insights)}

    #{format_recommendations(analysis.recommendations)}

    #{if Enum.any?(analysis.warnings), do: format_warnings(analysis.warnings), else: ""}

    #{format_footer()}
    """
  end

  # Private Functions

  defp detect_signals(perception_result) do
    signals = %{}

    # Check for human faces
    signals =
      if has_human_faces?(perception_result) do
        Map.put(signals, :human_faces, %{
          detected: true,
          count: count_faces(perception_result),
          confidence: 0.9
        })
      else
        signals
      end

    # Check for eye contact
    signals =
      if has_eye_contact?(perception_result) do
        Map.put(signals, :eye_contact, %{detected: true, confidence: 0.85})
      else
        signals
      end

    # Check for emotional expressions
    signals =
      if has_emotional_content?(perception_result) do
        Map.put(signals, :emotional_expression, %{
          detected: true,
          emotions: detect_emotions(perception_result),
          confidence: 0.8
        })
      else
        signals
      end

    # Check for bright colors
    signals =
      if has_bright_colors?(perception_result) do
        Map.put(signals, :bright_colors, %{
          detected: true,
          saturation_level: :high,
          confidence: 0.75
        })
      else
        signals
      end

    # Check for text overlay
    signals =
      if has_text_overlay?(perception_result) do
        Map.put(signals, :text_overlay, %{
          detected: true,
          readability: assess_text_readability(perception_result),
          confidence: 0.9
        })
      else
        signals
      end

    # Check for professional quality
    signals =
      if has_professional_quality?(perception_result) do
        Map.put(signals, :professional_quality, %{
          detected: true,
          quality_indicators: [:high_resolution, :good_composition],
          confidence: 0.85
        })
      else
        signals
      end

    # Check for data visualization
    signals =
      if has_data_visualization?(perception_result) do
        Map.put(signals, :data_visualization, %{
          detected: true,
          types: detect_viz_types(perception_result),
          confidence: 0.8
        })
      else
        signals
      end

    # Check for meme format
    signals =
      if is_meme_format?(perception_result) do
        Map.put(signals, :meme_format, %{
          detected: true,
          template_type: detect_meme_template(perception_result),
          confidence: 0.7
        })
      else
        signals
      end

    # Check mobile optimization
    signals =
      if is_mobile_optimized?(perception_result) do
        Map.put(signals, :mobile_optimized, %{
          detected: true,
          factors: [:proper_aspect, :readable_text, :simple_layout],
          confidence: 0.85
        })
      else
        signals
      end

    # Check quick comprehension
    signals =
      if has_quick_comprehension?(perception_result) do
        Map.put(signals, :quick_comprehension, %{
          detected: true,
          estimated_time: "< 3 seconds",
          confidence: 0.75
        })
      else
        signals
      end

    {:ok, signals}
  end

  defp score_signals(detected_signals, platform) do
    scored =
      Enum.map(detected_signals, fn {signal_key, detection} ->
        if definition = Map.get(@signal_definitions, signal_key) do
          # Adjust weight based on platform
          platform_weight = adjust_weight_for_platform(definition.weight, signal_key, platform)

          {signal_key,
           Map.merge(detection, %{
             category: definition.category,
             description: definition.description,
             educational_note: definition.educational_note,
             weight: platform_weight,
             score: platform_weight * detection.confidence
           })}
        else
          {signal_key, detection}
        end
      end)
      |> Enum.into(%{})

    {:ok, scored}
  end

  defp calculate_category_scores(scored_signals) do
    categories =
      Enum.reduce(scored_signals, %{}, fn {_signal, data}, acc ->
        category = Map.get(data, :category, :unknown)
        score = Map.get(data, :score, 0.0)

        Map.update(acc, category, %{score: score, count: 1}, fn existing ->
          %{
            score: existing.score + score,
            count: existing.count + 1
          }
        end)
      end)

    # Normalize scores
    normalized =
      Enum.map(categories, fn {cat, data} ->
        if cat_def = Map.get(@amplification_categories, cat) do
          {cat,
           Map.merge(data, %{
             normalized_score: Float.round(data.score / max(data.count, 1), 3),
             name: cat_def.name,
             description: cat_def.description,
             educational_value: cat_def.educational_value
           })}
        else
          {cat, data}
        end
      end)
      |> Enum.into(%{})

    {:ok, normalized}
  end

  defp calculate_amplification_potential(scored_signals, _categories) do
    # Calculate weighted average of all signal scores
    total_score =
      scored_signals
      |> Enum.map(fn {_k, v} -> Map.get(v, :score, 0.0) end)
      |> Enum.sum()

    # Normalize to 0-1 range
    signal_count = map_size(scored_signals)
    # Assuming max weight of 0.15
    max_possible = signal_count * 0.15

    potential =
      if max_possible > 0 do
        min(total_score / max_possible, 1.0)
      else
        0.0
      end

    {:ok, Float.round(potential, 3)}
  end

  defp generate_educational_insights(scored_signals, categories, verbose) do
    insights = []

    # Top category insight
    insights =
      if top_category = get_top_category(categories) do
        ["Your content shows strong #{top_category.name} characteristics" | insights]
      else
        insights
      end

    # Face detection insight
    insights =
      if Map.has_key?(scored_signals, :human_faces) do
        face_data = scored_signals.human_faces

        [
          "Human faces detected (#{face_data.count}), which naturally increase engagement"
          | insights
        ]
      else
        insights
      end

    # Text overlay insight
    insights =
      if Map.has_key?(scored_signals, :text_overlay) do
        ["Text overlay present, making content more shareable and accessible" | insights]
      else
        insights
      end

    # Professional quality insight
    insights =
      if Map.has_key?(scored_signals, :professional_quality) do
        ["Professional quality detected, signaling credibility to algorithms" | insights]
      else
        insights
      end

    # Mobile optimization insight
    insights =
      if Map.has_key?(scored_signals, :mobile_optimized) do
        ["Content appears mobile-optimized for better reach" | insights]
      else
        ["Consider mobile optimization as most viewing happens on phones" | insights]
      end

    # Add verbose explanations if requested
    insights =
      if verbose do
        insights ++ generate_verbose_explanations(scored_signals)
      else
        insights
      end

    {:ok, insights}
  end

  defp generate_educational_recommendations(categories, platform) do
    _recommendations = %{
      for_creators: [],
      for_consumers: []
    }

    # Creator recommendations (educational, not optimization)
    creator_recs = [
      "Focus on creating genuine value rather than gaming algorithms",
      "Authentic content performs better long-term than optimized content",
      "Consider your audience's needs over algorithmic signals"
    ]

    # Add category-specific educational notes
    creator_recs =
      creator_recs ++
        Enum.flat_map(categories, fn {_cat, data} ->
          if data.normalized_score < 0.3 do
            ["Understanding #{data.name}: #{data.educational_value}"]
          else
            []
          end
        end)

    # Consumer recommendations
    consumer_recs = [
      "High amplification potential doesn't equal high quality or truth",
      "Algorithms optimize for engagement, not accuracy",
      "Verify information independently before sharing"
    ]

    # Platform-specific educational notes
    consumer_recs =
      consumer_recs ++
        case platform do
          :instagram -> ["Instagram favors visual storytelling and faces"]
          :twitter -> ["Twitter amplifies controversial and timely content"]
          :linkedin -> ["LinkedIn promotes professional and educational content"]
          :tiktok -> ["TikTok rewards trends and quick entertainment"]
          _ -> []
        end

    {:ok,
     %{
       for_creators: creator_recs,
       for_consumers: consumer_recs
     }}
  end

  defp generate_ethical_warnings(scored_signals, potential) do
    warnings = []

    # High potential warning
    warnings =
      if potential > 0.8 do
        ["High amplification potential may indicate algorithmic optimization" | warnings]
      else
        warnings
      end

    # Controversial content warning
    warnings =
      if Map.has_key?(scored_signals, :controversial_elements) do
        ["Controversial elements detected - consider potential negative impacts" | warnings]
      else
        warnings
      end

    # Meme format warning
    warnings =
      if Map.has_key?(scored_signals, :meme_format) do
        ["Meme formats can spread misinformation quickly" | warnings]
      else
        warnings
      end

    # General warning
    warnings = [
      "Using this analysis to manipulate algorithms violates platform terms" | warnings
    ]

    warnings
  end

  defp build_disclaimer do
    """
    ⚠️ EDUCATIONAL ANALYSIS ONLY - NOT OPTIMIZATION ADVICE

    This analysis explains what platform algorithms might favor to help you
    understand content distribution dynamics. It is NOT intended as guidance
    for gaming algorithms or manipulating virality.

    Using these insights to manipulate platform algorithms may:
    • Violate platform terms of service
    • Result in account penalties or shadowbanning
    • Undermine authentic content creation
    • Reduce long-term audience trust

    Create valuable, authentic content for your audience, not algorithms.
    """
  end

  # Helper functions for signal detection

  defp has_human_faces?(perception_result) do
    scene = Map.get(perception_result, :scene_description, "")
    vision_result = Map.get(perception_result, :vision_result, %{})

    String.contains?(safe_downcase(scene), ["face", "person", "people", "portrait"]) ||
      Enum.any?(Map.get(vision_result, :objects_detected, []), &String.contains?(&1, "person"))
  end

  # Helper to safely downcase strings, handling nil and non-binary values
  defp safe_downcase(nil), do: ""
  defp safe_downcase(s) when is_binary(s), do: String.downcase(s)
  defp safe_downcase(_), do: ""

  defp count_faces(perception_result) do
    # Simple heuristic - in production would use actual face detection
    scene = Map.get(perception_result, :scene_description, "")

    cond do
      String.contains?(scene, "group") -> 3
      String.contains?(scene, "people") -> 2
      String.contains?(scene, "person") -> 1
      String.contains?(scene, "face") -> 1
      true -> 0
    end
  end

  defp has_eye_contact?(perception_result) do
    scene = Map.get(perception_result, :scene_description, "")
    String.contains?(safe_downcase(scene), ["looking at", "eye contact", "gazing", "direct look"])
  end

  defp has_emotional_content?(perception_result) do
    scene = Map.get(perception_result, :scene_description, "")

    emotion_words = [
      "happy",
      "sad",
      "angry",
      "excited",
      "surprised",
      "emotional",
      "crying",
      "laughing",
      "smiling"
    ]

    Enum.any?(emotion_words, &String.contains?(safe_downcase(scene), &1))
  end

  defp detect_emotions(perception_result) do
    scene = safe_downcase(Map.get(perception_result, :scene_description, ""))

    emotions = []

    emotions =
      if String.contains?(scene, ["happy", "smiling", "joy"]),
        do: [:happy | emotions],
        else: emotions

    emotions =
      if String.contains?(scene, ["sad", "crying", "tears"]),
        do: [:sad | emotions],
        else: emotions

    emotions =
      if String.contains?(scene, ["angry", "frustrated"]), do: [:angry | emotions], else: emotions

    emotions =
      if String.contains?(scene, ["surprised", "shocked"]),
        do: [:surprised | emotions],
        else: emotions

    emotions
  end

  defp has_bright_colors?(perception_result) do
    scene = Map.get(perception_result, :scene_description, "")

    String.contains?(safe_downcase(scene), ["bright", "vibrant", "colorful", "vivid", "saturated"])
  end

  defp has_text_overlay?(perception_result) do
    # Check if OCR found text or if description mentions text
    ocr_regions = Map.get(perception_result, :text_regions, [])
    scene = Map.get(perception_result, :scene_description, "")

    Enum.any?(ocr_regions) ||
      String.contains?(safe_downcase(scene), ["text", "caption", "title", "headline"])
  end

  defp assess_text_readability(perception_result) do
    # Simple assessment based on OCR confidence
    ocr_confidence = Map.get(perception_result, :ocr_confidence, 0.0)

    cond do
      ocr_confidence > 0.8 -> :excellent
      ocr_confidence > 0.6 -> :good
      ocr_confidence > 0.4 -> :fair
      true -> :poor
    end
  end

  defp has_professional_quality?(perception_result) do
    _metadata = Map.get(perception_result, :provider_metadata, %{})
    vision_confidence = Map.get(perception_result, :vision_confidence, 0.0)

    # High confidence usually indicates clear, professional images
    vision_confidence > 0.85
  end

  defp has_data_visualization?(perception_result) do
    scene = Map.get(perception_result, :scene_description, "")
    viz_terms = ["chart", "graph", "diagram", "infographic", "data", "statistics", "metrics"]
    Enum.any?(viz_terms, &String.contains?(safe_downcase(scene), &1))
  end

  defp detect_viz_types(perception_result) do
    scene = safe_downcase(Map.get(perception_result, :scene_description, ""))

    types = []

    types =
      if String.contains?(scene, ["bar chart", "bar graph"]),
        do: [:bar_chart | types],
        else: types

    types =
      if String.contains?(scene, ["line chart", "line graph"]),
        do: [:line_chart | types],
        else: types

    types = if String.contains?(scene, "pie chart"), do: [:pie_chart | types], else: types
    types = if String.contains?(scene, "infographic"), do: [:infographic | types], else: types

    types
  end

  defp is_meme_format?(perception_result) do
    scene = Map.get(perception_result, :scene_description, "")
    text_regions = Map.get(perception_result, :text_regions, [])

    # Memes typically have text at top/bottom or recognizable formats
    has_top_bottom_text = Enum.count(text_regions) >= 2
    mentions_meme = String.contains?(safe_downcase(scene), ["meme", "comic", "reaction"])

    has_top_bottom_text || mentions_meme
  end

  defp detect_meme_template(_perception_result) do
    # Simplified detection - in production would use template matching
    :generic_meme
  end

  defp is_mobile_optimized?(perception_result) do
    # Check for mobile-friendly characteristics
    text_regions = Map.get(perception_result, :text_regions, [])

    # Mobile optimized content typically has large, readable text and simple layouts
    avg_confidence =
      if Enum.any?(text_regions) do
        region_count = Enum.count(text_regions)

        Enum.map(text_regions, &Map.get(&1, :confidence, 0.0))
        |> Enum.sum()
        |> Kernel./(region_count)
      else
        0.0
      end

    avg_confidence > 0.7
  end

  defp has_quick_comprehension?(perception_result) do
    # Check if content can be understood quickly
    text_regions = Map.get(perception_result, :text_regions, [])
    scene = Map.get(perception_result, :scene_description, "")

    # Quick comprehension = short text + clear visual
    text_count =
      Enum.reduce(text_regions, 0, fn region, acc ->
        text = Map.get(region, :text, "")
        acc + Enum.count(String.split(text))
      end)

    # Use safe_string_length to handle nil or non-binary scenes
    text_count < 20 && safe_string_length(scene) > 0
  end

  defp safe_string_length(nil), do: 0
  defp safe_string_length(s) when is_binary(s), do: String.length(s)
  defp safe_string_length(_), do: 0

  defp adjust_weight_for_platform(base_weight, signal_key, platform) do
    # Platform-specific weight adjustments
    multiplier =
      case {platform, signal_key} do
        {:instagram, :human_faces} -> 1.2
        {:instagram, :bright_colors} -> 1.1
        {:twitter, :text_overlay} -> 1.3
        {:twitter, :controversial_elements} -> 1.2
        {:linkedin, :professional_quality} -> 1.3
        {:linkedin, :data_visualization} -> 1.2
        {:tiktok, :quick_comprehension} -> 1.4
        {:tiktok, :trending_aesthetic} -> 1.3
        _ -> 1.0
      end

    Float.round(base_weight * multiplier, 3)
  end

  defp get_top_category(categories) do
    categories
    |> Enum.max_by(fn {_k, v} -> v.normalized_score end, fn -> nil end)
    |> case do
      {_key, data} -> data
      nil -> nil
    end
  end

  defp generate_verbose_explanations(scored_signals) do
    scored_signals
    # Top 3 signals
    |> Enum.take(3)
    |> Enum.map(fn {_key, data} ->
      "• #{data.description}: #{data.educational_note}"
    end)
  end

  # Formatting functions for report generation

  defp format_detected_signals(signals) do
    if map_size(signals) == 0 do
      "No significant amplification signals detected."
    else
      lines = ["DETECTED SIGNALS:", ""]

      formatted =
        signals
        |> Enum.sort_by(fn {_k, v} -> -Map.get(v, :score, 0) end)
        |> Enum.map(fn {key, data} ->
          name = key |> to_string() |> String.replace("_", " ") |> String.capitalize()
          score = Float.round(data.score, 2)
          "✓ #{name}: #{format_strength(score)}"
        end)

      Enum.join(lines ++ formatted, "\n")
    end
  end

  defp format_strength(score) when score > 0.8, do: "Strong (#{score})"
  defp format_strength(score) when score > 0.5, do: "Moderate (#{score})"
  defp format_strength(score) when score > 0.2, do: "Weak (#{score})"
  defp format_strength(score), do: "Minimal (#{score})"

  defp format_category_analysis(categories) do
    if map_size(categories) == 0 do
      ""
    else
      lines = ["", "CATEGORY ANALYSIS:", ""]

      formatted =
        categories
        |> Enum.sort_by(fn {_k, v} -> -v.normalized_score end)
        |> Enum.map(fn {_key, data} ->
          score = Float.round(data.normalized_score, 2)

          """
          #{data.name}: #{format_strength(score)}
          └─ #{data.educational_value}
          """
        end)

      Enum.join(lines ++ formatted, "\n")
    end
  end

  defp format_amplification_potential(potential) do
    level =
      cond do
        potential > 0.8 -> "HIGH"
        potential > 0.6 -> "MODERATE-HIGH"
        potential > 0.4 -> "MODERATE"
        potential > 0.2 -> "LOW-MODERATE"
        true -> "LOW"
      end

    """

    AMPLIFICATION POTENTIAL: #{level} (#{Float.round(potential, 2)})

    What this means:
    • This score estimates how likely platforms are to amplify this content
    • It's based on detected visual and structural signals
    • High scores don't guarantee virality or indicate quality
    • Authentic, valuable content matters more than signals
    """
  end

  defp format_educational_insights(insights) do
    if Enum.empty?(insights) do
      ""
    else
      """

      EDUCATIONAL INSIGHTS:

      #{Enum.map(insights, &"• #{&1}") |> Enum.join("\n")}
      """
    end
  end

  defp format_recommendations(recommendations) do
    """

    EDUCATIONAL RECOMMENDATIONS:

    For Content Creators:
    #{Enum.map(recommendations.for_creators, &"• #{&1}") |> Enum.join("\n")}

    For Content Consumers:
    #{Enum.map(recommendations.for_consumers, &"• #{&1}") |> Enum.join("\n")}
    """
  end

  defp format_warnings(warnings) do
    """

    ⚠️ IMPORTANT WARNINGS:

    #{Enum.map(warnings, &"• #{&1}") |> Enum.join("\n")}
    """
  end

  defp format_footer do
    """

    #{String.duplicate("─", 60)}
    Remember: This analysis is for educational purposes only.
    Create content that provides genuine value to your audience.
    Sustainable success comes from authenticity, not optimization.
    #{String.duplicate("─", 60)}
    """
  end
end
