defmodule Sparkline.Core.EpistemicConfidence do
  @moduledoc """
  Epistemic Confidence Split - Content vs Model Confidence

  Separates confidence assessment into two distinct dimensions:

  ## Content Confidence (0.0-1.0)
  Intrinsic quality assessment of the content itself:
  - Clarity and structure
  - Evidence and data quality
  - Actionability and value
  - Engagement potential

  ## Model Confidence (0.0-1.0)
  Reliability of our predictions:
  - Domain familiarity (are we in our training domain?)
  - Input quality and completeness
  - Edge case detection
  - Prediction uncertainty

  ## Epistemic Honesty
  When model confidence is low, we explicitly communicate:
  - What we don't know
  - Why our predictions might be unreliable
  - What additional data would help
  - Actionable guidance despite uncertainty

  Performance target: < 25ms per analysis
  """

  require Logger

  @performance_budget_ms 25

  # Domain keywords for model confidence assessment
  @high_confidence_domains %{
    "marketing" =>
      ~w[engagement viral social media content hashtag trending audience reach impressions],
    "education" =>
      ~w[learn tutorial guide howto explain teach lesson course educational knowledge],
    "technology" =>
      ~w[code api software development programming tech digital app platform system],
    "business" => ~w[roi revenue profit growth strategy market customer sales conversion metrics]
  }

  # Edge case patterns that reduce model confidence
  @edge_case_patterns [
    # Non-ASCII heavy content
    ~r/[^\x00-\x7F]{10,}/u,
    # Excessive acronyms
    ~r/\b[A-Z]{15,}\b/,
    # Symbol-heavy content
    ~r/(?:[\p{So}\p{Sk}]){5,}/u,
    # Very long number sequences
    ~r/\d{20,}/,
    # Excessive character repetition
    ~r/(.)\1{10,}/
  ]

  @doc """
  Calculate both content and model confidence scores.

  ## Parameters
  - features: Content features map
  - context: Analysis context (platform, audience, etc.)
  - options: Additional options

  ## Returns
  Map containing:
  - content_confidence: Quality of content (0.0-1.0)
  - model_confidence: Reliability of predictions (0.0-1.0)
  - epistemic_warnings: List of honesty warnings
  - processing_time_ms: Performance metric
  """
  @spec split_confidence(map(), map(), keyword()) :: map()
  def split_confidence(features, context, _options \\ []) do
    start_time = System.monotonic_time(:millisecond)

    # Calculate content confidence (intrinsic quality)
    content_confidence = calculate_content_confidence(features)

    # Calculate model confidence (prediction reliability)
    model_confidence = calculate_model_confidence(features, context)

    # Generate epistemic honesty warnings if model confidence is low
    warnings = generate_epistemic_warnings(model_confidence, features, context)

    # Calculate combined confidence for backward compatibility
    total_confidence = combine_confidence(content_confidence, model_confidence)

    processing_time = System.monotonic_time(:millisecond) - start_time

    if processing_time > @performance_budget_ms do
      Logger.warning("Epistemic confidence calculation exceeded budget: #{processing_time}ms")
    end

    # Wave 4: Add coherence explanation when confidence differs
    epistemic_split =
      if abs(content_confidence - model_confidence) > 0.3 do
        generate_confidence_split_explanation(
          content_confidence,
          model_confidence,
          features,
          context
        )
      else
        nil
      end

    %{
      content_confidence: Float.round(content_confidence, 3),
      model_confidence: Float.round(model_confidence, 3),
      total_confidence: Float.round(total_confidence, 3),
      epistemic_warnings: warnings,
      epistemic_split: epistemic_split,
      confidence_factors: %{
        content: analyze_content_factors(features),
        model: analyze_model_factors(features, context)
      },
      recommendations: generate_confidence_recommendations(content_confidence, model_confidence),
      processing_time_ms: processing_time
    }
  end

  # Calculate content confidence based on intrinsic quality
  defp calculate_content_confidence(features) do
    factors = []

    # Structure and clarity (0.0-0.25)
    structure_score = assess_structure_quality(features)
    factors = [{:structure, structure_score * 0.25} | factors]

    # Evidence and data quality (0.0-0.25)
    evidence_score = assess_evidence_quality(features)
    factors = [{:evidence, evidence_score * 0.25} | factors]

    # Actionability (0.0-0.25)
    actionability_score = assess_actionability(features)
    factors = [{:actionability, actionability_score * 0.25} | factors]

    # Engagement potential (0.0-0.25)
    engagement_score = assess_engagement_potential(features)
    factors = [{:engagement, engagement_score * 0.25} | factors]

    # Sum all weighted factors
    factors
    |> Enum.map(fn {_, score} -> score end)
    |> Enum.sum()
    |> min(1.0)
    |> max(0.0)
  end

  # Calculate model confidence based on prediction reliability
  defp calculate_model_confidence(features, context) do
    factors = []

    # Domain familiarity (0.0-0.4)
    domain_score = assess_domain_familiarity(features, context)
    factors = [{:domain, domain_score * 0.4} | factors]

    # Input quality (0.0-0.3)
    input_score = assess_input_quality(features)
    factors = [{:input_quality, input_score * 0.3} | factors]

    # Edge case detection (0.0-0.3)
    edge_score = 1.0 - detect_edge_cases(features)
    factors = [{:edge_cases, edge_score * 0.3} | factors]

    # Sum all weighted factors
    factors
    |> Enum.map(fn {_, score} -> score end)
    |> Enum.sum()
    |> min(1.0)
    |> max(0.0)
  end

  # Assess structural quality of content
  defp assess_structure_quality(features) do
    scores = []

    # Length appropriateness
    length_score =
      cond do
        Map.get(features, :length) < 20 -> 0.2
        Map.get(features, :length) > 5000 -> 0.4
        Map.get(features, :length) >= 100 and Map.get(features, :length) <= 1000 -> 1.0
        true -> 0.7
      end

    scores = [length_score | scores]

    # Paragraph structure
    paragraph_score = if Map.get(features, :has_paragraphs), do: 1.0, else: 0.5
    scores = [paragraph_score | scores]

    # Sentence variety
    sentence_score =
      if Map.get(features, :avg_sentence_length) && Map.get(features, :avg_sentence_length) > 5 &&
           Map.get(features, :avg_sentence_length) < 25, do: 1.0, else: 0.6

    scores = [sentence_score | scores]

    # Calculate average
    score_count = Enum.count(scores)
    Enum.sum(scores) / score_count
  end

  # Assess evidence and data quality
  defp assess_evidence_quality(features) do
    scores = []

    # Presence of numbers/data
    data_score =
      cond do
        Map.get(features, :numbers_count) && Map.get(features, :numbers_count) > 5 -> 1.0
        Map.get(features, :numbers_count) && Map.get(features, :numbers_count) > 2 -> 0.8
        Map.get(features, :numbers_count) && Map.get(features, :numbers_count) > 0 -> 0.6
        true -> 0.3
      end

    scores = [data_score | scores]

    # Links and references
    link_score =
      cond do
        Map.get(features, :link_count) && Map.get(features, :link_count) > 3 -> 0.9
        Map.get(features, :link_count) && Map.get(features, :link_count) > 0 -> 0.7
        true -> 0.4
      end

    scores = [link_score | scores]

    # Specificity (opposite of vagueness)
    specificity_score = if Map.get(features, :contains_specific_claims), do: 1.0, else: 0.5
    scores = [specificity_score | scores]

    score_count = Enum.count(scores)
    Enum.sum(scores) / score_count
  end

  # Assess actionability of content
  defp assess_actionability(features) do
    action_indicators = [
      Map.get(features, :has_call_to_action),
      Map.get(features, :contains_how_to),
      Map.get(features, :has_numbered_list),
      Map.get(features, :contains_imperatives)
    ]

    action_count = Enum.count(action_indicators, & &1)

    cond do
      action_count >= 3 -> 1.0
      action_count == 2 -> 0.8
      action_count == 1 -> 0.6
      true -> 0.3
    end
  end

  # Assess engagement potential
  defp assess_engagement_potential(features) do
    scores = []

    # Emotional resonance
    emotion_score =
      if Map.get(features, :emotion_words) && Map.get(features, :emotion_words) > 0,
        do: 0.9,
        else: 0.4

    scores = [emotion_score | scores]

    # Question presence
    question_score = if Map.get(features, :has_question), do: 0.8, else: 0.5
    scores = [question_score | scores]

    # Hashtag optimization
    hashtag_count = Enum.count(features[:hashtags] || [])

    hashtag_score =
      cond do
        hashtag_count >= 3 and hashtag_count <= 7 -> 1.0
        hashtag_count > 0 -> 0.7
        true -> 0.3
      end

    scores = [hashtag_score | scores]

    # Hook quality
    hook_score = if Map.get(features, :strong_opening), do: 1.0, else: 0.5
    scores = [hook_score | scores]

    score_count = Enum.count(scores)
    Enum.sum(scores) / score_count
  end

  # Assess domain familiarity for model confidence
  defp assess_domain_familiarity(features, context) do
    content_text = features[:content] || ""
    platform = context[:platform] || "general"

    # Check for domain keyword matches
    domain_scores =
      @high_confidence_domains
      |> Enum.map(fn {domain, keywords} ->
        matches =
          Enum.count(keywords, fn keyword ->
            String.contains?(String.downcase(content_text), keyword)
          end)

        # 3+ keywords = full confidence
        score = min(matches / 3, 1.0)
        {domain, score}
      end)

    # Take the highest domain match
    max_domain_score =
      domain_scores
      |> Enum.map(fn {_, score} -> score end)
      # Base confidence even for unknown domains
      |> Enum.max(fn -> 0.3 end)

    # Platform familiarity bonus
    platform_bonus =
      case platform do
        p when p in ["x", "twitter", "linkedin", "instagram", "tiktok"] -> 0.2
        _ -> 0.0
      end

    min(max_domain_score + platform_bonus, 1.0)
  end

  # Assess input quality and completeness
  defp assess_input_quality(features) do
    required_features = [
      :content,
      :length,
      :hashtags,
      :platform,
      :language,
      :has_media,
      :engagement_triggers
    ]

    present_count =
      Enum.count(required_features, fn key ->
        Map.has_key?(features, key) && features[key] != nil
      end)

    completeness = present_count / Enum.count(required_features)

    # Check for data quality issues
    quality_penalty =
      cond do
        Map.get(features, :length) == 0 -> 0.5
        Map.get(features, :content) == "" -> 0.5
        true -> 0.0
      end

    max(completeness - quality_penalty, 0.1)
  end

  # Detect edge cases that reduce model confidence
  defp detect_edge_cases(features) do
    content = features[:content] || ""

    edge_case_score =
      @edge_case_patterns
      |> Enum.map(fn pattern ->
        if Regex.match?(pattern, content), do: 0.2, else: 0.0
      end)
      |> Enum.sum()

    # Check for unusual feature combinations
    unusual_score =
      cond do
        Map.get(features, :length) && Map.get(features, :length) > 10_000 -> 0.3
        Map.get(features, :length) && Map.get(features, :length) < 10 -> 0.3
        Enum.count(features[:hashtags] || []) > 30 -> 0.3
        true -> 0.0
      end

    min(edge_case_score + unusual_score, 1.0)
  end

  # Generate epistemic honesty warnings
  defp generate_epistemic_warnings(model_confidence, features, context) do
    warnings = []

    # Low model confidence warning
    warnings =
      if model_confidence < 0.5 do
        ["Model confidence low: Predictions may be unreliable for this content type" | warnings]
      else
        warnings
      end

    # Domain unfamiliarity warning
    warnings =
      if model_confidence < 0.6 && !detected_known_domain?(features) do
        ["Content appears to be outside primary training domains" | warnings]
      else
        warnings
      end

    # Edge case warnings
    warnings =
      if detect_edge_cases(features) > 0.3 do
        ["Unusual content patterns detected that may affect prediction accuracy" | warnings]
      else
        warnings
      end

    # Input quality warnings
    warnings =
      if assess_input_quality(features) < 0.5 do
        ["Incomplete or low-quality input data may affect analysis accuracy" | warnings]
      else
        warnings
      end

    # Platform-specific warnings
    warnings =
      case Map.get(context, :platform) do
        p when p not in ["x", "twitter", "linkedin", "instagram", "tiktok", "threads"] ->
          ["Platform '#{p}' has limited training data - predictions may vary" | warnings]

        _ ->
          warnings
      end

    Enum.reverse(warnings)
  end

  # Check if content matches known domains
  defp detected_known_domain?(features) do
    content_text = String.downcase(features[:content] || "")

    @high_confidence_domains
    |> Enum.any?(fn {_domain, keywords} ->
      matching_keywords =
        Enum.count(keywords, fn keyword ->
          String.contains?(content_text, keyword)
        end)

      matching_keywords >= 2
    end)
  end

  # Analyze content confidence factors
  defp analyze_content_factors(features) do
    %{
      structure: assess_structure_quality(features),
      evidence: assess_evidence_quality(features),
      actionability: assess_actionability(features),
      engagement_potential: assess_engagement_potential(features)
    }
  end

  # Analyze model confidence factors
  defp analyze_model_factors(features, context) do
    %{
      domain_familiarity: assess_domain_familiarity(features, context),
      input_quality: assess_input_quality(features),
      edge_case_risk: detect_edge_cases(features)
    }
  end

  # Combine content and model confidence
  defp combine_confidence(content_conf, model_conf) do
    # Use geometric mean to penalize low scores in either dimension
    # This ensures we don't overstate confidence when model is uncertain
    :math.sqrt(content_conf * model_conf)
  end

  # Wave 4: Explain confidence split when they significantly differ
  defp generate_confidence_split_explanation(content_conf, model_conf, features, context) do
    platform = context[:platform] || "unknown"

    cond do
      content_conf > model_conf + 0.3 ->
        # Content is good but model uncertain
        case platform do
          p when p in ["instagram", "tiktok"] ->
            "Content quality is strong (#{Float.round(content_conf * 100, 0)}%) but this appears to be a unique style. Monitor engagement closely."

          "linkedin" ->
            "Professional content quality is high (#{Float.round(content_conf * 100, 0)}%) but topic may be niche. Track industry response."

          _ ->
            "Content structure is solid (#{Float.round(content_conf * 100, 0)}%) but prediction confidence is lower (#{Float.round(model_conf * 100, 0)}%). This may be innovative content worth testing."
        end

      model_conf > content_conf + 0.3 ->
        # Model confident but content needs work
        missing = []

        missing =
          if Enum.empty?(features[:hashtags] || []), do: ["hashtags" | missing], else: missing

        missing = if Map.get(features, :length) < 50, do: ["more detail" | missing], else: missing

        missing =
          if not Map.get(features, :has_call_to_action, false),
            do: ["clear CTA" | missing],
            else: missing

        if Enum.empty?(missing) do
          "Analysis model is confident (#{Float.round(model_conf * 100, 0)}%) but content could be enhanced. Consider adding personality or unique perspective."
        else
          "Pattern recognition is strong (#{Float.round(model_conf * 100, 0)}%) but content needs: #{Enum.join(missing, ", ")}."
        end

      true ->
        nil
    end
  end

  # Generate actionable recommendations based on confidence split
  defp generate_confidence_recommendations(content_conf, model_conf) do
    recommendations = []

    # Content improvement recommendations
    recommendations =
      if content_conf < 0.7 do
        content_recs = []

        content_recs =
          if content_conf < 0.4,
            do: ["Add specific data points or evidence" | content_recs],
            else: content_recs

        content_recs =
          if content_conf < 0.5,
            do: ["Include a clear call-to-action" | content_recs],
            else: content_recs

        content_recs =
          if content_conf < 0.6,
            do: ["Optimize content structure with paragraphs" | content_recs],
            else: content_recs

        recommendations ++ content_recs
      else
        recommendations
      end

    # Model confidence recommendations
    recommendations =
      if model_conf < 0.6 do
        model_recs = []

        model_recs =
          if model_conf < 0.3,
            do: ["Consider A/B testing due to prediction uncertainty" | model_recs],
            else: model_recs

        model_recs =
          if model_conf < 0.5,
            do: ["Gather more engagement data for this content type" | model_recs],
            else: model_recs

        recommendations ++ model_recs
      else
        recommendations
      end

    # Combined recommendations
    recommendations =
      if content_conf > 0.7 && model_conf < 0.6 do
        ["Content quality is good but predictions uncertain - monitor closely" | recommendations]
      else
        recommendations
      end

    recommendations =
      if content_conf < 0.5 && model_conf > 0.7 do
        ["Model confident but content needs improvement - focus on quality" | recommendations]
      else
        recommendations
      end

    # Limit to top 5 recommendations
    Enum.take(recommendations, 5)
  end

  @doc """
  Calculate confidence scores for a batch of content items.
  Optimized for performance with parallel processing.
  """
  @spec batch_split_confidence(list(map()), map(), keyword()) :: list(map())
  def batch_split_confidence(features_list, context, options \\ []) do
    chunk_size = Keyword.get(options, :chunk_size, 10)
    max_concurrency = Keyword.get(options, :max_concurrency, System.schedulers_online())

    features_list
    |> Enum.chunk_every(chunk_size)
    |> Task.async_stream(
      fn chunk ->
        Enum.map(chunk, fn features ->
          split_confidence(features, context, options)
        end)
      end,
      max_concurrency: max_concurrency,
      timeout: 10_000
    )
    |> Enum.flat_map(fn {:ok, results} -> results end)
  end
end
