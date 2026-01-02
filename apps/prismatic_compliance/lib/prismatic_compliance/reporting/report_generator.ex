defmodule PrismaticCompliance.Reporting.ReportGenerator do
  @moduledoc """
  Generates compliance reports in various formats from assessments.

  The ReportGenerator transforms Assessment structs into human-readable
  reports in multiple formats (Markdown, JSON, HTML).

  ## Supported Formats

  - `:markdown` - Markdown format for documentation
  - `:json` - JSON format for API responses
  - `:html` - HTML format for web display

  ## Examples

      {:ok, report} = ReportGenerator.generate(assessment, format: :markdown)

      {:ok, report} = ReportGenerator.generate(assessment,
        format: :markdown,
        include_evidence: true,
        include_recommendations: true
      )

  """

  alias PrismaticCompliance.Assessment
  alias PrismaticCompliance.Schema.{Finding, Evidence}

  @type format :: :markdown | :json | :html
  @type report_opts :: keyword()

  @doc """
  Generates a compliance report from an assessment.

  ## Options

  - `:format` - Output format (:markdown, :json, :html) (default: :markdown)
  - `:include_evidence` - Include supporting evidence details (default: true)
  - `:include_recommendations` - Include recommendations (default: true)
  - `:include_gaps` - Include identified gaps (default: true)
  - `:summary_only` - Only include summary section (default: false)

  ## Examples

      {:ok, report} = ReportGenerator.generate(assessment)

  """
  @spec generate(Assessment.t(), report_opts()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes generate.

iex> PrismaticCompliance.Reporting.ReportGenerator.generate(match_1, arg_1)
    result

iex> PrismaticCompliance.Reporting.ReportGenerator.generate(match_2, arg_2)
    result

iex> PrismaticCompliance.Reporting.ReportGenerator.generate(match_3, arg_3)
    result
  """
  def generate(%Assessment{} = assessment, opts \\ []) do
    format = Keyword.get(opts, :format, :markdown)

    report =
      case format do
        :markdown -> generate_markdown(assessment, opts)
        :json -> generate_json(assessment, opts)
        :html -> generate_html(assessment, opts)
        _ -> {:error, :unsupported_format}
      end

    {:ok, report}
  end

  @doc """
  Generates a summary-only report.

  ## Examples

      {:ok, summary} = ReportGenerator.summary(assessment)

  """
  @spec summary(Assessment.t(), report_opts()) :: {:ok, String.t()}
  @doc """
  Executes summary.

iex> PrismaticCompliance.Reporting.ReportGenerator.summary(match_1, arg_1)
    result

iex> PrismaticCompliance.Reporting.ReportGenerator.summary(match_2, arg_2)
    result

iex> PrismaticCompliance.Reporting.ReportGenerator.summary(match_3, arg_3)
    result
  """
  def summary(%Assessment{} = assessment, opts \\ []) do
    generate(assessment, Keyword.put(opts, :summary_only, true))
  end

  # Markdown Generation

  defp generate_markdown(assessment, opts) do
    summary = Assessment.summary(assessment)
    summary_only = Keyword.get(opts, :summary_only, false)
    include_evidence = Keyword.get(opts, :include_evidence, true)
    include_recommendations = Keyword.get(opts, :include_recommendations, true)

    sections = [
      header_section(assessment),
      summary_section(summary),
      status_section(summary)
    ]

    sections =
      if summary_only do
        sections
      else
        sections ++
          [
            findings_section(assessment),
            if(include_recommendations, do: recommendations_section(assessment), else: nil),
            gaps_section(assessment),
            if(include_evidence, do: evidence_section(assessment), else: nil),
            footer_section(assessment)
          ]
      end

    sections
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n\n")
  end

  defp header_section(assessment) do
    """
    # Compliance Assessment Report

    **Framework**: #{assessment.framework.name}
    **Framework Version**: #{assessment.framework.version}
    **Assessment Date**: #{format_datetime(assessment.assessed_at)}
    **Assessment ID**: #{assessment.id}
    """
  end

  defp summary_section(summary) do
    """
    ## Executive Summary

    | Metric | Value |
    |--------|-------|
    | Total Requirements | #{summary.total_requirements} |
    | Compliant | #{summary.compliant} |
    | Partial Compliance | #{summary.partial} |
    | Non-Compliant | #{summary.non_compliant} |
    | Not Assessed | #{summary.not_assessed} |
    | **Compliance Score** | **#{Float.round(summary.compliance_score * 100, 1)}%** |
    """
  end

  defp status_section(summary) do
    status_badge = status_badge(summary.overall_status)

    """
    ## Overall Status

    #{status_badge}

    #{status_description(summary.overall_status)}
    """
  end

  defp findings_section(assessment) do
    findings_by_status = %{
      critical: Assessment.findings_by_status(assessment, :non_compliant) |> Enum.filter(&(&1.metadata[:priority] == :critical)),
      non_compliant: Assessment.findings_by_status(assessment, :non_compliant) |> Enum.reject(&(&1.metadata[:priority] == :critical)),
      partial: Assessment.findings_by_status(assessment, :partial),
      compliant: Assessment.findings_by_status(assessment, :compliant)
    }

    """
    ## Detailed Findings

    ### Critical Non-Compliance

    #{format_findings_list(findings_by_status.critical, :critical)}

    ### Non-Compliant

    #{format_findings_list(findings_by_status.non_compliant, :non_compliant)}

    ### Partial Compliance

    #{format_findings_list(findings_by_status.partial, :partial)}

    ### Compliant

    #{format_findings_list(findings_by_status.compliant, :compliant)}
    """
  end

  defp recommendations_section(assessment) do
    recommendations = Assessment.all_recommendations(assessment)

    case recommendations do
      [] ->
        """
        ## Recommendations

        No recommendations - all requirements are compliant.
        """

      [_ | _] ->
        rec_list =
          recommendations
          |> Enum.with_index(1)
          |> Enum.map(fn {rec, idx} -> "#{idx}. #{rec}" end)
          |> Enum.join("\n")

        """
        ## Recommendations

        #{rec_list}
        """
    end
  end

  defp gaps_section(assessment) do
    gaps = Assessment.all_gaps(assessment)

    case gaps do
      [] ->
        """
        ## Identified Gaps

        No gaps identified - all requirements have sufficient evidence.
        """

      [_ | _] ->
        gap_list =
          gaps
          |> Enum.map(&"- #{&1}")
          |> Enum.join("\n")

        """
        ## Identified Gaps

        #{gap_list}
        """
    end
  end

  defp evidence_section(assessment) do
    evidence = assessment.evidence

    case evidence do
      [] ->
        """
        ## Supporting Evidence

        No evidence collected for this assessment.
        """

      [_ | _] ->
        evidence_list =
          evidence
          |> Enum.take(20)
          |> Enum.map(&format_evidence/1)
          |> Enum.join("\n")

        """
        ## Supporting Evidence

        #{evidence_list}

        #{if length(evidence) > 20, do: "_...and #{length(evidence) - 20} more evidence items_", else: ""}
        """
    end
  end

  defp footer_section(assessment) do
    """
    ---

    _Report generated by PrismaticCompliance_
    _Framework: #{assessment.framework.name} v#{assessment.framework.version}_
    _Generated: #{format_datetime(DateTime.utc_now())}_
    """
  end

  # JSON Generation

  defp generate_json(assessment, opts) do
    include_evidence = Keyword.get(opts, :include_evidence, true)
    summary_only = Keyword.get(opts, :summary_only, false)

    data =
      if summary_only do
        Assessment.summary(assessment)
      else
        base = %{
          id: assessment.id,
          framework: %{
            id: assessment.framework.id,
            name: assessment.framework.name,
            version: assessment.framework.version
          },
          assessed_at: assessment.assessed_at,
          summary: Assessment.summary(assessment),
          findings:
            Enum.map(assessment.findings, fn f ->
              %{
                id: f.id,
                requirement_id: f.requirement_id,
                requirement_name: f.requirement_name,
                status: f.status,
                confidence: f.confidence,
                gaps: f.gaps,
                recommendations: f.recommendations
              }
            end),
          gaps: Assessment.all_gaps(assessment),
          recommendations: Assessment.all_recommendations(assessment)
        }

        if include_evidence do
          Map.put(base, :evidence, Enum.map(assessment.evidence, &evidence_to_map/1))
        else
          base
        end
      end

    Jason.encode!(data, pretty: true)
  end

  # HTML Generation

  defp generate_html(assessment, opts) do
    markdown = generate_markdown(assessment, opts)

    # Simple HTML wrapper - in production, you'd use a proper templating engine
    """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Compliance Report - #{assessment.framework.name}</title>
      <style>
        body { font-family: system-ui, sans-serif; max-width: 800px; margin: 0 auto; padding: 2rem; }
        table { border-collapse: collapse; width: 100%; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f4f4f4; }
        .status-compliant { color: green; }
        .status-partial { color: orange; }
        .status-non-compliant { color: red; }
        pre { background: #f4f4f4; padding: 1rem; overflow-x: auto; }
      </style>
    </head>
    <body>
      <div class="report">
        #{markdown_to_html(markdown)}
      </div>
    </body>
    </html>
    """
  end

  # Helper Functions

  defp format_findings_list([], _status), do: "_None_"

  defp format_findings_list(findings, status) do
    findings
    |> Enum.map(&format_finding(&1, status))
    |> Enum.join("\n")
  end

  defp format_finding(%Finding{} = finding, _status) do
    confidence_pct = Float.round(finding.confidence * 100, 1)

    """
    #### #{finding.requirement_id}: #{finding.requirement_name || "Unnamed"}

    - **Status**: #{finding.status}
    - **Confidence**: #{confidence_pct}%
    - **Evidence Items**: #{Finding.evidence_count(finding)}
    - **Gaps**: #{Finding.gap_count(finding)}
    """
  end

  defp format_evidence(%Evidence{} = evidence) do
    """
    - **#{evidence.id}** (#{evidence.evidence_type})
      - Agent: #{evidence.agent_id || "Unknown"}
      - Confidence: #{Float.round(evidence.confidence * 100, 1)}%
      - Timestamp: #{format_datetime(evidence.timestamp)}
    """
  end

  defp evidence_to_map(%Evidence{} = evidence) do
    %{
      id: evidence.id,
      source_id: evidence.source_id,
      evidence_type: evidence.evidence_type,
      agent_id: evidence.agent_id,
      confidence: evidence.confidence,
      timestamp: evidence.timestamp
    }
  end

  defp status_badge(:compliant), do: "**Status: COMPLIANT**"
  defp status_badge(:partial), do: "**Status: PARTIAL COMPLIANCE**"
  defp status_badge(:non_compliant), do: "**Status: NON-COMPLIANT**"
  defp status_badge(:not_assessed), do: "**Status: NOT ASSESSED**"

  defp status_description(:compliant), do: "All requirements are satisfied. The entity is compliant with the framework."
  defp status_description(:partial), do: "Some requirements are not fully satisfied. Remediation actions are recommended."
  defp status_description(:non_compliant), do: "Critical requirements are not satisfied. Immediate action is required."
  defp status_description(:not_assessed), do: "Insufficient evidence to assess compliance. Additional investigation needed."

  defp format_datetime(nil), do: "N/A"
  defp format_datetime(%DateTime{} = dt), do: DateTime.to_string(dt)

  defp markdown_to_html(markdown) do
    # Very basic markdown to HTML - in production use a proper library
    markdown
    |> String.replace(~r/^# (.+)$/m, "<h1>\\1</h1>")
    |> String.replace(~r/^## (.+)$/m, "<h2>\\1</h2>")
    |> String.replace(~r/^### (.+)$/m, "<h3>\\1</h3>")
    |> String.replace(~r/^#### (.+)$/m, "<h4>\\1</h4>")
    |> String.replace(~r/\*\*(.+?)\*\*/m, "<strong>\\1</strong>")
    |> String.replace(~r/^- (.+)$/m, "<li>\\1</li>")
    |> String.replace(~r/^\| (.+) \|$/m, "<tr><td>\\1</td></tr>")
    |> String.replace("\n\n", "</p><p>")
    |> then(&"<p>#{&1}</p>")
  end
end
