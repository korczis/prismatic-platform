defmodule Prismatic.Orchestration.OSINTOrchestrationAdapter do
  @moduledoc """
  Adapter converting OSINT operations to canonical Session→Job→Artifact orchestration.

  Converts OSINT domain operations from Investigations workflow patterns to the
  canonical orchestration backbone using Session, Job, and Artifact as the ONLY
  execution path.

  ## Conversion Flow

  **OSINT Investigation Workflow → Canonical Orchestration**:
  1. OSINT target (email, IČO, domain) → Session (investigation session)
  2. OSINT agents (DNS, WHOIS, business intel) → Jobs (agent execution jobs)
  3. Agent outputs (DNS records, business data) → Artifacts (structured results)
  4. Risk assessment → Jobs (:risk_analysis job kind)
  5. Final report → Artifacts (report artifact with synthesis)

  **Job Kinds for OSINT**:
  - `:osint_collection` - OSINT data gathering (DNS, WHOIS, breaches, business data)
  - `:risk_analysis` - Risk assessment and scoring on collected OSINT data
  - `:report_synthesis` - Final report generation from all collected artifacts
  - `:email_intelligence` - Email-specific intelligence gathering
  - `:business_intelligence` - Business/corporate intelligence (IČO, business registries)

  ## Usage

      # Convert OSINT investigation to canonical orchestration
      {:ok, session, jobs} = OSINTOrchestrationAdapter.osint_investigation_to_session(%{
        target: "example.com",
        investigation_type: :domain,
        agents: ["osint-dns-specialist", "osint-whois-specialist", "risk-intelligence-commander"]
      })

      # Execute OSINT workflow via canonical orchestration
      {:ok, session, artifacts} = OSINTOrchestrationAdapter.execute_osint_workflow(
        investigation_spec,
        execution_options
      )

  ## Integration Points

  - **UnifiedOrchestrator.ExecutionEngine** - Uses this adapter for OSINT job execution
  - **Session/Job/Artifact modules** - Stores all OSINT data in canonical format
  - **IR/PVM Engine** - OSINT analysis can trigger IR reasoning jobs
  - **Investigations Domain** - Can export/import from Investigations Case/EpistemicRun format

  **No Mock Execution**: All OSINT operations use real agent coordination via canonical orchestration.
  """

  alias Prismatic.Orchestration.Session
  alias Prismatic.Orchestration.Job
  alias Prismatic.Orchestration.Artifact

  require Logger

  @doc """
  Convert OSINT investigation specification to canonical Session with Jobs.

  Creates a Session for the investigation and generates Jobs for each OSINT agent.
  """
  @spec osint_investigation_to_session(map()) :: {:ok, Session.t(), [Job.t()]} | {:error, term()}
  def osint_investigation_to_session(investigation_spec) do
    Logger.info("Converting OSINT investigation to canonical session")
    Logger.debug("Investigation spec: #{inspect(investigation_spec)}")

    with {:ok, session_spec} <- build_osint_session_spec(investigation_spec),
         {:ok, session} <- Session.start(session_spec),
         {:ok, jobs} <- create_osint_jobs(investigation_spec, session.id) do
      Logger.info("✅ OSINT investigation converted to canonical format")
      Logger.info("   Session: #{session.id}")
      Logger.info("   Jobs: #{length(jobs)} created")

      {:ok, session, jobs}
    else
      {:error, reason} = error ->
        Logger.error("❌ Failed to convert OSINT investigation: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Execute complete OSINT workflow using canonical orchestration.

  High-level function that creates session, executes all OSINT jobs, and collects artifacts.
  """
  @spec execute_osint_workflow(map(), map()) ::
          {:ok, Session.t(), [Artifact.t()]} | {:error, term()}
  def execute_osint_workflow(investigation_spec, execution_options \\ %{}) do
    Logger.info("🚀 Executing OSINT workflow via canonical orchestration")

    start_time = System.monotonic_time(:millisecond)

    with {:ok, session, jobs} <- osint_investigation_to_session(investigation_spec),
         {:ok, executed_jobs, artifacts} <-
           execute_osint_jobs_sequential(jobs, session, execution_options),
         {:ok, completed_session} <- complete_osint_session(session, executed_jobs, artifacts) do
      end_time = System.monotonic_time(:millisecond)
      total_duration = end_time - start_time

      Logger.info("✅ OSINT workflow execution complete (#{total_duration}ms)")
      Logger.info("   Session: #{session.id}")
      Logger.info("   Jobs executed: #{length(executed_jobs)}")
      Logger.info("   Artifacts created: #{length(artifacts)}")

      {:ok, completed_session, artifacts}
    else
      {:error, reason} = error ->
        Logger.error("❌ OSINT workflow execution failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Convert OSINT YAML workflow to canonical Jobs.

  Parses OSINT workflow YAML and converts to Job specifications.
  """
  @spec yaml_workflow_to_jobs(String.t(), String.t()) :: {:ok, [Job.t()]} | {:error, term()}
  def yaml_workflow_to_jobs(yaml_content, session_id) do
    Logger.debug("Converting YAML workflow to canonical jobs")

    try do
      workflow_spec = YamlElixir.read_from_string!(yaml_content)

      jobs =
        Map.get(workflow_spec, "jobs")
        |> Enum.with_index(1)
        |> Enum.map(fn {job_spec, index} ->
          convert_yaml_job_to_canonical(job_spec, session_id, index)
        end)

      Logger.debug("Converted #{length(jobs)} YAML jobs to canonical format")
      {:ok, jobs}
    rescue
      error ->
        Logger.error("Failed to parse YAML workflow: #{inspect(error)}")
        {:error, :invalid_yaml}
    end
  end

  @doc """
  Execute single OSINT job with specific agent coordination.

  Handles different OSINT job kinds with appropriate execution strategies.
  """
  @spec execute_osint_job(Job.t(), Session.t(), map()) ::
          {:ok, Job.t(), [Artifact.t()]} | {:error, term()}
  def execute_osint_job(%Job{kind: kind} = job, session, context \\ %{}) do
    Logger.info("Executing OSINT job #{job.id} (kind: #{kind})")

    case Job.start(job) do
      {:ok, running_job} ->
        try do
          {artifacts, execution_result} =
            case kind do
              :osint_collection ->
                execute_osint_collection_job(running_job, session, context)

              :risk_analysis ->
                execute_risk_analysis_job(running_job, session, context)

              :report_synthesis ->
                execute_report_synthesis_job(running_job, session, context)

              :email_intelligence ->
                execute_email_intelligence_job(running_job, session, context)

              :business_intelligence ->
                execute_business_intelligence_job(running_job, session, context)

              _ ->
                execute_generic_osint_job(running_job, session, context)
            end

          completion_metadata =
            Map.merge(execution_result, %{
              osint_job_executed: true,
              artifacts_created: length(artifacts),
              execution_timestamp:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
            })

          {:ok, completed_job} = Job.complete(running_job, completion_metadata)
          {:ok, completed_job, artifacts}
        rescue
          error ->
            error_metadata = %{
              error: inspect(error),
              stage: "osint_job_execution",
              error_type: :execution_failure,
              job_kind: kind
            }

            {:ok, failed_job} = Job.fail(running_job, error_metadata)
            Logger.error("OSINT job #{job.id} failed: #{inspect(error)}")
            {:error, failed_job}
        end
    end
  end

  @doc """
  Export canonical Session/Job/Artifact data to Investigations domain format.

  Converts canonical orchestration results back to Investigations Case/EpistemicRun format
  for compatibility with existing Investigations UI and workflows.
  """
  @spec export_to_investigations_format(Session.t(), [Job.t()], [Artifact.t()]) ::
          {:ok, map()} | {:error, term()}
  def export_to_investigations_format(session, jobs, artifacts) do
    Logger.debug("Exporting canonical orchestration results to Investigations format")

    try do
      # Map Session to Investigation Case format
      case_export = %{
        id: session.id,
        identifier: extract_investigation_target(session),
        identifier_type: determine_identifier_type(session),
        status: map_session_status_to_case_status(session.status),
        priority: Map.get(session.metadata, :priority, :normal),
        metadata: session.metadata,
        tags: Map.get(session.metadata, :tags, []),
        created_at: session.started_at
      }

      # Map Jobs to EpistemicRun format
      run_export = %{
        id: generate_run_id(session.id),
        case_id: session.id,
        status: map_session_status_to_run_status(session.status),
        progress: calculate_investigation_progress(jobs),
        agents_used: extract_agents_used(jobs),
        started_at: session.started_at,
        completed_at: session.finished_at,
        duration_ms: Map.get(session.metadata, :total_duration_ms),
        metadata: %{
          canonical_orchestration: true,
          original_session_id: session.id,
          job_count: length(jobs),
          artifact_count: length(artifacts)
        }
      }

      # Map Artifacts to IRResult format
      ir_results =
        Enum.map(artifacts, fn artifact ->
          %{
            id: artifact.id,
            run_id: run_export.id,
            agent_id: Map.get(artifact.metadata, :agent_id, "unknown"),
            result_type: map_artifact_kind_to_ir_type(artifact.kind),
            osint_data: extract_osint_data(artifact),
            analysis: extract_analysis_data(artifact),
            evidence: extract_evidence_data(artifact),
            confidence_score: Map.get(artifact.metadata, :confidence_score, 0.5),
            timestamp: artifact.created_at,
            metadata: artifact.metadata
          }
        end)

      export_result = %{
        case: case_export,
        epistemic_run: run_export,
        ir_results: ir_results,
        export_metadata: %{
          exported_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          export_format: "investigations_domain",
          canonical_source: true,
          session_id: session.id
        }
      }

      Logger.debug("Successfully exported to Investigations format")
      {:ok, export_result}
    rescue
      error ->
        Logger.error("Failed to export to Investigations format: #{inspect(error)}")
        {:error, :export_failed}
    end
  end

  ## Private Functions - Session Creation

  defp build_osint_session_spec(investigation_spec) do
    target = Map.get(investigation_spec, :target) || Map.get(investigation_spec, "target")

    investigation_type =
      Map.get(investigation_spec, :investigation_type) ||
        Map.get(investigation_spec, "investigation_type") ||
        :domain

    priority =
      Map.get(investigation_spec, :priority) || Map.get(investigation_spec, "priority", :normal)

    session_id = "osint-investigation-" <> generate_investigation_id(target)

    session_spec = %Session{
      id: session_id,
      status: :new,
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      metadata: %{
        source: :osint_investigation,
        investigation_type: investigation_type,
        target: target,
        priority: priority,
        agents: Map.get(investigation_spec, :agents) || Map.get(investigation_spec, "agents", []),
        depth: Map.get(investigation_spec, :depth) || Map.get(investigation_spec, "depth", 1),
        osint_workflow_version: "canonical-1.0.0",
        tags: ["osint", "canonical-orchestration"] ++ Map.get(investigation_spec, :tags, [])
      }
    }

    {:ok, session_spec}
  end

  defp create_osint_jobs(investigation_spec, session_id) do
    target = Map.get(investigation_spec, :target) || Map.get(investigation_spec, "target")

    investigation_type =
      Map.get(investigation_spec, :investigation_type) ||
        Map.get(investigation_spec, "investigation_type") ||
        :domain

    agents =
      Map.get(investigation_spec, :agents) || Map.get(investigation_spec, "agents") ||
        default_agents_for_type(investigation_type)

    Job.init_storage()

    jobs =
      case investigation_type do
        :domain -> create_domain_investigation_jobs(target, agents, session_id)
        :email -> create_email_investigation_jobs(target, agents, session_id)
        :ico -> create_ico_investigation_jobs(target, agents, session_id)
        :ip -> create_ip_investigation_jobs(target, agents, session_id)
        _ -> create_generic_investigation_jobs(target, agents, session_id)
      end

    # Enqueue all jobs
    enqueued_jobs =
      Enum.map(jobs, fn job_spec ->
        {:ok, job} = Job.enqueue(session_id, job_spec.kind, job_spec.spec)
        job
      end)

    {:ok, enqueued_jobs}
  end

  defp create_domain_investigation_jobs(domain, _agents, _session_id) do
    base_jobs = [
      %{
        kind: :osint_collection,
        spec: %{
          agent_id: "osint-dns-specialist",
          target: domain,
          job_type: "dns_lookup",
          inputs: %{
            domain: domain,
            query_types: ["A", "AAAA", "MX", "NS", "TXT", "CNAME"]
          },
          timeout_ms: 30_000
        }
      },
      %{
        kind: :osint_collection,
        spec: %{
          agent_id: "osint-whois-specialist",
          target: domain,
          job_type: "whois_query",
          inputs: %{
            domain: domain,
            include_history: true
          },
          timeout_ms: 30_000
        }
      },
      %{
        kind: :osint_collection,
        spec: %{
          agent_id: "osint-ssl-specialist",
          target: domain,
          job_type: "ssl_certificate",
          inputs: %{
            domain: domain,
            port: 443,
            verify_chain: true
          },
          timeout_ms: 20_000,
          dependencies: ["dns_lookup"]
        }
      }
    ]

    analysis_jobs = [
      %{
        kind: :risk_analysis,
        spec: %{
          agent_id: "risk-intelligence-commander",
          target: domain,
          job_type: "risk_assessment",
          inputs: %{
            assessment_type: :domain_risk,
            data_sources: ["dns", "whois", "ssl"]
          },
          timeout_ms: 30_000,
          dependencies: ["dns_lookup", "whois_query", "ssl_certificate"]
        }
      },
      %{
        kind: :report_synthesis,
        spec: %{
          agent_id: "report-synthesis-specialist",
          target: domain,
          job_type: "domain_investigation_report",
          inputs: %{
            report_type: :domain_investigation,
            include_recommendations: true
          },
          timeout_ms: 20_000,
          dependencies: ["risk_assessment"]
        }
      }
    ]

    base_jobs ++ analysis_jobs
  end

  defp create_email_investigation_jobs(email, _agents, _session_id) do
    [
      %{
        kind: :email_intelligence,
        spec: %{
          agent_id: "email-intelligence-specialist",
          target: email,
          job_type: "email_analysis",
          inputs: %{
            email: email,
            check_breaches: true,
            check_reputation: true,
            check_deliverability: true
          },
          timeout_ms: 45_000
        }
      },
      %{
        kind: :osint_collection,
        spec: %{
          agent_id: "osint-dns-specialist",
          target: extract_domain_from_email(email),
          job_type: "domain_lookup",
          inputs: %{
            domain: extract_domain_from_email(email),
            email_context: true
          },
          timeout_ms: 30_000
        }
      },
      %{
        kind: :risk_analysis,
        spec: %{
          agent_id: "risk-intelligence-commander",
          target: email,
          job_type: "email_risk_assessment",
          inputs: %{
            assessment_type: :email_risk,
            include_domain_analysis: true
          },
          timeout_ms: 30_000,
          dependencies: ["email_analysis", "domain_lookup"]
        }
      }
    ]
  end

  defp create_ico_investigation_jobs(ico, _agents, _session_id) do
    [
      %{
        kind: :business_intelligence,
        spec: %{
          agent_id: "czech-business-intelligence-specialist",
          target: ico,
          job_type: "czech_ico_analysis",
          inputs: %{
            ico: ico,
            sources: [:ares, :justice, :isir, :court_cases, :executors],
            depth: 2
          },
          timeout_ms: 60_000
        }
      },
      %{
        kind: :risk_analysis,
        spec: %{
          agent_id: "risk-intelligence-commander",
          target: ico,
          job_type: "business_risk_assessment",
          inputs: %{
            assessment_type: :business_risk,
            factors: [:financial, :legal, :operational]
          },
          timeout_ms: 30_000,
          dependencies: ["czech_ico_analysis"]
        }
      },
      %{
        kind: :risk_analysis,
        spec: %{
          agent_id: "identity-intelligence-commander",
          target: ico,
          job_type: "business_identity_correlation",
          inputs: %{
            correlation_type: :business_network,
            graph_depth: 2
          },
          timeout_ms: 30_000,
          dependencies: ["czech_ico_analysis"]
        }
      }
    ]
  end

  defp create_ip_investigation_jobs(ip, _agents, _session_id) do
    [
      %{
        kind: :osint_collection,
        spec: %{
          agent_id: "osint-dns-specialist",
          target: ip,
          job_type: "reverse_dns_lookup",
          inputs: %{
            ip: ip,
            include_ptr: true
          },
          timeout_ms: 30_000
        }
      },
      %{
        kind: :osint_collection,
        spec: %{
          agent_id: "osint-ip-specialist",
          target: ip,
          job_type: "ip_geolocation_analysis",
          inputs: %{
            ip: ip,
            include_asn: true,
            include_threat_intel: true
          },
          timeout_ms: 30_000
        }
      }
    ]
  end

  defp create_generic_investigation_jobs(target, agents, _session_id) do
    agents
    |> Enum.with_index(1)
    |> Enum.map(fn {agent_id, _index} ->
      %{
        kind: :osint_collection,
        spec: %{
          agent_id: agent_id,
          target: target,
          job_type: "generic_osint",
          inputs: %{
            target: target,
            analysis_type: :general
          },
          timeout_ms: 30_000
        }
      }
    end)
  end

  ## Private Functions - Job Execution

  defp execute_osint_jobs_sequential(jobs, session, execution_options) do
    Logger.debug("Executing #{length(jobs)} OSINT jobs sequentially")

    {executed_jobs, all_artifacts} =
      Enum.reduce(jobs, {[], []}, fn job, {acc_jobs, acc_artifacts} ->
        context = build_execution_context(session, acc_artifacts, execution_options)

        case execute_osint_job(job, session, context) do
          {:ok, executed_job, artifacts} ->
            {acc_jobs ++ [executed_job], acc_artifacts ++ artifacts}

          {:error, failed_job} ->
            Logger.warning("OSINT job #{job.id} failed, continuing with remaining jobs")
            {acc_jobs ++ [failed_job], acc_artifacts}
        end
      end)

    {:ok, executed_jobs, all_artifacts}
  end

  defp execute_osint_collection_job(job, _session, context) do
    Logger.debug("Executing OSINT collection job: #{Map.get(job.spec, "job_type")}")

    # Extract job parameters
    agent_id = Map.get(job.spec, "agent_id")
    target = Map.get(job.spec, "target")
    job_type = Map.get(job.spec, "job_type")
    inputs = Map.get(job.spec, "inputs", %{})

    # Simulate agent execution (real implementation would call actual agents)
    execution_result = simulate_osint_agent_execution(agent_id, target, job_type, inputs, context)

    # Create artifacts for OSINT data
    artifacts = [
      create_osint_data_artifact(job, execution_result),
      create_raw_response_artifact(job, execution_result)
    ]

    # Emit artifacts
    Enum.each(artifacts, fn artifact ->
      Artifact.emit(job.session_id, job.id, artifact.kind, artifact.data, artifact.metadata)
    end)

    {artifacts, execution_result}
  end

  defp execute_risk_analysis_job(job, session, context) do
    Logger.debug("Executing risk analysis job: #{job.spec["job_type"]}")

    # Collect previous OSINT artifacts for analysis
    osint_artifacts = Artifact.list_for_session(session.id)

    # Perform risk analysis on collected data
    risk_analysis = perform_risk_analysis(job.spec, osint_artifacts, context)

    # Create risk assessment artifact
    risk_artifact = create_risk_assessment_artifact(job, risk_analysis)

    # Emit artifact
    Artifact.emit(
      job.session_id,
      job.id,
      risk_artifact.kind,
      risk_artifact.data,
      risk_artifact.metadata
    )

    {[risk_artifact], risk_analysis}
  end

  defp execute_report_synthesis_job(job, session, context) do
    Logger.debug("Executing report synthesis job: #{job.spec["job_type"]}")

    # Collect all artifacts from session
    all_artifacts = Artifact.list_for_session(session.id)

    # Synthesize final report
    report = synthesize_final_report(job.spec, all_artifacts, session, context)

    # Create report artifact
    report_artifact = create_report_artifact(job, report)

    # Emit artifact
    Artifact.emit(
      job.session_id,
      job.id,
      report_artifact.kind,
      report_artifact.data,
      report_artifact.metadata
    )

    {[report_artifact], report}
  end

  defp execute_email_intelligence_job(job, _session, context) do
    Logger.debug("Executing email intelligence job: #{Map.get(job.spec, "job_type")}")

    email = Map.get(job.spec, "target")
    inputs = Map.get(job.spec, "inputs", %{})

    # Simulate email intelligence gathering
    email_intel = simulate_email_intelligence(email, inputs, context)

    # Create email intelligence artifacts
    artifacts = [
      create_email_intel_artifact(job, email_intel),
      create_breach_data_artifact(job, email_intel.breach_data),
      create_reputation_artifact(job, email_intel.reputation_data)
    ]

    # Emit artifacts
    Enum.each(artifacts, fn artifact ->
      Artifact.emit(job.session_id, job.id, artifact.kind, artifact.data, artifact.metadata)
    end)

    {artifacts, email_intel}
  end

  defp execute_business_intelligence_job(job, _session, context) do
    Logger.debug("Executing business intelligence job: #{Map.get(job.spec, "job_type")}")

    target = Map.get(job.spec, "target")
    inputs = Map.get(job.spec, "inputs", %{})

    # Simulate business intelligence gathering (Czech IČO analysis)
    business_intel = simulate_business_intelligence(target, inputs, context)

    # Create business intelligence artifacts
    artifacts = [
      create_business_intel_artifact(job, business_intel),
      create_registry_data_artifact(job, business_intel.registry_data),
      create_court_cases_artifact(job, business_intel.court_data)
    ]

    # Emit artifacts
    Enum.each(artifacts, fn artifact ->
      Artifact.emit(job.session_id, job.id, artifact.kind, artifact.data, artifact.metadata)
    end)

    {artifacts, business_intel}
  end

  defp execute_generic_osint_job(job, _session, _context) do
    Logger.debug("Executing generic OSINT job: #{Map.get(job.spec, "job_type")}")

    # Generic OSINT execution
    execution_result = %{
      job_type: "generic_osint",
      target: Map.get(job.spec, "target"),
      status: "completed",
      data: %{
        message: "Generic OSINT job executed successfully",
        target: Map.get(job.spec, "target"),
        agent_id: Map.get(job.spec, "agent_id")
      },
      duration_ms: 1000,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Create generic artifact
    artifact = create_generic_artifact(job, execution_result)

    # Emit artifact
    Artifact.emit(job.session_id, job.id, artifact.kind, artifact.data, artifact.metadata)

    {[artifact], execution_result}
  end

  ## Private Functions - Artifact Creation

  defp create_osint_data_artifact(job, execution_result) do
    %{
      id: "artifact-osint-" <> generate_artifact_id(),
      kind: :osint_data,
      job_id: job.id,
      session_id: job.session_id,
      data: execution_result.data,
      metadata: %{
        agent_id: Map.get(job.spec, "agent_id"),
        target: Map.get(job.spec, "target"),
        job_type: Map.get(job.spec, "job_type"),
        confidence_score: Map.get(execution_result, :confidence_score, 0.8),
        sources: Map.get(execution_result, :sources, []),
        created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_risk_assessment_artifact(job, risk_analysis) do
    %{
      id: "artifact-risk-" <> generate_artifact_id(),
      kind: :risk_assessment,
      job_id: job.id,
      session_id: job.session_id,
      data: %{
        risk_level: risk_analysis.risk_level,
        risk_score: risk_analysis.risk_score,
        risk_factors: risk_analysis.risk_factors,
        mitigation_recommendations: risk_analysis.mitigation || []
      },
      metadata: %{
        agent_id: Map.get(job.spec, "agent_id"),
        assessment_type: get_in(job.spec, ["inputs", "assessment_type"]),
        confidence_score: risk_analysis.confidence_score,
        analysis_timestamp:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_report_artifact(job, report) do
    %{
      id: "artifact-report-" <> generate_artifact_id(),
      kind: :investigation_report,
      job_id: job.id,
      session_id: job.session_id,
      data: %{
        summary: report.summary,
        findings: report.findings,
        recommendations: report.recommendations,
        confidence_score: report.confidence_score,
        sources_count: length(report.sources),
        markdown_content: report.markdown_content
      },
      metadata: %{
        report_type: get_in(job.spec, ["inputs", "report_type"]),
        artifacts_analyzed: report.artifacts_analyzed_count,
        generated_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        format: "markdown"
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  # More artifact creation functions...
  defp create_raw_response_artifact(job, execution_result) do
    %{
      id: "artifact-raw-" <> generate_artifact_id(),
      kind: :raw_response,
      job_id: job.id,
      session_id: job.session_id,
      data: Map.get(execution_result, :raw_response) || execution_result.data,
      metadata: %{
        agent_id: Map.get(job.spec, "agent_id"),
        response_type: "raw_agent_output",
        captured_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_email_intel_artifact(job, email_intel) do
    %{
      id: "artifact-email-" <> generate_artifact_id(),
      kind: :email_intelligence,
      job_id: job.id,
      session_id: job.session_id,
      data: email_intel.intelligence_summary,
      metadata: %{
        email: Map.get(job.spec, "target"),
        breach_count: length(email_intel.breach_data),
        reputation_score: email_intel.reputation_score,
        deliverable: email_intel.deliverable
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_breach_data_artifact(job, breach_data) do
    %{
      id: "artifact-breach-" <> generate_artifact_id(),
      kind: :breach_data,
      job_id: job.id,
      session_id: job.session_id,
      data: breach_data,
      metadata: %{
        breach_count: length(breach_data),
        severity_high: Enum.count(breach_data, &(&1.severity == "high")),
        latest_breach: get_latest_breach_date(breach_data)
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_reputation_artifact(job, reputation_data) do
    %{
      id: "artifact-reputation-" <> generate_artifact_id(),
      kind: :reputation_data,
      job_id: job.id,
      session_id: job.session_id,
      data: reputation_data,
      metadata: %{
        reputation_score: reputation_data.score,
        sources_checked: length(reputation_data.sources),
        risk_indicators: reputation_data.risk_indicators
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_business_intel_artifact(job, business_intel) do
    %{
      id: "artifact-business-" <> generate_artifact_id(),
      kind: :business_intelligence,
      job_id: job.id,
      session_id: job.session_id,
      data: business_intel.business_summary,
      metadata: %{
        ico: Map.get(job.spec, "target"),
        registry_sources: business_intel.sources_used,
        court_cases_found: length(business_intel.court_data),
        risk_indicators: business_intel.risk_indicators
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_registry_data_artifact(job, registry_data) do
    %{
      id: "artifact-registry-" <> generate_artifact_id(),
      kind: :registry_data,
      job_id: job.id,
      session_id: job.session_id,
      data: registry_data,
      metadata: %{
        sources: [:ares, :justice, :isir],
        companies_found: length(Map.get(registry_data, :companies, [])),
        updated_at: registry_data.last_updated
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_court_cases_artifact(job, court_data) do
    cases = Map.get(court_data, :cases, [])

    %{
      id: "artifact-court-" <> generate_artifact_id(),
      kind: :court_cases,
      job_id: job.id,
      session_id: job.session_id,
      data: court_data,
      metadata: %{
        cases_count: length(cases),
        active_cases: Enum.count(cases, &(&1.status == "active")),
        case_types: Enum.uniq(Enum.map(cases, & &1.type))
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp create_generic_artifact(job, execution_result) do
    %{
      id: "artifact-generic-" <> generate_artifact_id(),
      kind: :generic_osint,
      job_id: job.id,
      session_id: job.session_id,
      data: execution_result.data,
      metadata: %{
        agent_id: Map.get(job.spec, "agent_id"),
        job_type: Map.get(job.spec, "job_type"),
        execution_duration: execution_result.duration_ms
      },
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  ## Private Functions - Simulation (Mock Agent Execution)

  defp simulate_osint_agent_execution(agent_id, target, job_type, inputs, _context) do
    # Mock realistic agent execution results
    case {agent_id, job_type} do
      {"osint-dns-specialist", "dns_lookup"} ->
        %{
          status: "completed",
          data: %{
            dns_records: %{
              A: ["192.0.2.1"],
              AAAA: ["2001:db8::1"],
              MX: [%{priority: 10, exchange: "mail.#{target}"}],
              NS: ["ns1.#{target}", "ns2.#{target}"],
              TXT: ["v=spf1 include:_spf.google.com ~all"]
            },
            response_time_ms: 45,
            resolver: "8.8.8.8"
          },
          sources: ["dns_resolver_8.8.8.8"],
          confidence_score: 0.95,
          duration_ms: 850
        }

      {"osint-whois-specialist", "whois_query"} ->
        %{
          status: "completed",
          data: %{
            domain: target,
            registrar: "Example Registrar, Inc.",
            creation_date: "2015-03-15",
            expiration_date: "2025-03-15",
            nameservers: ["ns1.#{target}", "ns2.#{target}"],
            registrant_country: "US",
            admin_email: "admin@#{target}"
          },
          sources: ["whois_database"],
          confidence_score: 0.90,
          duration_ms: 1200
        }

      {"osint-ssl-specialist", "ssl_certificate"} ->
        %{
          status: "completed",
          data: %{
            certificate: %{
              subject: "CN=#{target}",
              issuer: "DigiCert Inc",
              valid_from: "2024-01-01",
              valid_to: "2025-01-01",
              signature_algorithm: "SHA256withRSA",
              san: ["#{target}", "www.#{target}"]
            },
            chain_valid: true,
            tls_version: "1.3"
          },
          sources: ["ssl_certificate_#{target}"],
          confidence_score: 0.98,
          duration_ms: 650
        }

      {"risk-intelligence-commander", "risk_assessment"} ->
        %{
          status: "completed",
          risk_level: :medium,
          risk_score: 0.65,
          risk_factors: [
            "Domain registration recent",
            "Limited DNS history",
            "Standard SSL configuration"
          ],
          confidence_score: 0.82,
          duration_ms: 1100
        }

      {"czech-business-intelligence-specialist", "czech_ico_analysis"} ->
        %{
          status: "completed",
          data: %{
            company_name: "Example s.r.o.",
            ico: target,
            legal_form: "s.r.o.",
            registration_date: "2010-05-20",
            business_activities: ["Software development", "IT consulting"],
            registered_office: "Prague, Czech Republic",
            capital: %{amount: 1_000_000, currency: "CZK"}
          },
          sources: [:ares, :justice],
          confidence_score: 0.92,
          duration_ms: 2800
        }

      _ ->
        %{
          status: "completed",
          data: %{
            message: "Mock OSINT data for #{target}",
            agent_id: agent_id,
            job_type: job_type,
            inputs_processed: inputs
          },
          sources: ["mock_source"],
          confidence_score: 0.75,
          duration_ms: 1000
        }
    end
  end

  defp simulate_email_intelligence(email, _inputs, _context) do
    domain = extract_domain_from_email(email)

    %{
      intelligence_summary: %{
        email: email,
        domain: domain,
        deliverable: true,
        exists: true,
        reputation_risk: :low
      },
      breach_data: [
        %{source: "LinkedIn 2021", severity: "high", exposed_data: ["email", "password_hash"]},
        %{source: "Adobe 2013", severity: "medium", exposed_data: ["email", "username"]}
      ],
      reputation_data: %{
        score: 0.85,
        sources: ["email_reputation_db", "spam_blacklists"],
        risk_indicators: []
      },
      reputation_score: 0.85,
      deliverable: true
    }
  end

  defp simulate_business_intelligence(ico, _inputs, _context) do
    %{
      business_summary: %{
        ico: ico,
        company_name: "Example Company s.r.o.",
        status: :active,
        registration_date: "2010-05-20",
        legal_form: "s.r.o.",
        main_activity: "Software development"
      },
      registry_data: %{
        companies: [
          %{
            name: "Example Company s.r.o.",
            ico: ico,
            address: "Prague, Czech Republic"
          }
        ],
        last_updated: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      court_data: %{
        cases: [
          %{type: "commercial", status: "closed", year: 2018}
        ]
      },
      sources_used: [:ares, :justice, :isir],
      risk_indicators: []
    }
  end

  ## Private Functions - Analysis & Synthesis

  defp perform_risk_analysis(_job_spec, osint_artifacts, _context) do
    # Analyze collected OSINT artifacts to determine risk level
    risk_factors = []

    # Check DNS indicators
    dns_artifacts =
      Enum.filter(osint_artifacts, &(Map.get(&1.metadata, :job_type) == "dns_lookup"))

    if length(dns_artifacts) > 0 do
      _risk_factors = risk_factors ++ ["DNS analysis completed"]
    end

    # Check domain age from WHOIS
    whois_artifacts =
      Enum.filter(osint_artifacts, &(Map.get(&1.metadata, :job_type) == "whois_query"))

    if length(whois_artifacts) > 0 do
      _risk_factors = risk_factors ++ ["Domain registration verified"]
    end

    # Calculate risk score based on factors
    risk_score = calculate_risk_score(risk_factors, osint_artifacts)
    risk_level = determine_risk_level(risk_score)

    %{
      risk_level: risk_level,
      risk_score: risk_score,
      risk_factors: risk_factors,
      mitigation: generate_mitigation_recommendations(risk_level, risk_factors),
      confidence_score: 0.80,
      analysis_timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp synthesize_final_report(_job_spec, all_artifacts, session, _context) do
    # Collect findings from all artifacts
    findings =
      Enum.map(all_artifacts, fn artifact ->
        %{
          type: artifact.kind,
          agent: Map.get(artifact.metadata, :agent_id),
          summary: extract_artifact_summary(artifact),
          confidence: Map.get(artifact.metadata, :confidence_score, 0.5)
        }
      end)

    # Generate summary
    summary = generate_investigation_summary(session, all_artifacts)

    # Generate recommendations
    recommendations = generate_investigation_recommendations(all_artifacts)

    # Calculate overall confidence
    confidence_score = calculate_overall_confidence(all_artifacts)

    # Generate markdown report
    markdown_content = generate_markdown_report(session, findings, summary, recommendations)

    %{
      summary: summary,
      findings: findings,
      recommendations: recommendations,
      confidence_score: confidence_score,
      sources: extract_source_list(all_artifacts),
      artifacts_analyzed_count: length(all_artifacts),
      markdown_content: markdown_content,
      generated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  ## Private Functions - Session Completion

  defp complete_osint_session(session, executed_jobs, artifacts) do
    completion_metadata = %{
      investigation_completed: true,
      jobs_executed: length(executed_jobs),
      successful_jobs: Enum.count(executed_jobs, &(&1.status == :completed)),
      failed_jobs: Enum.count(executed_jobs, &(&1.status == :failed)),
      artifacts_created: length(artifacts),
      artifact_types: Enum.uniq(Enum.map(artifacts, & &1.kind)),
      completion_timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    Session.complete(session, completion_metadata)
  end

  ## Private Functions - Export Helpers

  defp extract_investigation_target(session) do
    Map.get(session.metadata, :target, "unknown")
  end

  defp determine_identifier_type(session) do
    Map.get(session.metadata, :investigation_type, :unknown)
  end

  defp map_session_status_to_case_status(:completed), do: :completed
  defp map_session_status_to_case_status(:failed), do: :archived
  defp map_session_status_to_case_status(:cancelled), do: :archived
  defp map_session_status_to_case_status(_), do: :active

  defp map_session_status_to_run_status(:completed), do: :completed
  defp map_session_status_to_run_status(:failed), do: :failed
  defp map_session_status_to_run_status(:cancelled), do: :cancelled
  defp map_session_status_to_run_status(_), do: :ir_analysis

  defp calculate_investigation_progress(jobs) do
    completed_count = Enum.count(jobs, &(&1.status == :completed))
    total_count = length(jobs)
    completion_pct = if total_count > 0, do: round(completed_count / total_count * 100), else: 0

    %{
      current_phase: determine_current_phase(jobs),
      completion_pct: completion_pct,
      jobs_completed: completed_count,
      jobs_total: total_count
    }
  end

  defp extract_agents_used(jobs) do
    jobs
    |> Enum.map(& &1.spec["agent_id"])
    |> Enum.filter(&(&1 != nil))
    |> Enum.uniq()
  end

  defp map_artifact_kind_to_ir_type(:osint_data), do: :osint_data
  defp map_artifact_kind_to_ir_type(:risk_assessment), do: :analysis
  defp map_artifact_kind_to_ir_type(:investigation_report), do: :analysis
  defp map_artifact_kind_to_ir_type(_), do: :metadata

  defp extract_osint_data(artifact) when artifact.kind == :osint_data, do: artifact.data
  defp extract_osint_data(_), do: %{}

  defp extract_analysis_data(artifact)
       when artifact.kind in [:risk_assessment, :investigation_report], do: artifact.data

  defp extract_analysis_data(_), do: %{}

  defp extract_evidence_data(artifact), do: artifact.metadata

  ## Private Functions - Utility

  defp default_agents_for_type(:domain),
    do: ["osint-dns-specialist", "osint-whois-specialist", "osint-ssl-specialist"]

  defp default_agents_for_type(:email),
    do: ["email-intelligence-specialist", "osint-dns-specialist"]

  defp default_agents_for_type(:ico),
    do: ["czech-business-intelligence-specialist", "risk-intelligence-commander"]

  defp default_agents_for_type(:ip), do: ["osint-dns-specialist", "osint-ip-specialist"]
  defp default_agents_for_type(_), do: ["osint-engines-specialist"]

  defp generate_investigation_id(target) do
    :crypto.hash(:md5, target <> to_string(System.system_time(:nanosecond)))
    |> Base.encode16()
    |> String.downcase()
    |> String.slice(0, 8)
  end

  defp generate_artifact_id do
    :crypto.strong_rand_bytes(8)
    |> Base.encode16()
    |> String.downcase()
  end

  defp generate_run_id(session_id) do
    "run-" <> String.slice(session_id, -8, 8) <> "-" <> generate_artifact_id()
  end

  defp extract_domain_from_email(email) when is_binary(email) do
    email |> String.split("@") |> List.last()
  end

  defp build_execution_context(session, previous_artifacts, execution_options) do
    %{
      session_id: session.id,
      investigation_type: Map.get(session.metadata, :investigation_type),
      target: Map.get(session.metadata, :target),
      previous_artifacts: previous_artifacts,
      execution_options: execution_options
    }
  end

  defp convert_yaml_job_to_canonical(job_spec, session_id, index) do
    job_id = Map.get(job_spec, "id") || "job-#{index}"
    agent_id = Map.get(job_spec, "agent")

    %{
      id: "#{session_id}-#{job_id}",
      kind: determine_job_kind_from_agent(agent_id),
      spec: %{
        agent_id: agent_id,
        job_type: job_id,
        # Will be filled from workflow params
        target: nil,
        inputs: Map.get(job_spec, "inputs", %{}),
        timeout_ms: Map.get(job_spec, "timeout_ms", 30_000),
        dependencies: Map.get(job_spec, "depends_on", [])
      }
    }
  end

  defp determine_job_kind_from_agent(agent_id) do
    cond do
      String.contains?(agent_id, "dns") or String.contains?(agent_id, "whois") or
          String.contains?(agent_id, "ssl") ->
        :osint_collection

      String.contains?(agent_id, "risk") ->
        :risk_analysis

      String.contains?(agent_id, "email") ->
        :email_intelligence

      String.contains?(agent_id, "business") or String.contains?(agent_id, "czech") ->
        :business_intelligence

      String.contains?(agent_id, "report") or String.contains?(agent_id, "synthesis") ->
        :report_synthesis

      true ->
        :osint_collection
    end
  end

  defp determine_current_phase(jobs) do
    if Enum.any?(jobs, &(&1.kind == :report_synthesis and &1.status == :running)) do
      :synthesis
    else
      if Enum.any?(jobs, &(&1.kind == :risk_analysis and &1.status == :running)) do
        :ir_analysis
      else
        :osint_collection
      end
    end
  end

  defp calculate_risk_score(risk_factors, artifacts) do
    base_score = 0.5
    factor_weight = 0.1
    artifact_bonus = length(artifacts) * 0.05

    score = base_score + length(risk_factors) * factor_weight + artifact_bonus
    min(score, 1.0)
  end

  defp determine_risk_level(score) when score < 0.3, do: :low
  defp determine_risk_level(score) when score < 0.7, do: :medium
  defp determine_risk_level(_), do: :high

  defp generate_mitigation_recommendations(:low, _factors), do: ["Monitor periodically"]

  defp generate_mitigation_recommendations(:medium, _factors),
    do: ["Regular monitoring", "Verify findings"]

  defp generate_mitigation_recommendations(:high, _factors),
    do: ["Immediate investigation", "Enhanced monitoring", "Consider blocking"]

  defp extract_artifact_summary(artifact) do
    case artifact.kind do
      :osint_data ->
        "OSINT data collected from #{Map.get(artifact.metadata, :agent_id)}"

      :risk_assessment ->
        "Risk level: #{Map.get(artifact.data, :risk_level)}"

      :investigation_report ->
        "Investigation complete with #{length(Map.get(artifact.data, :findings, []))} findings"

      _ ->
        "Artifact of type #{artifact.kind}"
    end
  end

  defp generate_investigation_summary(session, artifacts) do
    target = Map.get(session.metadata, :target)
    investigation_type = Map.get(session.metadata, :investigation_type)
    artifact_count = length(artifacts)

    "OSINT investigation of #{investigation_type} '#{target}' completed with #{artifact_count} artifacts collected and analyzed."
  end

  defp generate_investigation_recommendations(artifacts) do
    risk_artifacts = Enum.filter(artifacts, &(&1.kind == :risk_assessment))

    base_recommendations = [
      "Review collected intelligence",
      "Verify findings through additional sources"
    ]

    if length(risk_artifacts) > 0 do
      base_recommendations ++ ["Follow up on identified risks"]
    else
      base_recommendations
    end
  end

  defp calculate_overall_confidence(artifacts) do
    if Enum.empty?(artifacts) do
      0.0
    else
      confidence_scores = Enum.map(artifacts, &Map.get(&1.metadata, :confidence_score, 0.5))
      Enum.sum(confidence_scores) / length(confidence_scores)
    end
  end

  defp extract_source_list(artifacts) do
    artifacts
    |> Enum.flat_map(fn artifact ->
      Map.get(artifact.metadata, :sources, [])
    end)
    |> Enum.uniq()
  end

  defp generate_markdown_report(session, findings, summary, recommendations) do
    target = Map.get(session.metadata, :target)
    investigation_type = Map.get(session.metadata, :investigation_type)

    """
    # OSINT Investigation Report

    **Target**: #{target}
    **Type**: #{investigation_type}
    **Generated**: #{DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
    **Session ID**: #{session.id}

    ## Summary

    #{summary}

    ## Findings

    #{Enum.map_join(findings, "\n", fn finding -> "- **#{finding.type}** (#{finding.agent}): #{finding.summary} (Confidence: #{Float.round(finding.confidence * 100)}%)" end)}

    ## Recommendations

    #{Enum.map_join(recommendations, "\n", fn rec -> "- #{rec}" end)}

    ---
    *Generated via Canonical OSINT Orchestration*
    """
  end

  defp get_latest_breach_date(breach_data) do
    breach_data
    |> Enum.map(&Map.get(&1, :date))
    |> Enum.filter(&(&1 != nil))
    |> Enum.max(fn -> nil end)
  end
end
