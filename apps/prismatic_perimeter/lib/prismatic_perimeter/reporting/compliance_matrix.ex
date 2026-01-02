defmodule PrismaticPerimeter.Reporting.ComplianceMatrix do
  @moduledoc """
  Compliance Matrix Report Generation for External Attack Surface.

  Generates comprehensive compliance matrix reports mapping attack surface
  findings to NIS2 Directive and Czech ZKB 264/2025 Sb. requirements.

  ## Report Types

  1. **Matrix Report** - Full control-by-control mapping
  2. **Gap Analysis** - Focus on non-compliant areas
  3. **Executive Summary** - High-level compliance posture
  4. **Remediation Roadmap** - Prioritized action plan

  ## Matrix Structure

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                    COMPLIANCE MATRIX REPORT                         │
  ├─────────────────────────────────────────────────────────────────────┤
  │  Domain: example.com        Generated: 2026-01-01                   │
  │  Frameworks: NIS2, ZKB 264/2025                                     │
  ├─────────────────────────────────────────────────────────────────────┤
  │  Requirement  │ Control         │ Status   │ Evidence │ Gap        │
  │  ─────────────┼─────────────────┼──────────┼──────────┼──────────  │
  │  NIS2-RM-001  │ Risk Analysis   │ Partial  │ 3 items  │ Documented │
  │  NIS2-IM-001  │ Incident Plan   │ Compliant│ 5 items  │ None       │
  │  ZKB-AM-001   │ Asset Register  │ Non-Comp │ 0 items  │ Critical   │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ## Example

      {:ok, matrix} = ComplianceMatrix.generate("example.com", [:nis2, :zkb_264_2025])
      {:ok, gaps} = ComplianceMatrix.gap_analysis("example.com")
      {:ok, roadmap} = ComplianceMatrix.remediation_roadmap("example.com")
  """

  require Logger

  alias PrismaticPerimeter.Compliance.Assessor
  alias PrismaticPerimeter.Risk.UnifiedScorer

  @type compliance_status :: :compliant | :partial | :non_compliant | :not_assessed
  @type priority :: :critical | :high | :medium | :low

  @type matrix_entry :: %{
          requirement_id: String.t(),
          requirement_name: String.t(),
          framework: atom(),
          category: String.t(),
          status: compliance_status(),
          score: float(),
          controls_passed: non_neg_integer(),
          controls_total: non_neg_integer(),
          evidence_count: non_neg_integer(),
          evidence_summary: [String.t()],
          gaps: [String.t()],
          remediation: String.t() | nil,
          priority: priority(),
          deadline: Date.t() | nil
        }

  @type matrix_report :: %{
          domain: String.t(),
          generated_at: DateTime.t(),
          frameworks: [atom()],
          overall_score: float(),
          overall_status: compliance_status(),
          by_framework: %{atom() => map()},
          matrix: [matrix_entry()],
          summary: map(),
          metadata: map()
        }

  @type gap_report :: %{
          domain: String.t(),
          generated_at: DateTime.t(),
          total_gaps: non_neg_integer(),
          critical_gaps: non_neg_integer(),
          gaps: [map()],
          remediation_cost_estimate: String.t(),
          time_to_compliance: String.t()
        }

  @type roadmap :: %{
          domain: String.t(),
          generated_at: DateTime.t(),
          phases: [map()],
          total_items: non_neg_integer(),
          estimated_duration: String.t(),
          resource_requirements: map()
        }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Generates a comprehensive compliance matrix report.

  ## Options

  - `:include_evidence` - Include evidence details. Default: true
  - `:include_remediation` - Include remediation guidance. Default: true
  - `:format` - Output format (`:map`, `:json`, `:html`). Default: `:map`

  ## Examples

      {:ok, report} = ComplianceMatrix.generate("example.com", [:nis2, :zkb_264_2025])
  """
  @spec generate(String.t(), [atom()], keyword()) :: {:ok, matrix_report()} | {:error, term()}
  @doc """
  Executes generate.

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.generate(arg_1, arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.generate(arg_2, arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.generate(arg_3, arg_3, arg_3)
    result
  """
  def generate(domain, frameworks, opts \\ []) do
    include_evidence = Keyword.get(opts, :include_evidence, true)
    include_remediation = Keyword.get(opts, :include_remediation, true)

    with {:ok, assessment} <- Assessor.assess(domain, frameworks),
         {:ok, risk} <- UnifiedScorer.assess(domain) do
      matrix = build_matrix(assessment, include_evidence, include_remediation)
      by_framework = group_by_framework(matrix)
      summary = calculate_summary(matrix, assessment)

      report = %{
        domain: domain,
        generated_at: DateTime.utc_now(),
        frameworks: frameworks,
        overall_score: assessment.overall_score,
        overall_status: score_to_status(assessment.overall_score),
        by_framework: by_framework,
        matrix: matrix,
        summary: summary,
        metadata: %{
          risk_score: risk.score,
          risk_grade: risk.grade,
          evidence_count: length(assessment.findings),
          assessment_id: assessment.id
        }
      }

      emit_telemetry(:matrix_generated, %{
        domain: domain,
        frameworks: frameworks,
        entry_count: length(matrix)
      })

      {:ok, report}
    end
  end

  @doc """
  Generates a focused gap analysis report.

  Shows only non-compliant and partially compliant requirements
  with prioritized remediation guidance.
  """
  @spec gap_analysis(String.t(), keyword()) :: {:ok, gap_report()} | {:error, term()}
  @doc """
  Executes gap analysis.

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.gap_analysis(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.gap_analysis(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.gap_analysis(arg_3, arg_3)
    result
  """
  def gap_analysis(domain, opts \\ []) do
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb_264_2025])

    with {:ok, report} <- generate(domain, frameworks, opts) do
      gaps =
        report.matrix
        |> Enum.filter(fn entry -> entry.status in [:non_compliant, :partial] end)
        |> Enum.sort_by(fn entry -> priority_order(entry.priority) end)

      critical_gaps = Enum.count(gaps, fn g -> g.priority == :critical end)

      gap_report = %{
        domain: domain,
        generated_at: DateTime.utc_now(),
        total_gaps: length(gaps),
        critical_gaps: critical_gaps,
        gaps: gaps,
        remediation_cost_estimate: estimate_remediation_cost(gaps),
        time_to_compliance: estimate_time_to_compliance(gaps)
      }

      {:ok, gap_report}
    end
  end

  @doc """
  Generates a prioritized remediation roadmap.

  Organizes remediation actions into phases based on priority,
  dependencies, and resource requirements.
  """
  @spec remediation_roadmap(String.t(), keyword()) :: {:ok, roadmap()} | {:error, term()}
  @doc """
  Executes remediation roadmap.

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.remediation_roadmap(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.remediation_roadmap(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.remediation_roadmap(arg_3, arg_3)
    result
  """
  def remediation_roadmap(domain, opts \\ []) do
    with {:ok, gap_report} <- gap_analysis(domain, opts) do
      phases = build_remediation_phases(gap_report.gaps)
      total_items = Enum.sum(Enum.map(phases, fn p -> length(p.items) end))

      roadmap = %{
        domain: domain,
        generated_at: DateTime.utc_now(),
        phases: phases,
        total_items: total_items,
        estimated_duration: calculate_total_duration(phases),
        resource_requirements: aggregate_resources(phases)
      }

      {:ok, roadmap}
    end
  end

  @doc """
  Generates an executive summary report.

  High-level overview suitable for management and board reporting.
  """
  @spec executive_summary(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes executive summary.

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.executive_summary(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.executive_summary(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Reporting.ComplianceMatrix.executive_summary(arg_3, arg_3)
    result
  """
  def executive_summary(domain, opts \\ []) do
    with {:ok, report} <- generate(domain, Keyword.get(opts, :frameworks, [:nis2, :zkb_264_2025]), opts),
         {:ok, gap_report} <- gap_analysis(domain, opts) do
      summary = %{
        domain: domain,
        generated_at: DateTime.utc_now(),
        compliance_score: report.overall_score,
        compliance_status: report.overall_status,
        grade: score_to_grade(report.overall_score),
        risk_level: Map.get(report.metadata, :risk_grade, :unknown),
        frameworks_assessed: report.frameworks,
        total_requirements: length(report.matrix),
        compliant_count: Enum.count(report.matrix, fn e -> e.status == :compliant end),
        partial_count: Enum.count(report.matrix, fn e -> e.status == :partial end),
        non_compliant_count: Enum.count(report.matrix, fn e -> e.status == :non_compliant end),
        critical_gaps: gap_report.critical_gaps,
        top_priorities:
          Enum.take(gap_report.gaps, 5)
          |> Enum.map(fn g ->
            %{
              requirement: g.requirement_name,
              framework: g.framework,
              priority: g.priority,
              remediation: g.remediation
            }
          end),
        time_to_compliance: gap_report.time_to_compliance,
        next_review: calculate_next_review(report.overall_status)
      }

      {:ok, summary}
    end
  end

  @doc """
  Exports report to specified format.
  """
  @spec export(matrix_report() | gap_report() | roadmap(), atom()) ::
          {:ok, String.t()} | {:error, term()}
  def export(report, format) do
    case format do
      :json -> {:ok, Jason.encode!(report, pretty: true)}
      :csv -> export_csv(report)
      :html -> export_html(report)
      _ -> {:error, :unsupported_format}
    end
  end

  # =============================================================================
  # Matrix Building
  # =============================================================================

  defp build_matrix(assessment, include_evidence, include_remediation) do
    assessment.frameworks
    |> Enum.flat_map(fn framework_assessment ->
      framework_assessment.requirements
      |> Enum.map(fn req ->
        entry = %{
          requirement_id: req.id,
          requirement_name: req.name,
          framework: framework_assessment.framework_id,
          category: req.category,
          status: req.status,
          score: req.score,
          controls_passed: req.controls_passed,
          controls_total: req.controls_total,
          evidence_count: length(Map.get(req, :evidence, [])),
          evidence_summary:
            if include_evidence do
              extract_evidence_summary(req)
            else
              []
            end,
          gaps: extract_gaps(req),
          remediation:
            if include_remediation do
              get_remediation_guidance(req)
            else
              nil
            end,
          priority: calculate_priority(req),
          deadline: calculate_deadline(req, framework_assessment.framework_id)
        }

        entry
      end)
    end)
    |> Enum.sort_by(fn entry ->
      {priority_order(entry.priority), entry.framework, entry.requirement_id}
    end)
  end

  defp group_by_framework(matrix) do
    matrix
    |> Enum.group_by(& &1.framework)
    |> Enum.map(fn {framework, entries} ->
      compliant = Enum.count(entries, fn e -> e.status == :compliant end)
      total = length(entries)

      {framework,
       %{
         total_requirements: total,
         compliant: compliant,
         partial: Enum.count(entries, fn e -> e.status == :partial end),
         non_compliant: Enum.count(entries, fn e -> e.status == :non_compliant end),
         score: if(total > 0, do: compliant / total * 100, else: 0),
         entries: entries
       }}
    end)
    |> Enum.into(%{})
  end

  defp calculate_summary(matrix, assessment) do
    total = length(matrix)
    compliant = Enum.count(matrix, fn e -> e.status == :compliant end)
    partial = Enum.count(matrix, fn e -> e.status == :partial end)
    non_compliant = Enum.count(matrix, fn e -> e.status == :non_compliant end)

    %{
      total_requirements: total,
      compliant: compliant,
      partial: partial,
      non_compliant: non_compliant,
      not_assessed: total - compliant - partial - non_compliant,
      compliance_rate: if(total > 0, do: Float.round(compliant / total * 100, 1), else: 0),
      overall_score: assessment.overall_score,
      by_category: group_by_category(matrix),
      critical_gaps:
        Enum.count(matrix, fn e ->
          e.status == :non_compliant and e.priority == :critical
        end)
    }
  end

  defp group_by_category(matrix) do
    matrix
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, entries} ->
      compliant = Enum.count(entries, fn e -> e.status == :compliant end)
      total = length(entries)

      {category,
       %{
         total: total,
         compliant: compliant,
         score: if(total > 0, do: Float.round(compliant / total * 100, 1), else: 0)
       }}
    end)
    |> Enum.into(%{})
  end

  # =============================================================================
  # Helper Functions
  # =============================================================================

  defp extract_evidence_summary(%{evidence: evidence}) when is_list(evidence) do
    evidence
    |> Enum.take(3)
    |> Enum.map(fn e ->
      "#{Map.get(e, :source, :unknown)}: #{Map.get(e, :description, "Evidence found")}"
    end)
  end

  defp extract_evidence_summary(_), do: []

  defp extract_gaps(%{status: :compliant}), do: []

  defp extract_gaps(%{status: status, controls_passed: passed, controls_total: total} = req)
       when status in [:partial, :non_compliant] do
    base_gap = "#{total - passed}/#{total} controls not satisfied"

    additional_gaps =
      case req do
        %{missing_controls: controls} when is_list(controls) ->
          Enum.map(controls, fn c -> "Missing: #{c}" end)

        _ ->
          []
      end

    [base_gap | additional_gaps]
  end

  defp extract_gaps(_), do: []

  defp get_remediation_guidance(%{status: :compliant}), do: "No action required"

  defp get_remediation_guidance(%{category: category, priority: priority}) do
    guidance = remediation_templates()[category] || "Review and address compliance gaps"

    if priority == :critical do
      "URGENT: " <> guidance
    else
      guidance
    end
  end

  defp remediation_templates do
    %{
      "Risk Management" => "Implement formal risk assessment process and document risk register",
      "Incident Management" =>
        "Establish incident response plan with defined escalation procedures",
      "Business Continuity" =>
        "Create and test business continuity and disaster recovery plans",
      "Supply Chain Security" =>
        "Assess and document security requirements for critical suppliers",
      "Access Control" => "Implement role-based access control with regular access reviews",
      "Cryptography" => "Deploy encryption for data at rest and in transit",
      "Asset Management" => "Create comprehensive asset inventory with ownership assignment",
      "Vulnerability Management" =>
        "Implement vulnerability scanning and patch management process",
      "Audit & Logging" => "Enable comprehensive logging with centralized log management"
    }
  end

  defp calculate_priority(%{status: :non_compliant, category: category})
       when category in ["Risk Management", "Incident Management", "Access Control"] do
    :critical
  end

  defp calculate_priority(%{status: :non_compliant}), do: :high
  defp calculate_priority(%{status: :partial, score: score}) when score < 0.5, do: :high
  defp calculate_priority(%{status: :partial}), do: :medium
  defp calculate_priority(_), do: :low

  defp calculate_deadline(%{status: :compliant}, _framework), do: nil

  defp calculate_deadline(%{priority: priority}, framework) do
    days =
      case {framework, priority} do
        {:nis2, :critical} -> 30
        {:nis2, :high} -> 60
        {:nis2, _} -> 90
        {:zkb_264_2025, :critical} -> 30
        {:zkb_264_2025, :high} -> 45
        {:zkb_264_2025, _} -> 60
        {_, :critical} -> 30
        {_, :high} -> 60
        {_, _} -> 90
      end

    Date.add(Date.utc_today(), days)
  end

  defp priority_order(:critical), do: 0
  defp priority_order(:high), do: 1
  defp priority_order(:medium), do: 2
  defp priority_order(:low), do: 3
  defp priority_order(_), do: 4

  defp score_to_status(score) when score >= 0.9, do: :compliant
  defp score_to_status(score) when score >= 0.6, do: :partial
  defp score_to_status(_), do: :non_compliant

  defp score_to_grade(score) when score >= 0.9, do: :A
  defp score_to_grade(score) when score >= 0.8, do: :B
  defp score_to_grade(score) when score >= 0.6, do: :C
  defp score_to_grade(score) when score >= 0.4, do: :D
  defp score_to_grade(_), do: :F

  defp calculate_next_review(:compliant), do: Date.add(Date.utc_today(), 90)
  defp calculate_next_review(:partial), do: Date.add(Date.utc_today(), 30)
  defp calculate_next_review(_), do: Date.add(Date.utc_today(), 7)

  # =============================================================================
  # Remediation Roadmap
  # =============================================================================

  defp build_remediation_phases(gaps) do
    grouped =
      gaps
      |> Enum.group_by(& &1.priority)

    [
      %{
        phase: 1,
        name: "Critical Remediation",
        duration: "2-4 weeks",
        items: Map.get(grouped, :critical, []),
        resources: %{effort: :high, expertise: :security_specialist}
      },
      %{
        phase: 2,
        name: "High Priority Remediation",
        duration: "4-8 weeks",
        items: Map.get(grouped, :high, []),
        resources: %{effort: :medium, expertise: :it_security}
      },
      %{
        phase: 3,
        name: "Standard Remediation",
        duration: "8-12 weeks",
        items: Map.get(grouped, :medium, []) ++ Map.get(grouped, :low, []),
        resources: %{effort: :standard, expertise: :it_operations}
      }
    ]
    |> Enum.filter(fn phase -> match?([_ | _], phase.items) end)
  end

  defp calculate_total_duration(phases) do
    case length(phases) do
      0 -> "None required"
      1 -> List.first(phases).duration
      _ -> "12-16 weeks (phased approach)"
    end
  end

  defp aggregate_resources(phases) do
    %{
      security_specialist_hours: count_phase_items(phases, 1) * 8,
      it_security_hours: count_phase_items(phases, 2) * 4,
      it_operations_hours: count_phase_items(phases, 3) * 2,
      total_phases: length(phases)
    }
  end

  defp count_phase_items(phases, phase_num) do
    case Enum.find(phases, fn p -> p.phase == phase_num end) do
      nil -> 0
      phase -> length(phase.items)
    end
  end

  defp estimate_remediation_cost(gaps) do
    total =
      Enum.reduce(gaps, 0, fn gap, acc ->
        cost =
          case gap.priority do
            :critical -> 5000
            :high -> 3000
            :medium -> 1500
            :low -> 500
          end

        acc + cost
      end)

    cond do
      total > 50_000 -> "High ($50,000+)"
      total > 20_000 -> "Medium ($20,000-$50,000)"
      total > 5000 -> "Low ($5,000-$20,000)"
      true -> "Minimal (<$5,000)"
    end
  end

  defp estimate_time_to_compliance(gaps) do
    critical = Enum.count(gaps, fn g -> g.priority == :critical end)
    high = Enum.count(gaps, fn g -> g.priority == :high end)

    cond do
      critical > 5 -> "6+ months"
      critical > 0 or high > 10 -> "3-6 months"
      high > 0 or Enum.count(gaps) > 20 -> "2-3 months"
      match?([_ | _], gaps) -> "1-2 months"
      true -> "Compliant"
    end
  end

  # =============================================================================
  # Export Functions
  # =============================================================================

  defp export_csv(%{matrix: matrix}) do
    headers = [
      "Requirement ID",
      "Requirement Name",
      "Framework",
      "Category",
      "Status",
      "Score",
      "Controls Passed",
      "Controls Total",
      "Priority",
      "Deadline"
    ]

    rows =
      Enum.map(matrix, fn entry ->
        [
          entry.requirement_id,
          entry.requirement_name,
          to_string(entry.framework),
          entry.category,
          to_string(entry.status),
          to_string(entry.score),
          to_string(entry.controls_passed),
          to_string(entry.controls_total),
          to_string(entry.priority),
          if(entry.deadline, do: Date.to_string(entry.deadline), else: "")
        ]
      end)

    csv =
      [headers | rows]
      |> Enum.map(&Enum.join(&1, ","))
      |> Enum.join("\n")

    {:ok, csv}
  end

  defp export_csv(_), do: {:error, :invalid_report_type}

  defp export_html(%{matrix: matrix, summary: summary} = report) do
    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Compliance Matrix Report - #{report.domain}</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        h1 { color: #333; }
        table { border-collapse: collapse; width: 100%; margin-top: 20px; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #4CAF50; color: white; }
        .compliant { background-color: #dff0d8; }
        .partial { background-color: #fcf8e3; }
        .non_compliant { background-color: #f2dede; }
        .summary { background-color: #f5f5f5; padding: 15px; border-radius: 5px; }
      </style>
    </head>
    <body>
      <h1>Compliance Matrix Report</h1>
      <p><strong>Domain:</strong> #{report.domain}</p>
      <p><strong>Generated:</strong> #{DateTime.to_string(report.generated_at)}</p>

      <div class="summary">
        <h2>Summary</h2>
        <p>Overall Score: #{summary.overall_score}%</p>
        <p>Compliant: #{summary.compliant} | Partial: #{summary.partial} | Non-Compliant: #{summary.non_compliant}</p>
        <p>Critical Gaps: #{summary.critical_gaps}</p>
      </div>

      <h2>Compliance Matrix</h2>
      <table>
        <tr>
          <th>Requirement ID</th>
          <th>Name</th>
          <th>Framework</th>
          <th>Status</th>
          <th>Score</th>
          <th>Priority</th>
        </tr>
        #{matrix_rows_html(matrix)}
      </table>
    </body>
    </html>
    """

    {:ok, html}
  end

  defp export_html(_), do: {:error, :invalid_report_type}

  defp matrix_rows_html(matrix) do
    matrix
    |> Enum.map(fn entry ->
      status_class = to_string(entry.status)

      """
      <tr class="#{status_class}">
        <td>#{entry.requirement_id}</td>
        <td>#{entry.requirement_name}</td>
        <td>#{entry.framework}</td>
        <td>#{entry.status}</td>
        <td>#{Float.round(entry.score * 100, 1)}%</td>
        <td>#{entry.priority}</td>
      </tr>
      """
    end)
    |> Enum.join("\n")
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_perimeter, :compliance_matrix, event],
      %{count: 1},
      metadata
    )
  end
end
