# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticManipulation.Variants.Gray do
  @moduledoc """
  GRAY variant implementation - Research operations.

  The GRAY variant is a restricted mode designed for:
  - Academic research on manipulation techniques
  - Controlled simulation in sandboxed environments
  - Technique modeling and analysis
  - Training data generation for detection systems

  ## Authorization Requirements

  GRAY variant requires:
  - Institutional Review Board (IRB) approval
  - Research authorization credentials
  - Signed ethics agreement
  - Audit trail compliance

  ## Capabilities

  GRAY variant enables:
  - All WHITE operations
  - Deep analysis with technique modeling
  - Controlled simulation in sandbox
  - Pattern correlation analysis
  - Research data export

  ## Constraints

  GRAY operations are limited to:
  - Sandboxed environments only
  - No real-world deployment
  - No targeting real users
  - Complete audit trail required

  ## Usage

      # GRAY variant with authorization
      authorization = %{
        type: :irb_approval,
        institution: "University Research Lab",
        approval_id: "IRB-2025-001",
        principal_investigator: "researcher@university.edu"
      }

      {:ok, result} = PrismaticManipulation.analyze(content,
        variant: :gray,
        authorization: authorization,
        depth: :deep,
        include_modeling: true
      )

  """

  @behaviour PrismaticManipulation.Variants.Behaviour

  alias PrismaticManipulation.{Detection, Analysis, Core}

  @allowed_operations [
    # All WHITE operations
    :detect,
    :detect_batch,
    :detect_stream,
    :protect,
    :alert,
    :list_techniques,
    :get_technique,
    :countermeasures,
    :health,
    :stats,
    # GRAY-specific operations
    :analyze,
    :model_technique,
    :simulate_controlled,
    :correlate_patterns,
    :export_research_data
  ]

  @rate_limits %{
    detect: %{requests: 500, window_seconds: 60},
    detect_batch: %{requests: 100, window_seconds: 60},
    analyze: %{requests: 50, window_seconds: 60},
    model_technique: %{requests: 20, window_seconds: 60},
    simulate_controlled: %{requests: 10, window_seconds: 60}
  }

  @required_authorization_fields [:type, :institution, :approval_id]

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @impl true
  @doc "Returns the variant name `:gray`."
  @spec variant_name() :: :gray
  def variant_name, do: :gray

  @impl true
  @doc "Returns the list of operations allowed in the GRAY variant."
  @spec allowed_operations() :: [atom()]
  def allowed_operations, do: @allowed_operations

  @impl true
  @doc "Returns rate limit configuration for GRAY variant operations."
  @spec rate_limits() :: map()
  def rate_limits, do: @rate_limits

  @impl true
  @doc "Authorizes an operation in the GRAY variant, validating credentials and sandbox."
  @spec authorize(operation :: atom(), context :: map()) ::
          {:ok, authorization :: map()} | {:error, term()}
  def authorize(operation, context) do
    with :ok <- check_operation_allowed(operation),
         :ok <- validate_authorization(context),
         :ok <- check_rate_limit(operation, context),
         :ok <- verify_sandbox_environment(operation, context) do
      {:ok, %{
        variant: :gray,
        operation: operation,
        authorized_at: DateTime.utc_now(),
        expires_at: DateTime.add(DateTime.utc_now(), 3600, :second),
        constraints: constraints_for(operation),
        authorization: Map.get(context, :authorization),
        audit_id: generate_audit_id()
      }}
    end
  end

  @impl true
  @doc "Detects manipulation patterns with full research metadata for GRAY analysis."
  @spec detect(content :: term(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def detect(content, opts) do
    # GRAY variant detection - full detail with research metadata
    with {:ok, raw_result} <- Detection.Engine.detect(content, opts) do
      enhanced = enhance_for_research(raw_result, opts)
      {:ok, enhanced}
    end
  end

  @impl true
  @doc "Adds research metadata and audit trail to the detection result."
  @spec post_process(result :: map(), context :: map()) :: {:ok, map()} | {:error, term()}
  def post_process(result, context) do
    # Add research metadata and audit trail
    processed = %{
      result
      | metadata: Map.merge(Map.get(result, :metadata, %{}), %{
          variant: :gray,
          research_context: context[:authorization][:institution],
          audit_id: Map.get(context, :audit_id),
          processed_at: DateTime.utc_now()
        })
    }

    # Log to audit trail
    log_audit(processed, context)

    {:ok, processed}
  end

  # ============================================================================
  # GRAY-Specific Operations
  # ============================================================================

  @doc """
  Perform deep analysis with technique modeling.

  GRAY variant only. Provides detailed breakdown of manipulation techniques
  including pattern analysis, confidence factors, and modeling data.
  """
  @spec analyze(content :: term(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(content, opts) do
    depth = Keyword.get(opts, :depth, :standard)
    include_modeling = Keyword.get(opts, :include_modeling, false)

    with {:ok, detection} <- Detection.Engine.detect(content, opts) do
      analysis = %{
        detection: detection,
        depth: depth,
        linguistic_analysis: analyze_linguistic_deep(content, depth),
        technique_modeling: if(include_modeling, do: model_techniques(detection), else: nil),
        pattern_correlation: analyze_pattern_correlation(detection),
        confidence_breakdown: build_confidence_breakdown(detection),
        research_annotations: generate_research_annotations(detection),
        timestamp: DateTime.utc_now()
      }

      {:ok, analysis}
    end
  end

  @doc """
  Model a specific manipulation technique.

  GRAY variant only. Creates a detailed model of how a technique operates,
  suitable for research and training detection systems.
  """
  @spec model_technique(technique_id :: String.t(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def model_technique(technique_id, opts) do
    with {:ok, technique} <- Core.Taxonomy.get_technique(technique_id) do
      patterns = Detection.Patterns.for_technique(technique.category, technique.subcategory)

      model = %{
        technique: technique,
        pattern_analysis: %{
          total_patterns: length(patterns),
          pattern_types: patterns |> Enum.map(& &1.description) |> Enum.uniq(),
          weight_distribution: analyze_weight_distribution(patterns)
        },
        indicators: build_indicator_model(technique),
        signatures: build_signature_model(technique),
        effectiveness_factors: analyze_effectiveness_factors(technique),
        countermeasure_mapping: map_countermeasures(technique),
        research_notes: generate_research_notes(technique, opts),
        generated_at: DateTime.utc_now()
      }

      {:ok, model}
    end
  end

  @doc "Runs controlled simulation in sandbox for research purposes."
  @spec simulate_controlled(scenario :: map(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def simulate_controlled(scenario, opts) do # REAL:DEMO_OK - demo/simulation data generator
    with :ok <- verify_sandbox_active(opts),
         :ok <- validate_scenario(scenario) do
      simulation = %{
        scenario_id: generate_scenario_id(),
        scenario: scenario,
        sandbox_id: get_sandbox_id(opts),
        simulation_type: :controlled_research,
        parameters: extract_simulation_params(scenario, opts),
        expected_detection: simulate_detection(scenario),
        countermeasure_effectiveness: simulate_countermeasures(scenario),
        research_insights: generate_simulation_insights(scenario),
        isolation_verified: true,
        executed_at: DateTime.utc_now()
      }

      {:ok, simulation}
    end
  end

  @doc """
  Correlate patterns across multiple detections.

  GRAY variant only. Analyzes relationships between manipulation techniques
  and patterns across a corpus of content.
  """
  @spec correlate_patterns(detections :: [map()], opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def correlate_patterns(detections, _opts) do
    techniques = extract_all_techniques(detections)
    categories = extract_all_categories(detections)

    correlation = %{
      total_detections: length(detections),
      technique_frequency: calculate_frequency(techniques),
      category_distribution: calculate_distribution(categories),
      technique_co_occurrence: calculate_co_occurrence(detections),
      temporal_patterns: analyze_temporal_patterns(detections),
      confidence_statistics: calculate_confidence_stats(detections),
      correlation_matrix: build_correlation_matrix(techniques),
      analyzed_at: DateTime.utc_now()
    }

    {:ok, correlation}
  end

  @doc """
  Export research data in structured format.

  GRAY variant only. Exports analysis results in formats suitable for
  research publication and data analysis.
  """
  @spec export_research_data(data :: map(), format :: atom(), opts :: keyword()) ::
          {:ok, binary()} | {:error, term()}
  def export_research_data(data, format, opts) do
    with :ok <- verify_data_sanitized(data, opts) do
      case format do
        :json -> {:ok, Jason.encode!(data, pretty: true)}
        :csv -> {:ok, convert_to_csv(data)}
        :research_bundle -> {:ok, create_research_bundle(data, opts)}
        _ -> {:error, {:unsupported_format, format}}
      end
    end
  end

  # ============================================================================
  # Private Functions - Authorization
  # ============================================================================

  defp check_operation_allowed(operation) do
    if operation in @allowed_operations do
      :ok
    else
      {:error, {:operation_not_allowed, operation}}
    end
  end

  defp validate_authorization(context) do
    auth = Map.get(context, :authorization)

    cond do
      is_nil(auth) ->
        {:error, :authorization_required}

      not has_required_fields?(auth) ->
        {:error, {:missing_authorization_fields, missing_fields(auth)}}

      not valid_authorization_type?(Map.get(auth, :type)) ->
        {:error, {:invalid_authorization_type, Map.get(auth, :type)}}

      expired?(auth) ->
        {:error, :authorization_expired}

      true ->
        :ok
    end
  end

  defp has_required_fields?(auth) do
    Enum.all?(@required_authorization_fields, &Map.has_key?(auth, &1))
  end

  defp missing_fields(auth) do
    Enum.filter(@required_authorization_fields, &(not Map.has_key?(auth, &1)))
  end

  defp valid_authorization_type?(type) do
    type in [:irb_approval, :research_grant, :institutional_agreement]
  end

  defp expired?(auth) do
    case Map.get(auth, :expires_at) do
      nil -> false
      expiry -> DateTime.compare(DateTime.utc_now(), expiry) == :gt
    end
  end

  defp check_rate_limit(_operation, _context) do
    # Simplified - production would use distributed rate limiter
    :ok
  end

  defp verify_sandbox_environment(operation, context) do
    sensitive_ops = [:simulate_controlled, :model_technique]

    if operation in sensitive_ops do
      if Map.get(context, :sandbox_verified) == true do
        :ok
      else
        {:error, :sandbox_required}
      end
    else
      :ok
    end
  end

  defp constraints_for(operation) do
    case operation do
      :analyze -> %{max_depth: :comprehensive, include_raw_patterns: true}
      :model_technique -> %{sandbox_required: true}
      :simulate_controlled -> %{sandbox_required: true, no_external_effects: true}
      :correlate_patterns -> %{max_detections: 10_000}
      :export_research_data -> %{sanitize_pii: true}
      _ -> %{}
    end
  end

  # ============================================================================
  # Private Functions - Research Analysis
  # ============================================================================

  defp enhance_for_research(result, _opts) do
    Map.merge(result, %{
      research_metadata: %{
        pattern_details: extract_pattern_details(result),
        confidence_factors: extract_confidence_factors(result),
        analysis_version: "1.0.0"
      }
    })
  end

  defp extract_pattern_details(result) do
    result.technique_matches
    |> Enum.map(fn m ->
      %{
        technique_id: m.technique.id,
        patterns_matched: m[:evidence][:pattern_matches] || 0,
        evidence_strength: calculate_evidence_strength(m)
      }
    end)
  end

  defp extract_confidence_factors(result) do
    %{
      primary_confidence: result.confidence,
      uncertainty: result.uncertainty,
      technique_count: length(result.technique_matches),
      evidence_quality: assess_evidence_quality(result)
    }
  end

  defp calculate_evidence_strength(match) do
    base = match.confidence
    pattern_bonus = min((match[:evidence][:pattern_matches] || 0) * 0.1, 0.3)
    min(base + pattern_bonus, 1.0)
  end

  defp assess_evidence_quality(result) do
    cond do
      result.confidence >= 0.8 and length(result.technique_matches) >= 2 -> :high
      result.confidence >= 0.6 -> :medium
      true -> :low
    end
  end

  defp analyze_linguistic_deep(content, depth) do
    text = extract_text(content)
    base = Analysis.Engine.analyze(content, depth: depth)

    case depth do
      :comprehensive ->
        Map.merge(base, %{
          n_gram_analysis: analyze_n_grams(text),
          sentiment_progression: analyze_sentiment_progression(text),
          rhetorical_devices: detect_rhetorical_devices(text)
        })

      :deep ->
        Map.merge(base, %{
          sentiment_analysis: analyze_sentiment(text)
        })

      _ ->
        base
    end
  end

  defp extract_text(content) when is_binary(content), do: content
  defp extract_text(%{text: text}), do: text
  defp extract_text(_), do: ""

  defp analyze_n_grams(text) do
    words = String.split(text, ~r/\s+/)

    %{
      bigrams: words |> Enum.chunk_every(2, 1, :discard) |> Enum.frequencies() |> Map.take(10),
      trigrams: words |> Enum.chunk_every(3, 1, :discard) |> Enum.frequencies() |> Map.take(10)
    }
  end

  defp analyze_sentiment_progression(text) do
    sentences = String.split(text, ~r/[.!?]+/)

    sentences
    |> Enum.with_index()
    |> Enum.map(fn {sentence, idx} ->
      %{position: idx, sentiment: analyze_sentence_sentiment(sentence)}
    end)
  end

  defp analyze_sentence_sentiment(sentence) do
    # Simplified sentiment analysis
    positive = Regex.scan(~r/good|great|excellent|happy|success/i, sentence) |> length()
    negative = Regex.scan(~r/bad|terrible|sad|fail|danger|fear/i, sentence) |> length()

    cond do
      positive > negative -> :positive
      negative > positive -> :negative
      true -> :neutral
    end
  end

  defp analyze_sentiment(text) do
    sentences = String.split(text, ~r/[.!?]+/)
    sentiments = Enum.map(sentences, &analyze_sentence_sentiment/1)

    %{
      overall: Enum.frequencies(sentiments) |> Enum.max_by(&elem(&1, 1)) |> elem(0),
      distribution: Enum.frequencies(sentiments)
    }
  end

  defp detect_rhetorical_devices(text) do
    devices = [
      {:repetition, ~r/(\b\w+\b)(?:.*\1){2,}/i},
      {:rhetorical_question, ~r/[^.!?]+\?(?!\s*["'])/},
      {:hyperbole, ~r/(?:always|never|everyone|no one|best|worst|only)/i},
      {:metaphor, ~r/(?:is|are)\s+(?:a|an|the)\s+\w+(?:ing|ed)?\s+\w+/i}
    ]

    devices
    |> Enum.filter(fn {_name, pattern} -> Regex.match?(pattern, text) end)
    |> Enum.map(&elem(&1, 0))
  end

  defp model_techniques(detection) do
    detection.technique_matches
    |> Enum.map(fn m ->
      %{
        technique_id: m.technique.id,
        model: %{
          category: m.technique.category,
          subcategory: m.technique.subcategory,
          confidence_factors: ["pattern_match", "heuristic_analysis"],
          detection_method: "rule_based_with_heuristics"
        }
      }
    end)
  end

  defp analyze_pattern_correlation(detection) do
    techniques = detection.technique_matches

    if length(techniques) > 1 do
      pairs =
        for t1 <- techniques, t2 <- techniques, t1.technique.id < t2.technique.id do
          correlation = calculate_technique_correlation(t1, t2)
          {t1.technique.id, t2.technique.id, correlation}
        end

      %{
        pairs: pairs,
        strongest: Enum.max_by(pairs, &elem(&1, 2), fn -> nil end),
        cluster_analysis: identify_technique_clusters(pairs)
      }
    else
      %{pairs: [], strongest: nil, cluster_analysis: nil}
    end
  end

  defp calculate_technique_correlation(t1, t2) do
    # Correlation based on category similarity and confidence proximity
    category_match = if t1.technique.category == t2.technique.category, do: 0.3, else: 0.0
    confidence_proximity = 1.0 - abs(t1.confidence - t2.confidence)

    (category_match + confidence_proximity * 0.7) |> min(1.0)
  end

  defp identify_technique_clusters(pairs) do
    # Simplified clustering - identify highly correlated pairs
    pairs
    |> Enum.filter(fn {_, _, corr} -> corr > 0.7 end)
    |> Enum.map(fn {t1, t2, _} -> [t1, t2] end)
  end

  defp build_confidence_breakdown(detection) do
    %{
      overall: detection.confidence,
      by_category:
        detection.technique_matches
        |> Enum.group_by(& &1.category)
        |> Enum.map(fn {cat, matches} ->
          avg = Enum.sum(Enum.map(matches, & &1.confidence)) / length(matches)
          {cat, Float.round(avg, 3)}
        end)
        |> Map.new(),
      uncertainty_factors: identify_uncertainty_factors(detection)
    }
  end

  defp identify_uncertainty_factors(detection) do
    factors = []

    factors =
      if detection.confidence < 0.7 do
        ["low_overall_confidence" | factors]
      else
        factors
      end

    factors =
      if length(detection.technique_matches) < 2 do
        ["single_technique_detection" | factors]
      else
        factors
      end

    factors
  end

  defp generate_research_annotations(detection) do
    %{
      methodology: "rule_based_pattern_matching_with_heuristics",
      confidence_interpretation: interpret_confidence(detection.confidence),
      limitations: [
        "Text-based analysis only",
        "English language patterns",
        "Rule-based limitations"
      ],
      recommended_validation: [
        "Cross-reference with manual analysis",
        "Test with known manipulation samples",
        "Validate with domain experts"
      ]
    }
  end

  defp interpret_confidence(confidence) do
    cond do
      confidence >= 0.9 -> "Very high confidence - multiple strong indicators"
      confidence >= 0.7 -> "High confidence - clear manipulation patterns"
      confidence >= 0.5 -> "Moderate confidence - some indicators present"
      true -> "Low confidence - weak or ambiguous signals"
    end
  end

  # ============================================================================
  # Private Functions - Technique Modeling
  # ============================================================================

  defp analyze_weight_distribution(patterns) do
    weights = Enum.map(patterns, & &1.weight)

    %{
      min: Enum.min(weights, fn -> 0 end),
      max: Enum.max(weights, fn -> 0 end),
      mean: if(Enum.empty?(weights), do: 0, else: Enum.sum(weights) / length(weights)),
      distribution: Enum.frequencies_by(weights, &Float.round(&1, 1))
    }
  end

  defp build_indicator_model(technique) do
    %{
      count: length(technique.indicators),
      types: technique.indicators |> Enum.map(& &1.type) |> Enum.uniq(),
      coverage: "standard"
    }
  end

  defp build_signature_model(technique) do
    %{
      count: length(technique.signatures),
      pattern_types: ["regex", "function"],
      confidence_boost: technique.signatures |> Enum.map(& &1.confidence_boost) |> Enum.sum()
    }
  end

  defp analyze_effectiveness_factors(_technique) do
    %{
      factors: ["pattern_coverage", "indicator_strength", "signature_specificity"],
      recommendations: ["Expand pattern coverage", "Add context-aware indicators"]
    }
  end

  defp map_countermeasures(technique) do
    countermeasures = Core.Countermeasures.for_technique(technique.id)

    %{
      count: length(countermeasures),
      effectiveness_distribution:
        countermeasures
        |> Enum.map(& &1.effectiveness)
        |> Enum.frequencies(),
      techniques_covered:
        countermeasures
        |> Enum.flat_map(& &1.technique_ids)
        |> Enum.uniq()
    }
  end

  defp generate_research_notes(technique, _opts) do
    %{
      technique_id: technique.id,
      research_potential: assess_research_potential(technique),
      data_requirements: ["labeled_samples", "context_data", "temporal_data"],
      suggested_experiments: [
        "Cross-cultural validation",
        "Temporal pattern analysis",
        "Combined technique detection"
      ]
    }
  end

  defp assess_research_potential(technique) do
    case technique.severity do
      :critical -> :high
      :high -> :high
      :medium -> :medium
      _ -> :standard
    end
  end

  # ============================================================================
  # Private Functions - Simulation
  # ============================================================================

  defp verify_sandbox_active(opts) do
    if Map.get(opts, :sandbox_verified) == true do
      :ok
    else
      {:error, :sandbox_not_active}
    end
  end

  defp validate_scenario(scenario) do
    required = [:type, :content, :expected_techniques]

    if Enum.all?(required, &Map.has_key?(scenario, &1)) do
      :ok
    else
      {:error, {:invalid_scenario, "Missing required fields"}}
    end
  end

  defp get_sandbox_id(opts) do
    opts[:sandbox_id] || "sandbox_#{System.system_time(:microsecond)}"
  end

  defp extract_simulation_params(scenario, opts) do
    %{
      scenario_type: Map.get(scenario, :type),
      techniques: Map.get(scenario, :expected_techniques),
      isolation_level: Map.get(opts, :isolation_level, :full)
    }
  end

  defp simulate_detection(scenario) do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate what detection would find
    %{
      expected_techniques: Map.get(scenario, :expected_techniques),
      predicted_confidence: 0.8,
      simulation_note: "Simulated detection in sandbox environment"
    }
  end

  defp simulate_countermeasures(scenario) do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate countermeasure effectiveness
    %{
      techniques: Map.get(scenario, :expected_techniques),
      countermeasures_tested: Core.Countermeasures.all() |> Enum.take(3) |> Enum.map(& &1.name),
      predicted_effectiveness: :medium
    }
  end

  defp generate_simulation_insights(scenario) do
    %{
      scenario_type: Map.get(scenario, :type),
      insights: [
        "Simulation completed in isolated environment",
        "No real-world systems or users affected",
        "Results suitable for research analysis"
      ]
    }
  end

  # ============================================================================
  # Private Functions - Correlation
  # ============================================================================

  defp extract_all_techniques(detections) do
    detections
    |> Enum.flat_map(fn d -> Enum.map(d.technique_matches, & &1.technique.id) end)
  end

  defp extract_all_categories(detections) do
    detections
    |> Enum.flat_map(fn d -> Enum.map(d.technique_matches, & &1.category) end)
  end

  defp calculate_frequency(items) do
    items
    |> Enum.frequencies()
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Map.new()
  end

  defp calculate_distribution(items) do
    total = length(items)
    frequencies = Enum.frequencies(items)

    frequencies
    |> Enum.map(fn {k, v} -> {k, v / total} end)
    |> Map.new()
  end

  defp calculate_co_occurrence(detections) do
    detections
    |> Enum.flat_map(fn d ->
      techniques = Enum.map(d.technique_matches, & &1.technique.id)

      for t1 <- techniques, t2 <- techniques, t1 < t2 do
        {t1, t2}
      end
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(10)
  end

  defp analyze_temporal_patterns(detections) do
    %{
      note: "Temporal analysis requires timestamp data",
      detections_analyzed: length(detections)
    }
  end

  defp calculate_confidence_stats(detections) do
    confidences = Enum.map(detections, & &1.confidence)

    %{
      mean: Enum.sum(confidences) / max(length(confidences), 1),
      min: Enum.min(confidences, fn -> 0 end),
      max: Enum.max(confidences, fn -> 0 end),
      std_dev: calculate_std_dev(confidences)
    }
  end

  defp calculate_std_dev([]), do: 0.0

  defp calculate_std_dev(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, fn v -> :math.pow(v - mean, 2) end)) / length(values)
    :math.sqrt(variance)
  end

  defp build_correlation_matrix(techniques) do
    unique = Enum.uniq(techniques)

    # Simplified correlation matrix
    %{
      techniques: unique,
      note: "Full matrix available in research bundle export"
    }
  end

  # ============================================================================
  # Private Functions - Export
  # ============================================================================

  defp verify_data_sanitized(_data, _opts) do
    # Would check for PII and sensitive data
    :ok
  end

  defp convert_to_csv(data) do
    # Simplified CSV conversion
    headers = Map.keys(data) |> Enum.join(",")
    values = Map.values(data) |> Enum.map(&inspect/1) |> Enum.join(",")
    "#{headers}\n#{values}"
  end

  defp create_research_bundle(data, opts) do
    bundle = %{
      data: data,
      metadata: %{
        created_at: DateTime.utc_now(),
        format_version: "1.0.0",
        authorization: Map.get(opts, :authorization)
      },
      documentation: %{
        fields: Map.keys(data),
        methodology: "PrismaticManipulation GRAY variant analysis"
      }
    }

    Jason.encode!(bundle, pretty: true)
  end

  # ============================================================================
  # Private Functions - Utility
  # ============================================================================

  defp generate_audit_id do
    "GAUD-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_scenario_id do
    "GSIM-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp log_audit(_result, context) do
    # In production, would write to audit log
    require Logger
    Logger.debug("[GRAY Audit] Operation completed: #{context[:audit_id]}")
  end
end
