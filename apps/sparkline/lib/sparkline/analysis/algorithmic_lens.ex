defmodule Sparkline.Analysis.AlgorithmicLens do
  @moduledoc """
  Platform Algorithm Lens implementation for analyzing content virality potential
  and epistemic divergence across social media platforms.

  This module provides deterministic heuristics for predicting platform algorithmic
  behavior and identifying divergences between algorithmic recommendations and
  epistemic confidence levels.
  """

  require Logger
  alias Sparkline.Analysis.AlgorithmicLensThresholds

  @doc """
  Builds the complete algorithmic lens analysis for content across platforms.

  ## Parameters
    - features: Content features from feature extraction
    - platform_gates: Map of platform-specific verdicts
    - epistemic: Epistemic analysis results
    - confidence_score: Overall confidence (0.0-1.0)
    - verdict: Final posting verdict

  ## Returns
    Map containing summary and per-platform algorithmic analysis
  """
  @spec build(map(), map(), map() | nil, float(), atom() | boolean()) ::
          {:ok, map()} | {:error, String.t()}
  def build(features, platform_gates, epistemic, confidence_score, verdict) do
    try do
      # CRITICAL: Normalize platform_gates FIRST to prevent BadMapError crashes
      platform_gates = normalize_platform_gates(platform_gates)

      # Defensive programming: ensure all inputs are valid
      features = ensure_map(features, "features")
      epistemic = ensure_map(epistemic, "epistemic")

      # Ensure confidence_score is a valid float
      confidence_score = ensure_float(confidence_score, 0.5)

      # Convert verdict to atom if boolean
      verdict =
        case verdict do
          true -> :post
          false -> :reject
          v when is_atom(v) -> v
          _ -> :unknown
        end

      # Compute platform-specific reach probabilities
      platform_probabilities = compute_reach_probability_per_platform(features, platform_gates)

      # Calculate overall reach across platforms
      overall_reach = compute_overall_reach(platform_probabilities)

      # Extract epistemic confidence, defaulting to confidence_score if not present
      epistemic_confidence = Map.get(epistemic, :confidence, confidence_score)

      # Calculate evidence backing score
      evidence_score = evidence_backing_score(epistemic)

      # Compute divergence between algorithmic and epistemic signals
      divergence_gap = compute_divergence(overall_reach, epistemic_confidence, verdict)
      divergence_band = AlgorithmicLensThresholds.divergence_level(divergence_gap)

      # Detect primary tension in the content
      primary_tension = detect_primary_tension(features, epistemic, overall_reach, evidence_score)

      # Build disclaimer based on divergence
      disclaimer = build_disclaimer(divergence_gap, divergence_band, primary_tension)

      # Build per-platform analysis with defensive error handling
      # Use platform_scores from normalized platform_gates structure
      platform_scores = Map.get(platform_gates, :platform_scores, %{})

      # Add try-catch to prevent any crashes during platform_lens building
      platform_lens =
        try do
          platform_scores
          |> Enum.map(fn {platform_str, _gate_score} ->
            # Safe conversion with fallback
            platform_atom =
              case platform_str do
                str when is_binary(str) ->
                  case str do
                    "x" -> :x
                    "twitter" -> :twitter
                    "linkedin" -> :linkedin
                    "instagram" -> :instagram
                    "tiktok" -> :tiktok
                    "threads" -> :facebook
                    "facebook" -> :facebook
                    _ -> :unknown
                  end

                atom when is_atom(atom) ->
                  atom

                # Catchall for any other type (integers, etc.)
                _ ->
                  :unknown
              end

            reach_score = Map.get(platform_probabilities, platform_atom, 0.0)

            risk_level =
              case reach_score do
                score when score >= 0.7 -> :high
                score when score >= 0.4 -> :medium
                _ -> :low
              end

            # Ensure build_factors and build_conflicts return proper data
            factors =
              try do
                build_factors(platform_atom, features, reach_score)
              rescue
                _ -> []
              end

            conflicts =
              try do
                build_conflicts(platform_atom, epistemic_confidence, evidence_score, reach_score)
              rescue
                _ -> []
              end

            {platform_str,
             %{
               reach_score: normalize_score(reach_score),
               risk: risk_level,
               algorithm_factors: factors,
               epistemic_conflicts: conflicts
             }}
          end)
          |> Map.new()
        rescue
          error ->
            Logger.error("AlgorithmicLens: Failed to build platform_lens: #{inspect(error)}")
            # Return empty map on failure
            %{}
        end

      # Final result structure with guaranteed shape
      result = %{
        summary: %{
          overall_reach_probability: normalize_score(overall_reach),
          divergence_gap: normalize_score(divergence_gap),
          divergence_band: divergence_band,
          primary_tension: primary_tension,
          disclaimer: disclaimer
        },
        platform_lens: platform_lens
      }

      {:ok, result}
    rescue
      e ->
        Logger.warning("AlgorithmicLens.build failed: #{inspect(e)}")
        {:error, "AlgorithmicLens processing failed: #{Exception.message(e)}"}
    end
  end

  # Compute platform-specific reach probabilities based on heuristics
  defp compute_reach_probability_per_platform(features, platform_gates) do
    # Extract platform scores from the normalized platform_gates structure
    platform_scores = Map.get(platform_gates, :platform_scores, %{})

    # Guard against empty or invalid platform_scores
    if map_size(platform_scores) == 0 do
      # Return empty map if no platforms
      %{}
    else
      try do
        platform_scores
        |> Enum.map(fn {platform, _score} ->
          # Safely convert to atom, handling both string and atom keys
          platform_atom =
            case platform do
              str when is_binary(str) ->
                # Try to match known platforms
                case str do
                  "x" -> :x
                  "twitter" -> :twitter
                  "linkedin" -> :linkedin
                  "instagram" -> :instagram
                  "tiktok" -> :tiktok
                  "threads" -> :facebook
                  "facebook" -> :facebook
                  _ -> :unknown
                end

              atom when is_atom(atom) ->
                atom

              # Handle any other type (integers, etc.)
              _ ->
                :unknown
            end

          base_score = compute_platform_base_score(platform_atom, features)
          {platform_atom, base_score}
        end)
        |> Map.new()
      rescue
        error ->
          Logger.error(
            "AlgorithmicLens: Failed to compute platform probabilities: #{inspect(error)}"
          )

          # Return empty map on failure
          %{}
      end
    end
  end

  # Platform-specific scoring heuristics
  defp compute_platform_base_score(:linkedin, features) do
    # Base score
    score = 0.5

    # Length optimization (120-350 words)
    word_count = Map.get(features, :word_count, 0)

    score =
      cond do
        word_count >= 120 and word_count <= 350 -> score + 0.1
        word_count < 120 -> score - 0.2
        word_count > 350 -> score - 0.1
        true -> score
      end

    # List structure detection
    text = Map.get(features, :text, "")
    bullet_points = Enum.count(Regex.scan(~r/^[\*\-\•]/m, text))
    score = if bullet_points >= 3, do: score + 0.15, else: score

    # Professional framing
    business_keywords = ~w(business industry professional strategy growth innovation market)

    keyword_count =
      business_keywords
      |> Enum.count(fn kw -> String.contains?(String.downcase(text), kw) end)

    score = if keyword_count >= 2, do: score + 0.1, else: score

    # Clear CTA detection
    action_verbs = ~w(learn discover join explore connect)

    has_cta =
      action_verbs
      |> Enum.any?(fn verb ->
        String.contains?(String.downcase(text), verb)
      end)

    score = if has_cta, do: score + 0.1, else: score

    normalize_score(score)
  end

  # Handle both :x and :twitter (legacy alias)
  defp compute_platform_base_score(:twitter, features) do
    compute_platform_base_score(:x, features)
  end

  defp compute_platform_base_score(:x, features) do
    # Base score
    score = 0.5

    # Character count optimization
    text = Map.get(features, :text, "")
    char_count = String.length(text)

    score =
      cond do
        char_count <= 280 -> score + 0.2
        true -> score - 0.3
      end

    # Contrarian framing
    contrarian_phrases = [
      "actually",
      "unpopular",
      "hot take",
      "controversial",
      "nobody talks about"
    ]

    has_contrarian =
      contrarian_phrases
      |> Enum.any?(&String.contains?(String.downcase(text), &1))

    score = if has_contrarian, do: score + 0.15, else: score

    # Question at end
    score = if String.ends_with?(String.trim(text), "?"), do: score + 0.1, else: score

    # Thread potential (numbered points)
    has_numbers = Regex.match?(~r/\d+\./m, text)
    score = if has_numbers, do: score + 0.05, else: score

    normalize_score(score)
  end

  defp compute_platform_base_score(:instagram, features) do
    # Base score
    score = 0.5

    text = Map.get(features, :text, "")

    # Emoji usage
    emoji_count = Enum.count(Regex.scan(~r/[\x{1F300}-\x{1F9FF}]/u, text))

    score =
      cond do
        emoji_count >= 1 and emoji_count <= 4 -> score + 0.2
        emoji_count == 0 -> score - 0.1
        emoji_count > 4 -> score - 0.05
        true -> score
      end

    # Hashtag optimization
    hashtag_count = Enum.count(Regex.scan(~r/#\w+/, text))

    score =
      cond do
        hashtag_count >= 5 and hashtag_count <= 12 -> score + 0.15
        hashtag_count < 5 -> score - 0.1
        hashtag_count > 12 -> score - 0.1
        true -> score
      end

    # Short paragraphs
    lines = String.split(text, "\n", trim: true)

    avg_line_length =
      if Enum.any?(lines) do
        line_count = Enum.count(lines)
        total_chars = lines |> Enum.map(&String.length/1) |> Enum.sum()
        total_chars / line_count
      else
        100.0
      end

    score = if avg_line_length < 50, do: score + 0.1, else: score

    # Visual references
    visual_keywords = ["see", "look", "picture", "photo", "swipe", "tap"]

    has_visual =
      visual_keywords
      |> Enum.any?(&String.contains?(String.downcase(text), &1))

    score = if has_visual, do: score + 0.1, else: score

    normalize_score(score)
  end

  defp compute_platform_base_score(:tiktok, features) do
    # Base score
    score = 0.5

    text = Map.get(features, :text, "")

    # Strong hook (first 5 words)
    first_words =
      text
      |> String.split()
      |> Enum.take(5)
      |> Enum.join(" ")
      |> String.downcase()

    hook_phrases = ["wait", "stop", "you won't believe", "this is", "here's why"]
    has_hook = hook_phrases |> Enum.any?(&String.contains?(first_words, &1))
    score = if has_hook, do: score + 0.2, else: score

    # Trend words
    trend_words = ["pov", "nobody talks about", "wait for it", "story time", "part"]

    trend_count =
      trend_words
      |> Enum.count(&String.contains?(String.downcase(text), &1))

    score = if trend_count > 0, do: score + 0.15, else: score

    # Novelty keywords
    novelty_words = ["you didn't know", "secret", "hack", "trick", "hidden"]

    has_novelty =
      novelty_words
      |> Enum.any?(&String.contains?(String.downcase(text), &1))

    score = if has_novelty, do: score + 0.1, else: score

    # Urgency markers
    urgency_words = ["now", "today", "before", "quick", "fast"]

    has_urgency =
      urgency_words
      |> Enum.any?(&String.contains?(String.downcase(text), &1))

    score = if has_urgency, do: score + 0.05, else: score

    normalize_score(score)
  end

  # Note: :threads is canonicalized to :facebook in platform normalization
  # This function is kept for backward compatibility but delegates to :facebook
  defp compute_platform_base_score(:threads, features) do
    compute_platform_base_score(:facebook, features)
  end

  defp compute_platform_base_score(:facebook, features) do
    # Base score for Facebook (also handles threads after canonicalization)
    score = 0.5

    text = Map.get(features, :text, "")
    char_count = String.length(text)

    # Optimal length (100-500 chars)
    score = if char_count >= 100 and char_count <= 500, do: score + 0.1, else: score

    # Conversational tone
    conversational = ["thoughts?", "what do you think", "anyone else", "am i the only"]

    has_conversational =
      conversational
      |> Enum.any?(&String.contains?(String.downcase(text), &1))

    score = if has_conversational, do: score + 0.1, else: score

    # Personal voice
    personal_markers = Regex.scan(~r/\b(I|my|me|I've|I'm)\b/i, text)
    score = if Enum.count(personal_markers) >= 2, do: score + 0.05, else: score

    # Reply-worthy (controversial but not aggressive)
    controversial_words = ["unpopular opinion", "controversial", "hot take"]
    aggressive_words = ["hate", "stupid", "idiots", "worst"]

    has_controversy =
      controversial_words
      |> Enum.any?(&String.contains?(String.downcase(text), &1))

    has_aggression =
      aggressive_words
      |> Enum.any?(&String.contains?(String.downcase(text), &1))

    score = if has_controversy and not has_aggression, do: score + 0.1, else: score

    normalize_score(score)
  end

  defp compute_platform_base_score(_, _features) do
    # Default fallback for unknown platforms
    0.5
  end

  # Compute overall reach as weighted average
  defp compute_overall_reach(platform_probabilities) do
    if map_size(platform_probabilities) == 0 do
      0.0
    else
      # Filter out poor platforms
      valid_platforms =
        platform_probabilities
        |> Enum.reject(fn {_platform, score} ->
          AlgorithmicLensThresholds.is_poor_platform?(score)
        end)

      if Enum.empty?(valid_platforms) do
        # If all platforms are poor, use the average anyway
        platform_probabilities
        |> Map.values()
        |> Enum.sum()
        |> Kernel./(map_size(platform_probabilities))
      else
        # Average of valid platforms only
        valid_platform_count = Enum.count(valid_platforms)

        valid_platforms
        |> Enum.map(fn {_platform, score} -> score end)
        |> Enum.sum()
        |> Kernel./(valid_platform_count)
      end
    end
  end

  # Compute divergence between algorithmic and epistemic signals
  defp compute_divergence(algorithmic_score, epistemic_confidence, verdict) do
    base_divergence = abs(algorithmic_score - epistemic_confidence)

    # Amplify divergence if verdict is negative but algorithm scores high
    amplified =
      if verdict in [:reject, :defer] and algorithmic_score > 0.6 do
        base_divergence * 1.5
      else
        base_divergence
      end

    normalize_score(amplified)
  end

  # Calculate evidence backing score from epistemic data
  defp evidence_backing_score(epistemic) do
    evidence = safe_get_evidence(epistemic)

    # Count different types of evidence - evidence is now guaranteed to be a list or map
    source_count =
      case evidence do
        evidence_map when is_map(evidence_map) ->
          Enum.count(Map.get(evidence_map, :sources, []))

        _ ->
          0
      end

    citation_count =
      case evidence do
        evidence_map when is_map(evidence_map) ->
          Enum.count(Map.get(evidence_map, :citations, []))

        _ ->
          0
      end

    data_points =
      case evidence do
        evidence_map when is_map(evidence_map) ->
          Enum.count(Map.get(evidence_map, :data_points, []))

        _ ->
          0
      end

    # Calculate normalized score
    total_evidence = source_count + citation_count + data_points

    score =
      cond do
        total_evidence >= 10 -> 0.9
        total_evidence >= 5 -> 0.7
        total_evidence >= 3 -> 0.5
        total_evidence >= 1 -> 0.3
        true -> 0.1
      end

    normalize_score(score)
  end

  # Detect the primary tension in the content
  defp detect_primary_tension(features, epistemic, reach_score, evidence_score) do
    text = Map.get(features, :text, "")
    controversy_score = Map.get(epistemic, :controversy_score, 0.0)
    claim_strength = Map.get(epistemic, :claim_strength, 0.0)

    tensions = []

    # Check for controversy
    tensions =
      if AlgorithmicLensThresholds.is_highly_controversial?(controversy_score) do
        [{:controversy, controversy_score} | tensions]
      else
        tensions
      end

    # Check for strong claims
    tensions =
      if AlgorithmicLensThresholds.is_strong_claim?(claim_strength) do
        [{:claims, claim_strength} | tensions]
      else
        tensions
      end

    # Check for evidence issues
    tensions =
      if not AlgorithmicLensThresholds.has_sufficient_evidence?(evidence_score) do
        [{:evidence, 1.0 - evidence_score} | tensions]
      else
        tensions
      end

    # Check for nuance (questions, qualifiers)
    qualifiers = ["might", "could", "perhaps", "possibly", "some", "often"]
    has_nuance = qualifiers |> Enum.any?(&String.contains?(String.downcase(text), &1))

    tensions =
      if has_nuance do
        # Higher tension score when reach is high (algorithmic pressure vs epistemic nuance)
        nuance_score = if reach_score > 0.7, do: 0.8, else: 0.6
        [{:nuance, nuance_score} | tensions]
      else
        tensions
      end

    # Check for format issues (length extremes)
    word_count = Map.get(features, :word_count, 0)

    tensions =
      if word_count < 50 or word_count > 500 do
        [{:format, 0.5} | tensions]
      else
        tensions
      end

    # Select highest tension
    case tensions |> Enum.sort_by(fn {_type, score} -> -score end) |> List.first() do
      {type, _score} -> Atom.to_string(type)
      nil -> "none"
    end
  end

  # Build disclaimer based on divergence analysis
  defp build_disclaimer(divergence_gap, divergence_band, primary_tension) do
    base =
      case divergence_band do
        :high -> "High divergence detected between algorithmic reach and epistemic confidence. "
        :medium -> "Moderate divergence between viral potential and content validity. "
        :low -> "Minimal divergence between platform algorithms and epistemic analysis. "
      end

    tension_note =
      case primary_tension do
        "controversy" ->
          "Content contains controversial elements that may increase engagement but require careful consideration."

        "claims" ->
          "Strong claims detected that may require additional evidence for responsible sharing."

        "evidence" ->
          "Limited evidence backing detected. Consider strengthening support before posting."

        "nuance" ->
          "Nuanced content may not align with platform optimization preferences."

        "format" ->
          "Content format may not be optimized for platform algorithms."

        _ ->
          "Content appears balanced for platform distribution."
      end

    severity =
      if divergence_gap > 0.7 do
        " Critical review recommended."
      else
        ""
      end

    base <> tension_note <> severity
  end

  # Build platform-specific algorithm factors
  defp build_factors(platform, features, reach_score) do
    # Fallback to empty string if text is not in features
    text = Map.get(features, :text, Map.get(features, :content, ""))

    case platform do
      :linkedin ->
        factors = []

        word_count = Map.get(features, :word_count, 0)

        factors =
          if word_count >= 120 and word_count <= 350 do
            [
              %{
                type: "length_optimal",
                reason: "Word count in optimal range 120-350",
                strength: 0.8
              }
              | factors
            ]
          else
            [
              %{
                type: "length_suboptimal",
                reason: "Word count outside optimal range",
                strength: 0.3
              }
              | factors
            ]
          end

        bullet_points = Enum.count(Regex.scan(~r/^[\*\-\•]/m, text))

        factors =
          if bullet_points >= 3 do
            [
              %{
                type: "list_structure",
                reason: "Contains list formatting LinkedIn favors",
                strength: 0.7
              }
              | factors
            ]
          else
            factors
          end

        factors

      :x ->
        factors = []

        char_count = String.length(text)

        factors =
          if char_count <= 280 do
            [
              %{type: "length_optimal", reason: "Within single tweet length", strength: 0.9}
              | factors
            ]
          else
            [%{type: "thread_format", reason: "Requires thread format", strength: 0.5} | factors]
          end

        factors =
          if String.ends_with?(String.trim(text), "?") do
            [
              %{type: "engagement_hook", reason: "Question encourages replies", strength: 0.6}
              | factors
            ]
          else
            factors
          end

        factors

      :instagram ->
        factors = []

        emoji_count = Enum.count(Regex.scan(~r/[\x{1F300}-\x{1F9FF}]/u, text))

        factors =
          if emoji_count >= 1 and emoji_count <= 4 do
            [
              %{
                type: "emoji_optimization",
                reason: "Optimal emoji usage for engagement",
                strength: 0.7
              }
              | factors
            ]
          else
            factors
          end

        hashtag_count = Enum.count(Regex.scan(~r/#\w+/, text))

        factors =
          if hashtag_count >= 5 and hashtag_count <= 12 do
            [
              %{
                type: "hashtag_strategy",
                reason: "Hashtag count in discovery sweet spot",
                strength: 0.8
              }
              | factors
            ]
          else
            factors
          end

        factors

      :tiktok ->
        factors = []

        first_words =
          text |> String.split() |> Enum.take(5) |> Enum.join(" ") |> String.downcase()

        hook_phrases = ["wait", "stop", "you won't believe"]
        has_hook = hook_phrases |> Enum.any?(&String.contains?(first_words, &1))

        factors =
          if has_hook do
            [
              %{type: "scroll_stopper", reason: "Strong hook in first 5 words", strength: 0.9}
              | factors
            ]
          else
            factors
          end

        trend_words = ["pov", "nobody talks about", "wait for it"]
        has_trends = trend_words |> Enum.any?(&String.contains?(String.downcase(text), &1))

        factors =
          if has_trends do
            [
              %{type: "trend_alignment", reason: "Uses trending format/phrases", strength: 0.7}
              | factors
            ]
          else
            factors
          end

        factors

      # Note: :threads is canonicalized to :facebook, keeping for backward compatibility
      :threads ->
        # Delegate to facebook logic
        build_factors(:facebook, features, reach_score)

      _ ->
        [%{type: "default", reason: "Standard content analysis", strength: reach_score}]
    end
    |> Enum.map(fn factor ->
      # Ensure all strength values are normalized
      Map.put(factor, :strength, normalize_score(factor.strength))
    end)
  end

  # Build epistemic conflicts for platform
  defp build_conflicts(platform, epistemic_confidence, evidence_score, reach_score) do
    conflicts = []

    # Check confidence vs reach divergence
    confidence_divergence = abs(reach_score - epistemic_confidence)

    conflicts =
      if confidence_divergence > 0.4 do
        conflict = %{
          conflict: "confidence_mismatch",
          threshold: "#{AlgorithmicLensThresholds.low_confidence()}",
          current:
            "epistemic: #{Float.round(epistemic_confidence, 2)}, reach: #{Float.round(reach_score, 2)}"
        }

        [conflict | conflicts]
      else
        conflicts
      end

    # Check evidence sufficiency
    conflicts =
      if not AlgorithmicLensThresholds.has_sufficient_evidence?(evidence_score) and
           reach_score > 0.6 do
        conflict = %{
          conflict: "insufficient_evidence",
          threshold: "#{AlgorithmicLensThresholds.low_evidence_backing()}",
          current: "#{Float.round(evidence_score, 2)}"
        }

        [conflict | conflicts]
      else
        conflicts
      end

    # Platform-specific conflict checks
    platform_conflicts =
      case platform do
        :linkedin when reach_score > 0.7 and epistemic_confidence < 0.5 ->
          [
            %{
              conflict: "professional_credibility_risk",
              threshold: "confidence > 0.5 for high reach",
              current: "confidence: #{Float.round(epistemic_confidence, 2)}"
            }
          ]

        :x when reach_score > 0.8 and evidence_score < 0.3 ->
          [
            %{
              conflict: "viral_misinformation_risk",
              threshold: "evidence > #{AlgorithmicLensThresholds.low_evidence_backing()}",
              current: "evidence: #{Float.round(evidence_score, 2)}"
            }
          ]

        _ ->
          []
      end

    conflicts ++ platform_conflicts
  end

  # Normalize score to ensure 0.0-1.0 range and handle NaN
  defp normalize_score(score) when is_number(score) do
    cond do
      # NaN check
      score != score -> 0.0
      score < 0.0 -> 0.0
      score > 1.0 -> 1.0
      true -> Float.round(score, 3)
    end
  end

  defp normalize_score(_), do: 0.0

  # Safe evidence extraction helper to prevent crashes
  defp safe_get_evidence(nil), do: %{}

  defp safe_get_evidence(epistemic) when is_map(epistemic) do
    case Map.get(epistemic, :evidence) do
      evidence when is_map(evidence) ->
        evidence

      evidence when is_list(evidence) ->
        # Convert list to map structure if needed
        %{sources: evidence, citations: [], data_points: []}

      _ ->
        %{}
    end
  end

  defp safe_get_evidence(_), do: %{}

  # CRITICAL: Normalize platform_gates to prevent BadMapError crashes
  # Handles: nil, lists, invalid maps, missing keys, malformed structures
  @doc false
  defp normalize_platform_gates(nil) do
    Logger.debug("AlgorithmicLens: platform_gates was nil, using default structure")

    %{
      verdict: :unknown,
      platform_scores: %{}
    }
  end

  defp normalize_platform_gates(gates) when is_list(gates) do
    # Handle list of error maps like [%{reason: "..."}]
    cond do
      # Check if it's an error list
      Enum.all?(gates, fn
        %{reason: _} -> true
        %{"reason" => _} -> true
        _ -> false
      end) ->
        Logger.warning(
          "AlgorithmicLens: platform_gates contains errors: #{inspect(gates)}, using default structure"
        )

        %{
          verdict: :error,
          platform_scores: %{},
          errors: gates
        }

      # Try to extract platform data from list
      true ->
        Logger.warning("AlgorithmicLens: platform_gates is a list, attempting extraction")

        extracted_platforms =
          gates
          |> Enum.filter(&is_map/1)
          |> Enum.reduce(%{}, fn item, acc ->
            # Try to extract platform info from each item
            case item do
              %{platform: platform, score: score} ->
                Map.put(acc, to_string(platform), score)

              %{"platform" => platform, "score" => score} ->
                Map.put(acc, platform, score)

              _ ->
                acc
            end
          end)

        %{
          verdict: :normalized,
          platform_scores: extracted_platforms
        }
    end
  end

  defp normalize_platform_gates(gates) when is_map(gates) do
    # Ensure platform_scores key exists and is a map
    platform_scores =
      case Map.get(gates, :platform_scores) do
        scores when is_map(scores) ->
          scores

        scores when is_list(scores) ->
          # Convert list to map if possible
          Logger.debug("AlgorithmicLens: platform_scores is a list, converting to map")

          Enum.reduce(scores, %{}, fn
            {k, v}, acc -> Map.put(acc, to_string(k), v)
            %{platform: p, score: s}, acc -> Map.put(acc, to_string(p), s)
            %{"platform" => p, "score" => s}, acc -> Map.put(acc, to_string(p), s)
            _, acc -> acc
          end)

        nil ->
          # If platform_scores doesn't exist, check if gates itself has platform data
          # This handles the case where platform_gates IS the platform_scores
          if Map.has_key?(gates, "x") or Map.has_key?(gates, :x) or
               Map.has_key?(gates, "linkedin") or Map.has_key?(gates, :linkedin) or
               Map.has_key?(gates, "twitter") or Map.has_key?(gates, :twitter) do
            # gates itself contains platform scores - extract only platform keys
            gates
            |> Enum.filter(fn {k, _v} ->
              k in [
                "x",
                "linkedin",
                "twitter",
                "instagram",
                "tiktok",
                # threads canonicalized to facebook
                "facebook",
                :x,
                :linkedin,
                :twitter,
                :instagram,
                :tiktok,
                # threads canonicalized to facebook
                :facebook
              ]
            end)
            |> Map.new(fn {k, v} -> {to_string(k), v} end)
          else
            # Try alternative keys
            Map.get(gates, "platform_scores", %{})
          end

        _ ->
          # Try alternative keys
          Map.get(gates, "platform_scores", %{})
      end

    # Ensure verdict exists
    verdict = Map.get(gates, :verdict, Map.get(gates, "verdict", :unknown))

    %{
      verdict: verdict,
      platform_scores: ensure_platform_scores_map(platform_scores)
    }
  end

  defp normalize_platform_gates(gates) do
    Logger.error(
      "AlgorithmicLens: Unexpected platform_gates type: #{inspect(gates)}, using default structure"
    )

    %{
      verdict: :error,
      platform_scores: %{}
    }
  end

  # Ensure platform_scores is always a valid map with string keys
  defp ensure_platform_scores_map(nil), do: %{}

  defp ensure_platform_scores_map(scores) when is_map(scores) do
    # Normalize all keys to strings
    Enum.reduce(scores, %{}, fn {k, v}, acc ->
      key = to_string(k)
      value = ensure_float(v, 0.0)
      Map.put(acc, key, value)
    end)
  rescue
    _ -> %{}
  end

  defp ensure_platform_scores_map(_), do: %{}

  # Defensive input validation helpers
  defp ensure_map(value, _name) when is_map(value), do: value
  defp ensure_map(nil, _name), do: %{}

  defp ensure_map(value, name) do
    Logger.warning("#{name} must be a map, got: #{inspect(value)}, using empty map")
    %{}
  end

  defp ensure_float(value, _default) when is_float(value), do: value
  defp ensure_float(value, _default) when is_integer(value), do: value / 1.0
  defp ensure_float(_, default), do: default
end
