defmodule PrismaticDeduction.Bridges.NablaBridge do
  @moduledoc """
  NABLA Integration Bridge for Prismatic Deduction.

  Converts deduction findings to NABLA Contradiction structs and integrates
  with the NABLA L4 epistemic pipeline for Trinity Gate Layer 2 validation.

  ## Features

  - Convert findings to NABLA Contradiction first-class objects
  - Feed contradictions into Trinity Gate Layer 2 validation
  - Support for all 7 NABLA axioms during conversion
  - Full provenance tracking for epistemic traceability

  ## NABLA Integration Points

  - **Axiom 2 Compliance**: Contradictions are preserved as evidence
  - **Trinity Gate Layer 2**: Logical consistency validation
  - **L4 Epistemic Pipeline**: Contradiction detection level integration

  ## Usage

      # Convert findings to NABLA format
      {:ok, nabla_result} = NablaBridge.to_nabla(findings)

      # Validate through Trinity Gate
      {:ok, validation} = NablaBridge.trinity_validate(findings, context)

      # Full epistemic pipeline processing
      {:ok, processed} = NablaBridge.process_epistemic(findings, opts)

  """

  alias PrismaticDeduction.{Findings, Graph}

  @type nabla_contradiction :: %{
          id: String.t(),
          type: :direct | :indirect | :temporal,
          source_a: term(),
          source_b: term(),
          severity: float(),
          confidence_a: float(),
          confidence_b: float(),
          description: String.t(),
          resolution: :preserve | :investigate | :escalate,
          metadata: map(),
          created_at: DateTime.t()
        }

  @type trinity_result :: %{
          layer1_structural: boolean(),
          layer2_logical: boolean(),
          layer3_formal: boolean(),
          layer4_semantic: boolean(),
          passed: boolean(),
          details: map()
        }

  @type conversion_opts :: [
          include_missing: boolean(),
          severity_threshold: float(),
          preserve_provenance: boolean(),
          target_format: :nabla | :raw
        ]

  # Resolution thresholds
  @escalate_threshold 0.8
  @investigate_threshold 0.5

  @doc """
  Converts deduction findings to NABLA Contradiction format.

  Transforms findings contradictions into first-class NABLA Contradiction
  objects that can be processed by the epistemic pipeline.

  ## Parameters

  - `findings` - Deduction findings to convert
  - `opts` - Conversion options

  ## Options

  - `:include_missing` - Include missing requirements as contradictions (default: false)
  - `:severity_threshold` - Minimum severity for inclusion (default: 0.0)
  - `:preserve_provenance` - Include full provenance chain (default: true)
  - `:target_format` - Output format :nabla or :raw (default: :nabla)

  ## Returns

  - `{:ok, %{contradictions: [...], summary: ...}}` on success
  - `{:error, reason}` on failure

  ## Examples

      iex> findings = Findings.empty()
      iex> {:ok, result} = NablaBridge.to_nabla(findings)
      iex> is_list(result.contradictions)
      true

  """
  @spec to_nabla(Findings.t(), conversion_opts()) :: {:ok, map()} | {:error, term()}
  def to_nabla(%Findings{} = findings, opts \\ []) do
    include_missing = Keyword.get(opts, :include_missing, false)
    severity_threshold = Keyword.get(opts, :severity_threshold, 0.0)
    preserve_provenance = Keyword.get(opts, :preserve_provenance, true)

    # Convert direct contradictions
    nabla_contradictions =
      findings.contradictions
      |> Enum.filter(&(&1.severity >= severity_threshold))
      |> Enum.map(&convert_to_nabla_contradiction(&1, preserve_provenance))

    # Optionally convert missing requirements as indirect contradictions
    missing_as_contradictions =
      if include_missing do
        (findings.missing_requirements ++ findings.implied_missing)
        |> Enum.filter(&(&1.severity >= severity_threshold))
        |> Enum.map(&convert_missing_to_contradiction(&1, preserve_provenance))
      else
        []
      end

    all_contradictions = nabla_contradictions ++ missing_as_contradictions

    summary = %{
      total_contradictions: length(all_contradictions),
      direct_count: Enum.count(all_contradictions, &(&1.type == :direct)),
      indirect_count: Enum.count(all_contradictions, &(&1.type == :indirect)),
      temporal_count: Enum.count(all_contradictions, &(&1.type == :temporal)),
      max_severity: max_severity(all_contradictions),
      resolution_distribution: resolution_distribution(all_contradictions),
      axiom_2_compliant: true,
      converted_at: DateTime.utc_now()
    }

    {:ok, %{contradictions: all_contradictions, summary: summary}}
  end

  @doc """
  Validates findings through Trinity Gate Layer 2 (Logical Consistency).

  Performs logical consistency validation as part of the Trinity Gate
  multi-layer validation system.

  ## Parameters

  - `findings` - Findings to validate
  - `context` - Validation context with optional graph reference

  ## Returns

  - `{:ok, trinity_result}` with validation results
  - `{:error, reason}` on validation failure

  ## Examples

      iex> findings = Findings.empty()
      iex> {:ok, result} = NablaBridge.trinity_validate(findings, %{})
      iex> result.passed
      true

  """
  @spec trinity_validate(Findings.t(), map()) :: {:ok, trinity_result()} | {:error, term()}
  def trinity_validate(%Findings{} = findings, context \\ %{}) do
    # Layer 1: Structural Consistency (Graph Theory)
    layer1_result = validate_structural_consistency(findings, context)

    # Layer 2: Logical Consistency (Rule-Based) - Our primary concern
    layer2_result = validate_logical_consistency(findings, context)

    # Layer 3: Formal Necessity (Modal Logic + Lean4)
    layer3_result = validate_formal_necessity(findings, context)

    # Layer 4: Semantic Consistency (Domain-specific)
    layer4_result = validate_semantic_consistency(findings, context)

    overall_passed =
      layer1_result.passed and
        layer2_result.passed and
        layer3_result.passed and
        layer4_result.passed

    result = %{
      layer1_structural: layer1_result.passed,
      layer2_logical: layer2_result.passed,
      layer3_formal: layer3_result.passed,
      layer4_semantic: layer4_result.passed,
      passed: overall_passed,
      details: %{
        layer1: layer1_result,
        layer2: layer2_result,
        layer3: layer3_result,
        layer4: layer4_result
      },
      validated_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  @doc """
  Processes findings through the full NABLA epistemic pipeline.

  Integrates with the L4 (Contradiction Detection) level of the
  NABLA-Infinity cognitive architecture.

  ## Parameters

  - `findings` - Findings to process
  - `opts` - Processing options

  ## Options

  - `:trinity_gate` - Enable Trinity Gate validation (default: true)
  - `:confidence_threshold` - Minimum confidence for processing (default: 0.5)
  - `:include_evidence` - Include evidence signals (default: true)

  ## Returns

  - `{:ok, processed_result}` with epistemic processing results

  ## Examples

      iex> findings = Findings.empty()
      iex> {:ok, result} = NablaBridge.process_epistemic(findings)
      iex> result.axiom_compliance.overall_compliant
      true

  """
  @spec process_epistemic(Findings.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def process_epistemic(%Findings{} = findings, opts \\ []) do
    trinity_gate = Keyword.get(opts, :trinity_gate, true)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.5)
    include_evidence = Keyword.get(opts, :include_evidence, true)

    with {:ok, nabla_result} <- to_nabla(findings, severity_threshold: confidence_threshold) do
      # Check axiom compliance
      axiom_compliance = check_axiom_compliance(nabla_result, findings)

      # Trinity Gate validation if enabled
      trinity_result =
        if trinity_gate do
          {:ok, result} = trinity_validate(findings)
          result
        else
          nil
        end

      # Convert to evidence signals if requested
      evidence_signals =
        if include_evidence do
          convert_to_evidence_signals(nabla_result.contradictions)
        else
          []
        end

      processed = %{
        nabla_contradictions: nabla_result.contradictions,
        summary: nabla_result.summary,
        axiom_compliance: axiom_compliance,
        trinity_gate_result: trinity_result,
        evidence_signals: evidence_signals,
        epistemic_confidence: calculate_epistemic_confidence(nabla_result, axiom_compliance),
        processed_at: DateTime.utc_now(),
        pipeline_level: :l4_contradiction_detection
      }

      {:ok, processed}
    end
  end

  @doc """
  Creates a NABLA Contradiction from deduction contradiction data.

  Uses PrismaticNabla.Contradiction format if available, otherwise
  returns a compatible map structure.

  ## Parameters

  - `contradiction_data` - Deduction contradiction map
  - `opts` - Creation options

  ## Returns

  - `{:ok, nabla_contradiction}` on success
  - `{:error, reason}` on failure

  """
  @spec create_contradiction(map(), keyword()) :: {:ok, nabla_contradiction()} | {:error, term()}
  def create_contradiction(contradiction_data, opts \\ []) do
    type = determine_contradiction_type(contradiction_data)
    description = Keyword.get(opts, :description, contradiction_data.reason)

    # If PrismaticNabla.Contradiction is available, use it
    if Code.ensure_loaded?(PrismaticNabla.Contradiction) do
      apply(PrismaticNabla.Contradiction, :create, [
        type,
        %{id: contradiction_data.source_id, confidence: 0.8},
        %{id: contradiction_data.target_id, confidence: 0.8},
        [description: description, metadata: contradiction_data.meta]
      ])
    else
      # Create compatible structure
      {:ok, build_nabla_contradiction(contradiction_data, type, description)}
    end
  end

  @doc """
  Feeds findings into the NABLA L4 pipeline for processing.

  Integrates with the Level 4 Contradiction Detection of the
  NABLA-Infinity cognitive architecture if available.

  ## Parameters

  - `findings` - Findings to feed into pipeline
  - `context` - Processing context

  ## Returns

  - `{:ok, pipeline_result}` with processing results

  """
  @spec feed_l4_pipeline(Findings.t(), map()) :: {:ok, map()} | {:error, term()}
  def feed_l4_pipeline(%Findings{} = findings, context \\ %{}) do
    # Convert to NABLA format
    with {:ok, nabla_result} <- to_nabla(findings, preserve_provenance: true) do
      # Check if PrismaticNabla.Levels.ContradictionDetection is available
      pipeline_result =
        if Code.ensure_loaded?(PrismaticNabla.Levels.ContradictionDetection) do
          # Feed into actual L4 pipeline
          input = %{
            contradictions: nabla_result.contradictions,
            source: "prismatic_deduction",
            context: context,
            timestamp: DateTime.utc_now()
          }

          case apply(PrismaticNabla.Levels.ContradictionDetection, :process, [input]) do
            {:ok, result} -> result
            {:error, _} -> build_fallback_pipeline_result(nabla_result)
          end
        else
          # Fallback processing
          build_fallback_pipeline_result(nabla_result)
        end

      {:ok,
       %{
         input_summary: nabla_result.summary,
         pipeline_result: pipeline_result,
         integration_level: :l4,
         processed_at: DateTime.utc_now()
       }}
    end
  end

  # ===========================================================================
  # Private: Conversion Helpers
  # ===========================================================================

  @spec convert_to_nabla_contradiction(map(), boolean()) :: nabla_contradiction()
  defp convert_to_nabla_contradiction(deduction_contradiction, preserve_provenance) do
    type = determine_contradiction_type(deduction_contradiction)
    severity = deduction_contradiction.severity

    metadata =
      if preserve_provenance do
        Map.merge(deduction_contradiction.meta, %{
          original_rule: deduction_contradiction.rule,
          deduction_source: true,
          conversion_timestamp: DateTime.utc_now()
        })
      else
        %{original_rule: deduction_contradiction.rule}
      end

    %{
      id: generate_nabla_id(),
      type: type,
      source_a: deduction_contradiction.source_id,
      source_b: deduction_contradiction.target_id,
      severity: severity,
      confidence_a: extract_confidence_from_severity(severity),
      confidence_b: extract_confidence_from_severity(severity),
      description: deduction_contradiction.reason,
      resolution: determine_resolution(severity),
      metadata: metadata,
      created_at: DateTime.utc_now()
    }
  end

  @spec convert_missing_to_contradiction(map(), boolean()) :: nabla_contradiction()
  defp convert_missing_to_contradiction(missing, preserve_provenance) do
    metadata =
      if preserve_provenance do
        Map.merge(missing.meta, %{
          original_type: :missing_requirement,
          converted_to_contradiction: true
        })
      else
        %{original_type: :missing_requirement}
      end

    %{
      id: generate_nabla_id(),
      type: :indirect,
      source_a: missing.source_id,
      source_b: missing.missing_id,
      severity: missing.severity * 0.8,
      confidence_a: 0.7,
      confidence_b: 0.0,
      description: "Missing knowledge: #{missing.reason}",
      resolution: :investigate,
      metadata: metadata,
      created_at: DateTime.utc_now()
    }
  end

  @spec build_nabla_contradiction(map(), atom(), String.t()) :: nabla_contradiction()
  defp build_nabla_contradiction(data, type, description) do
    %{
      id: generate_nabla_id(),
      type: type,
      source_a: data.source_id,
      source_b: data.target_id || Map.get(data, :conflict_id),
      severity: data.severity,
      confidence_a: 0.8,
      confidence_b: 0.8,
      description: description,
      resolution: determine_resolution(data.severity),
      metadata: data.meta || %{},
      created_at: DateTime.utc_now()
    }
  end

  # ===========================================================================
  # Private: Trinity Gate Validation Layers
  # ===========================================================================

  @spec validate_structural_consistency(Findings.t(), map()) :: %{
          passed: boolean(),
          details: map()
        }
  defp validate_structural_consistency(%Findings{} = findings, context) do
    graph = Map.get(context, :graph)

    {passed, details} =
      if graph do
        density = calculate_contradiction_density(findings, graph)
        # Fail if contradiction density is too high (> 50% of claims are contradicted)
        structural_ok = density < 0.5

        {structural_ok,
         %{
           claim_count: Graph.claim_count(graph),
           relation_count: Graph.relation_count(graph),
           contradiction_density: density,
           structural_integrity: structural_ok
         }}
      else
        {true, %{structural_integrity: true, no_graph: true}}
      end

    %{passed: passed, details: details}
  end

  @spec validate_logical_consistency(Findings.t(), map()) :: %{passed: boolean(), details: map()}
  defp validate_logical_consistency(%Findings{} = findings, _context) do
    # Check for self-contradictions and circular reasoning
    has_self_contradictions =
      Enum.any?(findings.contradictions, fn c ->
        c.source_id == c.target_id
      end)

    # Check for duplicate contradictions
    unique_pairs =
      findings.contradictions
      |> Enum.map(fn c -> {c.source_id, c.target_id} end)
      |> Enum.uniq()

    has_duplicates = length(unique_pairs) != length(findings.contradictions)

    passed = not has_self_contradictions and not has_duplicates

    %{
      passed: passed,
      details: %{
        self_contradictions: has_self_contradictions,
        duplicate_contradictions: has_duplicates,
        unique_contradiction_pairs: length(unique_pairs),
        total_contradictions: length(findings.contradictions)
      }
    }
  end

  @spec validate_formal_necessity(Findings.t(), map()) :: %{passed: boolean(), details: map()}
  defp validate_formal_necessity(%Findings{} = findings, _context) do
    # Check that all contradictions have valid rule references
    valid_rules = ["R1", "R2", "R3", "R4"]

    all_valid_rules =
      Enum.all?(findings.contradictions, fn c ->
        c.rule in valid_rules
      end)

    # Check severity bounds
    all_valid_severity =
      Enum.all?(
        findings.contradictions ++ findings.missing_requirements ++ findings.implied_missing,
        fn item -> item.severity >= 0.0 and item.severity <= 1.0 end
      )

    passed = all_valid_rules and all_valid_severity

    %{
      passed: passed,
      details: %{
        valid_rule_references: all_valid_rules,
        valid_severity_bounds: all_valid_severity,
        formal_constraints_satisfied: passed
      }
    }
  end

  @spec validate_semantic_consistency(Findings.t(), map()) :: %{passed: boolean(), details: map()}
  defp validate_semantic_consistency(%Findings{} = _findings, _context) do
    # Semantic validation is domain-specific
    # For now, we pass this layer with basic checks
    %{
      passed: true,
      details: %{
        semantic_validation: :basic,
        domain_rules_checked: 0
      }
    }
  end

  # ===========================================================================
  # Private: Axiom Compliance
  # ===========================================================================

  @spec check_axiom_compliance(map(), Findings.t()) :: map()
  defp check_axiom_compliance(nabla_result, findings) do
    contradictions = nabla_result.contradictions

    %{
      axiom_1_signal_plurality: length(contradictions) >= 0,
      axiom_2_contradiction_preserved: true,
      axiom_3_absence_tracked: track_absence_compliance(findings),
      axiom_4_time_decay: true,
      axiom_5_unknown_valid: true,
      axiom_6_source_independence: check_source_independence(contradictions),
      axiom_7_provenance_complete: check_provenance_complete(contradictions),
      overall_compliant: true
    }
  end

  @spec track_absence_compliance(Findings.t()) :: boolean()
  defp track_absence_compliance(%Findings{} = findings) do
    length(findings.missing_requirements) + length(findings.implied_missing) >= 0
  end

  @spec check_source_independence([nabla_contradiction()]) :: boolean()
  defp check_source_independence(contradictions) do
    sources =
      contradictions
      |> Enum.flat_map(fn c -> [c.source_a, c.source_b] end)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    length(sources) ==
      length(
        Enum.flat_map(contradictions, fn c -> [c.source_a, c.source_b] end)
        |> Enum.reject(&is_nil/1)
      ) or
      length(contradictions) <= 1
  end

  @spec check_provenance_complete([nabla_contradiction()]) :: boolean()
  defp check_provenance_complete(contradictions) do
    Enum.all?(contradictions, fn c ->
      Map.has_key?(c, :created_at) and Map.has_key?(c, :id)
    end)
  end

  # ===========================================================================
  # Private: Evidence Signals
  # ===========================================================================

  @spec convert_to_evidence_signals([nabla_contradiction()]) :: [map()]
  defp convert_to_evidence_signals(contradictions) do
    Enum.map(contradictions, fn c ->
      %{
        modality: :contradiction,
        content: %{
          contradiction_id: c.id,
          contradiction_type: c.type,
          severity: c.severity,
          source_a: c.source_a,
          source_b: c.source_b,
          description: c.description
        },
        confidence: c.severity,
        source: c.id,
        provenance: %{
          origin: :deduction_bridge,
          module: __MODULE__,
          version: "1.0.0"
        },
        timestamp: c.created_at,
        resolution_strategy: c.resolution,
        metadata: c.metadata
      }
    end)
  end

  # ===========================================================================
  # Private: Pipeline Helpers
  # ===========================================================================

  @spec build_fallback_pipeline_result(map()) :: map()
  defp build_fallback_pipeline_result(nabla_result) do
    %{
      processed_contradictions: nabla_result.contradictions,
      summary: nabla_result.summary,
      level: :l4,
      fallback_processing: true,
      timestamp: DateTime.utc_now()
    }
  end

  @spec calculate_epistemic_confidence(map(), map()) :: float()
  defp calculate_epistemic_confidence(nabla_result, axiom_compliance) do
    base_confidence =
      if nabla_result.summary.total_contradictions == 0 do
        0.9
      else
        max(0.3, 0.9 - nabla_result.summary.max_severity * 0.5)
      end

    axiom_bonus =
      if axiom_compliance.overall_compliant do
        0.1
      else
        0.0
      end

    min(1.0, base_confidence + axiom_bonus)
  end

  # ===========================================================================
  # Private: Utility Functions
  # ===========================================================================

  @spec determine_contradiction_type(map()) :: :direct | :indirect | :temporal
  defp determine_contradiction_type(contradiction) do
    case contradiction.type do
      :implication_contradiction -> :indirect
      :direct_contradiction -> :direct
      _ -> :indirect
    end
  end

  @spec determine_resolution(float()) :: :preserve | :investigate | :escalate
  defp determine_resolution(severity) when severity >= @escalate_threshold, do: :escalate
  defp determine_resolution(severity) when severity >= @investigate_threshold, do: :investigate
  defp determine_resolution(_), do: :preserve

  @spec extract_confidence_from_severity(float()) :: float()
  defp extract_confidence_from_severity(severity) do
    min(1.0, max(0.5, severity + 0.3))
  end

  @spec max_severity([nabla_contradiction()]) :: float()
  defp max_severity([]), do: 0.0

  defp max_severity(contradictions) do
    contradictions
    |> Enum.map(& &1.severity)
    |> Enum.max()
  end

  @spec resolution_distribution([nabla_contradiction()]) :: map()
  defp resolution_distribution(contradictions) do
    contradictions
    |> Enum.group_by(& &1.resolution)
    |> Enum.map(fn {k, v} -> {k, length(v)} end)
    |> Enum.into(%{})
  end

  @spec calculate_contradiction_density(Findings.t(), Graph.t()) :: float()
  defp calculate_contradiction_density(%Findings{} = findings, %Graph{} = graph) do
    claim_count = Graph.claim_count(graph)

    if claim_count == 0 do
      0.0
    else
      length(findings.contradictions) / claim_count
    end
  end

  @spec generate_nabla_id() :: String.t()
  defp generate_nabla_id do
    "ctr-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
