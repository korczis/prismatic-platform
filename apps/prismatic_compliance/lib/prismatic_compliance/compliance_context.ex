defmodule PrismaticCompliance.ComplianceContext do
  @moduledoc """
  Compliance assessment and findings management GenServer.

  Manages compliance assessments, findings, and framework evaluations.
  Integrates with RiskContext and IncidentContext for comprehensive compliance workflows.

  ## Features
  - Complete compliance assessment lifecycle
  - Framework-agnostic evaluation engine
  - Automated compliance scoring and gap analysis
  - Cross-module integration (risks, incidents)
  - Real-time compliance dashboards
  - Regulatory deadline tracking
  """

  use GenServer
  require Logger

  alias PrismaticCompliance.SharedTypes.{
    ComplianceAssessment, ComplianceFinding, CrossModuleLink
  }

  # Import required schemas for assessment
  alias PrismaticCompliance.Schema.Framework
  alias PrismaticCompliance.Mapping.{EvidenceExtractor, ControlMatcher}

  @type assessment_id :: String.t()
  @type finding_id :: String.t()
  @type server :: pid() | atom()

  # Client API

  @doc """
  Starts the ComplianceContext GenServer.

  ## Options
    * `:name` - The name to register the server under
    * `:max_assessments` - Maximum assessments to keep in memory (default: 500)
    * `:auto_cleanup_days` - Days after which completed assessments are archived (default: 180)
    * `:auto_scoring_enabled` - Enable automatic compliance scoring (default: true)
    * `:regulatory_deadline_tracking` - Enable deadline tracking (default: true)
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

iex> PrismaticCompliance.ComplianceContext.start_link(arg_1)
    result

iex> PrismaticCompliance.ComplianceContext.start_link(arg_2)
    result

iex> PrismaticCompliance.ComplianceContext.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc "Creates a new compliance assessment."
  @spec create_assessment(server, map()) :: {:ok, ComplianceAssessment.t()} | {:error, term()}
  @doc """
  Creates assessment given server and given attrs.

iex> PrismaticCompliance.ComplianceContext.create_assessment(arg_1, %{})
    {:ok, struct}

iex> PrismaticCompliance.ComplianceContext.create_assessment(arg_2, %{})
    {:ok, struct}

iex> PrismaticCompliance.ComplianceContext.create_assessment(arg_3, %{})
    {:ok, struct}
  """
  def create_assessment(server, attrs) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:create_assessment, attrs}, 15_000)
  end

  @doc "Retrieves an assessment by ID."
  @spec get_assessment(server, assessment_id) :: {:ok, ComplianceAssessment.t()} | {:error, :not_found}
  @doc """
  Gets assessment given server and given assessment id.

iex> PrismaticCompliance.ComplianceContext.get_assessment(arg_1, "id_1")
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_assessment(arg_2, "id_2")
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_assessment(arg_3, "id_3")
    {:ok, result}
  """
  def get_assessment(server, assessment_id) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:get_assessment, assessment_id}, 5_000)
  end

  @doc "Updates assessment status with transition tracking."
  @spec update_assessment_status(server, assessment_id, atom(), map()) ::
          {:ok, ComplianceAssessment.t()} | {:error, term()}
  def update_assessment_status(server, assessment_id, new_status, transition_opts)
      when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:update_assessment_status, assessment_id, new_status, transition_opts}, 10_000)
  end

  @doc "Performs automated compliance assessment against a framework."
  @spec assess_compliance(server, assessment_id, [map()], keyword()) ::
          {:ok, ComplianceAssessment.t()} | {:error, term()}
  def assess_compliance(server, assessment_id, ir_results, opts \\ []) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:assess_compliance, assessment_id, ir_results, opts}, 30_000)
  end

  @doc "Lists assessments with optional filtering."
  @spec list_assessments(server, keyword()) :: {:ok, [ComplianceAssessment.t()]} | {:error, term()}
  @doc """
  Lists assessments given server.

iex> PrismaticCompliance.ComplianceContext.list_assessments(arg_1, arg_1)
    [...]

iex> PrismaticCompliance.ComplianceContext.list_assessments(arg_2, arg_2)
    [...]

iex> PrismaticCompliance.ComplianceContext.list_assessments(arg_3, arg_3)
    [...]
  """
  def list_assessments(server, opts \\ []) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:list_assessments, opts}, 10_000)
  end

  @doc "Gets compliance findings for an assessment."
  @spec get_findings(server, assessment_id, keyword()) :: {:ok, [ComplianceFinding.t()]} | {:error, term()}
  @doc """
  Gets findings given server and given assessment id.

iex> PrismaticCompliance.ComplianceContext.get_findings(arg_1, "id_1", arg_1)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_findings(arg_2, "id_2", arg_2)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_findings(arg_3, "id_3", arg_3)
    {:ok, result}
  """
  def get_findings(server, assessment_id, opts \\ []) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:get_findings, assessment_id, opts}, 5_000)
  end

  @doc "Updates a specific compliance finding."
  @spec update_finding(server, assessment_id, finding_id, map()) :: {:ok, ComplianceFinding.t()} | {:error, term()}
  @doc """
  Updates finding given server and given assessment id and given finding id and given updates.

