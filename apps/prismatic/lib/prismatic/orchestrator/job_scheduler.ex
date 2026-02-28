defmodule Prismatic.Orchestrator.JobScheduler do
  @moduledoc """
  Job execution planning and scheduling for orchestrator.

  Intelligently plans job execution based on input types, creating optimal
  execution graphs with dependency management and resource allocation.

  ## Features

  - **Intelligent Job Planning**: Plans jobs based on identifier type and priority
  - **Dependency Resolution**: Manages job dependencies and execution order
  - **Priority Scheduling**: Handles urgent, high, normal, low priority jobs
  - **Resource Optimization**: Balances execution load and parallelization
  - **Deterministic Planning**: Same input always produces same execution plan

  ## Job Planning Strategy

  Based on identifier type, creates appropriate job combinations:

  - **Email**: IR analysis → Email intelligence → Threat assessment
  - **Domain/IP**: IR analysis → Domain intelligence → Risk analysis
  - **Czech IČO**: Business registry → Financial analysis → Compliance check
  - **Generic**: Basic IR analysis → PVM workflow

  ## Usage

      # Plan execution based on input
      raw_input = %{
        identifier: "suspicious@example.com",
        identifier_type: :email,
        priority: :high,
        context: %{analyst: "john.doe"}
      }

      {:ok, job_plan} = JobScheduler.plan_execution(raw_input, "session-123")
      # Returns list of Job structs with dependencies
  """

  require Logger

  alias Prismatic.Orchestrator.Job

  @doc """
  Plan execution jobs based on raw input and session context.

  Analyzes input type, priority, and context to create optimal execution plan
  with appropriate job types, dependencies, and sequencing.

  ## Parameters

  - `raw_input` - Input data with identifier, type, priority, context
  - `session_id` - Parent session ID for job creation

  ## Returns

  - `{:ok, job_list}` - List of Job structs in dependency order
  - `{:error, reason}` - Planning error with context

  ## Examples

      # Email investigation
      raw_input = %{identifier: "test@evil.com", identifier_type: :email, priority: :high}
      {:ok, jobs} = JobScheduler.plan_execution(raw_input, "sess-123")
      # => [%Job{type: :ir_analysis}, %Job{type: :hybrid_execution, dependencies: ["job-1"]}]

      # Domain analysis
      raw_input = %{identifier: "suspicious.com", identifier_type: :domain, priority: :normal}
      {:ok, jobs} = JobScheduler.plan_execution(raw_input, "sess-123")
      # => [%Job{type: :ir_analysis}, %Job{type: :pvm_workflow, dependencies: ["job-1"]}]
  """
  @spec plan_execution(map(), String.t()) :: {:ok, [Job.t()]} | {:error, term()}
  def plan_execution(raw_input, session_id) when is_map(raw_input) and is_binary(session_id) do
    identifier_type = Map.get(raw_input, :identifier_type, :generic)
    priority = Map.get(raw_input, :priority, :normal)

    Logger.info("Planning job execution",
      session_id: session_id,
      identifier_type: identifier_type,
      priority: priority
    )

    try do
      jobs =
        case identifier_type do
          :email ->
            plan_email_investigation(raw_input, session_id, priority)

          :domain ->
            plan_domain_investigation(raw_input, session_id, priority)

          :ip ->
            plan_ip_investigation(raw_input, session_id, priority)

          :ico ->
            plan_czech_business_investigation(raw_input, session_id, priority)

          :phone ->
            plan_phone_investigation(raw_input, session_id, priority)

          :url ->
            plan_url_investigation(raw_input, session_id, priority)

          :person ->
            plan_person_investigation(raw_input, session_id, priority)

          _ ->
            plan_generic_investigation(raw_input, session_id, priority)
        end

      Logger.info("Job execution planned",
        session_id: session_id,
        job_count: length(jobs),
        job_types: Enum.map(jobs, & &1.type)
      )

      {:ok, jobs}
    rescue
      error ->
        Logger.error("Job planning failed",
          session_id: session_id,
          error: inspect(error)
        )

        {:error, {:job_planning_failed, error}}
    end
  end

  # === Job Planning Strategies ===

  @spec plan_email_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_email_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: IR Analysis (email-specific intelligence)
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :email_intelligence,
          focus_areas: [:breach_check, :reputation, :domain_analysis]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :email}
      )

    # Job 2: Hybrid execution for comprehensive analysis (depends on job1)
    job2 =
      Job.new(
        session_id,
        :hybrid_execution,
        Map.merge(base_payload, %{
          execution_type: :email_comprehensive,
          include_social: true,
          include_breaches: true
        }),
        dependencies: [job1.id],
        priority: priority,
        metadata: %{job_sequence: 2, investigation_type: :email}
      )

    # High priority: Add immediate threat assessment
    if priority in [:urgent, :high] do
      job3 =
        Job.new(
          session_id,
          :ir_analysis,
          Map.merge(base_payload, %{
            analysis_type: :immediate_threat_assessment,
            rapid_mode: true
          }),
          dependencies: [job1.id],
          priority: priority,
          metadata: %{job_sequence: 3, investigation_type: :email}
        )

      [job1, job2, job3]
    else
      [job1, job2]
    end
  end

  @spec plan_domain_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_domain_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: IR Analysis (domain intelligence)
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :domain_intelligence,
          focus_areas: [:whois, :dns, :subdomains, :certificates]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :domain}
      )

    # Job 2: PVM workflow for infrastructure analysis
    job2 =
      Job.new(
        session_id,
        :pvm_workflow,
        Map.merge(base_payload, %{
          workflow_type: :infrastructure_analysis,
          scan_depth: if(priority in [:urgent, :high], do: :deep, else: :standard)
        }),
        dependencies: [job1.id],
        priority: priority,
        metadata: %{job_sequence: 2, investigation_type: :domain}
      )

    [job1, job2]
  end

  @spec plan_ip_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_ip_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: IR Analysis (IP intelligence)
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :ip_intelligence,
          focus_areas: [:geolocation, :asn, :reputation, :ports]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :ip}
      )

    # Job 2: Hybrid execution for comprehensive IP analysis
    job2 =
      Job.new(
        session_id,
        :hybrid_execution,
        Map.merge(base_payload, %{
          execution_type: :ip_comprehensive,
          include_threat_feeds: true,
          include_passive_dns: priority in [:urgent, :high]
        }),
        dependencies: [job1.id],
        priority: priority,
        metadata: %{job_sequence: 2, investigation_type: :ip}
      )

    [job1, job2]
  end

  @spec plan_czech_business_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_czech_business_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: IR Analysis (Czech business registry)
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :czech_business_intelligence,
          focus_areas: [:ares_registry, :court_cases, :financial_data]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :czech_business}
      )

    # Job 2: PVM workflow for compliance and risk assessment
    job2 =
      Job.new(
        session_id,
        :pvm_workflow,
        Map.merge(base_payload, %{
          workflow_type: :czech_compliance_check,
          include_sanctions: true,
          include_ownership: true
        }),
        dependencies: [job1.id],
        priority: priority,
        metadata: %{job_sequence: 2, investigation_type: :czech_business}
      )

    [job1, job2]
  end

  @spec plan_phone_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_phone_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: IR Analysis (phone intelligence)
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :phone_intelligence,
          focus_areas: [:carrier, :location, :reputation, :social_profiles]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :phone}
      )

    # Phone investigation typically simpler
    [job1]
  end

  @spec plan_url_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_url_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: IR Analysis (URL intelligence)
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :url_intelligence,
          focus_areas: [:content_analysis, :reputation, :redirects, :certificates]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :url}
      )

    # Job 2: Hybrid execution for security assessment
    job2 =
      Job.new(
        session_id,
        :hybrid_execution,
        Map.merge(base_payload, %{
          execution_type: :url_security_assessment,
          include_screenshot: true,
          include_malware_scan: priority in [:urgent, :high]
        }),
        dependencies: [job1.id],
        priority: priority,
        metadata: %{job_sequence: 2, investigation_type: :url}
      )

    [job1, job2]
  end

  @spec plan_person_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_person_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: IR Analysis (person intelligence)
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :person_intelligence,
          focus_areas: [:social_profiles, :public_records, :professional_info]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :person}
      )

    # Job 2: PVM workflow for comprehensive person search
    job2 =
      Job.new(
        session_id,
        :pvm_workflow,
        Map.merge(base_payload, %{
          workflow_type: :person_comprehensive_search,
          privacy_compliant: true,
          include_associates: priority in [:urgent, :high]
        }),
        dependencies: [job1.id],
        priority: priority,
        metadata: %{job_sequence: 2, investigation_type: :person}
      )

    [job1, job2]
  end

  @spec plan_generic_investigation(map(), String.t(), atom()) :: [Job.t()]
  defp plan_generic_investigation(raw_input, session_id, priority) do
    base_payload = create_base_payload(raw_input)

    # Job 1: Basic IR Analysis
    job1 =
      Job.new(
        session_id,
        :ir_analysis,
        Map.merge(base_payload, %{
          analysis_type: :generic_intelligence,
          focus_areas: [:basic_intel, :reputation]
        }),
        priority: priority,
        metadata: %{job_sequence: 1, investigation_type: :generic}
      )

    # Job 2: PVM workflow for general processing
    job2 =
      Job.new(
        session_id,
        :pvm_workflow,
        Map.merge(base_payload, %{
          workflow_type: :general_analysis
        }),
        dependencies: [job1.id],
        priority: priority,
        metadata: %{job_sequence: 2, investigation_type: :generic}
      )

    [job1, job2]
  end

  # === Helper Functions ===

  @spec create_base_payload(map()) :: map()
  defp create_base_payload(raw_input) do
    %{
      identifier: Map.get(raw_input, :identifier),
      identifier_type: Map.get(raw_input, :identifier_type),
      context: Map.get(raw_input, :context, %{}),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end
end
