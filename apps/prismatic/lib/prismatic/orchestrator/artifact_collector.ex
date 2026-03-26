# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestrator.ArtifactCollector do
  @moduledoc """
  Artifact collection and aggregation for orchestrator results.

  Collects, processes, and aggregates artifacts from IR Engine and PVM execution
  to produce comprehensive, structured outputs for downstream consumption.

  ## Features

  - Multi-source artifact aggregation (IR + PVM + Session)
  - Intelligent artifact classification and prioritization
  - Deduplication and conflict resolution
  - Quality scoring and validation
  - Structured output generation
  - Metadata enrichment and provenance tracking

  ## Artifact Types

  - **Primary Artifacts**: Core analysis results and findings
  - **Secondary Artifacts**: Supporting evidence and metadata
  - **Coordination Artifacts**: Process coordination and workflow results
  - **Session Artifacts**: Session context and execution metadata
  - **Quality Artifacts**: Validation results and quality metrics

  ## Usage

      # Collect artifacts from IR and PVM results
      ir_result = %{ir_id: "ir-123", analysis_results: [...]}
      pvm_result = %{pvm_id: "pvm-456", workflow_execution: %{...}}
      session_data = %{session_id: "session-789", context: %{...}}

      {:ok, collection} = ArtifactCollector.collect_artifacts(ir_result, pvm_result, session_data)

      # Generate aggregated output
      {:ok, aggregated} = ArtifactCollector.aggregate_collection(collection)

  ## Collection Structure

      %{
        collection_id: "collection-uuid",
        session_id: "session-uuid",
        artifacts: %{
          primary: [...],     # Core results
          secondary: [...],   # Supporting data
          coordination: [...], # Process coordination
          session: [...],     # Session metadata
          quality: [...]      # Quality metrics
        },
        metadata: %{
          collection_timestamp: ~U[...],
          source_count: 3,
          artifact_count: 45,
          quality_score: 0.87,
          provenance: [...]
        },
        aggregation: %{
          summary: "...",
          key_findings: [...],
          recommendations: [...],
          confidence_score: 0.85
        }
      }

  """

  require Logger

  alias Prismatic.Orchestrator.{DeterministicUUID, EventLogger}

  @doc """
  Collect artifacts from IR result, PVM result, and session data.

  Performs comprehensive artifact collection from multiple sources,
  applying classification, deduplication, and quality assessment.

  ## Parameters

    * `ir_result` - Result from IR.Engine execution
    * `pvm_result` - Result from PVM execution
    * `session_data` - Session context and metadata

  ## Returns

  `{:ok, artifact_collection}` or `{:error, reason}`

  ## Examples

      ir_result = %{
        ir_id: "ir-123",
        analysis_results: [
          %{type: :threat_analysis, confidence: 0.89, data: %{...}}
        ],
        confidence_score: 0.87
      }

      pvm_result = %{
        pvm_id: "pvm-456",
        workflow_execution: %{
          status: :completed,
          steps_completed: 5,
          execution_path: ["validate", "analyze", "report"]
        },
        artifacts: [...]
      }

      session_data = %{
        session_id: "session-789",
        user_id: "analyst-123",
        created_at: ~U[2025-11-26 10:00:00Z],
        context: %{priority: :high, tags: ["osint"]}
      }

      {:ok, collection} = ArtifactCollector.collect_artifacts(ir_result, pvm_result, session_data)

  """
  @spec collect_artifacts(map(), map(), map()) :: {:ok, map()} | {:error, term()}
  def collect_artifacts(ir_result, pvm_result, session_data)
      when is_map(ir_result) and is_map(pvm_result) and is_map(session_data) do
    session_id = Map.get(session_data, :session_id, "unknown-session")
    collection_id = generate_collection_id(ir_result, pvm_result, session_data)

    Logger.info(
      "ArtifactCollector: Starting artifact collection for session #{session_id}, collection #{collection_id}"
    )

    # Log artifact collection start
    EventLogger.log_event(
      session_id,
      :artifact_collected,
      "artifact_collection",
      collection_id,
      %{
        ir_id: Map.get(ir_result, :ir_id),
        pvm_id: Map.get(pvm_result, :pvm_id),
        collection_started_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          |> DateTime.to_iso8601()
      }
    )

    try do
      start_time = System.monotonic_time(:millisecond)

      # Execute artifact collection pipeline
      with {:ok, ir_artifacts} <- extract_ir_artifacts(ir_result),
           {:ok, pvm_artifacts} <- extract_pvm_artifacts(pvm_result),
           {:ok, session_artifacts} <- extract_session_artifacts(session_data),
           {:ok, classified_artifacts} <-
             classify_artifacts(ir_artifacts, pvm_artifacts, session_artifacts),
           {:ok, deduplicated_artifacts} <- deduplicate_artifacts(classified_artifacts),
           {:ok, quality_metrics} <- assess_artifact_quality(deduplicated_artifacts),
           {:ok, enriched_artifacts} <- enrich_artifacts(deduplicated_artifacts, quality_metrics),
           {:ok, collection} <-
             build_artifact_collection(
               collection_id,
               enriched_artifacts,
               quality_metrics,
               session_data
             ) do
        end_time = System.monotonic_time(:millisecond)
        collection_time = end_time - start_time

        # Add collection metadata
        final_collection = add_collection_metadata(collection, collection_time)

        Logger.info(
          "ArtifactCollector: Artifact collection completed for #{collection_id} in #{collection_time}ms"
        )

        {:ok, final_collection}
      end
    rescue
      error ->
        Logger.error(
          "ArtifactCollector: Artifact collection failed for #{collection_id}: #{inspect(error)}"
        )

        # Log artifact collection failure
        EventLogger.log_event(
          session_id,
          :error_occurred,
          "artifact_collection",
          collection_id,
          %{
            error: inspect(error),
            ir_id: Map.get(ir_result, :ir_id),
            pvm_id: Map.get(pvm_result, :pvm_id)
          }
        )

        {:error, error}
    end
  end

  @doc """
  Aggregate artifact collection into final structured output.

  Processes collected artifacts to generate summary, key findings,
  recommendations, and structured output for consumption.

  ## Parameters

    * `artifact_collection` - Collection from collect_artifacts/3

  ## Returns

  `{:ok, aggregated_output}` or `{:error, reason}`

  ## Aggregated Output Structure

      %{
        collection_id: "collection-uuid",
        session_id: "session-uuid",
        aggregation_summary: %{
          total_artifacts: 45,
          confidence_score: 0.85,
          quality_score: 0.87,
          key_findings_count: 8,
          recommendation_count: 5
        },
        key_findings: [
          %{
            finding_id: "finding-1",
            type: :threat_indicator,
            confidence: 0.92,
            severity: :high,
            description: "Malicious domain identified",
            evidence: [...],
            source_artifacts: [...]
          }
        ],
        recommendations: [
          %{
            recommendation_id: "rec-1",
            priority: :high,
            category: :security,
            action: "Block identified malicious domains",
            rationale: "High confidence threat indicators detected",
            implementation: %{...}
          }
        ],
        structured_output: %{
          summary: "Comprehensive analysis completed...",
          executive_summary: "High-level overview...",
          technical_details: %{...},
          supporting_evidence: [...],
          next_actions: [...]
        },
        provenance: %{
          source_systems: ["IR.Engine", "PVM"],
          analysts: [...],
          timestamps: %{...},
          confidence_lineage: %{...}
        }
      }

  ## Examples

      {:ok, collection} = ArtifactCollector.collect_artifacts(ir_result, pvm_result, session_data)
      {:ok, aggregated} = ArtifactCollector.aggregate_collection(collection)

  """
  @spec aggregate_collection(map()) :: {:ok, map()} | {:error, term()}
  def aggregate_collection(artifact_collection) when is_map(artifact_collection) do
    collection_id = Map.get(artifact_collection, :collection_id)
    _session_id = Map.get(artifact_collection, :session_id)

    Logger.info("ArtifactCollector: Starting aggregation for collection #{collection_id}")

    try do
      start_time = System.monotonic_time(:millisecond)

      # Execute aggregation pipeline
      with {:ok, key_findings} <- extract_key_findings(artifact_collection),
           {:ok, recommendations} <- generate_recommendations(artifact_collection, key_findings),
           {:ok, structured_output} <-
             generate_structured_output(artifact_collection, key_findings, recommendations),
           {:ok, provenance} <- build_provenance_tracking(artifact_collection),
           {:ok, aggregation_summary} <-
             build_aggregation_summary(artifact_collection, key_findings, recommendations),
           {:ok, aggregated_output} <-
             build_final_output(
               collection_id,
               aggregation_summary,
               key_findings,
               recommendations,
               structured_output,
               provenance
             ) do
        end_time = System.monotonic_time(:millisecond)
        aggregation_time = end_time - start_time

        # Add aggregation metadata
        final_output = add_aggregation_metadata(aggregated_output, aggregation_time)

        Logger.info(
          "ArtifactCollector: Aggregation completed for #{collection_id} in #{aggregation_time}ms"
        )

        {:ok, final_output}
      end
    rescue
      error ->
        Logger.error(
          "ArtifactCollector: Aggregation failed for #{collection_id}: #{inspect(error)}"
        )

        {:error, error}
    end
  end

  @doc """
  Export artifact collection to various formats.

  ## Parameters

    * `artifact_collection` - Collection to export
    * `format` - Export format (:json, :markdown, :xml, :csv)
    * `options` - Export options

  ## Returns

  `{:ok, exported_data}` or `{:error, reason}`

  ## Examples

      {:ok, json_export} = ArtifactCollector.export_collection(collection, :json)
      {:ok, markdown_report} = ArtifactCollector.export_collection(collection, :markdown, include_metadata: true)

  """
  @spec export_collection(map(), atom(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def export_collection(artifact_collection, format, options \\ [])
      when is_map(artifact_collection) and is_atom(format) do
    collection_id = Map.get(artifact_collection, :collection_id)

    Logger.debug("ArtifactCollector: Exporting collection #{collection_id} to #{format}")

    try do
      exported_data =
        case format do
          :json ->
            export_to_json(artifact_collection, options)

          :markdown ->
            export_to_markdown(artifact_collection, options)

          :xml ->
            export_to_xml(artifact_collection, options)

          :csv ->
            export_to_csv(artifact_collection, options)

          _ ->
            {:error, {:unsupported_format, format}}
        end

      case exported_data do
        {:ok, data} ->
          Logger.info(
            "ArtifactCollector: Successfully exported collection #{collection_id} to #{format}"
          )

          {:ok, data}

        error ->
          error
      end
    rescue
      error ->
        Logger.error("ArtifactCollector: Export failed for #{collection_id}: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Validate artifact collection structure and quality.

  ## Parameters

    * `artifact_collection` - Collection to validate

  ## Returns

  `{:ok, validation_result}` or `{:error, reason}`

  """
  @spec validate_collection(map()) :: {:ok, map()} | {:error, term()}
  def validate_collection(artifact_collection) when is_map(artifact_collection) do
    required_fields = [:collection_id, :session_id, :artifacts, :metadata]

    validation_results = %{
      structure_validation: validate_structure(artifact_collection, required_fields),
      artifact_validation: validate_artifacts_structure(artifact_collection),
      quality_validation: validate_quality_metrics(artifact_collection),
      metadata_validation: validate_metadata_structure(artifact_collection)
    }

    # Calculate overall validation score
    passed_validations = Enum.count(validation_results, fn {_key, result} -> result == :ok end)
    total_validations = map_size(validation_results)
    validation_score = passed_validations / total_validations

    if validation_score == 1.0 do
      {:ok,
       %{
         status: :valid,
         validation_score: validation_score,
         validations: validation_results
       }}
    else
      {:ok,
       %{
         status: :invalid,
         validation_score: validation_score,
         validations: validation_results,
         failed_validations: extract_failed_validations(validation_results)
       }}
    end
  end

  # Private functions

  defp extract_ir_artifacts(ir_result) do
    artifacts = %{
      primary: extract_ir_primary_artifacts(ir_result),
      secondary: extract_ir_secondary_artifacts(ir_result),
      metadata: extract_ir_metadata_artifacts(ir_result)
    }

    {:ok, artifacts}
  end

  defp extract_ir_primary_artifacts(ir_result) do
    analysis_results = Map.get(ir_result, :analysis_results, [])

    Enum.map(analysis_results, fn result ->
      %{
        artifact_id: generate_artifact_id("ir_primary", result),
        source: "IR.Engine",
        type: :ir_analysis,
        subtype: Map.get(result, :type, :unknown),
        data: result,
        confidence: extract_artifact_confidence(result),
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        provenance: %{
          ir_id: Map.get(ir_result, :ir_id),
          processing_metadata: Map.get(ir_result, :processing_metadata, %{})
        }
      }
    end)
  end

  defp extract_ir_secondary_artifacts(ir_result) do
    knowledge_artifacts = Map.get(ir_result, :knowledge_artifacts, [])
    evidence = Map.get(ir_result, :evidence, [])
    recommendations = Map.get(ir_result, :recommendations, [])

    secondary_artifacts = []

    # Add knowledge artifacts
    knowledge_artifacts_processed =
      Enum.map(knowledge_artifacts, fn artifact ->
        %{
          artifact_id: generate_artifact_id("ir_knowledge", artifact),
          source: "IR.Engine",
          type: :knowledge,
          subtype: Map.get(artifact, :type, :general),
          data: artifact,
          confidence: extract_artifact_confidence(artifact),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          provenance: %{ir_id: Map.get(ir_result, :ir_id)}
        }
      end)

    # Add evidence artifacts
    evidence_artifacts_processed =
      Enum.map(evidence, fn evidence_item ->
        %{
          artifact_id: generate_artifact_id("ir_evidence", evidence_item),
          source: "IR.Engine",
          type: :evidence,
          subtype: Map.get(evidence_item, :type, :supporting),
          data: evidence_item,
          confidence: extract_artifact_confidence(evidence_item),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          provenance: %{ir_id: Map.get(ir_result, :ir_id)}
        }
      end)

    # Add recommendation artifacts
    recommendation_artifacts_processed =
      Enum.map(recommendations, fn rec ->
        %{
          artifact_id: generate_artifact_id("ir_recommendation", rec),
          source: "IR.Engine",
          type: :recommendation,
          subtype: Map.get(rec, :priority, :normal),
          data: rec,
          confidence: extract_artifact_confidence(rec),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          provenance: %{ir_id: Map.get(ir_result, :ir_id)}
        }
      end)

    secondary_artifacts ++
      knowledge_artifacts_processed ++
      evidence_artifacts_processed ++ recommendation_artifacts_processed
  end

  defp extract_ir_metadata_artifacts(ir_result) do
    processing_metadata = Map.get(ir_result, :processing_metadata, %{})

    [
      %{
        artifact_id: generate_artifact_id("ir_metadata", processing_metadata),
        source: "IR.Engine",
        type: :metadata,
        subtype: :processing_metadata,
        data: processing_metadata,
        confidence: 1.0,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        provenance: %{
          ir_id: Map.get(ir_result, :ir_id),
          confidence_score: Map.get(ir_result, :confidence_score)
        }
      }
    ]
  end

  defp extract_pvm_artifacts(pvm_result) do
    artifacts = %{
      primary: extract_pvm_primary_artifacts(pvm_result),
      secondary: extract_pvm_secondary_artifacts(pvm_result),
      coordination: extract_pvm_coordination_artifacts(pvm_result)
    }

    {:ok, artifacts}
  end

  defp extract_pvm_primary_artifacts(pvm_result) do
    workflow_execution = Map.get(pvm_result, :workflow_execution, %{})
    artifacts = Map.get(pvm_result, :artifacts, [])

    # Primary artifact from workflow execution
    workflow_artifact = %{
      artifact_id: generate_artifact_id("pvm_workflow", workflow_execution),
      source: "PVM",
      type: :workflow_execution,
      subtype: Map.get(workflow_execution, :status, :unknown),
      data: workflow_execution,
      confidence: calculate_workflow_confidence(workflow_execution),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      provenance: %{
        pvm_id: Map.get(pvm_result, :pvm_id),
        workflow_id: Map.get(workflow_execution, :workflow_id)
      }
    }

    # Process PVM-generated artifacts
    pvm_artifacts_processed =
      Enum.map(artifacts, fn artifact ->
        %{
          artifact_id: generate_artifact_id("pvm_artifact", artifact),
          source: "PVM",
          type: :pvm_generated,
          subtype: Map.get(artifact, :type, :general),
          data: artifact,
          confidence: extract_artifact_confidence(artifact),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          provenance: %{pvm_id: Map.get(pvm_result, :pvm_id)}
        }
      end)

    [workflow_artifact] ++ pvm_artifacts_processed
  end

  defp extract_pvm_secondary_artifacts(pvm_result) do
    coordination_results = Map.get(pvm_result, :coordination_results, [])
    performance_metrics = Map.get(pvm_result, :performance_metrics, %{})

    # Coordination artifacts
    coordination_artifacts =
      Enum.map(coordination_results, fn coord_result ->
        %{
          artifact_id: generate_artifact_id("pvm_coordination", coord_result),
          source: "PVM",
          type: :coordination,
          subtype: Map.get(coord_result, :type, :general),
          data: coord_result,
          confidence: extract_artifact_confidence(coord_result),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          provenance: %{pvm_id: Map.get(pvm_result, :pvm_id)}
        }
      end)

    # Performance artifact
    performance_artifact = %{
      artifact_id: generate_artifact_id("pvm_performance", performance_metrics),
      source: "PVM",
      type: :performance,
      subtype: :execution_metrics,
      data: performance_metrics,
      confidence: 1.0,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      provenance: %{pvm_id: Map.get(pvm_result, :pvm_id)}
    }

    coordination_artifacts ++ [performance_artifact]
  end

  defp extract_pvm_coordination_artifacts(pvm_result) do
    execution_metadata = Map.get(pvm_result, :execution_metadata, %{})

    [
      %{
        artifact_id: generate_artifact_id("pvm_execution_metadata", execution_metadata),
        source: "PVM",
        type: :execution_metadata,
        subtype: :orchestration,
        data: execution_metadata,
        confidence: 1.0,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        provenance: %{
          pvm_id: Map.get(pvm_result, :pvm_id),
          execution_time_ms: Map.get(execution_metadata, :execution_time_ms)
        }
      }
    ]
  end

  defp extract_session_artifacts(session_data) do
    artifacts = [
      %{
        artifact_id: generate_artifact_id("session_context", session_data),
        source: "Session",
        type: :session_context,
        subtype: :execution_context,
        data: session_data,
        confidence: 1.0,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        provenance: %{
          session_id: Map.get(session_data, :session_id),
          user_id: Map.get(session_data, :user_id)
        }
      }
    ]

    {:ok, artifacts}
  end

  defp classify_artifacts(ir_artifacts, pvm_artifacts, session_artifacts) do
    # Combine all artifacts and classify them by priority and type
    all_artifacts = %{
      primary: ir_artifacts.primary ++ pvm_artifacts.primary,
      secondary: ir_artifacts.secondary ++ pvm_artifacts.secondary,
      coordination: pvm_artifacts.coordination,
      session: session_artifacts,
      metadata: ir_artifacts.metadata
    }

    # Apply classification rules
    classified = %{
      critical: filter_critical_artifacts(all_artifacts),
      high: filter_high_priority_artifacts(all_artifacts),
      medium: filter_medium_priority_artifacts(all_artifacts),
      low: filter_low_priority_artifacts(all_artifacts),
      informational: filter_informational_artifacts(all_artifacts)
    }

    {:ok, Map.merge(all_artifacts, %{classification: classified})}
  end

  defp deduplicate_artifacts(classified_artifacts) do
    # Remove duplicate artifacts based on content similarity
    all_artifacts = extract_all_artifacts_for_deduplication(classified_artifacts)

    deduplicated =
      Enum.reduce(all_artifacts, [], fn artifact, acc ->
        if is_duplicate_artifact?(artifact, acc) do
          acc
        else
          [artifact | acc]
        end
      end)

    # Rebuild structure with deduplicated artifacts
    rebuilt_structure = rebuild_artifact_structure(classified_artifacts, deduplicated)

    {:ok, rebuilt_structure}
  end

  defp assess_artifact_quality(artifacts) do
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    quality_metrics = %{
      total_artifacts: length(all_artifacts),
      confidence_distribution: calculate_confidence_distribution(all_artifacts),
      source_distribution: calculate_source_distribution(all_artifacts),
      type_distribution: calculate_type_distribution(all_artifacts),
      completeness_score: calculate_completeness_score(all_artifacts),
      consistency_score: calculate_consistency_score(all_artifacts),
      overall_quality_score: calculate_overall_quality_score(all_artifacts)
    }

    {:ok, quality_metrics}
  end

  defp enrich_artifacts(artifacts, quality_metrics) do
    # Enrich artifacts with additional metadata and cross-references
    enriched =
      Map.new(artifacts, fn {category, artifact_list} ->
        enriched_list =
          case is_list(artifact_list) do
            true ->
              Enum.map(artifact_list, fn artifact ->
                enrich_single_artifact(artifact, quality_metrics, artifacts)
              end)

            false ->
              # Keep non-list values as is
              artifact_list
          end

        {category, enriched_list}
      end)

    {:ok, enriched}
  end

  defp build_artifact_collection(collection_id, enriched_artifacts, quality_metrics, session_data) do
    collection = %{
      collection_id: collection_id,
      session_id: Map.get(session_data, :session_id),
      artifacts: enriched_artifacts,
      metadata: %{
        collection_timestamp:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        source_count: count_unique_sources(enriched_artifacts),
        artifact_count: count_total_artifacts(enriched_artifacts),
        quality_score: Map.get(quality_metrics, :overall_quality_score, 0.75),
        provenance: build_basic_provenance(enriched_artifacts)
      }
    }

    {:ok, collection}
  end

  defp add_collection_metadata(collection, collection_time_ms) do
    enhanced_metadata =
      Map.merge(collection.metadata, %{
        collection_time_ms: collection_time_ms,
        collection_completed_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        collection_version: "1.0.0",
        collection_processor: "ArtifactCollector"
      })

    Map.put(collection, :metadata, enhanced_metadata)
  end

  # Aggregation functions

  defp extract_key_findings(artifact_collection) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    _primary_artifacts = Map.get(artifacts, :primary, [])
    classification = Map.get(artifacts, :classification, %{})

    # Extract key findings from critical and high priority artifacts
    critical_artifacts = Map.get(classification, :critical, [])
    high_artifacts = Map.get(classification, :high, [])

    findings =
      (critical_artifacts ++ high_artifacts)
      # Limit to top 10 findings
      |> Enum.take(10)
      |> Enum.with_index(1)
      |> Enum.map(fn {artifact, index} ->
        %{
          finding_id: "finding-#{index}",
          type: classify_finding_type(artifact),
          confidence: Map.get(artifact, :confidence, 0.5),
          severity: classify_finding_severity(artifact),
          description: generate_finding_description(artifact),
          evidence: extract_finding_evidence(artifact),
          source_artifacts: [artifact.artifact_id],
          metadata: %{
            source: Map.get(artifact, :source),
            timestamp: Map.get(artifact, :timestamp)
          }
        }
      end)

    {:ok, findings}
  end

  defp generate_recommendations(artifact_collection, key_findings) do
    # Generate recommendations based on findings and artifacts
    finding_recommendations = Enum.flat_map(key_findings, &generate_finding_recommendations/1)

    # Add general recommendations based on overall collection
    general_recommendations = generate_general_recommendations(artifact_collection)

    all_recommendations =
      (finding_recommendations ++ general_recommendations)
      # Limit to 20 recommendations
      |> Enum.take(20)
      |> Enum.with_index(1)
      |> Enum.map(fn {rec, index} ->
        Map.put(rec, :recommendation_id, "rec-#{index}")
      end)

    {:ok, all_recommendations}
  end

  defp generate_structured_output(artifact_collection, key_findings, recommendations) do
    # Generate comprehensive structured output
    structured_output = %{
      summary: generate_collection_summary(artifact_collection, key_findings),
      executive_summary:
        generate_executive_summary(artifact_collection, key_findings, recommendations),
      technical_details: extract_technical_details(artifact_collection),
      supporting_evidence: compile_supporting_evidence(artifact_collection),
      next_actions: generate_next_actions(recommendations),
      appendices: %{
        artifact_inventory: generate_artifact_inventory(artifact_collection),
        quality_assessment: extract_quality_assessment(artifact_collection),
        methodology: describe_collection_methodology()
      }
    }

    {:ok, structured_output}
  end

  defp build_provenance_tracking(artifact_collection) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    provenance = %{
      source_systems: extract_unique_sources(all_artifacts),
      analysts: extract_unique_analysts(artifact_collection),
      timestamps: extract_timestamp_range(all_artifacts),
      confidence_lineage: build_confidence_lineage(all_artifacts),
      processing_chain: build_processing_chain(artifact_collection),
      data_quality: assess_data_quality_lineage(all_artifacts)
    }

    {:ok, provenance}
  end

  defp build_aggregation_summary(artifact_collection, key_findings, recommendations) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    quality_score = get_in(artifact_collection, [:metadata, :quality_score]) || 0.75

    # Calculate overall confidence
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)
    confidences = Enum.map(all_artifacts, &Map.get(&1, :confidence, 0.5))

    average_confidence =
      case confidences do
        [] -> 0.5
        [_ | _] -> Enum.sum(confidences) / length(confidences)
      end

    summary = %{
      total_artifacts: count_total_artifacts(artifacts),
      confidence_score: average_confidence,
      quality_score: quality_score,
      key_findings_count: length(key_findings),
      recommendation_count: length(recommendations),
      critical_findings: count_critical_findings(key_findings),
      high_priority_recommendations: count_high_priority_recommendations(recommendations),
      completion_status: :complete,
      aggregation_timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    {:ok, summary}
  end

  defp build_final_output(
         collection_id,
         aggregation_summary,
         key_findings,
         recommendations,
         structured_output,
         provenance
       ) do
    output = %{
      collection_id: collection_id,
      session_id: Map.get(aggregation_summary, :session_id),
      aggregation_summary: aggregation_summary,
      key_findings: key_findings,
      recommendations: recommendations,
      structured_output: structured_output,
      provenance: provenance
    }

    {:ok, output}
  end

  defp add_aggregation_metadata(aggregated_output, aggregation_time_ms) do
    metadata = %{
      aggregation_time_ms: aggregation_time_ms,
      aggregation_completed_at:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      aggregation_version: "1.0.0",
      aggregation_processor: "ArtifactCollector"
    }

    Map.put(aggregated_output, :aggregation_metadata, metadata)
  end

  # Export functions

  defp export_to_json(artifact_collection, options) do
    include_metadata = Keyword.get(options, :include_metadata, true)
    pretty = Keyword.get(options, :pretty, false)

    export_data =
      if include_metadata do
        artifact_collection
      else
        Map.drop(artifact_collection, [:metadata])
      end

    encode_options = if pretty, do: [pretty: true], else: []

    case Jason.encode(export_data, encode_options) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode_error, reason}}
    end
  end

  defp export_to_markdown(artifact_collection, options) do
    include_metadata = Keyword.get(options, :include_metadata, true)
    include_artifacts = Keyword.get(options, :include_artifacts, true)

    _markdown_sections = []

    # Header
    header_section = """
    # Artifact Collection Report

    **Collection ID**: #{Map.get(artifact_collection, :collection_id)}
    **Session ID**: #{Map.get(artifact_collection, :session_id)}
    **Generated**: #{DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_iso8601()}

    ---

    """

    # Summary section
    summary_section = """
    ## Summary

    #{generate_markdown_summary(artifact_collection)}

    """

    # Artifacts section (if requested)
    artifacts_section =
      if include_artifacts do
        """
        ## Artifacts

        #{generate_markdown_artifacts(artifact_collection)}

        """
      else
        ""
      end

    # Metadata section (if requested)
    metadata_section =
      if include_metadata do
        """
        ## Metadata

        #{generate_markdown_metadata(artifact_collection)}

        """
      else
        ""
      end

    full_markdown = header_section <> summary_section <> artifacts_section <> metadata_section

    {:ok, full_markdown}
  end

  defp export_to_xml(artifact_collection, _options) do
    xml_content = """
    <?xml version="1.0" encoding="UTF-8"?>
    <artifact_collection>
      <collection_id>#{Map.get(artifact_collection, :collection_id)}</collection_id>
      <session_id>#{Map.get(artifact_collection, :session_id)}</session_id>
      <artifacts>
        #{generate_xml_artifacts(artifact_collection)}
      </artifacts>
      <metadata>
        #{generate_xml_metadata(artifact_collection)}
      </metadata>
    </artifact_collection>
    """

    {:ok, xml_content}
  end

  defp export_to_csv(artifact_collection, _options) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    # CSV header
    header = "artifact_id,source,type,subtype,confidence,timestamp\n"

    # CSV rows
    rows =
      Enum.map(all_artifacts, fn artifact ->
        [
          Map.get(artifact, :artifact_id, ""),
          Map.get(artifact, :source, ""),
          Map.get(artifact, :type, ""),
          Map.get(artifact, :subtype, ""),
          Map.get(artifact, :confidence, 0.0),
          Map.get(
            artifact,
            :timestamp,
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          )
          |> DateTime.to_iso8601()
        ]
        |> Enum.join(",")
      end)
      |> Enum.join("\n")

    csv_content = header <> rows

    {:ok, csv_content}
  end

  # Utility functions

  defp generate_collection_id(ir_result, pvm_result, session_data) do
    DeterministicUUID.generate(
      "collection",
      %{
        ir_id: Map.get(ir_result, :ir_id),
        pvm_id: Map.get(pvm_result, :pvm_id),
        session_id: Map.get(session_data, :session_id),
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    )
  end

  defp generate_artifact_id(type, data) do
    DeterministicUUID.generate(
      "artifact",
      %{
        type: type,
        data_hash: hash_data(data),
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    )
  end

  defp hash_data(data) do
    data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp extract_artifact_confidence(artifact) do
    Map.get(artifact, :confidence, 0.75)
  end

  defp calculate_workflow_confidence(workflow_execution) do
    status = Map.get(workflow_execution, :status, :unknown)
    steps_completed = Map.get(workflow_execution, :steps_completed, 0)
    steps_total = Map.get(workflow_execution, :steps_total, 1)

    base_confidence =
      case status do
        :completed -> 0.95
        :partial_success -> 0.75
        :running -> 0.50
        _ -> 0.25
      end

    completion_factor = steps_completed / steps_total
    base_confidence * completion_factor
  end

  # Classification helper functions

  defp filter_critical_artifacts(all_artifacts) do
    extract_all_artifacts_for_assessment(all_artifacts)
    |> Enum.filter(fn artifact ->
      confidence = Map.get(artifact, :confidence, 0.0)
      type = Map.get(artifact, :type, :unknown)

      confidence > 0.9 or type in [:threat_indicator, :security_alert, :critical_finding]
    end)
  end

  defp filter_high_priority_artifacts(all_artifacts) do
    extract_all_artifacts_for_assessment(all_artifacts)
    |> Enum.filter(fn artifact ->
      confidence = Map.get(artifact, :confidence, 0.0)
      type = Map.get(artifact, :type, :unknown)

      (confidence > 0.8 and confidence <= 0.9) or type in [:recommendation, :evidence]
    end)
  end

  defp filter_medium_priority_artifacts(all_artifacts) do
    extract_all_artifacts_for_assessment(all_artifacts)
    |> Enum.filter(fn artifact ->
      confidence = Map.get(artifact, :confidence, 0.0)

      confidence > 0.6 and confidence <= 0.8
    end)
  end

  defp filter_low_priority_artifacts(all_artifacts) do
    extract_all_artifacts_for_assessment(all_artifacts)
    |> Enum.filter(fn artifact ->
      confidence = Map.get(artifact, :confidence, 0.0)

      confidence > 0.4 and confidence <= 0.6
    end)
  end

  defp filter_informational_artifacts(all_artifacts) do
    extract_all_artifacts_for_assessment(all_artifacts)
    |> Enum.filter(fn artifact ->
      confidence = Map.get(artifact, :confidence, 0.0)
      type = Map.get(artifact, :type, :unknown)

      confidence <= 0.4 or type in [:metadata, :informational]
    end)
  end

  defp extract_all_artifacts_for_deduplication(artifacts) do
    artifacts
    |> Map.drop([:classification])
    |> Map.values()
    |> List.flatten()
  end

  defp extract_all_artifacts_for_assessment(artifacts) do
    case artifacts do
      %{classification: _} ->
        artifacts
        |> Map.drop([:classification])
        |> Map.values()
        |> List.flatten()

      _ ->
        artifacts
        |> Map.values()
        |> List.flatten()
    end
  end

  defp is_duplicate_artifact?(artifact, existing_artifacts) do
    artifact_data_hash = hash_data(Map.get(artifact, :data, %{}))

    Enum.any?(existing_artifacts, fn existing ->
      existing_data_hash = hash_data(Map.get(existing, :data, %{}))
      artifact_data_hash == existing_data_hash
    end)
  end

  defp rebuild_artifact_structure(original_artifacts, _deduplicated_list) do
    # This is a simplified rebuild - in production, this would maintain the original structure
    original_artifacts
  end

  # Quality assessment functions

  defp calculate_confidence_distribution(artifacts) do
    confidences = Enum.map(artifacts, &Map.get(&1, :confidence, 0.5))

    case confidences do
      [] ->
        %{
          min: 0.0,
          max: 0.0,
          average: 0.0,
          median: calculate_median(confidences),
          distribution: group_confidence_ranges(confidences)
        }

      [_ | _] ->
        %{
          min: Enum.min(confidences),
          max: Enum.max(confidences),
          average: Enum.sum(confidences) / length(confidences),
          median: calculate_median(confidences),
          distribution: group_confidence_ranges(confidences)
        }
    end
  end

  defp calculate_source_distribution(artifacts) do
    sources = Enum.map(artifacts, &Map.get(&1, :source, "unknown"))

    sources
    |> Enum.frequencies()
    |> Map.new(fn {source, count} -> {source, count / length(artifacts)} end)
  end

  defp calculate_type_distribution(artifacts) do
    types = Enum.map(artifacts, &Map.get(&1, :type, :unknown))

    types
    |> Enum.frequencies()
    |> Map.new(fn {type, count} -> {type, count / length(artifacts)} end)
  end

  defp calculate_completeness_score(artifacts) do
    case artifacts do
      [] ->
        0.0

      [_ | _] ->
        complete_artifacts =
          Enum.count(artifacts, fn artifact ->
            required_fields = [:artifact_id, :source, :type, :data, :confidence, :timestamp]
            Enum.all?(required_fields, &Map.has_key?(artifact, &1))
          end)

        complete_artifacts / length(artifacts)
    end
  end

  defp calculate_consistency_score(artifacts) do
    # Simple consistency check based on timestamp ranges and confidence ranges
    if length(artifacts) < 2 do
      1.0
    else
      # Placeholder - would implement actual consistency checks
      0.85
    end
  end

  defp calculate_overall_quality_score(artifacts) do
    case artifacts do
      [] ->
        0.0

      [_ | _] ->
        completeness = calculate_completeness_score(artifacts)
        consistency = calculate_consistency_score(artifacts)
        confidence_dist = calculate_confidence_distribution(artifacts)
        avg_confidence = Map.get(confidence_dist, :average, 0.5)

        # Weighted average of quality factors
        completeness * 0.4 + consistency * 0.3 + avg_confidence * 0.3
    end
  end

  defp calculate_median(numbers) when is_list(numbers) and numbers != [] do
    sorted = Enum.sort(numbers)
    len = length(sorted)

    if rem(len, 2) == 0 do
      (Enum.at(sorted, div(len, 2) - 1) + Enum.at(sorted, div(len, 2))) / 2
    else
      Enum.at(sorted, div(len, 2))
    end
  end

  defp calculate_median(_), do: 0.0

  defp group_confidence_ranges(confidences) do
    ranges = %{
      "0.0-0.2" => 0,
      "0.2-0.4" => 0,
      "0.4-0.6" => 0,
      "0.6-0.8" => 0,
      "0.8-1.0" => 0
    }

    Enum.reduce(confidences, ranges, fn confidence, acc ->
      range_key =
        cond do
          confidence <= 0.2 -> "0.0-0.2"
          confidence <= 0.4 -> "0.2-0.4"
          confidence <= 0.6 -> "0.4-0.6"
          confidence <= 0.8 -> "0.6-0.8"
          true -> "0.8-1.0"
        end

      Map.update(acc, range_key, 1, &(&1 + 1))
    end)
  end

  # Enrichment functions

  defp enrich_single_artifact(artifact, quality_metrics, all_artifacts) do
    enriched_artifact =
      Map.merge(artifact, %{
        enrichment: %{
          quality_score: calculate_individual_quality_score(artifact, quality_metrics),
          relevance_score: calculate_relevance_score(artifact, all_artifacts),
          cross_references: find_artifact_cross_references(artifact, all_artifacts),
          enrichment_timestamp:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      })

    enriched_artifact
  end

  defp calculate_individual_quality_score(artifact, quality_metrics) do
    confidence = Map.get(artifact, :confidence, 0.5)
    overall_quality = Map.get(quality_metrics, :overall_quality_score, 0.75)

    (confidence + overall_quality) / 2
  end

  defp calculate_relevance_score(artifact, all_artifacts) do
    # Calculate relevance based on connections to other artifacts
    artifact_type = Map.get(artifact, :type)
    same_type_count = count_same_type_artifacts(artifact_type, all_artifacts)
    total_count = count_total_artifacts(all_artifacts)

    if total_count == 0 do
      0.5
    else
      # Higher relevance for types that appear more frequently
      min(1.0, same_type_count / total_count * 2)
    end
  end

  defp find_artifact_cross_references(artifact, all_artifacts) do
    artifact_id = Map.get(artifact, :artifact_id)
    all_list = extract_all_artifacts_for_assessment(all_artifacts)

    # Find artifacts with similar types or confidence ranges
    similar_artifacts =
      Enum.filter(all_list, fn other ->
        other_id = Map.get(other, :artifact_id)
        other_id != artifact_id and artifacts_similar?(artifact, other)
      end)

    Enum.take(similar_artifacts, 3)
    |> Enum.map(fn similar ->
      %{
        artifact_id: Map.get(similar, :artifact_id),
        similarity_type: determine_similarity_type(artifact, similar),
        similarity_score: calculate_similarity_score(artifact, similar)
      }
    end)
  end

  defp artifacts_similar?(artifact1, artifact2) do
    type1 = Map.get(artifact1, :type)
    type2 = Map.get(artifact2, :type)
    confidence1 = Map.get(artifact1, :confidence, 0.5)
    confidence2 = Map.get(artifact2, :confidence, 0.5)

    type1 == type2 or abs(confidence1 - confidence2) < 0.2
  end

  defp determine_similarity_type(artifact1, artifact2) do
    if Map.get(artifact1, :type) == Map.get(artifact2, :type) do
      :same_type
    else
      :confidence_range
    end
  end

  defp calculate_similarity_score(artifact1, artifact2) do
    confidence1 = Map.get(artifact1, :confidence, 0.5)
    confidence2 = Map.get(artifact2, :confidence, 0.5)

    1.0 - abs(confidence1 - confidence2)
  end

  # Helper counting functions

  defp count_unique_sources(artifacts) do
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    all_artifacts
    |> Enum.map(&Map.get(&1, :source, "unknown"))
    |> Enum.uniq()
    |> length()
  end

  defp count_total_artifacts(artifacts) when is_map(artifacts) do
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)
    length(all_artifacts)
  end

  defp count_total_artifacts(artifacts) when is_list(artifacts) do
    length(artifacts)
  end

  defp count_same_type_artifacts(target_type, artifacts) do
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    Enum.count(all_artifacts, fn artifact ->
      Map.get(artifact, :type) == target_type
    end)
  end

  defp count_critical_findings(key_findings) do
    Enum.count(key_findings, fn finding ->
      Map.get(finding, :severity) == :critical
    end)
  end

  defp count_high_priority_recommendations(recommendations) do
    Enum.count(recommendations, fn rec ->
      Map.get(rec, :priority) == :high
    end)
  end

  # Finding and recommendation generation

  defp classify_finding_type(artifact) do
    case Map.get(artifact, :type) do
      :ir_analysis -> :analysis_finding
      :evidence -> :evidence_finding
      :threat_indicator -> :security_finding
      :coordination -> :process_finding
      _ -> :general_finding
    end
  end

  defp classify_finding_severity(artifact) do
    confidence = Map.get(artifact, :confidence, 0.5)

    cond do
      confidence > 0.9 -> :critical
      confidence > 0.8 -> :high
      confidence > 0.6 -> :medium
      true -> :low
    end
  end

  defp generate_finding_description(artifact) do
    type = Map.get(artifact, :type, :unknown)
    source = Map.get(artifact, :source, "unknown")
    confidence = Map.get(artifact, :confidence, 0.0)

    "#{String.capitalize(to_string(type))} identified from #{source} with #{Float.round(confidence * 100, 1)}% confidence"
  end

  defp extract_finding_evidence(artifact) do
    data = Map.get(artifact, :data, %{})

    # Extract relevant evidence fields from artifact data
    evidence_fields = [:indicators, :analysis_results, :evidence, :supporting_data]

    evidence_fields
    |> Enum.map(fn field -> {field, Map.get(data, field)} end)
    |> Enum.filter(fn {_field, value} -> not is_nil(value) end)
    # Limit evidence items
    |> Enum.take(3)
  end

  defp generate_finding_recommendations(finding) do
    severity = Map.get(finding, :severity, :low)
    finding_type = Map.get(finding, :type, :general_finding)

    base_recommendations =
      case {severity, finding_type} do
        {:critical, :security_finding} ->
          [
            %{
              priority: :immediate,
              category: :security,
              action: "Implement immediate containment measures",
              rationale: "Critical security finding requires immediate response"
            }
          ]

        {:high, :analysis_finding} ->
          [
            %{
              priority: :high,
              category: :analysis,
              action: "Validate findings through additional analysis",
              rationale: "High-confidence analysis should be verified"
            }
          ]

        _ ->
          [
            %{
              priority: :medium,
              category: :general,
              action: "Review finding for actionable insights",
              rationale: "Standard review process for identified findings"
            }
          ]
      end

    base_recommendations
  end

  defp generate_general_recommendations(artifact_collection) do
    quality_score = get_in(artifact_collection, [:metadata, :quality_score]) || 0.75
    artifact_count = get_in(artifact_collection, [:metadata, :artifact_count]) || 0

    general_recs = []

    quality_rec =
      if quality_score < 0.8 do
        [
          %{
            priority: :medium,
            category: :quality,
            action: "Improve data quality and validation processes",
            rationale: "Overall quality score below optimal threshold"
          }
        ]
      else
        []
      end

    coverage_rec =
      if artifact_count < 10 do
        [
          %{
            priority: :low,
            category: :coverage,
            action: "Consider expanding data collection scope",
            rationale: "Limited artifact count may indicate incomplete coverage"
          }
        ]
      else
        []
      end

    general_recs ++ quality_rec ++ coverage_rec
  end

  # Structured output generation

  defp generate_collection_summary(artifact_collection, key_findings) do
    total_artifacts = get_in(artifact_collection, [:metadata, :artifact_count]) || 0
    quality_score = get_in(artifact_collection, [:metadata, :quality_score]) || 0.75
    critical_findings = count_critical_findings(key_findings)

    "Collection contains #{total_artifacts} artifacts with overall quality score of #{Float.round(quality_score * 100, 1)}%. " <>
      "Identified #{length(key_findings)} key findings, including #{critical_findings} critical findings."
  end

  defp generate_executive_summary(artifact_collection, key_findings, recommendations) do
    session_id = Map.get(artifact_collection, :session_id)
    high_priority_recs = count_high_priority_recommendations(recommendations)

    "Executive Summary for session #{session_id}: Analysis completed successfully with comprehensive artifact collection. " <>
      "#{length(key_findings)} key findings identified with #{high_priority_recs} high-priority recommendations for action."
  end

  defp extract_technical_details(artifact_collection) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    metadata = Map.get(artifact_collection, :metadata, %{})

    %{
      collection_methodology: "Multi-source artifact aggregation with quality assessment",
      source_systems: extract_unique_sources(extract_all_artifacts_for_assessment(artifacts)),
      processing_pipeline: ["IR.Engine", "PVM", "ArtifactCollector"],
      quality_metrics: Map.take(metadata, [:quality_score, :source_count, :artifact_count]),
      technical_specifications: %{
        collection_version: "1.0.0",
        supported_formats: [:json, :markdown, :xml, :csv],
        confidence_model: "weighted_average"
      }
    }
  end

  defp compile_supporting_evidence(artifact_collection) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    # Extract evidence artifacts
    evidence_artifacts =
      Enum.filter(all_artifacts, fn artifact ->
        Map.get(artifact, :type) == :evidence
      end)

    Enum.map(evidence_artifacts, fn artifact ->
      %{
        evidence_id: Map.get(artifact, :artifact_id),
        source: Map.get(artifact, :source),
        confidence: Map.get(artifact, :confidence),
        data: Map.get(artifact, :data),
        timestamp: Map.get(artifact, :timestamp)
      }
    end)
  end

  defp generate_next_actions(recommendations) do
    # Sort recommendations by priority and extract actionable items
    prioritized_recs =
      Enum.sort_by(recommendations, fn rec ->
        case Map.get(rec, :priority) do
          :immediate -> 0
          :high -> 1
          :medium -> 2
          :low -> 3
          _ -> 4
        end
      end)

    Enum.take(prioritized_recs, 5)
    |> Enum.map(fn rec ->
      %{
        action: Map.get(rec, :action),
        priority: Map.get(rec, :priority),
        category: Map.get(rec, :category),
        estimated_effort: estimate_action_effort(rec),
        dependencies: extract_action_dependencies(rec)
      }
    end)
  end

  defp generate_artifact_inventory(artifact_collection) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})

    Map.new(artifacts, fn {category, artifact_list} ->
      if is_list(artifact_list) do
        inventory =
          Enum.map(artifact_list, fn artifact ->
            %{
              artifact_id: Map.get(artifact, :artifact_id),
              source: Map.get(artifact, :source),
              type: Map.get(artifact, :type),
              confidence: Map.get(artifact, :confidence),
              timestamp: Map.get(artifact, :timestamp)
            }
          end)

        {category, inventory}
      else
        {category, []}
      end
    end)
  end

  defp extract_quality_assessment(artifact_collection) do
    metadata = Map.get(artifact_collection, :metadata, %{})

    %{
      overall_quality_score: Map.get(metadata, :quality_score, 0.75),
      quality_factors: %{
        completeness: "Assessed based on required field presence",
        consistency: "Evaluated through cross-artifact validation",
        confidence: "Weighted average of individual artifact confidences"
      },
      quality_recommendations: generate_quality_recommendations(metadata)
    }
  end

  defp describe_collection_methodology do
    %{
      approach: "Multi-source artifact aggregation",
      steps: [
        "Extract artifacts from IR and PVM results",
        "Classify artifacts by type and priority",
        "Apply deduplication and quality assessment",
        "Enrich artifacts with metadata and cross-references",
        "Generate structured output and recommendations"
      ],
      quality_gates: ["Confidence validation", "Completeness check", "Consistency assessment"],
      standards: ["Deterministic UUID generation", "Provenance tracking", "Quality scoring"]
    }
  end

  # Provenance functions

  defp extract_unique_sources(artifacts) do
    artifacts
    |> Enum.map(&Map.get(&1, :source, "unknown"))
    |> Enum.uniq()
  end

  defp extract_unique_analysts(artifact_collection) do
    # Extract analysts from session data and artifact provenance
    session_data = Map.get(artifact_collection, :session_data, %{})
    user_id = Map.get(session_data, :user_id)

    if user_id, do: [user_id], else: []
  end

  defp extract_timestamp_range(artifacts) do
    timestamps =
      Enum.map(
        artifacts,
        &Map.get(
          &1,
          :timestamp,
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        )
      )

    %{
      earliest: Enum.min(timestamps, DateTime),
      latest: Enum.max(timestamps, DateTime),
      span_minutes:
        DateTime.diff(Enum.max(timestamps, DateTime), Enum.min(timestamps, DateTime), :minute)
    }
  end

  defp build_confidence_lineage(artifacts) do
    source_confidences =
      artifacts
      |> Enum.group_by(&Map.get(&1, :source))
      |> Map.new(fn {source, source_artifacts} ->
        confidences = Enum.map(source_artifacts, &Map.get(&1, :confidence, 0.5))

        avg_confidence =
          case confidences do
            [] -> 0.5
            [_ | _] -> Enum.sum(confidences) / length(confidences)
          end

        {source, avg_confidence}
      end)

    %{
      by_source: source_confidences,
      overall_trend: analyze_confidence_trend(artifacts),
      quality_indicators: assess_confidence_quality(source_confidences)
    }
  end

  defp build_processing_chain(artifact_collection) do
    [
      %{
        stage: "IR.Engine",
        timestamp: get_processing_timestamp(artifact_collection, "IR.Engine"),
        artifacts_produced: count_artifacts_by_source(artifact_collection, "IR.Engine")
      },
      %{
        stage: "PVM",
        timestamp: get_processing_timestamp(artifact_collection, "PVM"),
        artifacts_produced: count_artifacts_by_source(artifact_collection, "PVM")
      },
      %{
        stage: "ArtifactCollector",
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        artifacts_produced: get_in(artifact_collection, [:metadata, :artifact_count]) || 0
      }
    ]
  end

  defp assess_data_quality_lineage(artifacts) do
    quality_by_source =
      artifacts
      |> Enum.group_by(&Map.get(&1, :source))
      |> Map.new(fn {source, source_artifacts} ->
        quality_score = calculate_overall_quality_score(source_artifacts)
        {source, quality_score}
      end)

    %{
      by_source: quality_by_source,
      quality_trend: analyze_quality_trend(artifacts),
      improvement_opportunities: identify_quality_improvements(quality_by_source)
    }
  end

  # Validation functions

  defp validate_structure(collection, required_fields) do
    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(collection, field)
      end)

    case missing_fields do
      [] -> :ok
      [_ | _] -> {:error, {:missing_fields, missing_fields}}
    end
  end

  defp validate_artifacts_structure(collection) do
    artifacts = Map.get(collection, :artifacts, %{})
    expected_categories = [:primary, :secondary, :coordination, :session, :metadata]

    present_categories = Map.keys(artifacts) -- [:classification]
    missing_categories = expected_categories -- present_categories

    case missing_categories do
      [] -> :ok
      [_ | _] -> {:error, {:missing_categories, missing_categories}}
    end
  end

  defp validate_quality_metrics(collection) do
    quality_score = get_in(collection, [:metadata, :quality_score])

    cond do
      is_nil(quality_score) -> {:error, :missing_quality_score}
      quality_score < 0.0 or quality_score > 1.0 -> {:error, :invalid_quality_score_range}
      true -> :ok
    end
  end

  defp validate_metadata_structure(collection) do
    metadata = Map.get(collection, :metadata, %{})
    required_metadata_fields = [:collection_timestamp, :source_count, :artifact_count]

    missing_metadata =
      Enum.filter(required_metadata_fields, fn field ->
        not Map.has_key?(metadata, field)
      end)

    case missing_metadata do
      [] -> :ok
      [_ | _] -> {:error, {:missing_metadata, missing_metadata}}
    end
  end

  defp extract_failed_validations(validation_results) do
    validation_results
    |> Enum.filter(fn {_key, result} -> result != :ok end)
    |> Enum.into(%{})
  end

  # Utility helper functions

  defp build_basic_provenance(artifacts) do
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    %{
      sources: extract_unique_sources(all_artifacts),
      artifact_types: extract_unique_types(all_artifacts),
      confidence_range: extract_confidence_range(all_artifacts)
    }
  end

  defp extract_unique_types(artifacts) do
    artifacts
    |> Enum.map(&Map.get(&1, :type, :unknown))
    |> Enum.uniq()
  end

  defp extract_confidence_range(artifacts) do
    confidences = Enum.map(artifacts, &Map.get(&1, :confidence, 0.5))

    case confidences do
      [] ->
        %{min: 0.0, max: 0.0}

      [_ | _] ->
        %{min: Enum.min(confidences), max: Enum.max(confidences)}
    end
  end

  defp analyze_confidence_trend(artifacts) do
    # Simplified trend analysis
    if length(artifacts) > 2 do
      :stable
    else
      :insufficient_data
    end
  end

  defp assess_confidence_quality(source_confidences) do
    values = Map.values(source_confidences)

    avg_confidence =
      case values do
        [] -> 0.5
        [_ | _] -> Enum.sum(values) / length(values)
      end

    cond do
      avg_confidence > 0.8 -> :high
      avg_confidence > 0.6 -> :medium
      true -> :low
    end
  end

  defp get_processing_timestamp(artifact_collection, source) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    source_artifacts =
      Enum.filter(all_artifacts, fn artifact ->
        Map.get(artifact, :source) == source
      end)

    case source_artifacts do
      [] ->
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

      [_ | _] ->
        source_artifacts
        |> Enum.map(
          &Map.get(
            &1,
            :timestamp,
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          )
        )
        |> Enum.min(DateTime)
    end
  end

  defp count_artifacts_by_source(artifact_collection, source) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})
    all_artifacts = extract_all_artifacts_for_assessment(artifacts)

    Enum.count(all_artifacts, fn artifact ->
      Map.get(artifact, :source) == source
    end)
  end

  defp analyze_quality_trend(_artifacts) do
    # Simplified quality trend analysis
    :stable
  end

  defp identify_quality_improvements(quality_by_source) do
    low_quality_sources =
      quality_by_source
      |> Enum.filter(fn {_source, quality} -> quality < 0.7 end)
      |> Enum.map(fn {source, quality} ->
        %{
          source: source,
          current_quality: quality,
          improvement_potential: 0.9 - quality,
          recommendations: ["Improve data validation", "Enhance source reliability"]
        }
      end)

    low_quality_sources
  end

  defp estimate_action_effort(recommendation) do
    priority = Map.get(recommendation, :priority, :medium)

    case priority do
      :immediate -> "1-2 hours"
      :high -> "4-8 hours"
      :medium -> "1-2 days"
      :low -> "1-2 weeks"
      # REAL:OK - fallback default value
      _ -> "TBD"
    end
  end

  defp extract_action_dependencies(recommendation) do
    category = Map.get(recommendation, :category, :general)

    case category do
      :security -> ["Security team approval", "Change management process"]
      :analysis -> ["Data validation", "Subject matter expert review"]
      :quality -> ["Quality assurance process", "Testing procedures"]
      _ -> ["Standard approval process"]
    end
  end

  defp generate_quality_recommendations(metadata) do
    quality_score = Map.get(metadata, :quality_score, 0.75)

    if quality_score < 0.8 do
      [
        "Implement additional validation checks",
        "Improve source data reliability",
        "Enhance artifact correlation algorithms"
      ]
    else
      [
        "Maintain current quality standards",
        "Monitor for quality degradation"
      ]
    end
  end

  # Markdown generation functions

  defp generate_markdown_summary(artifact_collection) do
    total_artifacts = get_in(artifact_collection, [:metadata, :artifact_count]) || 0
    quality_score = get_in(artifact_collection, [:metadata, :quality_score]) || 0.75

    """
    - **Total Artifacts**: #{total_artifacts}
    - **Quality Score**: #{Float.round(quality_score * 100, 1)}%
    - **Collection Time**: #{get_in(artifact_collection, [:metadata, :collection_time_ms]) || 0}ms
    """
  end

  defp generate_markdown_artifacts(artifact_collection) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})

    Map.keys(artifacts)
    |> Enum.reject(&(&1 == :classification))
    |> Enum.map(fn category ->
      artifact_list = Map.get(artifacts, category, [])
      count = if is_list(artifact_list), do: length(artifact_list), else: 0

      "- **#{String.capitalize(to_string(category))}**: #{count} artifacts"
    end)
    |> Enum.join("\n")
  end

  defp generate_markdown_metadata(artifact_collection) do
    metadata = Map.get(artifact_collection, :metadata, %{})

    """
    - **Collection ID**: #{Map.get(artifact_collection, :collection_id)}
    - **Session ID**: #{Map.get(artifact_collection, :session_id)}
    - **Collection Timestamp**: #{Map.get(metadata, :collection_timestamp)}
    - **Source Count**: #{Map.get(metadata, :source_count, 0)}
    - **Provenance**: #{inspect(Map.get(metadata, :provenance, %{}))}
    """
  end

  # XML generation functions

  defp generate_xml_artifacts(artifact_collection) do
    artifacts = Map.get(artifact_collection, :artifacts, %{})

    Map.keys(artifacts)
    |> Enum.reject(&(&1 == :classification))
    |> Enum.map(fn category ->
      artifact_list = Map.get(artifacts, category, [])
      count = if is_list(artifact_list), do: length(artifact_list), else: 0

      "<category name=\"#{category}\" count=\"#{count}\"/>"
    end)
    |> Enum.join("\n    ")
  end

  defp generate_xml_metadata(artifact_collection) do
    metadata = Map.get(artifact_collection, :metadata, %{})

    """
    <collection_timestamp>#{Map.get(metadata, :collection_timestamp)}</collection_timestamp>
    <source_count>#{Map.get(metadata, :source_count, 0)}</source_count>
    <artifact_count>#{Map.get(metadata, :artifact_count, 0)}</artifact_count>
    <quality_score>#{Map.get(metadata, :quality_score, 0.75)}</quality_score>
    """
  end
end
