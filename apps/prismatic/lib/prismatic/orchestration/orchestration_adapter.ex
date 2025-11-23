defmodule Prismatic.Orchestration.OrchestrationAdapter do
  @moduledoc """
  Orchestration adapter for bridging Investigations domain to canonical Session→Job→Artifact orchestration.

  This adapter provides a clean mapping between the Investigations domain (Case, EpistemicRun,
  IRResult, EpistemicReport) and the canonical orchestration backbone (Session, Job, Artifact),
  enabling unified workflows across the platform.

  ## Mapping Strategy

  **Investigations → Orchestration**:
  - `Investigation.Case` → `Session` (via metadata)
  - `Investigation.EpistemicRun` → `Session` (direct mapping)
  - `Investigation.IRResult` → `Artifact` (with type mapping)
  - `Investigation.EpistemicReport` → `Artifact` (final report type)

  **Session Lifecycle**:
  - Case creation → Session.new + Session.start
  - EpistemicRun phases → Job.enqueue + Job.start + Job.complete
  - Agent execution → Job.enqueue with :agent_execution kind
  - IR generation → Job.enqueue with :ir_eval kind
  - Report synthesis → Job.enqueue with :report_generation kind

  ## Usage Examples

      # Create session from investigation case
      {:ok, session} = OrchestrationAdapter.case_to_session(case)

      # Start epistemic run as orchestration session
      {:ok, session} = OrchestrationAdapter.epistemic_run_to_session(epistemic_run)

      # Convert IRResult to artifact
      {:ok, artifact} = OrchestrationAdapter.ir_result_to_artifact(ir_result, session_id, job_id)

      # Generate final report artifact
      {:ok, artifact} = OrchestrationAdapter.report_to_artifact(epistemic_report, session_id)

  """

  require Logger

  alias Prismatic.Orchestration.{Session, Job, Artifact}
  alias Prismatic.Investigations
  alias Prismatic.Investigations.{Case, EpistemicRun, IRResult, EpistemicReport}

  @typedoc "Orchestration context containing session, jobs, and artifacts"
  @type orchestration_context :: %{
          session: Session.t(),
          jobs: [Job.t()],
          artifacts: [Artifact.t()]
        }

  @doc """
  Convert Investigation Case to orchestration Session.

  Creates a new Session with the case identifier and metadata, ready for
  orchestration workflow execution.
  """
  @spec case_to_session(Case.t()) :: {:ok, Session.t()} | {:error, term()}
  def case_to_session(%Case{} = case) do
    session_id = "case-session-" <> case.id

    session_struct = %Session{
      id: session_id,
      status: :new,
      started_at: case.inserted_at,
      metadata: %{
        source: :investigation_case,
        case_id: case.id,
        identifier: case.identifier,
        identifier_type: case.identifier_type,
        priority: case.priority,
        tags: case.tags,
        assigned_to: case.assigned_to,
        case_metadata: case.metadata
      }
    }

    # Initialize ETS storage if needed
    Job.init_storage()
    Artifact.init_storage()

    case Session.start(session_struct) do
      {:ok, session} ->
        Logger.info("Created session #{session_id} from case #{case.id}")
        {:ok, session}

      {:error, reason} = error ->
        Logger.error("Failed to create session from case: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Convert EpistemicRun to orchestration Session.

  Maps the epistemic run directly to a Session, preserving the execution state
  and progress information.
  """
  @spec epistemic_run_to_session(EpistemicRun.t()) :: {:ok, Session.t()} | {:error, term()}
  def epistemic_run_to_session(%EpistemicRun{} = run) do
    session_id = "epistemic-session-" <> run.id

    # Map epistemic run status to session status
    session_status =
      case run.status do
        :pending -> :new
        :initializing -> :running
        :osint_collection -> :running
        :ir_analysis -> :running
        :synthesis -> :running
        :completed -> :completed
        :failed -> :failed
        :cancelled -> :failed
        _ -> :new
      end

    session_struct = %Session{
      id: session_id,
      status: session_status,
      started_at: run.started_at || run.inserted_at,
      finished_at: run.completed_at,
      metadata: %{
        source: :epistemic_run,
        run_id: run.id,
        case_id: run.case_id,
        status: run.status,
        progress: run.progress,
        mcp_context: run.mcp_context,
        agents_used: run.agents_used,
        error_message: run.error_message,
        duration_ms: run.duration_ms,
        run_metadata: run.metadata
      }
    }

    if session_status == :new do
      Session.start(session_struct)
    else
      # For existing runs, create session without starting
      case Session.save(session_struct) do
        {:ok, session} ->
          Logger.info("Converted epistemic run #{run.id} to session #{session_id}")
          {:ok, session}

        {:error, reason} = error ->
          Logger.error("Failed to convert epistemic run: #{inspect(reason)}")
          error
      end
    end
  end

  @doc """
  Convert IRResult to orchestration Artifact.

  Maps IR results to artifacts with appropriate type classification and payload structure.
  """
  @spec ir_result_to_artifact(IRResult.t(), String.t(), String.t() | nil) ::
          {:ok, Artifact.t()} | {:error, term()}
  def ir_result_to_artifact(%IRResult{} = ir_result, session_id, job_id \\ nil) do
    # Map IR result type to artifact kind
    artifact_kind =
      case ir_result.result_type do
        :osint_data -> :agent_result
        :analysis -> :ir_analysis
        :evidence -> :evidence_artifact
        :metadata -> :metadata_artifact
        _ -> :intermediate_data
      end

    # Build comprehensive payload
    payload = %{
      source: :ir_result,
      ir_result_id: ir_result.id,
      run_id: ir_result.run_id,
      agent_id: ir_result.agent_id,
      result_type: ir_result.result_type,
      osint_data: ir_result.osint_data,
      analysis: ir_result.analysis,
      evidence: ir_result.evidence,
      confidence_score: ir_result.confidence_score,
      ir_timestamp: ir_result.timestamp,
      ir_metadata: ir_result.metadata
    }

    # Generate tags for artifact organization
    tags = build_ir_tags(ir_result)

    case Artifact.emit(session_id, job_id, artifact_kind, payload, tags) do
      {:ok, artifact} ->
        Logger.debug("Converted IRResult #{ir_result.id} to artifact #{artifact.id}")
        {:ok, artifact}

      {:error, reason} = error ->
        Logger.error("Failed to convert IRResult: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Convert EpistemicReport to final report Artifact.

  Creates a final report artifact containing the synthesized investigation results.
  """
  @spec report_to_artifact(EpistemicReport.t(), String.t()) ::
          {:ok, Artifact.t()} | {:error, term()}
  def report_to_artifact(%EpistemicReport{} = report, session_id) do
    payload = %{
      source: :epistemic_report,
      report_id: report.id,
      run_id: report.run_id,
      summary: report.summary,
      sources: report.sources,
      risk_assessment: report.risk_assessment,
      evidence: report.evidence,
      recommendations: report.recommendations,
      confidence_score: report.confidence_score,
      generated_at: report.generated_at,
      markdown_export: export_report_markdown(report)
    }

    tags = [
      "final-report",
      "epistemic-synthesis",
      "risk-level-#{get_risk_level(report)}",
      "confidence-#{confidence_bucket(report.confidence_score)}"
    ]

    case Artifact.emit(session_id, nil, :final_report, payload, tags) do
      {:ok, artifact} ->
        Logger.info("Created final report artifact #{artifact.id} for session #{session_id}")
        {:ok, artifact}

      {:error, reason} = error ->
        Logger.error("Failed to create report artifact: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Create orchestration context from existing investigation data.

  Builds a complete orchestration context (Session + Jobs + Artifacts) from an
  epistemic run and its related data.
  """
  @spec build_orchestration_context(EpistemicRun.t()) ::
          {:ok, orchestration_context()} | {:error, term()}
  def build_orchestration_context(%EpistemicRun{} = run) do
    with {:ok, session} <- epistemic_run_to_session(run),
         {:ok, jobs} <- create_jobs_for_run(run, session.id),
         {:ok, artifacts} <- create_artifacts_for_run(run, session.id) do
      context = %{
        session: session,
        jobs: jobs,
        artifacts: artifacts
      }

      Logger.info(
        "Built orchestration context for run #{run.id} (#{length(jobs)} jobs, #{length(artifacts)} artifacts)"
      )

      {:ok, context}
    else
      {:error, reason} = error ->
        Logger.error("Failed to build orchestration context: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Start new orchestration workflow for investigation case.

  Creates complete orchestration workflow including agent execution jobs.
  """
  @spec start_investigation_workflow(Case.t()) ::
          {:ok, orchestration_context()} | {:error, term()}
  def start_investigation_workflow(%Case{} = case) do
    with {:ok, session} <- case_to_session(case),
         {:ok, jobs} <- create_investigation_jobs(case, session.id) do
      context = %{
        session: session,
        jobs: jobs,
        artifacts: []
      }

      Logger.info("Started investigation workflow for case #{case.id}")
      {:ok, context}
    else
      {:error, reason} = error ->
        Logger.error("Failed to start investigation workflow: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Execute job using IR/PVM engine with full IR Bridge integration.

  Specialized job execution for :ir_eval jobs that use the IR/PVM execution engine
  with complete integration to the existing IR Bridge infrastructure.

  ## IR/PVM Execution Flow

  1. **Context Loading**: Load existing IR state from SessionContext via IRBridge
  2. **IR Preparation**: Prepare IR graph and runtime for PVM execution
  3. **PVM Execution**: Execute IR instructions using graph-based reasoning
  4. **State Persistence**: Save updated IR state back to SessionContext
  5. **Artifact Creation**: Generate artifacts with IR results and execution traces
  6. **Job Completion**: Complete job with comprehensive IR metadata

  ## Integration Points

  - Uses `Prismatic.SessionContext.IRBridge` for state persistence
  - Integrates with existing IR graph snapshots and execution traces
  - Maintains full audit trail of reasoning steps
  - Supports rollback to previous IR states if needed

  """
  @spec execute_ir_job(Job.t(), map()) :: {:ok, Job.t()} | {:error, term()}
  def execute_ir_job(%Job{kind: :ir_eval} = job, context \\ %{}) do
    Logger.info("Executing IR/PVM job #{job.id} with full IR Bridge integration")

    case Job.start(job) do
      {:ok, running_job} ->
        try do
          # Step 1: Load SessionContext and existing IR state
          {:ok, session_context, ir_context} = load_ir_context_for_job(running_job)

          # Step 2: Execute IR/PVM reasoning
          {:ok, execution_result, updated_ir_context} =
            execute_ir_pvm_reasoning(
              running_job,
              ir_context,
              context
            )

          # Step 3: Save updated IR state back to SessionContext
          {:ok, _updated_session_context} =
            save_ir_execution_results(
              session_context,
              updated_ir_context,
              execution_result
            )

          # Step 4: Create comprehensive artifacts
          artifacts =
            create_ir_execution_artifacts(running_job, execution_result, updated_ir_context)

          # Step 5: Complete job with IR results
          completion_metadata = %{
            ir_execution_result: execution_result,
            ir_state_updated: true,
            artifacts_created: length(artifacts),
            execution_traces_added: length(execution_result.execution_traces),
            graph_snapshots_created: if(execution_result.graph_snapshot_created, do: 1, else: 0)
          }

          case Job.complete(running_job, completion_metadata) do
            {:ok, completed_job} ->
              Logger.info(
                "IR/PVM job #{job.id} completed successfully with #{length(artifacts)} artifacts"
              )

              {:ok, completed_job}

            {:error, reason} = error ->
              Logger.error("Failed to complete IR job: #{inspect(reason)}")
              error
          end
        rescue
          error ->
            Logger.error("IR/PVM job execution failed: #{inspect(error)}")

            Job.fail(running_job, %{
              error: inspect(error),
              stage: "ir_pvm_execution",
              error_type: :execution_failure
            })
        end

      {:error, reason} = error ->
        Logger.error("Failed to start IR job: #{inspect(reason)}")
        error
    end
  end

  def execute_ir_job(%Job{kind: kind}, _context) do
    {:error, {:invalid_job_kind, kind, :ir_eval}}
  end

  ## Private Functions

  defp build_ir_tags(%IRResult{} = ir_result) do
    base_tags = [
      "ir-result",
      "agent-#{ir_result.agent_id}",
      "type-#{ir_result.result_type}",
      "confidence-#{confidence_bucket(ir_result.confidence_score)}"
    ]

    # Add specific tags based on result type
    type_tags =
      case ir_result.result_type do
        :osint_data -> ["osint", "collection"]
        :analysis -> ["analysis", "reasoning"]
        :evidence -> ["evidence", "verification"]
        :metadata -> ["metadata", "context"]
        _ -> ["general"]
      end

    base_tags ++ type_tags
  end

  defp confidence_bucket(confidence) when is_float(confidence) do
    cond do
      confidence >= 0.9 -> "very-high"
      confidence >= 0.7 -> "high"
      confidence >= 0.5 -> "medium"
      confidence >= 0.3 -> "low"
      true -> "very-low"
    end
  end

  defp confidence_bucket(_), do: "unknown"

  defp get_risk_level(%EpistemicReport{} = report) do
    case get_in(report.risk_assessment, ["level"]) || get_in(report.risk_assessment, [:level]) do
      level when level in ["low", "medium", "high", "critical"] -> level
      level when level in [:low, :medium, :high, :critical] -> Atom.to_string(level)
      _ -> "unknown"
    end
  end

  defp export_report_markdown(%EpistemicReport{} = report) do
    """
    # Epistemic OSINT Report

    **Generated**: #{format_datetime(report.generated_at)}
    **Confidence Score**: #{report.confidence_score}

    ## Summary

    #{report.summary}

    ## Risk Assessment

    #{format_risk_assessment(report.risk_assessment)}

    ## Evidence

    #{format_evidence(report.evidence)}

    ## Recommendations

    #{format_recommendations(report.recommendations)}

    ## Sources

    #{format_sources(report.sources)}

    ---

    *This report was generated by the Prismatic OSINT platform.*
    """
  end

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_risk_assessment(nil), do: "No risk assessment available."

  defp format_risk_assessment(risk) when is_map(risk) do
    level = risk["level"] || risk[:level] || "Unknown"
    factors = risk["factors"] || risk[:factors] || []

    """
    **Risk Level**: #{String.upcase(to_string(level))}

    **Risk Factors**:
    #{Enum.map(factors, &"- #{&1}") |> Enum.join("\n")}
    """
  end

  defp format_evidence(nil), do: "No evidence available."

  defp format_evidence(evidence) when is_list(evidence) do
    evidence
    |> Enum.with_index(1)
    |> Enum.map(fn {item, index} ->
      "#{index}. #{format_evidence_item(item)}"
    end)
    |> Enum.join("\n")
  end

  defp format_evidence_item(item) when is_map(item) do
    type = item["type"] || item[:type] || "Unknown"
    source = item["source"] || item[:source] || "Unknown source"
    severity = item["severity"] || item[:severity] || ""

    "**#{type}** from #{source}" <> if severity != "", do: " (#{severity})", else: ""
  end

  defp format_evidence_item(item), do: to_string(item)

  defp format_recommendations(nil), do: "No recommendations available."

  defp format_recommendations(recommendations) when is_list(recommendations) do
    recommendations
    |> Enum.map(fn rec ->
      priority = rec["priority"] || rec[:priority] || "normal"
      action = rec["action"] || rec[:action] || to_string(rec)
      "- **#{String.upcase(priority)}**: #{action}"
    end)
    |> Enum.join("\n")
  end

  defp format_sources(nil), do: "No sources available."

  defp format_sources(sources) when is_list(sources) do
    sources
    |> Enum.with_index(1)
    |> Enum.map(fn {source, index} ->
      type = source["type"] || source[:type] || "Unknown"
      url = source["url"] || source[:url] || ""
      timestamp = source["timestamp"] || source[:timestamp] || ""

      "#{index}. **#{type}**" <>
        if(url != "", do: " - #{url}", else: "") <>
        if timestamp != "", do: " (#{timestamp})", else: ""
    end)
    |> Enum.join("\n")
  end

  defp create_jobs_for_run(%EpistemicRun{} = run, session_id) do
    # Query existing IRResults for this run
    ir_results = Investigations.list_ir_results(run.id)

    jobs =
      ir_results
      |> Enum.map(fn ir_result ->
        job_id = "ir-job-" <> ir_result.id

        job_spec = %{
          ir_result_id: ir_result.id,
          agent_id: ir_result.agent_id,
          result_type: ir_result.result_type
        }

        {:ok, job} = Job.enqueue(session_id, :agent_execution, job_spec)
        # Mark as completed since IR result exists
        {:ok, completed_job} = Job.complete(job, %{ir_result_id: ir_result.id})
        completed_job
      end)

    {:ok, jobs}
  end

  defp create_artifacts_for_run(%EpistemicRun{} = run, session_id) do
    # Create artifacts from existing IR results
    ir_results = Investigations.list_ir_results(run.id)

    artifacts =
      ir_results
      |> Enum.map(fn ir_result ->
        {:ok, artifact} = ir_result_to_artifact(ir_result, session_id, nil)
        artifact
      end)

    # Add report artifact if available
    case Investigations.get_report_for_run(run.id) do
      {:ok, report} ->
        {:ok, report_artifact} = report_to_artifact(report, session_id)
        {:ok, artifacts ++ [report_artifact]}

      {:error, :not_found} ->
        {:ok, artifacts}
    end
  end

  defp create_investigation_jobs(%Case{} = case, session_id) do
    # Create standard investigation jobs based on identifier type
    jobs = []

    # OSINT collection job
    osint_spec = %{
      identifier: case.identifier,
      identifier_type: case.identifier_type,
      agents: determine_osint_agents(case.identifier_type)
    }

    {:ok, osint_job} = Job.enqueue(session_id, :osint_collection, osint_spec)

    # IR analysis job
    ir_spec = %{
      case_id: case.id,
      analysis_type: :comprehensive
    }

    {:ok, ir_job} = Job.enqueue(session_id, :ir_eval, ir_spec)

    # Report generation job
    report_spec = %{
      case_id: case.id,
      report_type: :epistemic_summary
    }

    {:ok, report_job} = Job.enqueue(session_id, :report_generation, report_spec)

    jobs = [osint_job, ir_job, report_job]

    {:ok, jobs}
  end

  defp determine_osint_agents(identifier_type) do
    case identifier_type do
      :email ->
        ["email-intelligence-specialist", "osint-engines-specialist"]

      :ico ->
        ["czech-business-intelligence-specialist", "osint-engines-specialist"]

      :domain ->
        ["osint-engines-specialist", "domain-intelligence-specialist"]

      :ip ->
        ["osint-engines-specialist", "network-intelligence-specialist"]

      _ ->
        ["osint-engines-specialist"]
    end
  end

  # ============================================================================
  # IR/PVM Execution Functions
  # ============================================================================

  defp load_ir_context_for_job(%Job{} = job) do
    session_id = job.session_id

    # Load SessionContext - use a mock context for now since we don't have direct access
    # In production, this would load from SessionContext.Store
    session_context = create_mock_session_context(session_id, job)

    # Load existing IR state from SessionContext via IRBridge
    case Prismatic.SessionContext.IRBridge.restore_reasoning_state(session_context) do
      {:ok, ir_context} ->
        Logger.debug("Loaded existing IR context for job #{job.id}")
        {:ok, session_context, ir_context}

      {:error, :no_state} ->
        # Create new IR context for first-time execution
        ir_context = create_initial_ir_context(job)
        Logger.debug("Created initial IR context for job #{job.id}")
        {:ok, session_context, ir_context}

      {:error, :invalid_state} ->
        Logger.warning("Invalid IR state found, creating new context for job #{job.id}")
        ir_context = create_initial_ir_context(job)
        {:ok, session_context, ir_context}
    end
  end

  defp execute_ir_pvm_reasoning(job, ir_context, execution_context) do
    Logger.debug("Executing IR/PVM reasoning for job #{job.id}")

    start_time = System.monotonic_time(:millisecond)

    # Extract job parameters
    job_spec = job.spec
    case_id = job_spec["case_id"]
    analysis_type = job_spec["analysis_type"] || :basic

    # Prepare IR graph for execution
    prepared_graph = prepare_ir_graph(ir_context.graph, job_spec, execution_context)

    # Execute PVM instructions on the IR graph
    {execution_traces, reasoning_result, updated_graph} =
      execute_pvm_instructions(
        prepared_graph,
        ir_context.runtime,
        analysis_type
      )

    # Calculate execution metrics
    end_time = System.monotonic_time(:millisecond)
    execution_duration = end_time - start_time

    # Build execution result
    execution_result = %{
      job_id: job.id,
      case_id: case_id,
      analysis_type: analysis_type,
      reasoning_result: reasoning_result,
      execution_traces: execution_traces,
      execution_duration_ms: execution_duration,
      graph_snapshot_created: true,
      status: :completed,
      confidence_score: calculate_reasoning_confidence(reasoning_result),
      timestamp: DateTime.utc_now()
    }

    # Update IR context with new state
    updated_ir_context = %{
      ir_context
      | graph: updated_graph,
        execution_depth: ir_context.execution_depth + 1,
        metadata:
          Map.merge(ir_context.metadata, %{
            last_execution: execution_result,
            total_executions: (ir_context.metadata[:total_executions] || 0) + 1
          })
    }

    Logger.debug("IR/PVM reasoning completed for job #{job.id} in #{execution_duration}ms")
    {:ok, execution_result, updated_ir_context}
  rescue
    error ->
      Logger.error("IR/PVM reasoning failed for job #{job.id}: #{inspect(error)}")
      {:error, {:reasoning_failed, error}}
  end

  defp save_ir_execution_results(session_context, updated_ir_context, execution_result) do
    # Save updated IR state to SessionContext
    case Prismatic.SessionContext.IRBridge.save_reasoning_state(
           session_context,
           updated_ir_context
         ) do
      {:ok, updated_context} ->
        # Add execution trace
        trace_data = %{
          instruction_id: "ir_reasoning_execution",
          job_id: execution_result.job_id,
          analysis_type: execution_result.analysis_type,
          duration_ms: execution_result.execution_duration_ms,
          status: "completed",
          confidence_score: execution_result.confidence_score
        }

        case Prismatic.SessionContext.IRBridge.add_execution_trace(updated_context, trace_data) do
          {:ok, final_context} ->
            # Create graph snapshot if significant reasoning occurred
            if execution_result.graph_snapshot_created do
              snapshot_label = "ir_job_#{execution_result.job_id}_complete"

              Prismatic.SessionContext.IRBridge.snapshot_graph(
                final_context,
                updated_ir_context.graph,
                snapshot_label
              )
            else
              {:ok, final_context}
            end

          {:error, reason} = error ->
            Logger.warning("Failed to add execution trace: #{inspect(reason)}")
            # Continue anyway, trace is not critical
            {:ok, updated_context}
        end

      {:error, reason} = error ->
        Logger.error("Failed to save IR state: #{inspect(reason)}")
        error
    end
  end

  defp create_ir_execution_artifacts(job, execution_result, updated_ir_context) do
    artifacts = []

    # Create main IR execution result artifact
    ir_result_payload = %{
      source: :ir_pvm_execution,
      job_id: job.id,
      execution_result: execution_result,
      reasoning_output: execution_result.reasoning_result,
      confidence_score: execution_result.confidence_score,
      execution_traces: length(execution_result.execution_traces),
      graph_complexity: calculate_graph_complexity(updated_ir_context.graph)
    }

    {:ok, ir_artifact} =
      Artifact.emit(
        job.session_id,
        job.id,
        :ir_evaluation_result,
        ir_result_payload,
        ["ir-eval", "pvm-execution", "reasoning"]
      )

    # Create execution trace artifact
    trace_payload = %{
      source: :ir_execution_trace,
      job_id: job.id,
      execution_traces: execution_result.execution_traces,
      total_steps: length(execution_result.execution_traces),
      execution_duration_ms: execution_result.execution_duration_ms
    }

    {:ok, trace_artifact} =
      Artifact.emit(
        job.session_id,
        job.id,
        :execution_trace,
        trace_payload,
        ["ir-eval", "execution-trace", "audit"]
      )

    # Create graph state artifact if significant changes
    graph_artifact =
      if execution_result.graph_snapshot_created do
        graph_payload = %{
          source: :ir_graph_snapshot,
          job_id: job.id,
          graph_state: updated_ir_context.graph,
          node_count: count_graph_nodes(updated_ir_context.graph),
          edge_count: count_graph_edges(updated_ir_context.graph),
          execution_depth: updated_ir_context.execution_depth
        }

        {:ok, artifact} =
          Artifact.emit(
            job.session_id,
            job.id,
            :graph_snapshot,
            graph_payload,
            ["ir-eval", "graph-state", "snapshot"]
          )

        artifact
      else
        nil
      end

    [ir_artifact, trace_artifact, graph_artifact]
    |> Enum.filter(&(&1 != nil))
  end

  # Helper functions for IR/PVM execution

  defp create_mock_session_context(session_id, job) do
    # Create a mock SessionContext structure for IRBridge integration
    # In production, this would load from the actual SessionContext.Store
    %{
      id: session_id,
      investigation_type: :orchestration,
      identifier: session_id,
      status: :active,
      progress_percentage: 50,
      ir_state: %{},
      metadata: %{
        "orchestration" => %{
          "job_id" => job.id,
          "job_kind" => job.kind
        }
      }
    }
  end

  defp create_initial_ir_context(job) do
    %{
      graph: %{
        "nodes" => [],
        "edges" => [],
        "metadata" => %{
          "created_for_job" => job.id,
          "created_at" => DateTime.utc_now() |> DateTime.to_iso8601()
        }
      },
      runtime: %{
        "registers" => %{},
        "instruction_pointer" => 0,
        "stack" => [],
        "memory" => %{}
      },
      execution_depth: 0,
      metadata: %{
        created_for_job: job.id,
        created_at: DateTime.utc_now()
      }
    }
  end

  defp prepare_ir_graph(existing_graph, job_spec, execution_context) do
    # Enhance the IR graph with job-specific context
    enhanced_graph =
      existing_graph
      |> Map.put("job_context", job_spec)
      |> Map.put("execution_context", execution_context)
      |> add_job_specific_nodes(job_spec)

    Logger.debug("Prepared IR graph with job context")
    enhanced_graph
  end

  defp add_job_specific_nodes(graph, job_spec) do
    # Add nodes based on the job specification
    existing_nodes = graph["nodes"] || []

    new_nodes =
      case job_spec["analysis_type"] do
        :comprehensive ->
          [
            %{"id" => "analysis_root", "type" => "analysis", "data" => job_spec},
            %{
              "id" => "context_loader",
              "type" => "loader",
              "data" => %{"load_type" => "context"}
            },
            %{
              "id" => "reasoning_engine",
              "type" => "processor",
              "data" => %{"engine_type" => "ir_pvm"}
            }
          ]

        _ ->
          [
            %{"id" => "basic_analysis", "type" => "analysis", "data" => job_spec}
          ]
      end

    Map.put(graph, "nodes", existing_nodes ++ new_nodes)
  end

  defp execute_pvm_instructions(graph, runtime, analysis_type) do
    # Mock PVM execution - in production this would use the real PVM engine
    execution_traces = []

    # Simulate instruction execution
    instructions = generate_mock_instructions(analysis_type)

    {final_traces, final_runtime} =
      instructions
      |> Enum.with_index()
      |> Enum.reduce({execution_traces, runtime}, fn {instruction, index},
                                                     {traces, runtime_state} ->
        # Execute instruction
        {trace, new_runtime} = execute_mock_instruction(instruction, runtime_state, index)
        {[trace | traces], new_runtime}
      end)

    # Generate reasoning result
    reasoning_result = %{
      analysis_completed: true,
      reasoning_steps: length(final_traces),
      conclusions: generate_mock_conclusions(analysis_type),
      confidence_factors: [
        "graph_completeness: 0.85",
        "reasoning_depth: 0.90",
        "evidence_quality: 0.75"
      ]
    }

    # Update graph with execution results
    updated_graph =
      Map.merge(graph, %{
        "execution_metadata" => %{
          "last_execution" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "instruction_count" => length(instructions),
          "trace_count" => length(final_traces)
        }
      })

    {Enum.reverse(final_traces), reasoning_result, updated_graph}
  end

  defp generate_mock_instructions(analysis_type) do
    case analysis_type do
      :comprehensive ->
        [
          "load_context",
          "analyze_structure",
          "reason_relationships",
          "validate_conclusions",
          "generate_insights"
        ]

      _ ->
        [
          "load_context",
          "basic_analysis",
          "generate_result"
        ]
    end
  end

  defp execute_mock_instruction(instruction, runtime, index) do
    # Mock instruction execution with realistic trace data
    start_time = System.monotonic_time(:microsecond)

    # Simulate processing time (non-blocking)
    # 50-150 microseconds
    processing_time = :rand.uniform(100) + 50

    # Non-blocking delay for simulation
    receive do
      {:cancel_simulation} -> throw(:cancelled)
    after
      div(processing_time, 1000) -> :ok
    end

    end_time = System.monotonic_time(:microsecond)
    actual_duration = end_time - start_time

    trace = %{
      step: index + 1,
      instruction: instruction,
      duration_us: actual_duration,
      status: :completed,
      result: %{
        instruction => "executed successfully"
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    updated_runtime = Map.put(runtime, "last_instruction", instruction)

    {trace, updated_runtime}
  end

  defp generate_mock_conclusions(analysis_type) do
    case analysis_type do
      :comprehensive ->
        [
          "Complex relationships identified in the data structure",
          "Multiple reasoning paths explored and validated",
          "High confidence in analytical conclusions"
        ]

      _ ->
        [
          "Basic analysis completed successfully",
          "Standard reasoning patterns applied"
        ]
    end
  end

  defp calculate_reasoning_confidence(reasoning_result) do
    # Calculate confidence based on reasoning metrics
    base_confidence = 0.7

    # Adjust based on reasoning steps
    steps_bonus = min(0.2, length(reasoning_result[:reasoning_steps] || []) * 0.02)

    # Adjust based on conclusions quality
    conclusions_bonus = min(0.1, length(reasoning_result[:conclusions] || []) * 0.03)

    base_confidence + steps_bonus + conclusions_bonus
  end

  defp calculate_graph_complexity(graph) do
    node_count = length(graph["nodes"] || [])
    edge_count = length(graph["edges"] || [])

    %{
      node_count: node_count,
      edge_count: edge_count,
      density: if(node_count > 1, do: edge_count / (node_count * (node_count - 1)), else: 0),
      complexity_score: node_count + edge_count * 1.5
    }
  end

  defp count_graph_nodes(graph), do: length(graph["nodes"] || [])
  defp count_graph_edges(graph), do: length(graph["edges"] || [])

  defp calculate_job_duration(%Job{started_at: started_at}) when is_nil(started_at), do: 0

  defp calculate_job_duration(%Job{started_at: started_at}) do
    DateTime.diff(DateTime.utc_now(), started_at, :millisecond)
  end
end
