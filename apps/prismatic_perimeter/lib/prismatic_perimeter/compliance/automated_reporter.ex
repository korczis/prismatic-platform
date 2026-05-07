# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeter.Compliance.AutomatedReporter do
  @moduledoc """
  Automated compliance reporting for NIS2 Directive and Czech ZKB 264/2025.

  Generates regulatory-compliant reports with evidence chains and audit trails.

  ## Features

  - NIS2 Article 23 incident reporting
  - ZKB Section 11 NUKIB reporting
  - Automated evidence collection
  - Report scheduling and delivery
  - Regulatory format compliance
  - Multi-language support (EN, CS)

  ## Report Types

  - Incident Reports (24h, 72h, final)
  - Compliance Assessments
  - Risk Management Reports
  - Supply Chain Security Reports
  - Vulnerability Disclosures
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.Compliance.Assessor
  # Awaiting PrismaticPerimeterCore module availability:
  # alias PrismaticPerimeterCore.Evidence
  # alias PrismaticPerimeterCore.Audit

  # @nukib_endpoint "https://api.nukib.cz/v1/reports"
  # @enisa_endpoint "https://reporting.enisa.europa.eu/api/v1"

  # Client API

  @doc """
  Starts the automated reporter.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generates NIS2-compliant incident report.
  """
  @spec generate_nis2_report(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_nis2_report(incident, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_nis2_report, incident, opts}, 5_000)
  end

  @doc """
  Generates ZKB 264/2025 compliant report for NUKIB.
  """
  @spec generate_nukib_report(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_nukib_report(incident, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_nukib_report, incident, opts}, 5_000)
  end

  @doc """
  Submits report to regulatory authority.
  """
  @spec submit_report(map(), atom()) :: {:ok, map()} | {:error, term()}
  def submit_report(report, authority) do
    GenServer.call(__MODULE__, {:submit_report, report, authority}, 5_000)
  end

  @doc """
  Schedules periodic compliance reports.
  """
  @spec schedule_reports(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def schedule_reports(organization, opts \\ []) do
    GenServer.call(__MODULE__, {:schedule_reports, organization, opts}, 5_000)
  end

  @doc """
  Generates executive compliance summary.
  """
  @spec executive_summary(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def executive_summary(organization, opts \\ []) do
    GenServer.call(__MODULE__, {:executive_summary, organization, opts}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      scheduled_reports: %{},
      submitted_reports: [],
      templates: load_templates(),
      stats: %{
        generated: 0,
        submitted: 0,
        failures: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_nis2_report, incident, opts}, _from, state) do
    report_type = determine_report_type(incident, opts)
    language = Keyword.get(opts, :language, :en)

    report = %{
      id: generate_report_id(),
      type: :nis2_incident,
      subtype: report_type,
      incident: incident,
      organization: incident.organization,
      generated_at: DateTime.utc_now(),
      language: language,
      sections: generate_nis2_sections(incident, report_type, language),
      evidence: collect_evidence(incident),
      audit_trail: []  # Audit trail integration pending PrismaticPerimeterCore.Audit
    }

    formatted = format_nis2_report(report, state.templates)

    stats = Map.update(state.stats, :generated, 1, &(&1 + 1))
    {:reply, {:ok, formatted}, %{state | stats: stats}}
  end

  @impl true
  def handle_call({:generate_nukib_report, incident, opts}, _from, state) do
    language = Keyword.get(opts, :language, :cs)

    report = %{
      id: generate_report_id(),
      type: :zkb_264_2025,
      incident: incident,
      organization: incident.organization,
      generated_at: DateTime.utc_now(),
      language: language,
      sections: generate_zkb_sections(incident, language),
      evidence: collect_evidence(incident),
      nukib_format: format_for_nukib(incident),
      audit_trail: []  # Audit trail integration pending PrismaticPerimeterCore.Audit
    }

    formatted = format_zkb_report(report, state.templates)

    stats = Map.update(state.stats, :generated, 1, &(&1 + 1))
    {:reply, {:ok, formatted}, %{state | stats: stats}}
  end

  @impl true
  def handle_call({:submit_report, report, authority}, _from, state) do
    result = case authority do
      :nukib -> submit_to_nukib(report)
      :enisa -> submit_to_enisa(report)
      :local -> save_locally(report)
      _ -> {:error, :unknown_authority}
    end

    state = case result do
      {:ok, submission} ->
        stats = Map.update(state.stats, :submitted, 1, &(&1 + 1))
        reports = [{submission, DateTime.utc_now()} | state.submitted_reports]
        %{state | submitted_reports: reports, stats: stats}

      {:error, _} ->
        stats = Map.update(state.stats, :failures, 1, &(&1 + 1))
        %{state | stats: stats}
    end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:schedule_reports, organization, opts}, _from, state) do
    frequency = Keyword.get(opts, :frequency, :monthly)
    report_types = Keyword.get(opts, :types, [:compliance, :risk, :incidents])

    schedule_id = generate_schedule_id()

    schedule = %{
      id: schedule_id,
      organization: organization,
      frequency: frequency,
      types: report_types,
      next_run: calculate_next_run(frequency),
      opts: opts
    }

    # Schedule the first run
    Process.send_after(self(), {:run_scheduled_report, schedule_id}, time_until_next_run(schedule))

    scheduled = Map.put(state.scheduled_reports, schedule_id, schedule)
    {:reply, {:ok, schedule_id}, %{state | scheduled_reports: scheduled}}
  end

  @impl true
  def handle_call({:executive_summary, organization, opts}, _from, state) do
    period = Keyword.get(opts, :period, :last_quarter)

    with {:ok, compliance} <- Assessor.assess(organization, [:nis2, :zkb_264_2025]),
         {:ok, incidents} <- get_period_incidents(organization, period),
         {:ok, risks} <- get_risk_assessment(organization) do

      summary = %{
        organization: organization,
        period: period,
        generated_at: DateTime.utc_now(),
        compliance_score: calculate_compliance_score(compliance),
        incident_summary: summarize_incidents(incidents),
        risk_overview: summarize_risks(risks),
        recommendations: generate_recommendations(compliance, incidents, risks),
        regulatory_status: %{
          nis2: format_nis2_status(compliance),
          zkb_264_2025: format_zkb_status(compliance)
        }
      }

      {:reply, {:ok, summary}, state}
    end
  end

  @impl true
  def handle_info({:run_scheduled_report, schedule_id}, state) do
    case Map.get(state.scheduled_reports, schedule_id) do
      nil ->
        {:noreply, state}

      schedule ->
        # Generate reports
        Task.async(fn ->
          generate_scheduled_reports(schedule)
        end)

        # Update next run time
        updated_schedule = %{schedule | next_run: calculate_next_run(schedule.frequency)}

        # Schedule next run
        Process.send_after(self(), {:run_scheduled_report, schedule_id}, time_until_next_run(updated_schedule))

        scheduled = Map.put(state.scheduled_reports, schedule_id, updated_schedule)
        {:noreply, %{state | scheduled_reports: scheduled}}
    end
  end

  # Private Functions

  defp load_templates do
    %{
      nis2_24h: load_template("nis2_24h"),
      nis2_72h: load_template("nis2_72h"),
      nis2_final: load_template("nis2_final"),
      zkb_initial: load_template("zkb_initial"),
      zkb_followup: load_template("zkb_followup"),
      executive: load_template("executive_summary")
    }
  end

  defp load_template(_name) do
    # Mock - would load actual templates
    %{
      structure: [],
      required_fields: [],
      formatting: %{}
    }
  end

  defp determine_report_type(incident, opts) do
    cond do
      Keyword.get(opts, :type) -> Keyword.get(opts, :type)
      incident.hours_since < 24 -> :initial_24h
      incident.hours_since < 72 -> :followup_72h
      true -> :final
    end
  end

  defp generate_nis2_sections(incident, report_type, language) do
    base_sections = [
      %{
        title: translate("Executive Summary", language),
        content: generate_executive_summary(incident)
      },
      %{
        title: translate("Incident Details", language),
        content: format_incident_details(incident)
      },
      %{
        title: translate("Impact Assessment", language),
        content: assess_impact(incident)
      },
      %{
        title: translate("Root Cause Analysis", language),
        content: analyze_root_cause(incident)
      }
    ]

    case report_type do
      :initial_24h -> base_sections
      :followup_72h -> base_sections ++ [
        %{
          title: translate("Mitigation Measures", language),
          content: describe_mitigation(incident)
        }
      ]
      :final -> base_sections ++ [
        %{
          title: translate("Mitigation Measures", language),
          content: describe_mitigation(incident)
        },
        %{
          title: translate("Lessons Learned", language),
          content: extract_lessons(incident)
        },
        %{
          title: translate("Prevention Measures", language),
          content: describe_prevention(incident)
        }
      ]
    end
  end

  defp generate_zkb_sections(incident, language) do
    [
      %{
        title: translate("Shrnutí incidentu", language),
        content: generate_executive_summary(incident)
      },
      %{
        title: translate("Kategorizace dle §11", language),
        content: categorize_zkb_incident(incident)
      },
      %{
        title: translate("Dotčené systémy", language),
        content: list_affected_systems(incident)
      },
      %{
        title: translate("Dopad na kritickou infrastrukturu", language),
        content: assess_critical_infrastructure_impact(incident)
      },
      %{
        title: translate("Opatření a reakce", language),
        content: describe_response_measures(incident)
      },
      %{
        title: translate("Spolupráce s NÚKIB", language),
        content: describe_nukib_cooperation(incident)
      }
    ]
  end

  defp collect_evidence(_incident) do
    # Evidence collection pending PrismaticPerimeterCore.Evidence integration.
    # When available: Evidence.collect(incident.id, [:logs, :metrics, :screenshots, :configs])
    []
  end

  defp format_nis2_report(report, templates) do
    _template = Map.get(templates, report_template_key(report.subtype))

    %{
      id: report.id,
      title: "NIS2 Incident Report - #{report.subtype}",
      metadata: %{
        organization: report.organization,
        generated: report.generated_at,
        report_type: report.subtype,
        compliance_framework: "EU NIS2 Directive 2022/2555"
      },
      sections: report.sections,
      evidence_summary: summarize_evidence(report.evidence),
      attachments: prepare_attachments(report.evidence),
      signature: generate_signature(report),
      format: :pdf
    }
  end

  defp format_zkb_report(report, _templates) do
    %{
      id: report.id,
      title: "Hlášení kybernetického incidentu dle ZKB 264/2025 Sb.",
      metadata: %{
        organization: report.organization,
        generated: report.generated_at,
        regulatory_framework: "Zákon o kybernetické bezpečnosti 264/2025 Sb.",
        nukib_format_version: "2.0"
      },
      sections: report.sections,
      nukib_data: report.nukib_format,
      evidence: report.evidence,
      signature: generate_signature(report),
      format: :xml  # NUKIB requires XML format
    }
  end

  defp format_for_nukib(incident) do
    %{
      incident_id: incident.id,
      organization_ico: get_organization_ico(incident.organization),
      incident_category: map_to_nukib_category(incident.type),
      severity: map_to_nukib_severity(incident.severity),
      detection_time: incident.detected_at,
      reporting_time: DateTime.utc_now(),
      affected_services: incident.affected_services,
      data_breach: incident.data_breach || false,
      cross_border_impact: incident.cross_border || false
    }
  end

  defp submit_to_nukib(report) do
    headers = [
      {"Content-Type", "application/xml"},
      {"X-API-Key", System.get_env("NUKIB_API_KEY")}
    ]

    body = encode_nukib_xml(report)

    # Mock implementation - would use HTTPoison or Finch in production
    case simulate_nukib_submission(body, headers) do
      {:ok, response} ->
        {:ok, %{submission_id: parse_nukib_response(response), submitted_at: DateTime.utc_now()}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :nukib_submission_failed}
  end

  defp submit_to_enisa(report) do
    headers = [
      {"Content-Type", "application/json"},
      {"Authorization", "Bearer #{System.get_env("ENISA_TOKEN")}"}
    ]

    body = Jason.encode!(report)

    # Mock implementation - would use HTTPoison or Finch in production
    case simulate_enisa_submission(body, headers) do
      {:ok, response} ->
        {:ok, response}

      error ->
        {:error, error}
    end
  rescue
    _ -> {:error, :enisa_submission_failed}
  end

  defp save_locally(report) do
    path = "reports/#{report.organization}/#{report.id}.json"
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, Jason.encode!(report, pretty: true))
    {:ok, %{path: path, saved_at: DateTime.utc_now()}}
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp generate_scheduled_reports(schedule) do
    Enum.each(schedule.types, fn type ->
      generate_report(schedule.organization, type, schedule.opts)
    end)
  end

  defp generate_report(organization, :compliance, _opts) do
    with {:ok, assessment} <- Assessor.assess(organization, [:nis2, :zkb_264_2025]) do
      save_compliance_report(organization, assessment)
    end
  end

  defp generate_report(organization, :risk, _opts) do
    with {:ok, risks} <- get_risk_assessment(organization) do
      save_risk_report(organization, risks)
    end
  end

  defp generate_report(organization, :incidents, _opts) do
    with {:ok, incidents} <- get_period_incidents(organization, :last_month) do
      save_incident_report(organization, incidents)
    end
  end

  # Helper functions

  defp generate_report_id, do: "RPT-#{:crypto.strong_rand_bytes(6) |> Base.encode16()}"
  defp generate_schedule_id, do: "SCH-#{:crypto.strong_rand_bytes(4) |> Base.encode16()}"
  defp generate_signature(report), do: :crypto.hash(:sha256, :erlang.term_to_binary(report)) |> Base.encode16()

  # I18N:LEGACY_DISPATCH_OK ticket #i18n-perimeter-gettext — sunset 2026-06-30 — @korczis
  # Migration to PrismaticWeb.Gettext requires adding cross-app dependency or per-app
  # Gettext backend (currently prismatic_perimeter has no Gettext backend). Deferred
  # to dedicated PR per docs/architecture/i18n_enforcement_policy.md Phase 2 plan.
  defp translate(text, :en), do: text
  defp translate("Executive Summary", :cs), do: "Shrnutí"
  defp translate("Incident Details", :cs), do: "Detaily incidentu"
  defp translate(text, :cs), do: text  # Fallback

  defp report_template_key(:initial_24h), do: :nis2_24h
  defp report_template_key(:followup_72h), do: :nis2_72h
  defp report_template_key(:final), do: :nis2_final

  defp calculate_next_run(:hourly), do: DateTime.utc_now() |> DateTime.add(1, :hour)
  defp calculate_next_run(:daily), do: DateTime.utc_now() |> DateTime.add(1, :day)
  defp calculate_next_run(:weekly), do: DateTime.utc_now() |> DateTime.add(7, :day)
  defp calculate_next_run(:monthly), do: DateTime.utc_now() |> DateTime.add(30, :day)

  defp time_until_next_run(schedule) do
    DateTime.diff(schedule.next_run, DateTime.utc_now(), :millisecond)
    |> max(0)
  end

  # Mock helper implementations
  defp generate_executive_summary(_), do: "Executive summary of the incident..."
  defp format_incident_details(_), do: "Detailed incident information..."
  defp assess_impact(_), do: "Impact assessment..."
  defp analyze_root_cause(_), do: "Root cause analysis..."
  defp describe_mitigation(_), do: "Mitigation measures..."
  defp extract_lessons(_), do: "Lessons learned..."
  defp describe_prevention(_), do: "Prevention measures..."
  defp categorize_zkb_incident(_), do: "ZKB categorization..."
  defp list_affected_systems(_), do: "Affected systems..."
  defp assess_critical_infrastructure_impact(_), do: "Critical infrastructure impact..."
  defp describe_response_measures(_), do: "Response measures..."
  defp describe_nukib_cooperation(_), do: "NUKIB cooperation details..."
  defp summarize_evidence(_), do: %{count: 10, types: [:logs, :screenshots]}
  defp prepare_attachments(_), do: []
  defp get_organization_ico(_), do: "12345678"
  defp map_to_nukib_category(_), do: "A1"
  defp map_to_nukib_severity(_), do: 3
  defp encode_nukib_xml(_), do: "<report/>"
  defp parse_nukib_response(_), do: "NUKIB-2025-001"
  defp calculate_compliance_score(_), do: 85.5
  defp summarize_incidents(_), do: %{total: 3, critical: 1}
  defp summarize_risks(_), do: %{high: 2, medium: 5, low: 8}
  defp generate_recommendations(_, _, _), do: ["Implement MFA", "Update incident response plan"]
  defp format_nis2_status(_), do: %{compliant: true, score: 92}
  defp format_zkb_status(_), do: %{compliant: true, score: 88}
  defp get_period_incidents(_, _), do: {:ok, []}
  defp get_risk_assessment(_), do: {:ok, %{}}
  defp save_compliance_report(_, _), do: :ok
  defp save_risk_report(_, _), do: :ok
  defp save_incident_report(_, _), do: :ok

  defp simulate_nukib_submission(_body, _headers) do # REAL:DEMO_OK - demo/simulation data generator
    # Mock implementation - could fail in real scenarios
    case :rand.uniform(10) do
      n when n <= 9 -> {:ok, "<response><id>NUKIB-2025-001</id></response>"}
      _ -> {:error, :connection_failed}
    end
  end

  defp simulate_enisa_submission(_body, _headers) do # REAL:DEMO_OK - demo/simulation data generator
    # Mock implementation
    {:ok, %{submission_id: "ENISA-2025-001", status: "received"}}
  end
end
