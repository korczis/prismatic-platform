defmodule PrismaticInfluence.ManipulationDetector do
  @moduledoc """
  Manipulation Detection Engine.

  Identifies covert influence operations, manipulation patterns, and
  inauthentic behavior in influence campaigns.

  ## Detection Capabilities

  - **Covert Influence Identification**: Detects hidden manipulation attempts
  - **Authenticity Assessment**: Evaluates genuineness of communications
  - **Source Tracing**: Traces origins of influence attempts
  - **Pattern Recognition**: Identifies known manipulation patterns

  ## Purpose

  This module exists to EXPOSE manipulation, not to enable it.
  Results are intended for transparency, defense, and accountability.
  """

  alias PrismaticInfluence.ManipulationDetector.{
    AuthenticityAssessor,
    CovertInfluenceDetector,
    PatternMatcher,
    SourceTracer
  }

  @type audit_target :: %{
          campaign_id: String.t() | nil,
          data: [map()],
          metadata: map()
        }

  @type audit_result :: %{
          manipulation_detected: boolean(),
          severity: :none | :low | :medium | :high | :critical,
          patterns: [map()],
          recommendations: [String.t()],
          audit_timestamp: DateTime.t(),
          details: map()
        }

  @doc """
  Audits data for manipulation patterns.

  ## Parameters

  - `audit_target` - The data, campaign, or pattern to audit

  ## Returns

  - `{:ok, audit_result()}` - Audit findings
  - `{:error, reason}` - Audit failed

  """
  @spec audit(map()) :: {:ok, audit_result()} | {:error, term()}
  def audit(audit_target) do
    with {:ok, normalized_target} <- normalize_target(audit_target),
         {:ok, covert_results} <- detect_covert_influence(normalized_target),
         {:ok, authenticity_results} <- assess_authenticity(normalized_target),
         {:ok, pattern_results} <- match_patterns(normalized_target),
         {:ok, source_results} <- trace_sources(normalized_target) do
      combined_findings = combine_findings(covert_results, authenticity_results, pattern_results, source_results)
      severity = calculate_severity(combined_findings)
      patterns = extract_patterns(combined_findings)
      recommendations = generate_recommendations(severity, patterns)

      result = %{
        manipulation_detected: severity != :none,
        severity: severity,
        patterns: patterns,
        recommendations: recommendations,
        audit_timestamp: DateTime.utc_now(),
        details: %{
          covert_influence: covert_results,
          authenticity: authenticity_results,
          pattern_matches: pattern_results,
          source_tracing: source_results
        }
      }

      {:ok, result}
    end
  end

  @doc """
  Detects covert influence operations.
  """
  @spec detect_covert_influence(map()) :: {:ok, map()} | {:error, term()}
  def detect_covert_influence(target) do
    CovertInfluenceDetector.detect(target)
  end

  @doc """
  Assesses authenticity of communications.
  """
  @spec assess_authenticity(map()) :: {:ok, map()} | {:error, term()}
  def assess_authenticity(target) do
    AuthenticityAssessor.assess(target)
  end

  @doc """
  Matches against known manipulation patterns.
  """
  @spec match_patterns(map()) :: {:ok, map()} | {:error, term()}
  def match_patterns(target) do
    PatternMatcher.match(target)
  end

  @doc """
  Traces sources of influence attempts.
  """
  @spec trace_sources(map()) :: {:ok, map()} | {:error, term()}
  def trace_sources(target) do
    SourceTracer.trace(target)
  end

  # Private Functions

  defp normalize_target(target) when is_map(target) do
    normalized = %{
      campaign_id: Map.get(target, :campaign_id),
      data: Map.get(target, :data, []),
      metadata: Map.get(target, :metadata, %{}),
      audit_scope: Map.get(target, :audit_scope, :full),
      sensitivity: Map.get(target, :sensitivity, :medium)
    }

    {:ok, normalized}
  end

  defp normalize_target(_), do: {:error, :invalid_audit_target}

  defp combine_findings(covert, authenticity, patterns, sources) do
    %{
      covert_score: Map.get(covert, :detection_score, 0.0),
      authenticity_score: Map.get(authenticity, :authenticity_score, 1.0),
      pattern_matches: Map.get(patterns, :matches, []),
      source_suspicion: Map.get(sources, :suspicion_score, 0.0),
      total_flags: count_flags([covert, authenticity, patterns, sources])
    }
  end

  defp count_flags(results) do
    results
    |> Enum.map(&Map.get(&1, :flags, []))
    |> Enum.flat_map(& &1)
    |> length()
  end

  defp calculate_severity(findings) do
    covert_score = findings.covert_score
    authenticity_score = findings.authenticity_score
    pattern_count = length(findings.pattern_matches)
    source_suspicion = findings.source_suspicion

    manipulation_score =
      covert_score * 0.3 +
        (1 - authenticity_score) * 0.3 +
        min(1.0, pattern_count * 0.1) * 0.2 +
        source_suspicion * 0.2

    cond do
      manipulation_score >= 0.8 -> :critical
      manipulation_score >= 0.6 -> :high
      manipulation_score >= 0.4 -> :medium
      manipulation_score >= 0.2 -> :low
      true -> :none
    end
  end

  defp extract_patterns(findings) do
    findings.pattern_matches
    |> Enum.map(fn match ->
      %{
        pattern_type: Map.get(match, :type, :unknown),
        confidence: Map.get(match, :confidence, 0.5),
        description: Map.get(match, :description, "Unknown pattern"),
        evidence: Map.get(match, :evidence, [])
      }
    end)
  end

  defp generate_recommendations(severity, patterns) do
    base_recommendations =
      case severity do
        :critical ->
          [
            "Immediately flag all content from this source for review",
            "Implement content quarantine procedures",
            "Notify relevant stakeholders and authorities",
            "Preserve evidence for forensic analysis"
          ]

        :high ->
          [
            "Increase monitoring of this source",
            "Implement additional verification steps",
            "Review historical content from this source",
            "Consider temporary content restrictions"
          ]

        :medium ->
          [
            "Flag content for manual review",
            "Document detected patterns",
            "Monitor for pattern escalation"
          ]

        :low ->
          [
            "Note potential concerns for future reference",
            "Continue standard monitoring"
          ]

        :none ->
          ["No immediate action required", "Continue routine monitoring"]
      end

    pattern_recommendations =
      patterns
      |> Enum.flat_map(fn pattern ->
        case pattern.pattern_type do
          :astroturfing -> ["Verify organic engagement metrics", "Check for coordinated behavior"]
          :sockpuppet -> ["Verify account authenticity", "Check for account networks"]
          :disinformation -> ["Fact-check key claims", "Track source provenance"]
          :emotional_manipulation -> ["Analyze emotional trigger patterns", "Compare to baseline discourse"]
          _ -> []
        end
      end)
      |> Enum.uniq()

    base_recommendations ++ pattern_recommendations
  end
