#!/usr/bin/env elixir

# Nabla Infinity Agent - Confidence Scoring Examples
#
# This script demonstrates the capabilities of the Nabla Infinity agent
# for epistemic confidence scoring and uncertainty quantification in the
# Prismatic Singularity validation system.

Mix.install([
  {:jason, "~> 1.4"}
])

defmodule NablaExamples do
  @moduledoc """
  Comprehensive examples of Nabla Infinity agent usage for confidence scoring
  and uncertainty quantification across different domains and consciousness levels.
  """

  def run_all_examples do
    IO.puts("🔮 Nabla Infinity Agent - Confidence Scoring Examples")
    IO.puts("=" |> String.duplicate(60))

    basic_confidence_scoring_example()
    uncertainty_quantification_example()
    bayesian_update_example()
    meta_epistemic_analysis_example()
    multi_source_aggregation_example()
    consciousness_level_adaptation_example()
    domain_specific_examples()
    advanced_scenarios()

    IO.puts("\n✅ All Nabla Infinity examples completed successfully!")
  end

  defp basic_confidence_scoring_example do
    IO.puts("\n📊 Basic Confidence Scoring Example")
    IO.puts("-" |> String.duplicate(40))

    # Sample investigation findings
    findings = [
      %{
        type: "person",
        name: "alice_johnson",
        evidence: ["passport_scan", "utility_bill", "employment_record"],
        confidence: 0.85,
        source_reliability: 0.9,
        created_at: DateTime.utc_now()
      },
      %{
        type: "financial_transaction",
        name: "suspicious_wire_transfer",
        evidence: ["swift_message", "bank_statement"],
        confidence: 0.7,
        source_reliability: 0.95,
        created_at: DateTime.add(DateTime.utc_now(), -3600, :second)
      },
      %{
        type: "connection",
        name: "alice_offshore_company",
        evidence: ["beneficial_ownership_record"],
        confidence: 0.6,
        source_reliability: 0.8,
        created_at: DateTime.add(DateTime.utc_now(), -7200, :second)
      }
    ]

    IO.puts("Investigation Findings:")
    Enum.each(findings, fn finding ->
      IO.puts("  • #{finding.type}: #{finding.name} (confidence: #{finding.confidence})")
    end)

    # Demonstrate different confidence scoring methods
    methods = [:bayesian, :frequentist, :fuzzy, :dempster_shafer, :information_theoretic]

    IO.puts("\nConfidence Scoring Results by Method:")
    Enum.each(methods, fn method ->
      result = simulate_confidence_scoring(findings, method)
      IO.puts("  #{method |> to_string() |> String.capitalize()}: #{result.overall_confidence} (meta: #{result.meta_confidence || "N/A"})")
    end)
  end

  defp uncertainty_quantification_example do
    IO.puts("\n🎯 Uncertainty Quantification Example")
    IO.puts("-" |> String.duplicate(40))

    findings = [
      %{type: "threat_indicator", confidence: 0.75, evidence: ["network_traffic", "malware_signature"]},
      %{type: "attribution", confidence: 0.45, evidence: ["ip_geolocation"]},
      %{type: "impact_assessment", confidence: 0.65, evidence: ["vulnerability_scan"]}
    ]

    uncertainty_result = simulate_uncertainty_quantification(findings)

    IO.puts("Uncertainty Analysis Results:")
    IO.puts("  • Aleatory Uncertainty: #{uncertainty_result.aleatory_uncertainty}")
    IO.puts("  • Epistemic Uncertainty: #{uncertainty_result.epistemic_uncertainty}")
    IO.puts("  • Model Uncertainty: #{uncertainty_result.model_uncertainty}")
    IO.puts("  • Measurement Uncertainty: #{uncertainty_result.measurement_uncertainty}")
    IO.puts("  • Total Uncertainty: #{uncertainty_result.total_uncertainty}")

    IO.puts("\nConfidence Intervals:")
    Enum.each(uncertainty_result.confidence_intervals, fn {level, [lower, upper]} ->
      IO.puts("  • #{trunc(level * 100)}%: [#{Float.round(lower, 3)}, #{Float.round(upper, 3)}]")
    end)
  end

  defp bayesian_update_example do
    IO.puts("\n🔄 Bayesian Update Example")
    IO.puts("-" |> String.duplicate(40))

    # Initial findings
    initial_findings = [
      %{type: "identity", name: "target_person", confidence: 0.6, evidence: ["social_media"]}
    ]

    IO.puts("Initial Confidence: #{hd(initial_findings).confidence}")

    # Sequential evidence updates
    evidence_updates = [
      %{
        finding_id: "identity_target_person",
        type: "email_verification",
        result: "confirmed",
        confidence: 0.9,
        source: "email_provider_api",
        weight: 0.8
      },
      %{
        finding_id: "identity_target_person",
        type: "document_verification",
        result: "confirmed",
        confidence: 0.95,
        source: "government_database",
        weight: 0.9
      },
      %{
        finding_id: "identity_target_person",
        type: "biometric_verification",
        result: "confirmed",
        confidence: 0.98,
        source: "facial_recognition",
        weight: 0.7
      }
    ]

    current_findings = initial_findings
    IO.puts("\nBayesian Update Sequence:")

    Enum.each(evidence_updates, fn evidence ->
      updated_result = simulate_bayesian_update(current_findings, evidence)
      new_confidence = hd(updated_result.updated_findings).confidence

      IO.puts("  • #{evidence.type}: #{evidence.confidence} → Updated: #{Float.round(new_confidence, 3)}")
      current_findings = updated_result.updated_findings
    end)

    final_confidence = hd(current_findings).confidence
    IO.puts("\nFinal Confidence: #{Float.round(final_confidence, 3)}")
  end

  defp meta_epistemic_analysis_example do
    IO.puts("\n🧠 Meta-Epistemic Analysis Example")
    IO.puts("-" |> String.duplicate(40))

    # Historical confidence data with actual outcomes
    historical_data = [
      %{confidence: 0.9, actual_outcome: true, finding_type: "identity"},
      %{confidence: 0.8, actual_outcome: true, finding_type: "identity"},
      %{confidence: 0.7, actual_outcome: false, finding_type: "connection"},
      %{confidence: 0.6, actual_outcome: true, finding_type: "transaction"},
      %{confidence: 0.5, actual_outcome: false, finding_type: "transaction"},
      %{confidence: 0.4, actual_outcome: false, finding_type: "connection"},
      %{confidence: 0.3, actual_outcome: false, finding_type: "identity"},
      %{confidence: 0.85, actual_outcome: true, finding_type: "legal_entity"},
      %{confidence: 0.75, actual_outcome: true, finding_type: "legal_entity"},
      %{confidence: 0.65, actual_outcome: false, finding_type: "threat"}
    ]

    meta_result = simulate_meta_analysis(historical_data)

    IO.puts("Meta-Epistemic Analysis Results:")
    IO.puts("  • Calibration Score: #{meta_result.calibration_score} (higher is better)")
    IO.puts("  • Overconfidence Bias: #{meta_result.overconfidence_bias}")
    IO.puts("  • Underconfidence Bias: #{meta_result.underconfidence_bias}")
    IO.puts("  • Reliability Index: #{meta_result.reliability_index}")
    IO.puts("  • Brier Score: #{meta_result.brier_score} (lower is better)")

    # Interpretation
    IO.puts("\nInterpretation:")
    if meta_result.calibration_score > 0.8 do
      IO.puts("  ✅ Well-calibrated confidence scores")
    else
      IO.puts("  ⚠️  Confidence scores need calibration improvement")
    end

    if meta_result.overconfidence_bias > 0.1 do
      IO.puts("  ⚠️  Significant overconfidence bias detected")
    else
      IO.puts("  ✅ Overconfidence bias within acceptable range")
    end
  end

  defp multi_source_aggregation_example do
    IO.puts("\n🔗 Multi-Source Confidence Aggregation Example")
    IO.puts("-" |> String.duplicate(40))

    # Confidence scores from different validation sources
    confidence_sources = [
      %{
        source: "prolog_logical_validation",
        confidence: 0.88,
        weight: 0.25,
        reliability: 0.95,
        timestamp: DateTime.utc_now()
      },
      %{
        source: "lean4_formal_verification",
        confidence: 0.94,
        weight: 0.35,
        reliability: 0.98,
        timestamp: DateTime.add(DateTime.utc_now(), -120, :second)
      },
      %{
        source: "human_expert_assessment",
        confidence: 0.72,
        weight: 0.20,
        reliability: 0.85,
        timestamp: DateTime.add(DateTime.utc_now(), -900, :second)
      },
      %{
        source: "automated_osint_analysis",
        confidence: 0.65,
        weight: 0.20,
        reliability: 0.75,
        timestamp: DateTime.add(DateTime.utc_now(), -1800, :second)
      }
    ]

    IO.puts("Source Confidence Scores:")
    Enum.each(confidence_sources, fn source ->
      IO.puts("  • #{source.source}: #{source.confidence} (weight: #{source.weight}, reliability: #{source.reliability})")
    end)

    # Test different aggregation methods
    aggregation_methods = [:weighted_average, :bayesian_fusion, :dempster_shafer, :fuzzy_fusion]

    IO.puts("\nAggregation Results by Method:")
    Enum.each(aggregation_methods, fn method ->
      result = simulate_confidence_aggregation(confidence_sources, method)
      IO.puts("  #{method |> to_string() |> String.capitalize()}: #{Float.round(result.aggregated_confidence, 3)}")
    end)
  end

  defp consciousness_level_adaptation_example do
    IO.puts("\n🧘 Consciousness Level Adaptation Example")
    IO.puts("-" |> String.duplicate(40))

    findings = [%{type: "person", name: "test_subject", confidence: 0.7}]

    consciousness_levels = [
      {:l6_abstraction, "Standard"},
      {:l8_epistemic_resonance, "Advanced"},
      {:l10_trans_ontological, "Transcendent"},
      {:l12_singularity, "Singularity"}
    ]

    IO.puts("Confidence Scoring Adaptation by Consciousness Level:")
    Enum.each(consciousness_levels, fn {level, description} ->
      config = get_consciousness_config(level)
      result = simulate_consciousness_adapted_scoring(findings, level)

      IO.puts("  • #{description} (#{level}):")
      IO.puts("    - Memory Limit: #{format_bytes(config.memory_limit)}")
      IO.puts("    - Max Network Size: #{config.max_network_size} nodes")
      IO.puts("    - Calibration Samples: #{config.calibration_samples}")
      IO.puts("    - Confidence: #{result.confidence} (meta: #{result.meta_confidence})")
      IO.puts("    - Features: #{Enum.join(result.features, ", ")}")
    end)
  end

  defp domain_specific_examples do
    IO.puts("\n🏢 Domain-Specific Confidence Scoring Examples")
    IO.puts("-" |> String.duplicate(40))

    domains = [
      {
        :osint,
        [
          %{type: "person", name: "target", evidence: ["social_media", "public_records"], confidence: 0.8},
          %{type: "connection", name: "target_associate", evidence: ["linkedin"], confidence: 0.6}
        ]
      },
      {
        :financial,
        [
          %{type: "transaction", name: "wire_transfer", evidence: ["swift_message"], confidence: 0.7},
          %{type: "account", name: "offshore_account", evidence: ["bank_statement"], confidence: 0.5}
        ]
      },
      {
        :legal,
        [
          %{type: "legal_entity", name: "shell_company", evidence: ["company_registry"], confidence: 0.6},
          %{type: "compliance_check", name: "kyc_verification", evidence: ["due_diligence"], confidence: 0.8}
        ]
      },
      {
        :threat_analysis,
        [
          %{type: "threat_indicator", name: "malware_sample", evidence: ["hash_analysis"], confidence: 0.9},
          %{type: "attribution", name: "threat_actor", evidence: ["ttps_analysis"], confidence: 0.4}
        ]
      }
    ]

    Enum.each(domains, fn {domain, domain_findings} ->
      result = simulate_domain_specific_scoring(domain_findings, domain)

      IO.puts("#{domain |> to_string() |> String.upcase()} Domain:")
      IO.puts("  • Overall Confidence: #{result.overall_confidence}")
      IO.puts("  • Method: #{result.method}")
      IO.puts("  • Domain-Specific Features: #{Enum.join(result.domain_features, ", ")}")

      Enum.each(result.individual_scores, fn score ->
        IO.puts("    - #{score.finding_type}: #{score.confidence}")
      end)
    end)
  end

  defp advanced_scenarios do
    IO.puts("\n🚀 Advanced Confidence Scoring Scenarios")
    IO.puts("-" |> String.duplicate(40))

    # Scenario 1: Large-scale investigation with network effects
    large_scale_investigation_example()

    # Scenario 2: Conflicting evidence resolution
    conflicting_evidence_example()

    # Scenario 3: Temporal confidence dynamics
    temporal_dynamics_example()

    # Scenario 4: Cross-domain confidence propagation
    cross_domain_propagation_example()
  end

  defp large_scale_investigation_example do
    IO.puts("\n📈 Large-Scale Investigation (1000+ findings)")

    # Simulate large investigation
    large_findings = Enum.map(1..1000, fn i ->
      %{
        type: Enum.random(["person", "transaction", "connection", "legal_entity"]),
        name: "entity_#{i}",
        confidence: 0.3 + :rand.uniform() * 0.7,
        evidence: Enum.take_random(["document", "database", "witness", "digital"], :rand.uniform(3))
      }
    end)

    result = simulate_large_scale_scoring(large_findings)

    IO.puts("  • Findings Count: #{result.findings_count}")
    IO.puts("  • Overall Confidence: #{Float.round(result.overall_confidence, 3)}")
    IO.puts("  • Network Complexity: #{result.network_complexity} nodes")
    IO.puts("  • Computation Time: #{result.computation_time_ms}ms")
    IO.puts("  • Memory Usage: #{format_bytes(result.memory_usage)}")
  end

  defp conflicting_evidence_example do
    IO.puts("\n⚔️  Conflicting Evidence Resolution")

    conflicting_sources = [
      %{source: "source_a", confidence: 0.9, reliability: 0.8},
      %{source: "source_b", confidence: 0.2, reliability: 0.9},  # High reliability, low confidence
      %{source: "source_c", confidence: 0.7, reliability: 0.6}
    ]

    result = simulate_conflict_resolution(conflicting_sources)

    IO.puts("  • Conflicts Detected: #{result.conflicts_detected}")
    IO.puts("  • Resolution Method: #{result.resolution_method}")
    IO.puts("  • Final Aggregated Confidence: #{result.aggregated_confidence}")
    IO.puts("  • Conflict Details:")
    Enum.each(result.conflicts, fn conflict ->
      IO.puts("    - #{Enum.join(conflict.sources, " vs ")}: difference #{conflict.confidence_difference}")
    end)
  end

  defp temporal_dynamics_example do
    IO.puts("\n⏰ Temporal Confidence Dynamics")

    # Evidence at different time points
    temporal_evidence = [
      %{timestamp: DateTime.add(DateTime.utc_now(), -86400 * 7, :second), confidence: 0.9, age: "1 week"},
      %{timestamp: DateTime.add(DateTime.utc_now(), -86400, :second), confidence: 0.8, age: "1 day"},
      %{timestamp: DateTime.add(DateTime.utc_now(), -3600, :second), confidence: 0.7, age: "1 hour"},
      %{timestamp: DateTime.utc_now(), confidence: 0.6, age: "now"}
    ]

    IO.puts("  Temporal Decay Analysis:")
    Enum.each(temporal_evidence, fn evidence ->
      decayed_confidence = apply_temporal_decay(evidence.confidence, evidence.timestamp)
      decay_factor = decayed_confidence / evidence.confidence

      IO.puts("    • #{evidence.age}: #{evidence.confidence} → #{Float.round(decayed_confidence, 3)} (decay: #{Float.round(1 - decay_factor, 3)})")
    end)
  end

  defp cross_domain_propagation_example do
    IO.puts("\n🌐 Cross-Domain Confidence Propagation")

    # Multi-domain investigation
    domains = [
      {:osint, 0.85, "Strong identity verification"},
      {:financial, 0.6, "Suspicious transaction patterns"},
      {:legal, 0.7, "Complex corporate structure"},
      {:threat, 0.4, "Potential security implications"}
    ]

    IO.puts("  Cross-Domain Confidence Propagation:")
    Enum.each(domains, fn {domain, confidence, description} ->
      propagated = simulate_cross_domain_propagation(confidence, domain)
      IO.puts("    • #{domain |> to_string() |> String.upcase()}: #{confidence} → #{Float.round(propagated.adjusted_confidence, 3)}")
      IO.puts("      #{description}")
      IO.puts("      Propagation factor: #{Float.round(propagated.propagation_factor, 3)}")
    end)
  end

  # Simulation functions (would call actual Nabla agent in real implementation)

  defp simulate_confidence_scoring(findings, method) do
    base_confidence = Enum.reduce(findings, 0.0, fn f, acc -> acc + f.confidence end) / length(findings)

    # Simulate method-specific adjustments
    adjusted_confidence = case method do
      :bayesian -> base_confidence * 1.05
      :frequentist -> base_confidence * 0.98
      :fuzzy -> base_confidence * 1.02
      :dempster_shafer -> base_confidence * 0.95
      :information_theoretic -> base_confidence * 1.01
    end

    %{
      method: method,
      overall_confidence: Float.round(min(1.0, adjusted_confidence), 3),
      meta_confidence: if(method == :bayesian, do: 0.85, else: nil),
      individual_scores: Enum.map(findings, fn f ->
        %{finding_id: "#{f.type}_#{f.name}", confidence: f.confidence, finding_type: f.type}
      end)
    }
  end

  defp simulate_uncertainty_quantification(findings) do
    base_uncertainty = 0.1 + :rand.uniform() * 0.2

    %{
      aleatory_uncertainty: Float.round(base_uncertainty * 0.6, 3),
      epistemic_uncertainty: Float.round(base_uncertainty * 1.2, 3),
      model_uncertainty: Float.round(base_uncertainty * 0.4, 3),
      measurement_uncertainty: Float.round(base_uncertainty * 0.8, 3),
      total_uncertainty: Float.round(base_uncertainty, 3),
      confidence_intervals: %{
        0.68 => [0.35, 0.65],
        0.95 => [0.20, 0.80],
        0.99 => [0.10, 0.90]
      }
    }
  end

  defp simulate_bayesian_update(findings, evidence) do
    finding = hd(findings)
    prior_confidence = finding.confidence
    evidence_confidence = evidence.confidence
    weight = Map.get(evidence, :weight, 1.0)

    # Simple Bayesian update simulation
    updated_confidence = (prior_confidence + evidence_confidence * weight) / (1 + weight)
    updated_confidence = Float.round(min(1.0, max(0.0, updated_confidence)), 3)

    %{
      updated_findings: [Map.put(finding, :confidence, updated_confidence)],
      target_finding_id: evidence.finding_id,
      evidence_incorporated: evidence,
      update_method: "standard"
    }
  end

  defp simulate_meta_analysis(historical_data) do
    # Simulate calibration analysis
    correct_predictions = Enum.count(historical_data, fn data ->
      predicted = data.confidence > 0.5
      predicted == data.actual_outcome
    end)

    accuracy = correct_predictions / length(historical_data)

    # Simulate bias calculations
    overconfidence_bias = Enum.reduce(historical_data, 0.0, fn data, acc ->
      actual = if data.actual_outcome, do: 1.0, else: 0.0
      bias = data.confidence - actual
      acc + max(0.0, bias)
    end) / length(historical_data)

    underconfidence_bias = Enum.reduce(historical_data, 0.0, fn data, acc ->
      actual = if data.actual_outcome, do: 1.0, else: 0.0
      bias = actual - data.confidence
      acc + max(0.0, bias)
    end) / length(historical_data)

    # Simulate Brier score
    brier_score = Enum.reduce(historical_data, 0.0, fn data, acc ->
      actual = if data.actual_outcome, do: 1.0, else: 0.0
      acc + :math.pow(data.confidence - actual, 2)
    end) / length(historical_data)

    %{
      calibration_score: Float.round(accuracy, 3),
      overconfidence_bias: Float.round(overconfidence_bias, 3),
      underconfidence_bias: Float.round(underconfidence_bias, 3),
      reliability_index: Float.round(accuracy * 0.9 + (1 - brier_score) * 0.1, 3),
      brier_score: Float.round(brier_score, 3)
    }
  end

  defp simulate_confidence_aggregation(sources, method) do
    # Simulate different aggregation methods
    aggregated = case method do
      :weighted_average ->
        total_weighted = Enum.reduce(sources, 0.0, fn s, acc -> acc + s.confidence * s.weight end)
        total_weight = Enum.reduce(sources, 0.0, fn s, acc -> acc + s.weight end)
        total_weighted / total_weight

      :bayesian_fusion ->
        # Simulate Bayesian fusion (simplified)
        weighted_avg = Enum.reduce(sources, 0.0, fn s, acc -> acc + s.confidence * s.reliability end) /
                      Enum.reduce(sources, 0.0, fn s, acc -> acc + s.reliability end)
        weighted_avg * 1.02  # Slight boost for Bayesian fusion

      :dempster_shafer ->
        # Simulate Dempster-Shafer aggregation
        Enum.reduce(sources, 0.0, fn s, acc -> acc + s.confidence * s.reliability end) / length(sources)

      :fuzzy_fusion ->
        # Simulate fuzzy fusion
        Enum.reduce(sources, 0.0, fn s, acc -> acc + s.confidence end) / length(sources)
    end

    %{
      aggregated_confidence: Float.round(aggregated, 3),
      aggregation_method: method,
      source_count: length(sources)
    }
  end

  defp simulate_consciousness_adapted_scoring(findings, consciousness_level) do
    base_confidence = hd(findings).confidence

    # Simulate consciousness-level adaptations
    {adjusted_confidence, meta_confidence, features} = case consciousness_level do
      :l6_abstraction ->
        {base_confidence, 0.7, ["basic_bayesian", "standard_uncertainty"]}

      :l8_epistemic_resonance ->
        {base_confidence * 1.05, 0.8, ["advanced_bayesian", "meta_epistemic", "calibration"]}

      :l10_trans_ontological ->
        {base_confidence * 1.08, 0.9, ["self_referential", "trans_ontological", "advanced_meta"]}

      :l12_singularity ->
        {base_confidence * 1.1, 0.95, ["infinite_regress", "consciousness_aware", "transcendent_meta"]}
    end

    %{
      confidence: Float.round(min(1.0, adjusted_confidence), 3),
      meta_confidence: meta_confidence,
      features: features
    }
  end

  defp get_consciousness_config(consciousness_level) do
    case consciousness_level do
      :l6_abstraction ->
        %{memory_limit: 512 * 1024 * 1024, max_network_size: 1_000, calibration_samples: 10_000}
      :l8_epistemic_resonance ->
        %{memory_limit: 1024 * 1024 * 1024, max_network_size: 2_000, calibration_samples: 25_000}
      :l10_trans_ontological ->
        %{memory_limit: 2 * 1024 * 1024 * 1024, max_network_size: 5_000, calibration_samples: 50_000}
      :l12_singularity ->
        %{memory_limit: 2 * 1024 * 1024 * 1024, max_network_size: 10_000, calibration_samples: 100_000}
    end
  end

  defp simulate_large_scale_scoring(findings) do
    %{
      findings_count: length(findings),
      overall_confidence: Float.round(0.6 + :rand.uniform() * 0.3, 3),
      network_complexity: min(length(findings), 1000),
      computation_time_ms: length(findings) * 2,  # Simulate 2ms per finding
      memory_usage: length(findings) * 1024  # Simulate 1KB per finding
    }
  end

  defp simulate_conflict_resolution(sources) do
    # Detect conflicts (simplified)
    conflicts = for i <- 0..(length(sources) - 1),
                    j <- (i + 1)..(length(sources) - 1) do
      source_a = Enum.at(sources, i)
      source_b = Enum.at(sources, j)
      diff = abs(source_a.confidence - source_b.confidence)

      if diff > 0.3 do
        %{
          sources: [source_a.source, source_b.source],
          confidence_difference: Float.round(diff, 3)
        }
      end
    end |> Enum.filter(& &1)

    # Simulate resolution
    aggregated = Enum.reduce(sources, 0.0, fn s, acc -> acc + s.confidence * s.reliability end) /
                Enum.reduce(sources, 0.0, fn s, acc -> acc + s.reliability end)

    %{
      conflicts_detected: length(conflicts),
      conflicts: conflicts,
      resolution_method: "reliability_weighted",
      aggregated_confidence: Float.round(aggregated, 3)
    }
  end

  defp apply_temporal_decay(confidence, timestamp) do
    age_hours = DateTime.diff(DateTime.utc_now(), timestamp, :hour)

    decay_factor = cond do
      age_hours < 1 -> 1.0
      age_hours < 24 -> 0.95
      age_hours < 168 -> 0.85  # 1 week
      true -> 0.7
    end

    confidence * decay_factor
  end

  defp simulate_cross_domain_propagation(confidence, domain) do
    # Simulate domain-specific propagation factors
    propagation_factor = case domain do
      :osint -> 1.0      # No adjustment
      :financial -> 0.9  # More conservative
      :legal -> 0.95     # Slightly conservative
      :threat -> 0.85    # Most conservative
    end

    %{
      adjusted_confidence: confidence * propagation_factor,
      propagation_factor: propagation_factor
    }
  end

  defp simulate_domain_specific_scoring(findings, domain) do
    base_confidence = Enum.reduce(findings, 0.0, fn f, acc -> acc + f.confidence end) / length(findings)

    # Domain-specific features and adjustments
    {method, features, adjustment} = case domain do
      :osint ->
        {:bayesian, ["source_credibility", "identity_verification", "relationship_analysis"], 1.02}
      :financial ->
        {:dempster_shafer, ["risk_assessment", "fraud_detection", "compliance_validation"], 0.98}
      :legal ->
        {:fuzzy, ["legal_reasoning", "jurisdiction_analysis", "contract_validity"], 1.0}
      :threat_analysis ->
        {:information_theoretic, ["threat_modeling", "attribution_analysis", "impact_assessment"], 0.95}
    end

    %{
      overall_confidence: Float.round(base_confidence * adjustment, 3),
      method: method,
      domain_features: features,
      individual_scores: Enum.map(findings, fn f ->
        %{finding_id: "#{f.type}_#{f.name}", confidence: f.confidence, finding_type: f.type}
      end)
    }
  end

  defp format_bytes(bytes) do
    cond do
      bytes >= 1024 * 1024 * 1024 -> "#{Float.round(bytes / (1024 * 1024 * 1024), 1)}GB"
      bytes >= 1024 * 1024 -> "#{Float.round(bytes / (1024 * 1024), 1)}MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 1)}KB"
      true -> "#{bytes}B"
    end
  end
end

# Run examples if script is executed directly
if __ENV__.file == :stdin do
  NablaExamples.run_all_examples()
end