iex> PrismaticCompliance.ComplianceContext.update_finding(arg_1, "id_1", "id_1", ~D[2024-01-01])
    {:ok, updated}

iex> PrismaticCompliance.ComplianceContext.update_finding(arg_2, "id_2", "id_2", ~D[2024-01-02])
    {:ok, updated}

iex> PrismaticCompliance.ComplianceContext.update_finding(arg_3, "id_3", "id_3", ~D[2024-01-03])
    {:ok, updated}
  """
  def update_finding(server, assessment_id, finding_id, updates) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:update_finding, assessment_id, finding_id, updates}, 5_000)
  end

  @doc "Links an assessment to a risk."
  @spec link_to_risk(server, assessment_id, String.t(), map()) :: {:ok, ComplianceAssessment.t()} | {:error, term()}
  @doc """
  Executes link to risk.

iex> PrismaticCompliance.ComplianceContext.link_to_risk(arg_1, "id_1", "id_1", arg_1)
    result

iex> PrismaticCompliance.ComplianceContext.link_to_risk(arg_2, "id_2", "id_2", arg_2)
    result

iex> PrismaticCompliance.ComplianceContext.link_to_risk(arg_3, "id_3", "id_3", arg_3)
    result
  """
  def link_to_risk(server, assessment_id, risk_id, link_opts \\ %{}) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:link_to_risk, assessment_id, risk_id, link_opts}, 5_000)
  end

  @doc "Links a finding to an incident."
  @spec link_finding_to_incident(server, assessment_id, finding_id, String.t(), map()) ::
          {:ok, ComplianceFinding.t()} | {:error, term()}
  def link_finding_to_incident(server, assessment_id, finding_id, incident_id, link_opts \\ %{})
      when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:link_finding_to_incident, assessment_id, finding_id, incident_id, link_opts}, 5_000)
  end

  @doc "Generates compliance dashboard data."
  @spec get_compliance_dashboard(server, keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets compliance dashboard given server.

iex> PrismaticCompliance.ComplianceContext.get_compliance_dashboard(arg_1, arg_1)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_compliance_dashboard(arg_2, arg_2)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_compliance_dashboard(arg_3, arg_3)
    {:ok, result}
  """
  def get_compliance_dashboard(server, opts \\ []) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:get_compliance_dashboard, opts}, 10_000)
  end

  @doc "Gets regulatory deadlines and upcoming reviews."
  @spec get_regulatory_deadlines(server, keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets regulatory deadlines given server.

iex> PrismaticCompliance.ComplianceContext.get_regulatory_deadlines(arg_1, arg_1)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_regulatory_deadlines(arg_2, arg_2)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_regulatory_deadlines(arg_3, arg_3)
    {:ok, result}
  """
  def get_regulatory_deadlines(server, opts \\ []) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:get_regulatory_deadlines, opts}, 5_000)
  end

  @doc "Archives old completed assessments."
  @spec cleanup_assessments(server) :: {:ok, {integer(), integer()}} | {:error, term()}
  @doc """
  Executes cleanup assessments.

iex> PrismaticCompliance.ComplianceContext.cleanup_assessments(arg_1)
    result

iex> PrismaticCompliance.ComplianceContext.cleanup_assessments(arg_2)
    result

iex> PrismaticCompliance.ComplianceContext.cleanup_assessments(arg_3)
    result
  """
  def cleanup_assessments(server) when is_pid(server) or is_atom(server) do
    GenServer.call(server, :cleanup_assessments, 20_000)
  end

  @doc "Gets compliance statistics and metrics."
  @spec get_compliance_statistics(server) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets compliance statistics given server.

iex> PrismaticCompliance.ComplianceContext.get_compliance_statistics(arg_1)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_compliance_statistics(arg_2)
    {:ok, result}

iex> PrismaticCompliance.ComplianceContext.get_compliance_statistics(arg_3)
    {:ok, result}
  """
  def get_compliance_statistics(server) when is_pid(server) or is_atom(server) do
    GenServer.call(server, :get_compliance_statistics, 10_000)
  end

  # GenServer callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticCompliance.ComplianceContext.init([])
    result

iex> PrismaticCompliance.ComplianceContext.init([])
    result

iex> PrismaticCompliance.ComplianceContext.init([])
    result
  """
  def init(opts) do
    state = %{
      assessments: %{},
      assessment_counter: 0,
      max_assessments: Keyword.get(opts, :max_assessments, 500),
      auto_cleanup_days: Keyword.get(opts, :auto_cleanup_days, 180),
      auto_scoring_enabled: Keyword.get(opts, :auto_scoring_enabled, true),
      regulatory_deadline_tracking: Keyword.get(opts, :regulatory_deadline_tracking, true),
      cross_module_links: %{},
      compliance_cache: %{}
    }

    # Schedule periodic cleanup and deadline checks
    schedule_cleanup()
    if state.regulatory_deadline_tracking do
      schedule_deadline_check()
    end

    Logger.info("ComplianceContext started with max_assessments: #{state.max_assessments}")
    {:ok, state}
  end

  @impl true
  def handle_call({:create_assessment, attrs}, _from, state) do
    try do
      assessment_id = generate_assessment_id(state.assessment_counter)
      now = DateTime.utc_now()

      # Validate framework exists
      framework_id = Map.get(attrs, :framework_id)
      case Framework.load(framework_id) do
        {:ok, _framework} ->
          assessment = %ComplianceAssessment{
            id: assessment_id,
            framework_id: framework_id,
            investigation_id: Map.get(attrs, :investigation_id),
            status: :draft,
            overall_score: 0.0,
            compliance_score: 0.0,
            risk_score: 0.0,
            findings: [],
            summary: %{},
            assessor: Map.get(attrs, :assessor, "system"),
            reviewer: nil,
            created_at: now,
            updated_at: now,
            completed_at: nil,
            approved_at: nil,
            regulatory_context: Map.get(attrs, :regulatory_context),
            metadata: Map.get(attrs, :metadata, %{})
          }

          new_assessments = Map.put(state.assessments, assessment_id, assessment)
          new_state = %{state |
            assessments: new_assessments,
            assessment_counter: state.assessment_counter + 1
          }

          Logger.info("Created compliance assessment #{assessment_id} for framework #{framework_id}")
          {:reply, {:ok, assessment}, new_state}

        {:error, reason} ->
          Logger.error("Invalid framework #{framework_id}: #{inspect(reason)}")
          {:reply, {:error, {:invalid_framework, reason}}, state}
      end
    rescue
      error ->
        Logger.error("Failed to create assessment: #{Exception.message(error)}")
        {:reply, {:error, :creation_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_assessment, assessment_id}, _from, state) do
    case Map.get(state.assessments, assessment_id) do
      nil ->
        {:reply, {:error, :not_found}, state}
      assessment ->
        {:reply, {:ok, assessment}, state}
    end
  end

  @impl true
  def handle_call({:update_assessment_status, assessment_id, new_status, transition_opts}, _from, state) do
    case Map.get(state.assessments, assessment_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      assessment ->
        try do
          # Validate status transition
          case validate_status_transition(assessment.status, new_status, :assessment) do
            {:ok, _} ->
              now = DateTime.utc_now()

              # Set completion and approval timestamps
              completed_at = if new_status == :completed and assessment.status != :completed do
                now
              else
                assessment.completed_at
              end

              approved_at = if new_status == :approved and assessment.status != :approved do
                now
              else
                assessment.approved_at
              end

              updated_assessment = %{assessment |
                status: new_status,
                updated_at: now,
                completed_at: completed_at,
                approved_at: approved_at,
                reviewer: Map.get(transition_opts, :reviewer, assessment.reviewer)
              }

              new_assessments = Map.put(state.assessments, assessment_id, updated_assessment)
              new_state = %{state | assessments: new_assessments}

              Logger.info("Updated assessment #{assessment_id}: #{assessment.status} -> #{new_status}")
              {:reply, {:ok, updated_assessment}, new_state}

            {:error, reason} ->
              Logger.warning("Invalid status transition for assessment #{assessment_id}: #{reason}")
              {:reply, {:error, {:invalid_transition, reason}}, state}
          end
        rescue
          error ->
            Logger.error("Failed to update assessment status #{assessment_id}: #{Exception.message(error)}")
            {:reply, {:error, :update_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:assess_compliance, assessment_id, ir_results, opts}, _from, state) do
    case Map.get(state.assessments, assessment_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      assessment ->
        try do
          # Load framework
          {:ok, framework} = Framework.load(assessment.framework_id)

          # Extract evidence from IR results
          {:ok, evidence} = EvidenceExtractor.extract(ir_results, Keyword.merge([
            confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.7),
            include_partial: Keyword.get(opts, :include_partial, true)
          ], opts))

          # Perform control matching
          {:ok, findings} = ControlMatcher.match(framework, evidence, opts)

          # Calculate compliance scores
          compliance_scores = calculate_compliance_scores(findings)

          # Calculate risk score if enabled
          risk_score = if state.auto_scoring_enabled do
            calculate_risk_score_from_findings(findings)
          else
            assessment.risk_score
          end

          # Create compliance findings structs
          compliance_findings = Enum.map(findings, fn finding ->
            create_compliance_finding(assessment.id, assessment.framework_id, finding)
          end)

          # Generate summary
          summary = generate_assessment_summary(compliance_findings, compliance_scores)

          # Update assessment
          updated_assessment = %{assessment |
            status: :completed,
            overall_score: compliance_scores.overall_score,
            compliance_score: compliance_scores.compliance_score,
            risk_score: risk_score,
            findings: compliance_findings,
            summary: summary,
            updated_at: DateTime.utc_now(),
            completed_at: DateTime.utc_now()
          }

          new_assessments = Map.put(state.assessments, assessment_id, updated_assessment)
          new_state = %{state | assessments: new_assessments}

          Logger.info("Completed compliance assessment #{assessment_id}: score=#{compliance_scores.compliance_score}")
          {:reply, {:ok, updated_assessment}, new_state}
        rescue
          error ->
            Logger.error("Failed to assess compliance #{assessment_id}: #{Exception.message(error)}")
            {:reply, {:error, :assessment_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:list_assessments, opts}, _from, state) do
    try do
      assessments = state.assessments
                    |> Map.values()
                    |> apply_assessment_filters(opts)
                    |> sort_assessments(opts)
                    |> limit_assessments(opts)

      {:reply, {:ok, assessments}, state}
    rescue
      error ->
        Logger.error("Failed to list assessments: #{Exception.message(error)}")
        {:reply, {:error, :list_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_findings, assessment_id, opts}, _from, state) do
    case Map.get(state.assessments, assessment_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      assessment ->
        findings = assessment.findings
                   |> apply_finding_filters(opts)
                   |> sort_findings(opts)

        {:reply, {:ok, findings}, state}
    end
  end

  @impl true
  def handle_call({:update_finding, assessment_id, finding_id, updates}, _from, state) do
    case Map.get(state.assessments, assessment_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      assessment ->
        case Enum.find(assessment.findings, &(&1.id == finding_id)) do
          nil ->
            {:reply, {:error, :finding_not_found}, state}

          finding ->
            # Update finding
            updated_finding = Map.merge(finding, Map.merge(updates, %{
              assessed_at: DateTime.utc_now(),
              assessed_by: Map.get(updates, :assessed_by, finding.assessed_by)
            }))

            # Update findings list
            updated_findings = Enum.map(assessment.findings, fn f ->
              if f.id == finding_id, do: updated_finding, else: f
            end)

            # Recalculate scores
            compliance_scores = calculate_compliance_scores(updated_findings)

            updated_assessment = %{assessment |
              findings: updated_findings,
              compliance_score: compliance_scores.compliance_score,
              overall_score: compliance_scores.overall_score,
              updated_at: DateTime.utc_now()
            }

            new_assessments = Map.put(state.assessments, assessment_id, updated_assessment)
            new_state = %{state | assessments: new_assessments}

            {:reply, {:ok, updated_finding}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:link_to_risk, assessment_id, risk_id, link_opts}, _from, state) do
    case Map.get(state.assessments, assessment_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      assessment ->
        try do
          # Create cross-module link
          {:ok, link} = create_cross_module_link(
            :compliance_context,
            assessment_id,
            :risk_context,
            risk_id,
            :assessment_to_risk,
            Map.merge(%{
              strength: 1.0,
              created_by: "system",
              metadata: %{framework_id: assessment.framework_id}
            }, link_opts)
          )

          # Store link
          new_links = Map.put(state.cross_module_links, link.id, link)

          updated_assessment = %{assessment |
            updated_at: DateTime.utc_now(),
            metadata: Map.put(assessment.metadata, :linked_risk_id, risk_id)
          }

          new_assessments = Map.put(state.assessments, assessment_id, updated_assessment)
          new_state = %{state | assessments: new_assessments, cross_module_links: new_links}

          Logger.info("Linked assessment #{assessment_id} to risk #{risk_id} (link: #{link.id})")
          {:reply, {:ok, updated_assessment}, new_state}
        rescue
          error ->
            Logger.error("Failed to link assessment #{assessment_id} to risk #{risk_id}: #{Exception.message(error)}")
            {:reply, {:error, :link_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:link_finding_to_incident, assessment_id, finding_id, incident_id, link_opts}, _from, state) do
    case Map.get(state.assessments, assessment_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      assessment ->
        case Enum.find(assessment.findings, &(&1.id == finding_id)) do
          nil ->
            {:reply, {:error, :finding_not_found}, state}

          finding ->
            try do
              # Create cross-module link
              {:ok, link} = create_cross_module_link(
                :compliance_context,
                finding_id,
                :incident_context,
                incident_id,
                :finding_to_incident,
                Map.merge(%{
                  strength: 1.0,
                  created_by: "system",
                  metadata: %{
                    assessment_id: assessment_id,
                    framework_id: finding.framework_id,
                    requirement_id: finding.requirement_id
                  }
                }, link_opts)
              )

              # Update finding with incident link
              updated_finding = %{finding |
                metadata: Map.put(finding.metadata || %{}, :linked_incident_id, incident_id)
              }

              # Update findings list
              updated_findings = Enum.map(assessment.findings, fn f ->
                if f.id == finding_id, do: updated_finding, else: f
              end)

              updated_assessment = %{assessment |
                findings: updated_findings,
                updated_at: DateTime.utc_now()
              }

              # Store link and update state
              new_links = Map.put(state.cross_module_links, link.id, link)
              new_assessments = Map.put(state.assessments, assessment_id, updated_assessment)
              new_state = %{state | assessments: new_assessments, cross_module_links: new_links}

              Logger.info("Linked finding #{finding_id} to incident #{incident_id} (link: #{link.id})")
              {:reply, {:ok, updated_finding}, new_state}
            rescue
              error ->
                Logger.error("Failed to link finding #{finding_id} to incident #{incident_id}: #{Exception.message(error)}")
                {:reply, {:error, :link_failed}, state}
            end
        end
    end
  end

  @impl true
  def handle_call({:get_compliance_dashboard, opts}, _from, state) do
    try do
      assessments = Map.values(state.assessments)

      dashboard = %{
        summary: %{
          total_assessments: length(assessments),
          by_status: count_by_status(assessments),
          by_framework: count_by_framework(assessments),
          average_compliance_score: calculate_average_compliance_score(assessments),
          critical_findings: count_critical_findings(assessments),
          pending_reviews: count_pending_reviews(assessments)
        },
        recent_assessments: get_recent_assessments(assessments, 5),
        compliance_trends: calculate_compliance_trends(assessments),
        framework_scores: calculate_framework_scores(assessments),
        risk_heatmap: generate_risk_heatmap(assessments),
        upcoming_deadlines: if state.regulatory_deadline_tracking do
          get_upcoming_deadlines(assessments, Keyword.get(opts, :days_ahead, 30))
        else
          []
        end,
        generated_at: DateTime.utc_now()
      }

      {:reply, {:ok, dashboard}, state}
    rescue
      error ->
        Logger.error("Failed to generate compliance dashboard: #{Exception.message(error)}")
        {:reply, {:error, :dashboard_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_regulatory_deadlines, opts}, _from, state) do
    if state.regulatory_deadline_tracking do
      try do
        assessments = Map.values(state.assessments)
        days_ahead = Keyword.get(opts, :days_ahead, 90)

        deadlines = assessments
                    |> extract_regulatory_deadlines(days_ahead)
                    |> sort_deadlines_by_urgency()

        {:reply, {:ok, deadlines}, state}
      rescue
        error ->
          Logger.error("Failed to get regulatory deadlines: #{Exception.message(error)}")
          {:reply, {:error, :deadlines_failed}, state}
      end
    else
      {:reply, {:ok, []}, state}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticCompliance.ComplianceContext.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticCompliance.ComplianceContext.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticCompliance.ComplianceContext.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:cleanup_assessments, _from, state) do
    try do
      cutoff_time = DateTime.add(DateTime.utc_now(), -state.auto_cleanup_days, :day)

      {kept_assessments, archived_count} =
        Enum.reduce(state.assessments, {%{}, 0}, fn {id, assessment}, {kept, archived} ->
          if assessment.status in [:approved, :rejected] and
             assessment.completed_at &&
             DateTime.compare(assessment.completed_at, cutoff_time) == :lt do
            # Archive this assessment (remove from memory)
            {kept, archived + 1}
          else
            # Keep this assessment
            {Map.put(kept, id, assessment), archived}
          end
        end)

      new_state = %{state | assessments: kept_assessments}
      total_remaining = map_size(kept_assessments)

      Logger.info("Cleaned up #{archived_count} completed assessments, #{total_remaining} remaining")
      {:reply, {:ok, {archived_count, total_remaining}}, new_state}
    rescue
      error ->
        Logger.error("Failed to cleanup assessments: #{Exception.message(error)}")
        {:reply, {:error, :cleanup_failed}, state}
    end
  end

  @impl true
  def handle_call(:get_compliance_statistics, _from, state) do
    try do
      assessments = Map.values(state.assessments)
      findings = Enum.flat_map(assessments, & &1.findings)

      stats = %{
        total_assessments: length(assessments),
        total_findings: length(findings),
        by_status: count_by_status(assessments),
        by_framework: count_by_framework(assessments),
        finding_status_breakdown: count_findings_by_status(findings),
        finding_severity_breakdown: count_findings_by_severity(findings),
        average_compliance_score: calculate_average_compliance_score(assessments),
        average_risk_score: calculate_average_risk_score(assessments),
        compliance_trend: calculate_recent_compliance_trend(assessments),
        critical_gaps: identify_critical_gaps(findings),
        cross_module_links: map_size(state.cross_module_links),
        cache_size: map_size(state.compliance_cache)
      }

      {:reply, {:ok, stats}, state}
    rescue
      error ->
        Logger.error("Failed to get compliance statistics: #{Exception.message(error)}")
        {:reply, {:error, :statistics_failed}, state}
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticCompliance.ComplianceContext.handle_info(:value, %{})
    result

iex> PrismaticCompliance.ComplianceContext.handle_info(:value, %{})
    result

iex> PrismaticCompliance.ComplianceContext.handle_info(:value, %{})
    result
  """
  def handle_info(:periodic_cleanup, state) do
    # Perform cleanup without blocking caller
    caller_pid = self()
    spawn_link(fn ->
      try do
        GenServer.call(caller_pid, :cleanup_assessments, 20_000)
      rescue
        error ->
          Logger.warning("Periodic cleanup failed: #{Exception.message(error)}")
      end
    end)

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, state}
  end

  @impl true
  def handle_info(:check_deadlines, state) do
    if state.regulatory_deadline_tracking do
      # Check for approaching deadlines and notify
      spawn_link(fn ->
        try do
          assessments = Map.values(state.assessments)
          urgent_deadlines = get_upcoming_deadlines(assessments, 7) # 7 days ahead

          if not Enum.empty?(urgent_deadlines) do
            Logger.warning("Urgent compliance deadlines approaching: #{length(urgent_deadlines)} items")
          end
        rescue
          error ->
            Logger.warning("Deadline check failed: #{Exception.message(error)}")
        end
      end)
    end

    # Schedule next check
    schedule_deadline_check()

    {:noreply, state}
  end

  # Private functions

  defp generate_assessment_id(counter) do
    date_prefix = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string() |> String.replace("-", "")
    "ASSESS-#{date_prefix}-#{String.pad_leading(to_string(counter), 4, "0")}"
  end

  defp validate_status_transition(from_status, to_status, entity_type) do
    valid_transitions = get_valid_transitions(entity_type)
    if {from_status, to_status} in valid_transitions do
      {:ok, :valid}
    else
      {:error, "Invalid transition from #{from_status} to #{to_status} for #{entity_type}"}
    end
  end

  defp get_valid_transitions(:assessment) do
    [
      {:draft, :in_progress},
      {:in_progress, :completed},
      {:completed, :approved},
      {:completed, :rejected},
      {:rejected, :in_progress},  # Reopen for fixes
      {:approved, :in_progress}   # Reopen for updates
    ]
  end

  defp calculate_compliance_scores(findings) do
    case findings do
      [] ->
        %{overall_score: 0.0, compliance_score: 0.0}

      _ ->
        total_findings = length(findings)

        compliant_count = Enum.count(findings, &(&1.status == :compliant))
        partial_count = Enum.count(findings, &(&1.status == :partial))

        # Calculate compliance score (compliant + 0.5 * partial)
        compliance_score = (compliant_count + 0.5 * partial_count) / total_findings

        # Calculate overall score including confidence weights
        confidence_weighted_score = findings
                                   |> Enum.map(fn finding ->
                                     case finding.status do
                                       :compliant -> finding.confidence || 1.0
                                       :partial -> (finding.confidence || 0.5) * 0.5
                                       _ -> 0.0
                                     end
                                   end)
                                   |> Enum.sum()
                                   |> Kernel./(total_findings)

        %{
          overall_score: Float.round(confidence_weighted_score, 3),
          compliance_score: Float.round(compliance_score, 3)
        }
    end
  end

  defp calculate_risk_score_from_findings(findings) do
    non_compliant = Enum.count(findings, &(&1.status == :non_compliant))
    critical_findings = Enum.count(findings, &(&1.severity == :critical))
    high_findings = Enum.count(findings, &(&1.severity == :high))

    # Risk score based on non-compliance and severity
    base_risk = non_compliant / max(length(findings), 1)
    severity_multiplier = 1 + 0.5 * critical_findings + 0.3 * high_findings

    Float.round(min(base_risk * severity_multiplier, 1.0), 3)
  end

  defp create_compliance_finding(assessment_id, framework_id, finding_data) do
    %ComplianceFinding{
      id: "finding_#{System.unique_integer([:positive])}",
      framework_id: framework_id,
      requirement_id: finding_data.requirement_id,
      control_ids: Enum.map(Map.get(finding_data, :supporting_controls, []), & &1.id),
      status: finding_data.status,
      severity: determine_finding_severity(finding_data),
      confidence: finding_data.confidence || 0.8,
      evidence_count: length(Map.get(finding_data, :supporting_evidence, [])),
      supporting_evidence: Map.get(finding_data, :supporting_evidence, []),
      gaps: Map.get(finding_data, :gaps, []),
      recommendations: Map.get(finding_data, :recommendations, []),
      assessed_by: "system",
      assessed_at: DateTime.utc_now(),
      next_review_at: calculate_next_review_date(finding_data),
      metadata: %{
        assessment_id: assessment_id,
        control_scores: Map.get(finding_data, :control_scores, %{})
      }
    }
  end

  defp determine_finding_severity(finding_data) do
    case finding_data.status do
      :non_compliant ->
        critical_controls = Map.get(finding_data, :critical_controls, 0)
        if critical_controls > 0, do: :critical, else: :high
      :partial ->
        :medium
      :compliant ->
        :low
      _ ->
        :low
    end
  end

  defp calculate_next_review_date(finding_data) do
    case finding_data.status do
      :non_compliant -> DateTime.add(DateTime.utc_now(), 30, :day)  # 30 days
      :partial -> DateTime.add(DateTime.utc_now(), 90, :day)        # 90 days
      :compliant -> DateTime.add(DateTime.utc_now(), 365, :day)     # 1 year
      _ -> DateTime.add(DateTime.utc_now(), 180, :day)              # 6 months default
    end
  end

  defp generate_assessment_summary(findings, compliance_scores) do
    %{
      total_findings: length(findings),
      compliant: Enum.count(findings, &(&1.status == :compliant)),
      partial: Enum.count(findings, &(&1.status == :partial)),
      non_compliant: Enum.count(findings, &(&1.status == :non_compliant)),
      not_applicable: Enum.count(findings, &(&1.status == :not_applicable)),
      pending_review: Enum.count(findings, &(&1.status == :pending_review)),
      critical_gaps: Enum.count(findings, &(&1.severity == :critical)),
      high_severity: Enum.count(findings, &(&1.severity == :high)),
      compliance_percentage: Float.round(compliance_scores.compliance_score * 100, 1),
      overall_score: compliance_scores.overall_score,
      generated_at: DateTime.utc_now()
    }
  end

  defp create_cross_module_link(source_module, source_id, target_module, target_id, link_type, opts) do
    link = %CrossModuleLink{
      id: "link_" <> Base.encode32(:crypto.strong_rand_bytes(8), padding: false),
      source_module: source_module,
      source_id: source_id,
      target_module: target_module,
      target_id: target_id,
      link_type: link_type,
      strength: Map.get(opts, :strength, 1.0),
      created_at: Map.get(opts, :created_at, DateTime.utc_now()),
      created_by: Map.get(opts, :created_by, "system"),
      metadata: Map.get(opts, :metadata, %{})
    }
    {:ok, link}
  end

  # Filtering and sorting functions

  defp apply_assessment_filters(assessments, opts) do
    assessments
    |> filter_by_status(Keyword.get(opts, :status))
    |> filter_by_framework(Keyword.get(opts, :framework_id))
    |> filter_by_assessor(Keyword.get(opts, :assessor))
    |> filter_by_date_range(Keyword.get(opts, :created_after), Keyword.get(opts, :created_before))
  end

  defp filter_by_status(assessments, nil), do: assessments
  defp filter_by_status(assessments, status), do: Enum.filter(assessments, &(&1.status == status))

  defp filter_by_framework(assessments, nil), do: assessments
  defp filter_by_framework(assessments, framework_id), do: Enum.filter(assessments, &(&1.framework_id == framework_id))

  defp filter_by_assessor(assessments, nil), do: assessments
  defp filter_by_assessor(assessments, assessor), do: Enum.filter(assessments, &(&1.assessor == assessor))

  defp filter_by_date_range(assessments, nil, nil), do: assessments
  defp filter_by_date_range(assessments, created_after, created_before) do
    Enum.filter(assessments, fn assessment ->
      after_check = if created_after, do: DateTime.compare(assessment.created_at, created_after) != :lt, else: true
      before_check = if created_before, do: DateTime.compare(assessment.created_at, created_before) != :gt, else: true
      after_check and before_check
    end)
  end

  defp sort_assessments(assessments, opts) do
    sort_by = Keyword.get(opts, :sort_by, :created_at)
    sort_order = Keyword.get(opts, :sort_order, :desc)

    case sort_by do
      :created_at ->
        Enum.sort(assessments, fn a, b ->
          compare_result = DateTime.compare(a.created_at, b.created_at)
          if sort_order == :desc, do: compare_result == :gt, else: compare_result == :lt
        end)

      :compliance_score ->
        Enum.sort(assessments, fn a, b ->
          if sort_order == :desc, do: a.compliance_score > b.compliance_score, else: a.compliance_score < b.compliance_score
        end)

      :status ->
        status_order = [:draft, :in_progress, :completed, :approved, :rejected]
        Enum.sort(assessments, fn a, b ->
          a_index = Enum.find_index(status_order, &(&1 == a.status)) || 999
          b_index = Enum.find_index(status_order, &(&1 == b.status)) || 999
          if sort_order == :desc, do: a_index > b_index, else: a_index < b_index
        end)

      _ ->
        assessments
    end
  end

  defp limit_assessments(assessments, opts) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    assessments
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  defp apply_finding_filters(findings, opts) do
    findings
    |> filter_findings_by_status(Keyword.get(opts, :status))
    |> filter_findings_by_severity(Keyword.get(opts, :severity))
    |> filter_findings_by_requirement(Keyword.get(opts, :requirement_id))
  end

  defp filter_findings_by_status(findings, nil), do: findings
  defp filter_findings_by_status(findings, status), do: Enum.filter(findings, &(&1.status == status))

  defp filter_findings_by_severity(findings, nil), do: findings
  defp filter_findings_by_severity(findings, severity), do: Enum.filter(findings, &(&1.severity == severity))

  defp filter_findings_by_requirement(findings, nil), do: findings
  defp filter_findings_by_requirement(findings, requirement_id), do: Enum.filter(findings, &(&1.requirement_id == requirement_id))

  defp sort_findings(findings, opts) do
    sort_by = Keyword.get(opts, :sort_by, :severity)

    case sort_by do
      :severity ->
        severity_order = [:critical, :high, :medium, :low]
        Enum.sort(findings, fn a, b ->
          a_index = Enum.find_index(severity_order, &(&1 == a.severity)) || 999
          b_index = Enum.find_index(severity_order, &(&1 == b.severity)) || 999
          a_index < b_index
        end)

      :confidence ->
        Enum.sort(findings, &(&1.confidence >= &2.confidence))

      _ ->
        findings
    end
  end

  # Statistics and dashboard functions

  defp count_by_status(assessments) do
    Enum.reduce(assessments, %{}, fn assessment, acc ->
      Map.update(acc, assessment.status, 1, &(&1 + 1))
    end)
  end

  defp count_by_framework(assessments) do
    Enum.reduce(assessments, %{}, fn assessment, acc ->
      Map.update(acc, assessment.framework_id, 1, &(&1 + 1))
    end)
  end

  defp count_findings_by_status(findings) do
    Enum.reduce(findings, %{}, fn finding, acc ->
      Map.update(acc, finding.status, 1, &(&1 + 1))
    end)
  end

  defp count_findings_by_severity(findings) do
    Enum.reduce(findings, %{}, fn finding, acc ->
      Map.update(acc, finding.severity, 1, &(&1 + 1))
    end)
  end

  defp calculate_average_compliance_score(assessments) do
    case assessments do
      [] -> 0.0
      _ ->
        total = Enum.reduce(assessments, 0.0, &(&2 + &1.compliance_score))
        Float.round(total / length(assessments), 3)
    end
  end

  defp calculate_average_risk_score(assessments) do
    case assessments do
      [] -> 0.0
      _ ->
        total = Enum.reduce(assessments, 0.0, &(&2 + &1.risk_score))
        Float.round(total / length(assessments), 3)
    end
  end

  defp count_critical_findings(assessments) do
    assessments
    |> Enum.flat_map(& &1.findings)
    |> Enum.count(&(&1.severity == :critical))
  end

  defp count_pending_reviews(assessments) do
    Enum.count(assessments, &(&1.status == :completed))
  end

  defp get_recent_assessments(assessments, limit) do
    assessments
    |> Enum.sort(&(DateTime.compare(&1.created_at, &2.created_at) == :gt))
    |> Enum.take(limit)
  end

  defp calculate_compliance_trends(assessments) do
    # Simple trend calculation over last 30 days
    now = DateTime.utc_now()
    thirty_days_ago = DateTime.add(now, -30, :day)

    recent_assessments = Enum.filter(assessments, fn assessment ->
      DateTime.compare(assessment.created_at, thirty_days_ago) == :gt
    end)

    case recent_assessments do
      [] -> %{trend: "stable", average: 0.0}
      _ ->
        avg_score = calculate_average_compliance_score(recent_assessments)
        %{trend: "improving", average: avg_score}  # Simplified trend analysis
    end
  end

  defp calculate_framework_scores(assessments) do
    assessments
    |> Enum.group_by(& &1.framework_id)
    |> Enum.map(fn {framework_id, framework_assessments} ->
      {framework_id, %{
        average_score: calculate_average_compliance_score(framework_assessments),
        count: length(framework_assessments),
        last_updated: Enum.max_by(framework_assessments, & &1.updated_at).updated_at
      }}
    end)
    |> Map.new()
  end

  defp generate_risk_heatmap(assessments) do
    assessments
    |> Enum.group_by(& &1.framework_id)
    |> Enum.map(fn {framework_id, framework_assessments} ->
      avg_risk = calculate_average_risk_score(framework_assessments)
      avg_compliance = calculate_average_compliance_score(framework_assessments)

      {framework_id, %{
        risk_score: avg_risk,
        compliance_score: avg_compliance,
        risk_level: determine_risk_level(avg_risk, avg_compliance)
      }}
    end)
    |> Map.new()
  end

  defp determine_risk_level(risk_score, compliance_score) do
    cond do
      risk_score > 0.8 or compliance_score < 0.3 -> :critical
      risk_score > 0.6 or compliance_score < 0.5 -> :high
      risk_score > 0.4 or compliance_score < 0.7 -> :medium
      true -> :low
    end
  end

  defp get_upcoming_deadlines(assessments, days_ahead) do
    cutoff_date = DateTime.add(DateTime.utc_now(), days_ahead, :day)

    assessments
    |> Enum.flat_map(& &1.findings)
    |> Enum.filter(fn finding ->
      finding.next_review_at &&
      DateTime.compare(finding.next_review_at, cutoff_date) == :lt
    end)
    |> Enum.map(fn finding ->
      %{
        finding_id: finding.id,
        requirement_id: finding.requirement_id,
        framework_id: finding.framework_id,
        deadline: finding.next_review_at,
        severity: finding.severity,
        status: finding.status,
        days_until: DateTime.diff(finding.next_review_at, DateTime.utc_now(), :day)
      }
    end)
    |> Enum.sort_by(& &1.days_until)
  end

  defp extract_regulatory_deadlines(assessments, days_ahead) do
    get_upcoming_deadlines(assessments, days_ahead)
  end

  defp sort_deadlines_by_urgency(deadlines) do
    Enum.sort(deadlines, &(&1.days_until <= &2.days_until))
  end

  defp calculate_recent_compliance_trend(assessments) do
    # Calculate trend over time periods
    now = DateTime.utc_now()
    periods = [
      {7, :week},
      {30, :month},
      {90, :quarter}
    ]

    Enum.map(periods, fn {days, period} ->
      start_date = DateTime.add(now, -days, :day)
      period_assessments = Enum.filter(assessments, fn assessment ->
        DateTime.compare(assessment.created_at, start_date) == :gt
      end)

      {period, %{
        count: length(period_assessments),
        average_score: calculate_average_compliance_score(period_assessments)
      }}
    end)
    |> Map.new()
  end

  defp identify_critical_gaps(findings) do
    findings
    |> Enum.filter(&(&1.severity in [:critical, :high] and &1.status == :non_compliant))
    |> Enum.map(fn finding ->
      %{
        requirement_id: finding.requirement_id,
        framework_id: finding.framework_id,
        severity: finding.severity,
        gaps: finding.gaps,
        recommendations: finding.recommendations
      }
    end)
    |> Enum.take(10)  # Top 10 critical gaps
  end

  defp schedule_cleanup do
    # Clean up every 24 hours
    Process.send_after(self(), :periodic_cleanup, :timer.hours(24))
  end

  defp schedule_deadline_check do
    # Check deadlines every 4 hours
    Process.send_after(self(), :check_deadlines, :timer.hours(4))
  end
end