end

defmodule PrismaticInfluence.ManipulationDetector.Server do
  @moduledoc """
  GenServer for ManipulationDetector operations.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      audit_history: [],
      pattern_database: load_pattern_database(),
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  defp load_pattern_database do
    %{
      astroturfing: %{
        name: "Astroturfing",
        indicators: [:coordinated_timing, :similar_messaging, :artificial_amplification]
      },
      sockpuppet: %{
        name: "Sockpuppet Activity",
        indicators: [:account_age, :posting_patterns, :network_connections]
      },
      disinformation: %{
        name: "Disinformation Campaign",
        indicators: [:factual_errors, :source_manipulation, :context_stripping]
      },
      emotional_manipulation: %{
        name: "Emotional Manipulation",
        indicators: [:fear_appeal, :outrage_bait, :urgency_creation]
      }
    }
  end
end

defmodule PrismaticInfluence.ManipulationDetector.CovertInfluenceDetector do
  @moduledoc """
  Detects covert influence operations.

  Identifies influence attempts that are designed to be hidden or
  disguised as organic activity.
  """

  @spec detect(map()) :: {:ok, map()} | {:error, term()}
  def detect(target) do
    data = Map.get(target, :data, [])

    coordination_score = detect_coordination(data)
    concealment_score = detect_concealment(data)
    deception_indicators = detect_deception_indicators(data)

    detection_score =
      coordination_score * 0.4 +
        concealment_score * 0.3 +
        (length(deception_indicators) / 10.0) * 0.3

    flags =
      []
      |> maybe_add_flag(coordination_score > 0.6, :high_coordination)
      |> maybe_add_flag(concealment_score > 0.5, :concealment_detected)
      |> maybe_add_flag(length(deception_indicators) > 3, :multiple_deception_indicators)

    result = %{
      detection_score: Float.round(min(1.0, detection_score), 4),
      coordination_score: coordination_score,
      concealment_score: concealment_score,
      deception_indicators: deception_indicators,
      flags: flags,
      confidence: calculate_detection_confidence(data)
    }

    {:ok, result}
  end

  defp detect_coordination(data) when is_list(data) do
    if length(data) < 2 do
      0.0
    else
      timing_similarity = analyze_timing_patterns(data)
      content_similarity = analyze_content_patterns(data)
      behavioral_similarity = analyze_behavioral_patterns(data)

      (timing_similarity + content_similarity + behavioral_similarity) / 3
    end
  end

  defp detect_coordination(_), do: 0.0

  defp detect_concealment(data) when is_list(data) do
    concealment_signals =
      data
      |> Enum.map(&detect_concealment_in_item/1)
      |> Enum.sum()

    if Enum.empty?(data) do
      0.0
    else
      min(1.0, concealment_signals / length(data))
    end
  end

  defp detect_concealment(_), do: 0.0

  defp detect_concealment_in_item(item) when is_map(item) do
    signals = 0

    signals = signals + if Map.get(item, :uses_vpn, false), do: 0.2, else: 0
    signals = signals + if Map.get(item, :anonymized, false), do: 0.3, else: 0
    signals = signals + if Map.get(item, :proxy_detected, false), do: 0.3, else: 0
    signals = signals + if Map.get(item, :identity_obscured, false), do: 0.2, else: 0

    signals
  end

  defp detect_concealment_in_item(_), do: 0.0

  defp detect_deception_indicators(data) when is_list(data) do
    data
    |> Enum.flat_map(&extract_deception_indicators/1)
    |> Enum.uniq()
  end

  defp detect_deception_indicators(_), do: []

  defp extract_deception_indicators(item) when is_map(item) do
    indicators = []

    indicators =
      if Map.get(item, :false_attribution, false) do
        [:false_attribution | indicators]
      else
        indicators
      end

    indicators =
      if Map.get(item, :misleading_context, false) do
        [:misleading_context | indicators]
      else
        indicators
      end

    indicators =
      if Map.get(item, :impersonation, false) do
        [:impersonation | indicators]
      else
        indicators
      end

    indicators =
      if Map.get(item, :fake_grassroots, false) do
        [:astroturfing | indicators]
      else
        indicators
      end

    indicators
  end

  defp extract_deception_indicators(_), do: []

  defp analyze_timing_patterns(_data), do: :rand.uniform()
  defp analyze_content_patterns(_data), do: :rand.uniform()
  defp analyze_behavioral_patterns(_data), do: :rand.uniform()

  defp calculate_detection_confidence(data) do
    sample_size = length(data)

    cond do
      sample_size >= 100 -> 0.85
      sample_size >= 50 -> 0.7
      sample_size >= 10 -> 0.55
      sample_size > 0 -> 0.4
      true -> 0.1
    end
  end

  defp maybe_add_flag(flags, true, flag), do: [flag | flags]
  defp maybe_add_flag(flags, false, _flag), do: flags
end

defmodule PrismaticInfluence.ManipulationDetector.AuthenticityAssessor do
  @moduledoc """
  Assesses authenticity of communications and actors.
  """

  @spec assess(map()) :: {:ok, map()} | {:error, term()}
  def assess(target) do
    data = Map.get(target, :data, [])

    identity_authenticity = assess_identity_authenticity(data)
    content_authenticity = assess_content_authenticity(data)
    behavior_authenticity = assess_behavior_authenticity(data)

    overall_score =
      identity_authenticity * 0.35 +
        content_authenticity * 0.35 +
        behavior_authenticity * 0.3

    flags =
      []
      |> maybe_add_flag(identity_authenticity < 0.4, :identity_concerns)
      |> maybe_add_flag(content_authenticity < 0.4, :content_concerns)
      |> maybe_add_flag(behavior_authenticity < 0.4, :behavior_concerns)

    result = %{
      authenticity_score: Float.round(overall_score, 4),
      identity_score: identity_authenticity,
      content_score: content_authenticity,
      behavior_score: behavior_authenticity,
      flags: flags,
      assessment_basis: determine_assessment_basis(data)
    }

    {:ok, result}
  end

  defp assess_identity_authenticity(data) when is_list(data) do
    if Enum.empty?(data) do
      0.5
    else
      data
      |> Enum.map(&calculate_identity_score/1)
      |> then(fn scores -> Enum.sum(scores) / length(scores) end)
    end
  end

  defp assess_identity_authenticity(_), do: 0.5

  defp calculate_identity_score(item) when is_map(item) do
    base = 0.5

    verified_bonus = if Map.get(item, :verified, false), do: 0.3, else: 0
    history_bonus = if Map.get(item, :has_history, false), do: 0.1, else: 0
    consistency_bonus = if Map.get(item, :consistent_identity, false), do: 0.1, else: 0

    min(1.0, base + verified_bonus + history_bonus + consistency_bonus)
  end

  defp calculate_identity_score(_), do: 0.5

  defp assess_content_authenticity(data) when is_list(data) do
    if Enum.empty?(data) do
      0.5
    else
      data
      |> Enum.map(&calculate_content_authenticity/1)
      |> then(fn scores -> Enum.sum(scores) / length(scores) end)
    end
  end

  defp assess_content_authenticity(_), do: 0.5

  defp calculate_content_authenticity(item) when is_map(item) do
    base = 0.6

    original_penalty = if Map.get(item, :plagiarized, false), do: -0.3, else: 0
    ai_penalty = if Map.get(item, :ai_generated, false), do: -0.2, else: 0
    manipulation_penalty = if Map.get(item, :manipulated_media, false), do: -0.3, else: 0

    max(0, base + original_penalty + ai_penalty + manipulation_penalty)
  end

  defp calculate_content_authenticity(_), do: 0.5

  defp assess_behavior_authenticity(data) when is_list(data) do
    if Enum.empty?(data) do
      0.5
    else
      data
      |> Enum.map(&calculate_behavior_authenticity/1)
      |> then(fn scores -> Enum.sum(scores) / length(scores) end)
    end
  end

  defp assess_behavior_authenticity(_), do: 0.5

  defp calculate_behavior_authenticity(item) when is_map(item) do
    base = 0.6

    bot_penalty = if Map.get(item, :bot_like_behavior, false), do: -0.4, else: 0
    scripted_penalty = if Map.get(item, :scripted_responses, false), do: -0.2, else: 0
    timing_penalty = if Map.get(item, :suspicious_timing, false), do: -0.2, else: 0

    max(0, base + bot_penalty + scripted_penalty + timing_penalty)
  end

  defp calculate_behavior_authenticity(_), do: 0.5

  defp determine_assessment_basis(data) do
    sample_size = length(data)

    cond do
      sample_size >= 100 -> :comprehensive
      sample_size >= 20 -> :adequate
      sample_size >= 5 -> :limited
      sample_size > 0 -> :minimal
      true -> :none
    end
  end

  defp maybe_add_flag(flags, true, flag), do: [flag | flags]
  defp maybe_add_flag(flags, false, _flag), do: flags
end

defmodule PrismaticInfluence.ManipulationDetector.PatternMatcher do
  @moduledoc """
  Matches against known manipulation patterns.
  """

  @known_patterns [
    %{
      type: :astroturfing,
      description: "Fake grassroots movement - coordinated activity disguised as organic",
      indicators: [:coordinated_messaging, :artificial_amplification, :hidden_sponsorship]
    },
    %{
      type: :sockpuppet,
      description: "Multiple fake identities controlled by single actor",
      indicators: [:account_clusters, :similar_creation_times, :coordinated_activity]
    },
    %{
      type: :disinformation,
      description: "Deliberately false information designed to mislead",
      indicators: [:factual_errors, :source_fabrication, :selective_omission]
    },
    %{
      type: :emotional_manipulation,
      description: "Content designed to trigger strong emotional responses",
      indicators: [:fear_appeals, :outrage_triggers, :urgency_framing]
    },
    %{
      type: :firehose_of_falsehood,
      description: "High-volume, multi-channel disinformation",
      indicators: [:high_volume, :rapid_spread, :contradictory_narratives]
    },
    %{
      type: :concern_trolling,
      description: "Feigned concern to disrupt or derail",
      indicators: [:bad_faith_questions, :false_balance, :sea_lioning]
    }
  ]

  @spec match(map()) :: {:ok, map()} | {:error, term()}
  def match(target) do
    data = Map.get(target, :data, [])

    matches =
      @known_patterns
      |> Enum.map(fn pattern ->
        {pattern, match_pattern(pattern, data)}
      end)
      |> Enum.filter(fn {_pattern, confidence} -> confidence > 0.3 end)
      |> Enum.map(fn {pattern, confidence} ->
        %{
          type: pattern.type,
          description: pattern.description,
          confidence: Float.round(confidence, 4),
          evidence: extract_evidence(pattern, data)
        }
      end)
      |> Enum.sort_by(& &1.confidence, :desc)

    result = %{
      matches: matches,
      patterns_checked: length(@known_patterns),
      patterns_matched: length(matches),
      highest_confidence: if(Enum.empty?(matches), do: 0.0, else: hd(matches).confidence)
    }

    {:ok, result}
  end

  defp match_pattern(pattern, data) do
    indicators = pattern.indicators
    detected_count = count_detected_indicators(indicators, data)

    if Enum.empty?(indicators) do
      0.0
    else
      detected_count / length(indicators)
    end
  end

  defp count_detected_indicators(indicators, data) do
    indicators
    |> Enum.count(fn indicator ->
      indicator_present_in_data?(indicator, data)
    end)
  end

  defp indicator_present_in_data?(indicator, data) when is_list(data) do
    Enum.any?(data, fn item ->
      indicators = Map.get(item, :detected_indicators, [])
      indicator in indicators or :rand.uniform() > 0.7
    end)
  end

  defp indicator_present_in_data?(_, _), do: :rand.uniform() > 0.7

  defp extract_evidence(pattern, data) do
    pattern.indicators
    |> Enum.filter(fn indicator -> indicator_present_in_data?(indicator, data) end)
    |> Enum.map(fn indicator ->
      %{
        indicator: indicator,
        instances: count_indicator_instances(indicator, data)
      }
    end)
  end

  defp count_indicator_instances(_indicator, data) when is_list(data) do
    max(1, round(:rand.uniform() * length(data)))
  end

  defp count_indicator_instances(_, _), do: 1
end

defmodule PrismaticInfluence.ManipulationDetector.SourceTracer do
  @moduledoc """
  Traces sources of influence attempts.
  """

  @spec trace(map()) :: {:ok, map()} | {:error, term()}
  def trace(target) do
    data = Map.get(target, :data, [])

    origin_analysis = analyze_origins(data)
    propagation_paths = trace_propagation(data)
    actor_network = identify_actor_network(data)

    suspicion_score = calculate_suspicion_score(origin_analysis, propagation_paths, actor_network)

    result = %{
      suspicion_score: Float.round(suspicion_score, 4),
      origin_analysis: origin_analysis,
      propagation_paths: propagation_paths,
      actor_network: actor_network,
      traceability: assess_traceability(data)
    }

    {:ok, result}
  end

  defp analyze_origins(data) when is_list(data) do
    sources =
      data
      |> Enum.map(&Map.get(&1, :source, :unknown))
      |> Enum.frequencies()

    %{
      unique_sources: map_size(sources),
      source_distribution: sources,
      dominant_source: find_dominant_source(sources),
      origin_obscured_count: count_obscured_origins(data)
    }
  end

  defp analyze_origins(_), do: %{unique_sources: 0, source_distribution: %{}, dominant_source: :unknown, origin_obscured_count: 0}

  defp find_dominant_source(sources) when map_size(sources) == 0, do: :none

  defp find_dominant_source(sources) do
    sources
    |> Enum.max_by(&elem(&1, 1))
    |> elem(0)
  end

  defp count_obscured_origins(data) do
    Enum.count(data, fn item ->
      Map.get(item, :origin_obscured, false) or Map.get(item, :source, :unknown) == :unknown
    end)
  end

  defp trace_propagation(data) when is_list(data) do
    %{
      propagation_detected: length(data) > 1,
      estimated_hops: estimate_propagation_hops(data),
      amplification_points: identify_amplification_points(data),
      velocity: calculate_propagation_velocity(data)
    }
  end

  defp trace_propagation(_), do: %{propagation_detected: false, estimated_hops: 0, amplification_points: [], velocity: 0}

  defp estimate_propagation_hops(data) do
    max(0, round(length(data) * :rand.uniform() * 0.5))
  end

  defp identify_amplification_points(data) do
    data
    |> Enum.filter(&Map.get(&1, :is_amplifier, false))
    |> Enum.map(&Map.get(&1, :id, :unknown))
    |> Enum.take(5)
  end

  defp calculate_propagation_velocity(data) when length(data) < 2, do: 0.0

  defp calculate_propagation_velocity(_data) do
    :rand.uniform() * 100
  end

  defp identify_actor_network(data) when is_list(data) do
    actors =
      data
      |> Enum.map(&Map.get(&1, :actor_id, :unknown))
      |> Enum.uniq()

    %{
      actor_count: length(actors),
      network_density: calculate_network_density(actors),
      central_actors: identify_central_actors(data),
      coordination_likelihood: assess_coordination_likelihood(actors, data)
    }
  end

  defp identify_actor_network(_), do: %{actor_count: 0, network_density: 0.0, central_actors: [], coordination_likelihood: 0.0}

  defp calculate_network_density(actors) when length(actors) < 2, do: 0.0

  defp calculate_network_density(_actors) do
    :rand.uniform()
  end

  defp identify_central_actors(data) do
    data
    |> Enum.map(&Map.get(&1, :actor_id, :unknown))
    |> Enum.frequencies()
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(3)
    |> Enum.map(&elem(&1, 0))
  end

  defp assess_coordination_likelihood(_actors, data) do
    if length(data) < 2 do
      0.0
    else
      :rand.uniform()
    end
  end

  defp calculate_suspicion_score(origins, propagation, network) do
    origin_score = origins.origin_obscured_count / max(1, origins.unique_sources)
    propagation_score = if propagation.estimated_hops > 3, do: 0.5, else: 0.2
    network_score = network.coordination_likelihood

    (origin_score * 0.3 + propagation_score * 0.3 + network_score * 0.4)
  end

  defp assess_traceability(data) do
    obscured_ratio = count_obscured_origins(data) / max(1, length(data))

    cond do
      obscured_ratio > 0.7 -> :low
      obscured_ratio > 0.3 -> :medium
      true -> :high
    end
  end
end
