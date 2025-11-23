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
  @spec report_to_artifact(EpistemicReport.t(), String.t()) :: {:ok, Artifact.t()} | {:error, term()}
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

      Logger.info("Built orchestration context for run #{run.id} (#{length(jobs)} jobs, #{length(artifacts)} artifacts)")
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
  @spec start_investigation_workflow(Case.t()) :: {:ok, orchestration_context()} | {:error, term()}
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
          {:ok, execution_result, updated_ir_context} = execute_ir_pvm_reasoning(
            running_job,
            ir_context,
            context
          )

          # Step 3: Save updated IR state back to SessionContext
          {:ok, _updated_session_context} = save_ir_execution_results(
            session_context,
            updated_ir_context,
            execution_result
          )

          # Step 4: Create comprehensive artifacts
          artifacts = create_ir_execution_artifacts(running_job, execution_result, updated_ir_context)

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
              Logger.info("IR/PVM job #{job.id} completed successfully with #{length(artifacts)} artifacts")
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
        if url != "", do: " - #{url}", else: "" <>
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

  defp execute_ir_evaluation(%Job{} = job, context) do
    # Mock IR evaluation - in production this would call the actual IR/PVM engine
    %{
      job_id: job.id,
      evaluation_type: :mock_ir_evaluation,
      context: context,
      result: %{
        status: :completed,
        output: "Mock IR evaluation result",
        confidence: 0.85
      }
    }
  end

  defp calculate_job_duration(%Job{started_at: started_at}) when is_nil(started_at), do: 0

  defp calculate_job_duration(%Job{started_at: started_at}) do
    DateTime.diff(DateTime.utc_now(), started_at, :millisecond)
  end
end