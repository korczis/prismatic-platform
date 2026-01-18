defmodule Prismatic.Epistemic.SelfDeep.Pipeline do
  @moduledoc """
  SELF-EPISTEMIC LAB PIPELINE
  ===========================

  End-to-end pipeline for Self-Deep Digital Footprint Analysis using the
  Trinity Bridge (KUZU, PROLOG, LEAN) architecture.

  ## Pipeline Stages

  ```
  Digital Footprint Data
       ↓
  [STAGE 1] KUZU Layer - Evidence Graph
       ↓ Observable artifacts, metadata, weak signals
  [STAGE 2] PROLOG Layer - Hypothesis Generation
       ↓ Perception, reputation, role hypotheses
  [STAGE 3] LEAN Layer - Invariant Enforcement
       ↓ Validated hypotheses only
  [STAGE 4] Report Synthesis
       ↓
  Self-Epistemic Report (Hypotheses + Counterfactuals)
  ```

  ## Key Principles

  1. **Strict Epistemic Boundaries**: Each layer enforces its epistemic scope
  2. **All Outputs Are Hypotheses**: No assertions without counterfactuals
  3. **Confidence Ranges**: Never point estimates
  4. **Multi-Observer Simulation**: Multiple perspectives on same evidence
  5. **Full Provenance**: Complete trace from evidence to hypothesis

  ## Usage

      alias Prismatic.Epistemic.SelfDeep.Pipeline

      # Run full pipeline
      {:ok, report} = Pipeline.analyze_digital_footprint(subject_data, opts)

      # Run specific stage
      {:ok, evidence} = Pipeline.extract_evidence(raw_data)
      {:ok, hypotheses} = Pipeline.generate_hypotheses(evidence)
      {:ok, validated} = Pipeline.validate_hypotheses(hypotheses, evidence)
  """

  alias Prismatic.Epistemic.SelfDeep.{
    KuzuLayer,
    PrologLayer,
    LeanLayer,
    Types
  }

  alias Types.{
    ContentArtifact,
    WeakSignal,
    ObserverModel,
    EpistemicInvariant
  }

  require Logger

  @type pipeline_options :: [
          observer_types: [Types.observer_model()],
          max_hypotheses_per_observer: pos_integer(),
          confidence_threshold: float(),
          include_counterfactuals: boolean(),
          enable_lean4_verification: boolean()
        ]

  @type pipeline_result :: %{
          valid: boolean(),
          evidence_graph: map(),
          hypotheses: [map()],
          validated_hypotheses: [map()],
          violations: [map()],
          report: map(),
          metadata: map()
        }

  @default_options [
    observer_types: [:recruiter, :investor, :journalist, :regulator, :general_public],
    max_hypotheses_per_observer: 10,
    confidence_threshold: 0.3,
    include_counterfactuals: true,
    enable_lean4_verification: false
  ]

  # ===========================================================================
  # PUBLIC API - FULL PIPELINE
  # ===========================================================================

  @doc """
  Executes the full Self-Deep Digital Footprint Analysis pipeline.

  ## Parameters

  - `subject_data` - Raw digital footprint data containing:
    - `:artifacts` - List of digital content items
    - `:platform_data` - Platform-specific data (LinkedIn, Twitter, etc.)
    - `:metadata` - Additional metadata
  - `opts` - Pipeline options (see type spec)

  ## Returns

  Complete pipeline result including:
  - Evidence graph from KUZU layer
  - Generated hypotheses from PROLOG layer
  - Validated hypotheses from LEAN layer
  - Final epistemic report

  ## Examples

      subject_data = %{
        artifacts: [
          %{platform: :linkedin, content_type: :profile, raw_content: %{title: "CEO"}},
          %{platform: :twitter, content_type: :post, raw_content: %{text: "Excited about AI"}}
        ],
        metadata: %{subject_id: "person_123"}
      }

      {:ok, report} = Pipeline.analyze_digital_footprint(subject_data)
  """
  @spec analyze_digital_footprint(map(), keyword()) :: {:ok, pipeline_result()} | {:error, term()}
  def analyze_digital_footprint(subject_data, opts \\ []) do
    opts = Keyword.merge(@default_options, opts)
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting Self-Deep analysis pipeline")

    with {:ok, evidence_graph} <- stage_1_extract_evidence(subject_data),
         {:ok, hypotheses} <- stage_2_generate_hypotheses(evidence_graph, opts),
         {:ok, validation_result} <- stage_3_validate_hypotheses(hypotheses, evidence_graph),
         {:ok, report} <- stage_4_synthesize_report(evidence_graph, validation_result, opts) do
      execution_time = System.monotonic_time(:millisecond) - start_time

      result = %{
        valid: validation_result.valid,
        evidence_graph: evidence_graph,
        hypotheses: hypotheses,
        validated_hypotheses: validation_result.validated,
        violations: validation_result.violations,
        report: report,
        metadata: %{
          execution_time_ms: execution_time,
          options: opts,
          timestamp: DateTime.utc_now(),
          version: "1.0.0"
        }
      }

      Logger.info("Self-Deep analysis completed in #{execution_time}ms")
      {:ok, result}
    else
      {:error, stage, reason} ->
        Logger.error("Pipeline failed at #{stage}: #{inspect(reason)}")
        {:error, {stage, reason}}

      {:error, reason} ->
        Logger.error("Pipeline failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ===========================================================================
  # PUBLIC API - INDIVIDUAL STAGES
  # ===========================================================================

  @doc """
  Stage 1: Extract evidence from raw digital footprint data.

  Processes raw data into observable artifacts, metadata, and weak signals.
  All outputs are pure OBSERVATION - no interpretation.
  """
  @spec extract_evidence(map()) :: {:ok, map()} | {:error, term()}
  def extract_evidence(subject_data) do
    stage_1_extract_evidence(subject_data)
  end

  @doc """
  Stage 2: Generate hypotheses from evidence graph.

  Uses PROLOG layer to generate perception, reputation, and role hypotheses
  from multiple observer perspectives.
  """
  @spec generate_hypotheses(map(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def generate_hypotheses(evidence_graph, opts \\ []) do
    opts = Keyword.merge(@default_options, opts)
    stage_2_generate_hypotheses(evidence_graph, opts)
  end

  @doc """
  Stage 3: Validate hypotheses against epistemic invariants.

  Uses LEAN layer to enforce all epistemic invariants and filter
  out hypotheses that violate constraints.
  """
  @spec validate_hypotheses([map()], map()) :: {:ok, map()} | {:error, term()}
  def validate_hypotheses(hypotheses, evidence_graph) do
    stage_3_validate_hypotheses(hypotheses, evidence_graph)
  end

  @doc """
  Stage 4: Synthesize final report from validated hypotheses.

  Creates structured report with hypotheses, counterfactuals, and
  confidence assessments.
  """
  @spec synthesize_report(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def synthesize_report(evidence_graph, validation_result, opts \\ []) do
    opts = Keyword.merge(@default_options, opts)
    stage_4_synthesize_report(evidence_graph, validation_result, opts)
  end

  # ===========================================================================
  # PUBLIC API - INCREMENTAL ANALYSIS
  # ===========================================================================

  @doc """
  Adds new evidence to existing analysis and updates hypotheses.

  Useful for streaming or incremental analysis where new data arrives over time.
  """
  @spec add_evidence(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def add_evidence(existing_result, new_data, opts \\ []) do
    opts = Keyword.merge(@default_options, opts)

    # Extract evidence from new data
    with {:ok, new_evidence} <- stage_1_extract_evidence(new_data) do
      # Merge with existing evidence
      merged_evidence = merge_evidence_graphs(existing_result.evidence_graph, new_evidence)

      # Re-run hypothesis generation and validation
      with {:ok, hypotheses} <- stage_2_generate_hypotheses(merged_evidence, opts),
           {:ok, validation_result} <- stage_3_validate_hypotheses(hypotheses, merged_evidence),
           {:ok, report} <- stage_4_synthesize_report(merged_evidence, validation_result, opts) do
        {:ok,
         %{
           existing_result
           | evidence_graph: merged_evidence,
             hypotheses: hypotheses,
             validated_hypotheses: validation_result.validated,
             violations: validation_result.violations,
             report: report,
             metadata: Map.put(existing_result.metadata, :last_updated, DateTime.utc_now())
         }}
      end
    end
  end

  @doc """
  Simulates how a specific observer type would perceive the subject.

  Useful for targeted analysis of reputation in specific contexts.
  """
  @spec simulate_observer_perception(map(), Types.observer_model()) ::
          {:ok, map()} | {:error, term()}
  def simulate_observer_perception(evidence_graph, observer_type) do
    observer_model = ObserverModel.get(observer_type)

    with {:ok, kb} <- PrologLayer.init_knowledge_base(),
         :ok <- PrologLayer.load_evidence(kb, evidence_graph.artifacts, evidence_graph.signals),
         {:ok, perception_hypotheses} <-
           PrologLayer.generate_perception_hypotheses(kb, observer_type),
         {:ok, risk_assessment} <- PrologLayer.assess_misinterpretation_risk(kb) do
      {:ok,
       %{
         observer_type: observer_type,
         observer_model: observer_model,
         perception_hypotheses: perception_hypotheses,
         risk_assessment: risk_assessment,
         attention_focus: observer_model.attention_focus,
         red_flags_detected: detect_red_flags(evidence_graph, observer_model),
         positive_signals_detected: detect_positive_signals(evidence_graph, observer_model)
       }}
    end
  end

  # ===========================================================================
  # PRIVATE - STAGE 1: EVIDENCE EXTRACTION
  # ===========================================================================

  defp stage_1_extract_evidence(subject_data) do
    Logger.debug("Stage 1: Extracting evidence from digital footprint")

    try do
      artifacts = Map.get(subject_data, :artifacts, [])
      platform_data = Map.get(subject_data, :platform_data, %{})

      # Process raw artifacts into ContentArtifact structs
      processed_artifacts =
        process_raw_artifacts(artifacts ++ extract_platform_artifacts(platform_data))

      # Store artifacts in KUZU
      artifact_ids =
        Enum.reduce(processed_artifacts, [], fn artifact, acc ->
          case KuzuLayer.store_artifact(artifact) do
            {:ok, id} -> [id | acc]
            {:error, _} -> acc
          end
        end)

      # Extract metadata from artifacts
      metadata = extract_metadata_from_artifacts(processed_artifacts)

      # Detect weak signals
      signals = detect_weak_signals(processed_artifacts)

      # Store signals in KUZU
      Enum.each(signals, &KuzuLayer.store_signal/1)

      evidence_graph = %{
        artifacts: processed_artifacts,
        artifact_ids: artifact_ids,
        metadata: metadata,
        signals: signals,
        stats: %{
          artifact_count: Enum.count(processed_artifacts),
          metadata_count: Enum.count(metadata),
          signal_count: Enum.count(signals)
        }
      }

      {:ok, evidence_graph}
    rescue
      error ->
        Logger.error("Stage 1 failed: #{Exception.message(error)}")
        {:error, :stage_1_evidence_extraction, Exception.message(error)}
    end
  end

  defp process_raw_artifacts(raw_artifacts) do
    Enum.map(raw_artifacts, fn raw ->
      case ContentArtifact.new(%{
             platform: Map.get(raw, :platform, :other),
             content_type: Map.get(raw, :content_type, :other),
             raw_content: Map.get(raw, :raw_content, %{}),
             url: Map.get(raw, :url),
             observed_at: Map.get(raw, :observed_at, DateTime.utc_now()),
             observer_agent: Map.get(raw, :observer_agent),
             metadata: Map.get(raw, :metadata, %{})
           }) do
        {:ok, artifact} -> artifact
        {:error, _} -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_platform_artifacts(platform_data) when is_map(platform_data) do
    Enum.flat_map(platform_data, fn {platform, data} ->
      case data do
        %{posts: posts} ->
          Enum.map(posts, fn post ->
            %{platform: platform, content_type: :post, raw_content: post}
          end)

        %{profile: profile} ->
          [%{platform: platform, content_type: :profile, raw_content: profile}]

        _ when is_list(data) ->
          Enum.map(data, fn item ->
            %{platform: platform, content_type: :other, raw_content: item}
          end)

        _ ->
          []
      end
    end)
  end

  defp extract_metadata_from_artifacts(artifacts) do
    Enum.flat_map(artifacts, fn artifact ->
      base_metadata = [
        %{
          artifact_id: artifact.id,
          attribute_type: :platform,
          attribute_key: "platform",
          attribute_value: artifact.platform
        },
        %{
          artifact_id: artifact.id,
          attribute_type: :timestamp,
          attribute_key: "observed_at",
          attribute_value: artifact.observed_at
        }
      ]

      # Extract additional metadata from raw_content
      content_metadata =
        case artifact.raw_content do
          %{} = content ->
            Enum.map(content, fn {key, value} ->
              %{
                artifact_id: artifact.id,
                attribute_type: :platform_specific,
                attribute_key: to_string(key),
                attribute_value: value
              }
            end)

          _ ->
            []
        end

      base_metadata ++ content_metadata
    end)
  end

  defp detect_weak_signals(artifacts) do
    signals = []

    # Detect frequency patterns
    signals = signals ++ detect_frequency_patterns(artifacts)

    # Detect temporal patterns
    signals = signals ++ detect_temporal_patterns(artifacts)

    # Detect content similarities
    signals = signals ++ detect_content_similarities(artifacts)

    # Detect absence patterns
    signals = signals ++ detect_absence_patterns(artifacts)

    signals
  end

  defp detect_frequency_patterns(artifacts) do
    # Group by platform and count
    platform_counts =
      Enum.reduce(artifacts, %{}, fn artifact, acc ->
        Map.update(acc, artifact.platform, 1, &(&1 + 1))
      end)

    # Detect imbalanced presence
    total = Enum.sum(Map.values(platform_counts))

    Enum.flat_map(platform_counts, fn {platform, count} ->
      ratio = count / max(total, 1)

      cond do
        ratio > 0.7 ->
          [
            create_weak_signal(
              :frequency_pattern,
              %{
                pattern: "dominant_platform",
                platform: platform,
                ratio: ratio
              },
              Enum.filter(artifacts, &(&1.platform == platform)) |> Enum.map(& &1.id)
            )
          ]

        ratio < 0.1 and count > 0 ->
          [
            create_weak_signal(
              :frequency_pattern,
              %{
                pattern: "minimal_platform_presence",
                platform: platform,
                ratio: ratio
              },
              Enum.filter(artifacts, &(&1.platform == platform)) |> Enum.map(& &1.id)
            )
          ]

        true ->
          []
      end
    end)
  end

  defp detect_temporal_patterns(artifacts) do
    # Sort by observed_at
    sorted = Enum.sort_by(artifacts, & &1.observed_at, DateTime)

    # Detect gaps
    gaps = detect_activity_gaps(sorted)

    # Detect bursts
    bursts = detect_activity_bursts(sorted)

    gaps ++ bursts
  end

  defp detect_activity_gaps(sorted_artifacts) do
    sorted_artifacts
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.flat_map(fn [a1, a2] ->
      diff_days = DateTime.diff(a2.observed_at, a1.observed_at, :day)

      if diff_days > 90 do
        [
          create_weak_signal(
            :temporal_pattern,
            %{
              pattern: "activity_gap",
              gap_days: diff_days,
              start_date: a1.observed_at,
              end_date: a2.observed_at
            },
            [a1.id, a2.id]
          )
        ]
      else
        []
      end
    end)
  end

  defp detect_activity_bursts(sorted_artifacts) do
    # Group by day
    by_day =
      Enum.group_by(sorted_artifacts, fn a ->
        DateTime.to_date(a.observed_at)
      end)

    Enum.flat_map(by_day, fn {date, artifacts} ->
      artifact_count = Enum.count(artifacts)

      if artifact_count > 10 do
        [
          create_weak_signal(
            :temporal_pattern,
            %{
              pattern: "activity_burst",
              date: date,
              count: artifact_count
            },
            Enum.map(artifacts, & &1.id)
          )
        ]
      else
        []
      end
    end)
  end

  defp detect_content_similarities(_artifacts) do
    # Simplified: would use embedding similarity in production
    []
  end

  defp detect_absence_patterns(artifacts) do
    # Detect notable absences
    present_platforms = MapSet.new(Enum.map(artifacts, & &1.platform))

    expected_professional = MapSet.new([:linkedin, :website])
    expected_social = MapSet.new([:twitter, :facebook, :instagram])

    signals = []

    # Check professional platform absence
    signals =
      if MapSet.disjoint?(present_platforms, expected_professional) do
        [
          create_weak_signal(
            :absence_pattern,
            %{
              pattern: "no_professional_presence",
              expected: MapSet.to_list(expected_professional),
              present: MapSet.to_list(present_platforms)
            },
            Enum.map(artifacts, & &1.id)
          )
          | signals
        ]
      else
        signals
      end

    # Check social platform absence
    signals =
      if MapSet.disjoint?(present_platforms, expected_social) do
        [
          create_weak_signal(
            :absence_pattern,
            %{
              pattern: "no_social_presence",
              expected: MapSet.to_list(expected_social),
              present: MapSet.to_list(present_platforms)
            },
            Enum.map(artifacts, & &1.id)
          )
          | signals
        ]
      else
        signals
      end

    signals
  end

  defp create_weak_signal(signal_type, pattern, source_ids) do
    case WeakSignal.new(%{
           source_artifact_ids: source_ids,
           signal_type: signal_type,
           signal_pattern: pattern,
           signal_strength: determine_signal_strength(pattern),
           potential_meanings: generate_potential_meanings(signal_type, pattern)
         }) do
      {:ok, signal} -> signal
      {:error, _} -> nil
    end
  end

  defp determine_signal_strength(pattern) do
    case Map.get(pattern, :pattern) do
      "dominant_platform" -> :moderate
      "activity_gap" -> :weak
      "activity_burst" -> :moderate
      "no_professional_presence" -> :strong
      "no_social_presence" -> :moderate
      _ -> :weak
    end
  end

  defp generate_potential_meanings(signal_type, pattern) do
    case {signal_type, Map.get(pattern, :pattern)} do
      {:frequency_pattern, "dominant_platform"} ->
        [
          "Primary communication channel",
          "Platform preference",
          "Industry standard",
          "Privacy conscious on other platforms"
        ]

      {:temporal_pattern, "activity_gap"} ->
        [
          "Career transition",
          "Personal circumstances",
          "Platform change",
          "Privacy adjustment",
          "Data not captured"
        ]

      {:temporal_pattern, "activity_burst"} ->
        ["Product launch", "News event", "Marketing campaign", "Unusual activity", "Bot behavior"]

      {:absence_pattern, "no_professional_presence"} ->
        [
          "Privacy conscious",
          "Career transition",
          "Industry norm",
          "Alternative professional channels",
          "Early career"
        ]

      {:absence_pattern, "no_social_presence"} ->
        [
          "Privacy conscious",
          "Professional focus",
          "Age demographic",
          "Platform preference",
          "Pseudonymous activity"
        ]

      _ ->
        ["Requires further investigation"]
    end
  end

  # ===========================================================================
  # PRIVATE - STAGE 2: HYPOTHESIS GENERATION
  # ===========================================================================

  defp stage_2_generate_hypotheses(evidence_graph, opts) do
    Logger.debug("Stage 2: Generating hypotheses from evidence")

    observer_types = Keyword.get(opts, :observer_types, [:general_public])
    max_hypotheses = Keyword.get(opts, :max_hypotheses_per_observer, 10)

    try do
      with {:ok, kb} <- PrologLayer.init_knowledge_base(),
           :ok <- PrologLayer.load_evidence(kb, evidence_graph.artifacts, evidence_graph.signals) do
        # Generate hypotheses for each observer type
        all_hypotheses =
          Enum.flat_map(observer_types, fn observer_type ->
            generate_observer_hypotheses(kb, observer_type, max_hypotheses)
          end)

        # Build multi-observer results for conflict detection
        multi_observer_results = %{
          perceptions:
            observer_types
            |> Enum.map(fn observer_type ->
              {observer_type, generate_observer_hypotheses(kb, observer_type, max_hypotheses)}
            end)
            |> Map.new()
        }

        # Add cross-observer analysis
        conflicts = PrologLayer.find_perception_conflicts(multi_observer_results)

        # Generate reputation hypotheses
        reputation_hypotheses = generate_reputation_hypotheses(kb, evidence_graph)

        # Generate role hypotheses
        role_hypotheses = generate_role_hypotheses(kb, evidence_graph)

        hypotheses = %{
          perception: all_hypotheses,
          reputation: reputation_hypotheses,
          role: role_hypotheses,
          conflicts: conflicts,
          stats: %{
            perception_count: Enum.count(all_hypotheses),
            reputation_count: Enum.count(reputation_hypotheses),
            role_count: Enum.count(role_hypotheses),
            conflict_count: Enum.count(conflicts)
          }
        }

        {:ok, hypotheses}
      end
    rescue
      error ->
        Logger.error("Stage 2 failed: #{Exception.message(error)}")
        {:error, :stage_2_hypothesis_generation, Exception.message(error)}
    end
  end

  defp generate_observer_hypotheses(kb, observer_type, max_hypotheses) do
    {:ok, hypotheses} = PrologLayer.generate_perception_hypotheses(kb, observer_type)
    Enum.take(hypotheses, max_hypotheses)
  end

  defp generate_reputation_hypotheses(kb, _evidence_graph) do
    # Generate for professional domain
    domains = [:professional, :social, :technical]

    Enum.flat_map(domains, fn domain ->
      {:ok, hypotheses} = PrologLayer.generate_reputation_hypotheses(kb, domain)
      hypotheses
    end)
  end

  defp generate_role_hypotheses(kb, _evidence_graph) do
    # Infer roles from evidence patterns
    {:ok, hypotheses} = PrologLayer.generate_role_hypotheses(kb)
    hypotheses
  end

  # ===========================================================================
  # PRIVATE - STAGE 3: HYPOTHESIS VALIDATION
  # ===========================================================================

  defp stage_3_validate_hypotheses(hypotheses, evidence_graph) do
    Logger.debug("Stage 3: Validating hypotheses against invariants")

    try do
      # Flatten all hypotheses
      all_hypotheses = flatten_hypotheses(hypotheses)

      # Add artifacts to graph for validation
      graph_with_hypotheses = Map.put(evidence_graph, :hypotheses, all_hypotheses)

      # Validate entire graph
      {:ok, validation_report} = LeanLayer.validate_evidence_graph(graph_with_hypotheses)

      # Separate validated from rejected hypotheses
      {validated, rejected} = partition_hypotheses(all_hypotheses, validation_report.violations)

      result = %{
        valid: validation_report.valid,
        validated: validated,
        rejected: rejected,
        violations: validation_report.violations,
        statistics: validation_report.statistics,
        recommendations: validation_report.recommendations
      }

      {:ok, result}
    rescue
      error ->
        Logger.error("Stage 3 failed: #{Exception.message(error)}")
        {:error, :stage_3_validation, Exception.message(error)}
    end
  end

  defp flatten_hypotheses(hypotheses) when is_map(hypotheses) do
    perception = Map.get(hypotheses, :perception, [])
    reputation = Map.get(hypotheses, :reputation, [])
    role = Map.get(hypotheses, :role, [])

    perception ++ reputation ++ role
  end

  defp flatten_hypotheses(hypotheses) when is_list(hypotheses), do: hypotheses

  defp partition_hypotheses(hypotheses, violations) do
    violated_ids = MapSet.new(Enum.map(violations, & &1.node_id))

    Enum.split_with(hypotheses, fn h ->
      not MapSet.member?(violated_ids, Map.get(h, :id))
    end)
  end

  # ===========================================================================
  # PRIVATE - STAGE 4: REPORT SYNTHESIS
  # ===========================================================================

  defp stage_4_synthesize_report(evidence_graph, validation_result, opts) do
    Logger.debug("Stage 4: Synthesizing epistemic report")

    include_counterfactuals = Keyword.get(opts, :include_counterfactuals, true)

    try do
      report = %{
        summary: generate_summary(evidence_graph, validation_result),
        evidence_overview: summarize_evidence(evidence_graph),
        hypotheses: %{
          perception: format_perception_hypotheses(validation_result.validated),
          reputation: format_reputation_hypotheses(validation_result.validated),
          role: format_role_hypotheses(validation_result.validated)
        },
        counterfactuals:
          if(include_counterfactuals,
            do: extract_counterfactuals(validation_result.validated),
            else: nil
          ),
        confidence_summary: generate_confidence_summary(validation_result.validated),
        observer_perspectives: generate_observer_perspectives(validation_result.validated),
        weak_signals: format_weak_signals(evidence_graph.signals),
        validation_summary: %{
          total_hypotheses_generated:
            Enum.count(validation_result.validated) + Enum.count(validation_result.rejected),
          hypotheses_validated: Enum.count(validation_result.validated),
          hypotheses_rejected: Enum.count(validation_result.rejected),
          critical_violations:
            Enum.count(validation_result.violations, &(&1.severity == :critical)),
          recommendations: validation_result.recommendations
        },
        epistemic_warnings: generate_epistemic_warnings(validation_result),
        metadata: %{
          generated_at: DateTime.utc_now(),
          invariants_applied: Enum.map(EpistemicInvariant.core_invariants(), & &1.name),
          version: "1.0.0"
        }
      }

      {:ok, report}
    rescue
      error ->
        Logger.error("Stage 4 failed: #{Exception.message(error)}")
        {:error, :stage_4_report_synthesis, Exception.message(error)}
    end
  end

  defp generate_summary(evidence_graph, validation_result) do
    artifact_count = Enum.count(Map.get(evidence_graph, :artifacts, []))
    signal_count = Enum.count(Map.get(evidence_graph, :signals, []))
    hypothesis_count = Enum.count(validation_result.validated)

    """
    Self-Deep Epistemic Analysis Report
    ===================================

    Evidence Base: #{artifact_count} artifacts, #{signal_count} weak signals
    Validated Hypotheses: #{hypothesis_count}

    IMPORTANT: All statements in this report are HYPOTHESES based on observable
    digital footprint evidence. They represent how external observers MIGHT
    perceive the subject, NOT factual assertions about the subject.

    Each hypothesis includes:
    - Confidence RANGE (not point estimate)
    - Counterfactual conditions (what would change this perception)
    - Observer perspective context
    """
  end

  defp summarize_evidence(evidence_graph) do
    artifacts = Map.get(evidence_graph, :artifacts, [])
    signals = Map.get(evidence_graph, :signals, [])

    %{
      platforms_present: artifacts |> Enum.map(& &1.platform) |> Enum.uniq(),
      content_types: artifacts |> Enum.map(& &1.content_type) |> Enum.frequencies(),
      signal_types: signals |> Enum.map(& &1.signal_type) |> Enum.frequencies(),
      temporal_range: calculate_temporal_range(artifacts)
    }
  end

  defp calculate_temporal_range(artifacts) do
    timestamps = Enum.map(artifacts, & &1.observed_at) |> Enum.reject(&is_nil/1)

    if Enum.empty?(timestamps) do
      %{earliest: nil, latest: nil}
    else
      %{
        earliest: Enum.min(timestamps, DateTime),
        latest: Enum.max(timestamps, DateTime)
      }
    end
  end

  defp format_perception_hypotheses(hypotheses) do
    hypotheses
    |> Enum.filter(&is_perception_hypothesis?/1)
    |> Enum.map(&format_hypothesis/1)
  end

  defp format_reputation_hypotheses(hypotheses) do
    hypotheses
    |> Enum.filter(&is_reputation_hypothesis?/1)
    |> Enum.map(&format_hypothesis/1)
  end

  defp format_role_hypotheses(hypotheses) do
    hypotheses
    |> Enum.filter(&is_role_hypothesis?/1)
    |> Enum.map(&format_hypothesis/1)
  end

  defp is_perception_hypothesis?(h), do: Map.get(h, :observer_model) != nil
  defp is_reputation_hypothesis?(h), do: Map.get(h, :domain) != nil
  defp is_role_hypothesis?(h), do: Map.get(h, :role_type) != nil

  defp format_hypothesis(hypothesis) do
    %{
      id: Map.get(hypothesis, :id),
      type: determine_hypothesis_type(hypothesis),
      confidence_range: Map.get(hypothesis, :confidence_range),
      key_attributes: get_key_attributes(hypothesis),
      counterfactual_conditions: Map.get(hypothesis, :counterfactual_conditions, []),
      evidence_count: Enum.count(Map.get(hypothesis, :evidence_ids, []))
    }
  end

  defp determine_hypothesis_type(h) do
    cond do
      is_perception_hypothesis?(h) -> :perception
      is_reputation_hypothesis?(h) -> :reputation
      is_role_hypothesis?(h) -> :role
      true -> :unknown
    end
  end

  defp get_key_attributes(hypothesis) do
    cond do
      Map.has_key?(hypothesis, :perceived_attributes) -> hypothesis.perceived_attributes
      Map.has_key?(hypothesis, :reputation_dimensions) -> hypothesis.reputation_dimensions
      Map.has_key?(hypothesis, :role_attributes) -> hypothesis.role_attributes
      true -> %{}
    end
  end

  defp extract_counterfactuals(hypotheses) do
    Enum.flat_map(hypotheses, fn h ->
      conditions = Map.get(h, :counterfactual_conditions, [])

      Enum.map(conditions, fn condition ->
        %{
          hypothesis_id: Map.get(h, :id),
          condition: condition
        }
      end)
    end)
  end

  defp generate_confidence_summary(hypotheses) do
    if Enum.empty?(hypotheses) do
      %{average: 0.0, range: {0.0, 0.0}, distribution: %{}}
    else
      ranges = Enum.map(hypotheses, &Map.get(&1, :confidence_range, {0.5, 0.5}))
      lows = Enum.map(ranges, fn {low, _} -> low end)
      highs = Enum.map(ranges, fn {_, high} -> high end)

      count = Enum.count(lows)

      %{
        average_low: Enum.sum(lows) / count,
        average_high: Enum.sum(highs) / count,
        min_confidence: Enum.min(lows),
        max_confidence: Enum.max(highs),
        distribution: %{
          high: Enum.count(ranges, fn {low, _} -> low > 0.7 end),
          medium: Enum.count(ranges, fn {low, high} -> low <= 0.7 and high >= 0.3 end),
          low: Enum.count(ranges, fn {_, high} -> high < 0.3 end)
        }
      }
    end
  end

  defp generate_observer_perspectives(hypotheses) do
    hypotheses
    |> Enum.filter(&is_perception_hypothesis?/1)
    |> Enum.group_by(&Map.get(&1, :observer_model))
    |> Enum.map(fn {observer, hyps} ->
      %{
        observer_type: observer,
        hypothesis_count: Enum.count(hyps),
        key_perceptions:
          Enum.flat_map(hyps, &Map.get(&1, :perceived_attributes, []))
          |> Enum.frequencies()
          |> Enum.sort_by(fn {_, count} -> -count end)
          |> Enum.take(5)
      }
    end)
  end

  defp format_weak_signals(signals) do
    Enum.map(signals, fn signal ->
      %{
        id: signal.id,
        type: signal.signal_type,
        strength: signal.signal_strength,
        pattern: signal.signal_pattern,
        potential_meanings: signal.potential_meanings,
        requires_interpretation: true
      }
    end)
  end

  defp generate_epistemic_warnings(validation_result) do
    warnings = []

    # Warn about critical violations
    warnings =
      if Enum.any?(validation_result.violations, &(&1.severity == :critical)) do
        ["CRITICAL: Some hypotheses violated epistemic invariants and were rejected" | warnings]
      else
        warnings
      end

    # Warn about low confidence
    low_confidence =
      Enum.filter(validation_result.validated, fn h ->
        {_, high} = Map.get(h, :confidence_range, {0.5, 0.5})
        high < 0.5
      end)

    low_confidence_count = Enum.count(low_confidence)

    warnings =
      if low_confidence_count > 0 do
        ["WARNING: #{low_confidence_count} hypotheses have low confidence ranges" | warnings]
      else
        warnings
      end

    # Warn about missing counterfactuals
    missing_counterfactuals =
      Enum.filter(validation_result.validated, fn h ->
        conditions = Map.get(h, :counterfactual_conditions, [])
        Enum.empty?(conditions)
      end)

    missing_count = Enum.count(missing_counterfactuals)

    warnings =
      if missing_count > 0 do
        ["WARNING: #{missing_count} hypotheses lack counterfactual conditions" | warnings]
      else
        warnings
      end

    warnings
  end

  # ===========================================================================
  # PRIVATE - HELPER FUNCTIONS
  # ===========================================================================

  defp merge_evidence_graphs(existing, new) do
    %{
      artifacts: Map.get(existing, :artifacts, []) ++ Map.get(new, :artifacts, []),
      artifact_ids: Map.get(existing, :artifact_ids, []) ++ Map.get(new, :artifact_ids, []),
      metadata: Map.get(existing, :metadata, []) ++ Map.get(new, :metadata, []),
      signals: Map.get(existing, :signals, []) ++ Map.get(new, :signals, []),
      stats: %{
        artifact_count:
          Enum.count(Map.get(existing, :artifacts, [])) + Enum.count(Map.get(new, :artifacts, [])),
        metadata_count:
          Enum.count(Map.get(existing, :metadata, [])) + Enum.count(Map.get(new, :metadata, [])),
        signal_count:
          Enum.count(Map.get(existing, :signals, [])) + Enum.count(Map.get(new, :signals, []))
      }
    }
  end

  defp detect_red_flags(evidence_graph, observer_model) do
    signals = Map.get(evidence_graph, :signals, [])

    red_flag_patterns = observer_model.red_flags || []

    Enum.filter(signals, fn signal ->
      pattern_type = get_in(signal.signal_pattern, [:pattern]) |> to_string()

      Enum.any?(red_flag_patterns, fn flag ->
        String.contains?(pattern_type, to_string(flag))
      end)
    end)
  end

  defp detect_positive_signals(evidence_graph, observer_model) do
    artifacts = Map.get(evidence_graph, :artifacts, [])

    positive_patterns = observer_model.positive_signals || []

    Enum.filter(artifacts, fn artifact ->
      content_str = inspect(artifact.raw_content) |> String.downcase()

      Enum.any?(positive_patterns, fn signal ->
        String.contains?(content_str, to_string(signal) |> String.downcase())
      end)
    end)
  end
end
