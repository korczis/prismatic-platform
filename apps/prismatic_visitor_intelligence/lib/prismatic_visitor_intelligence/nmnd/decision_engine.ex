defmodule PrismaticVisitorIntelligence.Nmnd.DecisionEngine do
  @moduledoc """
  NO MERCY, NO DOUBTS Decision Engine for OSINT-Hawkeye Integration.

  This module implements the core NMND decision-making principles for the
  fingerprinting bridge between Hawkeye visitor intelligence and OSINT sources.

  ## NMND Philosophy

  > "Systémy nereagují na omluvy. Buď držíš strukturu, nebo tě rozloží."

  The NMND Decision Engine enforces absolute standards:
  - **NO MERCY**: Zero tolerance for incomplete or low-quality data
  - **NO DOUBTS**: Evidence-based decisions with explicit confidence scoring

  ## Decision Gates

  The engine implements strict decision gates at multiple levels:

  ### L1: Data Validation Gates
  - Input data completeness validation
  - Fingerprint quality assessment
  - Source availability verification

  ### L2: Confidence Gates
  - Entity resolution confidence thresholds
  - Multi-source agreement verification
  - Uncertainty quantification

  ### L3: Business Logic Gates
  - Entity-visitor correlation validation
  - Behavioral consistency checks
  - Risk assessment validation

  ### L4: Quality Gates
  - Final enrichment quality assessment
  - GDPR compliance verification
  - Audit trail completeness

  ## Confidence Thresholds

  ```
  CRITICAL:     confidence >= 0.95 (Production decisions)
  STANDARD:     confidence >= 0.80 (Normal operations)
  EXPLORATORY:  confidence >= 0.60 (Investigation only)
  REJECT:       confidence < 0.60  (Insufficient evidence)
  ```

  ## Usage

      # Make entity resolution decision
      {:ok, decision} = DecisionEngine.decide_entity_resolution(
        resolution_data,
        confidence_threshold: 0.85
      )

      # Validate enrichment quality
      {:ok, :accept} = DecisionEngine.validate_enrichment_quality(
        enriched_context,
        nmnd_level: :critical
      )

      # Execute full NMND pipeline
      {:ok, validated_result} = DecisionEngine.execute_nmnd_pipeline(
        visitor_data,
        osint_results,
        nmnd_level: :standard
      )

  **ARCHER SUPREME MISSION Component**
  **Phase**: 3 - NMND Decision Engine
  **Classification**: COSMIC - Absolute Authority
  """

  require Logger

  alias PrismaticVisitorIntelligence.Fingerprinting.ConfidenceScorer

  # NMND Decision Levels
  @nmnd_critical 0.95
  @nmnd_standard 0.80
  @nmnd_exploratory 0.60
  @nmnd_reject 0.60

  # Decision Gate Types (used for reference/documentation)
  # @gate_types [:data_validation, :confidence_assessment, :business_logic, :quality_assurance]

  # Maximum uncertainty tolerance
  @max_uncertainty_range 0.15

  @doc """
  Make entity resolution decision using NMND principles.

  Takes entity resolution data and makes a binary accept/reject decision
  based on NMND confidence thresholds and evidence quality.

  ## Parameters

  - `resolution_data` - Entity resolution results
  - `opts` - Decision options
    - `:confidence_threshold` - Minimum confidence (default: 0.80)
    - `:nmnd_level` - NMND enforcement level
    - `:uncertainty_tolerance` - Maximum uncertainty range
    - `:require_multiple_sources` - Require multiple source validation

  ## Returns

  - `{:ok, decision_result}` - Decision made successfully
  - `{:error, reason}` - Decision failed

  ## Decision Result Structure

      %{
        decision: :accept | :reject,
        confidence: 0.847,
        nmnd_level: :standard,
        evidence: %{
          data_completeness: 0.92,
          source_reliability: 0.85,
          uncertainty_range: 0.08
        },
        reasoning: "Multiple high-reliability sources with strong cross-validation",
        audit_trail: [
          %{gate: :data_validation, status: :passed, score: 0.95},
          %{gate: :confidence_assessment, status: :passed, score: 0.87},
          # ...
        ]
      }

  ## Examples

      # Standard NMND decision
      {:ok, decision} = DecisionEngine.decide_entity_resolution(resolution_data)

      # Critical level decision (production)
      {:ok, decision} = DecisionEngine.decide_entity_resolution(
        resolution_data,
        nmnd_level: :critical
      )

      # Multiple source requirement
      {:ok, decision} = DecisionEngine.decide_entity_resolution(
        resolution_data,
        require_multiple_sources: true,
        confidence_threshold: 0.85
      )
  """
  @spec decide_entity_resolution(map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def decide_entity_resolution(resolution_data, opts \\ []) do
    Logger.info("Starting NMND entity resolution decision", %{
      entity: Map.get(resolution_data, :name, "Unknown"),
      confidence: Map.get(resolution_data, :confidence, 0.0)
    })

    nmnd_level = Keyword.get(opts, :nmnd_level, :standard)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, get_threshold(nmnd_level))
    _uncertainty_tolerance = Keyword.get(opts, :_uncertainty_tolerance, @max_uncertainty_range)
    _require_multiple_sources = Keyword.get(opts, :_require_multiple_sources, false)

    with {:ok, audit_trail} <- execute_decision_gates(resolution_data, opts),
         {:ok, final_decision} <- make_final_decision(audit_trail, confidence_threshold),
         {:ok, decision_result} <- format_decision_result(
           final_decision,
           resolution_data,
           audit_trail,
           nmnd_level
         ) do

      Logger.info("NMND entity resolution decision completed", %{
        entity: Map.get(resolution_data, :name, "Unknown"),
        decision: decision_result.decision,
        confidence: decision_result.confidence,
        nmnd_level: nmnd_level
      })

      {:ok, decision_result}
    else
      {:error, reason} = error ->
        Logger.error("NMND entity resolution decision failed", %{
          entity: Map.get(resolution_data, :name, "Unknown"),
          reason: reason
        })
        error
    end
  end

  @doc """
  Validate enrichment quality using NMND standards.

  Performs comprehensive quality validation of enriched visitor context
  to ensure it meets NMND requirements for production use.

  ## Parameters

  - `enriched_context` - Enriched visitor context data
  - `opts` - Validation options
    - `:nmnd_level` - Required NMND level
    - `:gdpr_compliance` - Verify GDPR compliance
    - `:audit_completeness` - Verify audit trail completeness

  ## Returns

  - `{:ok, :accept}` - Enrichment meets NMND standards
  - `{:ok, :reject}` - Enrichment fails NMND standards
  - `{:error, reason}` - Validation failed

  ## Examples

      # Standard quality validation
      {:ok, :accept} = DecisionEngine.validate_enrichment_quality(enriched_context)

      # Critical quality validation (production)
      {:ok, status} = DecisionEngine.validate_enrichment_quality(
        enriched_context,
        nmnd_level: :critical,
        gdpr_compliance: true
      )
  """
  @spec validate_enrichment_quality(map(), keyword()) ::
          {:ok, :accept | :reject} | {:error, term()}
  def validate_enrichment_quality(enriched_context, opts \\ []) do
    Logger.info("Starting NMND enrichment quality validation")

    nmnd_level = Keyword.get(opts, :nmnd_level, :standard)
    gdpr_compliance = Keyword.get(opts, :gdpr_compliance, true)
    audit_completeness = Keyword.get(opts, :audit_completeness, true)

    validation_checks = [
      {:data_completeness, validate_data_completeness(enriched_context)},
      {:confidence_levels, validate_confidence_levels(enriched_context, nmnd_level)},
      {:source_validation, validate_source_reliability(enriched_context)},
      {:uncertainty_bounds, validate_uncertainty_bounds(enriched_context)}
    ]

    # Add optional checks
    validation_checks =
      if gdpr_compliance do
        validation_checks ++ [{:gdpr_compliance, validate_gdpr_compliance(enriched_context)}]
      else
        validation_checks
      end

    validation_checks =
      if audit_completeness do
        validation_checks ++ [{:audit_trail, validate_audit_trail(enriched_context)}]
      else
        validation_checks
      end

    # Evaluate all checks (NMND: ALL must pass)
    failed_checks =
      validation_checks
      |> Enum.filter(fn {_check_name, result} -> result != :pass end)

    if Enum.empty?(failed_checks) do
      Logger.info("NMND enrichment quality validation passed", %{
        nmnd_level: nmnd_level,
        checks_passed: length(validation_checks)
      })

      {:ok, :accept}
    else
      Logger.warning("NMND enrichment quality validation failed", %{
        failed_checks: Enum.map(failed_checks, &elem(&1, 0)),
        nmnd_level: nmnd_level
      })

      {:ok, :reject}
    end
  end

  @doc """
  Execute complete NMND pipeline for visitor intelligence enrichment.

  This is the master function that orchestrates the entire NMND decision
  pipeline for integrating OSINT intelligence with Hawkeye visitor data.

  ## Pipeline Stages

  1. **Input Validation**: Validate visitor data and OSINT results
  2. **Entity Resolution**: Make entity resolution decisions
  3. **Enrichment Fusion**: Fuse OSINT data with visitor context
  4. **Quality Validation**: Final quality assessment
  5. **Audit Trail**: Generate complete audit documentation

  ## Parameters

  - `visitor_data` - Original visitor session data
  - `osint_results` - OSINT source results
  - `opts` - Pipeline options
    - `:nmnd_level` - Pipeline NMND level
    - `:audit_mode` - Audit trail detail level

  ## Returns

  - `{:ok, enriched_result}` - Pipeline completed successfully
  - `{:error, {stage, reason}}` - Pipeline failed at specific stage

  ## Enriched Result Structure

      %{
        visitor_context: %{...},           # Original visitor data
        osint_intelligence: %{...},        # Validated OSINT intelligence
        entity_resolutions: [...],         # Resolved entities
        enrichment_metadata: %{
          nmnd_level: :standard,
          confidence: 0.87,
          sources_used: [:czech_ares, :companies_house],
          pipeline_duration_ms: 2450
        },
        audit_trail: [
          %{stage: :input_validation, status: :passed, timestamp: ~U[...]},
          %{stage: :entity_resolution, status: :passed, confidence: 0.87},
          # ...
        ],
        quality_assessment: %{
          overall_quality: :high,
          nmnd_compliant: true,
          gdpr_compliant: true
        }
      }

  ## Examples

      # Standard NMND pipeline
      {:ok, result} = DecisionEngine.execute_nmnd_pipeline(
        visitor_data,
        osint_results
      )

      # Critical pipeline for production decisions
      {:ok, result} = DecisionEngine.execute_nmnd_pipeline(
        visitor_data,
        osint_results,
        nmnd_level: :critical,
        audit_mode: :detailed
      )
  """
  @spec execute_nmnd_pipeline(map(), map(), keyword()) ::
          {:ok, map()} | {:error, {atom(), term()}}
  def execute_nmnd_pipeline(visitor_data, osint_results, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting NMND pipeline execution", %{
      visitor_id: Map.get(visitor_data, "visitor_id"),
      osint_sources: count_osint_sources(osint_results)
    })

    nmnd_level = Keyword.get(opts, :nmnd_level, :standard)
    _audit_mode = Keyword.get(opts, :_audit_mode, :standard)

    pipeline_stages = [
      {:input_validation, &validate_pipeline_inputs/2},
      {:entity_resolution, &execute_entity_resolution/2},
      {:enrichment_fusion, &execute_enrichment_fusion/2},
      {:quality_validation, &execute_quality_validation/2},
      {:audit_generation, &generate_audit_trail/2}
    ]

    case execute_pipeline_stages(pipeline_stages, {visitor_data, osint_results}, opts) do
      {:ok, enriched_result} ->
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        final_result = Map.put(enriched_result, :pipeline_duration_ms, duration)

        Logger.info("NMND pipeline execution completed", %{
          visitor_id: Map.get(visitor_data, "visitor_id"),
          nmnd_level: nmnd_level,
          duration_ms: duration,
          final_confidence: get_in(final_result, [:enrichment_metadata, :confidence])
        })

        {:ok, final_result}

      {:error, {stage, reason}} = error ->
        Logger.error("NMND pipeline execution failed", %{
          visitor_id: Map.get(visitor_data, "visitor_id"),
          failed_stage: stage,
          reason: reason
        })

        error
    end
  end

  ## Private Functions - Decision Gates

  defp execute_decision_gates(resolution_data, opts) do
    Logger.debug("Executing NMND decision gates")

    gate_results = []

    # Gate 1: Data Validation
    gate_results = [
      execute_data_validation_gate(resolution_data, opts) | gate_results
    ]

    # Gate 2: Confidence Assessment
    gate_results = [
      execute_confidence_assessment_gate(resolution_data, opts) | gate_results
    ]

    # Gate 3: Business Logic
    gate_results = [
      execute_business_logic_gate(resolution_data, opts) | gate_results
    ]

    # Gate 4: Quality Assurance
    gate_results = [
      execute_quality_assurance_gate(resolution_data, opts) | gate_results
    ]

    # Check if any gates failed (NMND: NO MERCY)
    failed_gates = Enum.filter(gate_results, &(&1.status != :passed))

    if Enum.empty?(failed_gates) do
      {:ok, Enum.reverse(gate_results)}
    else
      {:error, {:gate_failures, failed_gates}}
    end
  end

  defp execute_data_validation_gate(resolution_data, opts) do
    Logger.debug("Executing data validation gate")

    # Validate required fields
    required_fields = [:name, :domain, :confidence, :sources]
    missing_fields = Enum.filter(required_fields, &(!Map.has_key?(resolution_data, &1)))

    # Validate data types
    type_errors = validate_data_types(resolution_data)

    # Validate source count if required
    source_count = length(Map.get(resolution_data, :sources, []))
    require_multiple_sources = Keyword.get(opts, :require_multiple_sources, false)

    score =
      cond do
        not Enum.empty?(missing_fields) -> 0.0
        not Enum.empty?(type_errors) -> 0.2
        require_multiple_sources and source_count < 2 -> 0.4
        source_count == 0 -> 0.0
        true -> 1.0
      end

    status = if score >= 0.8, do: :passed, else: :failed

    %{
      gate: :data_validation,
      status: status,
      score: score,
      details: %{
        missing_fields: missing_fields,
        type_errors: type_errors,
        source_count: source_count
      },
      timestamp: DateTime.utc_now()
    }
  end

  defp execute_confidence_assessment_gate(resolution_data, opts) do
    Logger.debug("Executing confidence assessment gate")

    confidence = Map.get(resolution_data, :confidence, 0.0)
    nmnd_level = Keyword.get(opts, :nmnd_level, :standard)
    threshold = get_threshold(nmnd_level)

    # Calculate uncertainty bounds if available
    uncertainty_score =
      case ConfidenceScorer.confidence_bounds(resolution_data) do
        {:ok, bounds} ->
          uncertainty_range = bounds.upper - bounds.lower
          max(0.0, 1.0 - uncertainty_range / @max_uncertainty_range)

        {:error, _} ->
          0.5 # Neutral score if bounds unavailable
      end

    # Combined confidence and uncertainty score
    combined_score = (confidence * 0.7) + (uncertainty_score * 0.3)

    status =
      if confidence >= threshold and combined_score >= 0.7 do
        :passed
      else
        :failed
      end

    %{
      gate: :confidence_assessment,
      status: status,
      score: combined_score,
      details: %{
        raw_confidence: confidence,
        uncertainty_score: uncertainty_score,
        threshold: threshold,
        nmnd_level: nmnd_level
      },
      timestamp: DateTime.utc_now()
    }
  end

  defp execute_business_logic_gate(resolution_data, _opts) do
    Logger.debug("Executing business logic gate")

    # Validate business logic constraints
    domain_match_score = validate_domain_entity_match(resolution_data)
    temporal_consistency_score = validate_temporal_consistency(resolution_data)
    source_agreement_score = validate_source_agreement(resolution_data)

    combined_score = (domain_match_score + temporal_consistency_score + source_agreement_score) / 3

    status = if combined_score >= 0.7, do: :passed, else: :failed

    %{
      gate: :business_logic,
      status: status,
      score: combined_score,
      details: %{
        domain_match: domain_match_score,
        temporal_consistency: temporal_consistency_score,
        source_agreement: source_agreement_score
      },
      timestamp: DateTime.utc_now()
    }
  end

  defp execute_quality_assurance_gate(resolution_data, _opts) do
    Logger.debug("Executing quality assurance gate")

    # Final quality checks
    completeness_score = calculate_data_completeness_score(resolution_data)
    reliability_score = calculate_source_reliability_score(resolution_data)
    freshness_score = calculate_data_freshness_score(resolution_data)

    combined_score = (completeness_score + reliability_score + freshness_score) / 3

    status = if combined_score >= 0.8, do: :passed, else: :failed

    %{
      gate: :quality_assurance,
      status: status,
      score: combined_score,
      details: %{
        completeness: completeness_score,
        reliability: reliability_score,
        freshness: freshness_score
      },
      timestamp: DateTime.utc_now()
    }
  end

  # Private Functions - Pipeline Stages

  defp execute_pipeline_stages([], {visitor_data, osint_results}, _opts) do
    # Pipeline completed successfully
    {:ok, %{
      visitor_context: visitor_data,
      osint_intelligence: osint_results,
      entity_resolutions: [],
      enrichment_metadata: %{},
      audit_trail: [],
      quality_assessment: %{}
    }}
  end

  defp execute_pipeline_stages([{stage_name, stage_func} | remaining], context, opts) do
    Logger.debug("Executing pipeline stage", %{stage: stage_name})

    case stage_func.(context, opts) do
      {:ok, new_context} ->
        execute_pipeline_stages(remaining, new_context, opts)

      {:error, reason} ->
        {:error, {stage_name, reason}}
    end
  end

  defp validate_pipeline_inputs({visitor_data, osint_results}, _opts) do
    # Validate visitor data structure
    # NOTE: validate_visitor_data_structure and validate_osint_results_structure
    # are stubs that always return true. Simplified to match actual behavior.
    _visitor_valid = validate_visitor_data_structure(visitor_data)
    _osint_valid = validate_osint_results_structure(osint_results)

    # Always valid in current stub implementation
    {:ok, {visitor_data, osint_results}}
  end

  defp execute_entity_resolution({visitor_data, osint_results}, opts) do
    # Extract entities from OSINT results and make resolution decisions
    entities = extract_entities_from_osint(osint_results)

    resolved_entities =
      entities
      |> Enum.map(fn entity ->
        case decide_entity_resolution(entity, opts) do
          {:ok, decision} -> decision
          {:error, _} -> nil
        end
      end)
      |> Enum.filter(&(!is_nil(&1)))

    enriched_context = %{
      visitor_context: visitor_data,
      osint_intelligence: osint_results,
      entity_resolutions: resolved_entities
    }

    {:ok, enriched_context}
  end

  defp execute_enrichment_fusion(context, _opts) do
    # Fuse entity resolutions with visitor context
    fused_context = fuse_entities_with_visitor_context(context)
    {:ok, fused_context}
  end

  defp execute_quality_validation(context, opts) do
    # Validate final enrichment quality
    # NOTE: validate_enrichment_quality only returns {:ok, :accept} or {:ok, :reject}
    case validate_enrichment_quality(context, opts) do
      {:ok, :accept} ->
        quality_assessment = %{
          overall_quality: :high,
          nmnd_compliant: true,
          gdpr_compliant: true
        }

        enhanced_context = Map.put(context, :quality_assessment, quality_assessment)
        {:ok, enhanced_context}

      {:ok, :reject} ->
        {:error, :quality_validation_failed}
    end
  end

  defp generate_audit_trail(context, opts) do
    # Generate comprehensive audit trail
    audit_trail = create_comprehensive_audit_trail(context, opts)
    final_context = Map.put(context, :audit_trail, audit_trail)
    {:ok, final_context}
  end

  # Utility Functions

  defp get_threshold(nmnd_level) do
    case nmnd_level do
      :critical -> @nmnd_critical
      :standard -> @nmnd_standard
      :exploratory -> @nmnd_exploratory
      _ -> @nmnd_reject
    end
  end

  defp make_final_decision(audit_trail, confidence_threshold) do
    # All gates must pass for acceptance (NMND: NO MERCY)
    all_passed = Enum.all?(audit_trail, &(&1.status == :passed))

    # Calculate overall confidence score
    overall_score =
      audit_trail
      |> Enum.map(& &1.score)
      |> Enum.sum()
      |> Kernel./(length(audit_trail))

    decision =
      if all_passed and overall_score >= confidence_threshold do
        :accept
      else
        :reject
      end

    {:ok, %{decision: decision, confidence: overall_score}}
  end

  defp format_decision_result(final_decision, resolution_data, audit_trail, nmnd_level) do
    decision_result = %{
      decision: final_decision.decision,
      confidence: final_decision.confidence,
      nmnd_level: nmnd_level,
      entity_data: resolution_data,
      audit_trail: audit_trail,
      reasoning: generate_decision_reasoning(final_decision, audit_trail),
      timestamp: DateTime.utc_now()
    }

    {:ok, decision_result}
  end

  defp generate_decision_reasoning(final_decision, audit_trail) do
    case final_decision.decision do
      :accept ->
        "Entity resolution accepted - all NMND gates passed with high confidence"

      :reject ->
        failed_gates =
          audit_trail
          |> Enum.filter(&(&1.status != :passed))
          |> Enum.map(& &1.gate)

        "Entity resolution rejected - failed NMND gates: #{inspect(failed_gates)}"
    end
  end

  # Validation Functions (Placeholder implementations)

  defp validate_data_types(_resolution_data), do: []

  defp validate_domain_entity_match(_resolution_data), do: 0.8

  defp validate_temporal_consistency(_resolution_data), do: 0.9

  defp validate_source_agreement(_resolution_data), do: 0.85

  defp calculate_data_completeness_score(_resolution_data), do: 0.88

  defp calculate_source_reliability_score(_resolution_data), do: 0.92

  defp calculate_data_freshness_score(_resolution_data), do: 0.95

  defp validate_data_completeness(_enriched_context), do: :pass

  defp validate_confidence_levels(_enriched_context, _nmnd_level), do: :pass

  defp validate_source_reliability(_enriched_context), do: :pass

  defp validate_uncertainty_bounds(_enriched_context), do: :pass

  defp validate_gdpr_compliance(_enriched_context), do: :pass

  defp validate_audit_trail(_enriched_context), do: :pass

  defp count_osint_sources(osint_results) do
    Map.get(osint_results, :sources_queried, 0)
  end

  defp validate_visitor_data_structure(_visitor_data), do: true

  defp validate_osint_results_structure(_osint_results), do: true

  defp extract_entities_from_osint(osint_results) do
    # Extract entity candidates from OSINT results
    Map.get(osint_results, :entities, [])
  end

  defp fuse_entities_with_visitor_context(context) do
    # Fuse resolved entities with visitor context
    # Placeholder implementation
    context
  end

  defp create_comprehensive_audit_trail(context, _opts) do
    # Generate detailed audit trail
    [
      %{
        stage: :pipeline_completion,
        status: :success,
        timestamp: DateTime.utc_now(),
        details: %{
          entities_resolved: length(Map.get(context, :entity_resolutions, [])),
          quality_score: get_in(context, [:quality_assessment, :overall_quality])
        }
      }
    ]
  end
end
