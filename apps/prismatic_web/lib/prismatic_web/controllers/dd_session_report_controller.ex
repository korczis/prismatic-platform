defmodule PrismaticWeb.DdSessionReportController do
  @moduledoc """
  Export DD investigation session reports in multiple formats.

  Generates comprehensive OSINT reports from a completed DD session's
  persisted investigation record and findings.

  Routes:
  - GET /hub/dd/sessions/:session_id/report?format=:format

  Supported formats: markdown (default), json, html, pdf
  """
  use PrismaticWeb, :controller

  alias PrismaticDd.Persistence

  require Logger

  @spec export(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def export(conn, %{"session_id" => session_id} = params) do
    format = Map.get(params, "format", "markdown")

    # Validate UUID format before querying
    case Ecto.UUID.cast(session_id) do
      :error ->
        send_resp(conn, 400, "Invalid session ID format")

      {:ok, _} ->
        export_for_session(conn, session_id, format)
    end
  end

  defp export_for_session(conn, session_id, format) do
    case Persistence.get_investigation(session_id) do
      {:ok, investigation} ->
        findings = investigation.findings || []
        subject = investigation.target_display_name || investigation.target_query || "Unknown"

        # Run DecisionEngine scoring (graceful fallback to nil)
        decision = compute_decision(investigation, findings)

        markdown = build_report(investigation, findings, decision)

        case format do
          "json" -> export_json(conn, investigation, findings, markdown, decision)
          "html" -> export_html(conn, subject, markdown)
          "pdf" -> export_pdf(conn, subject, markdown)
          _ -> export_markdown(conn, subject, markdown)
        end

      {:error, :not_found} ->
        send_resp(conn, 404, "Investigation session not found")
    end
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.warning("[DdSessionReport] DB error: #{inspect(e)}")
      send_resp(conn, 500, "Database error loading investigation")
  end

  # -- Decision Engine Integration --

  defp compute_decision(investigation, findings) do
    case_id = investigation.case_id
    subject = investigation.target_display_name || investigation.target_query || "Unknown"

    entity_type =
      case investigation.target_type do
        nil -> :unknown
        t when is_atom(t) -> t
        t when is_binary(t) -> String.to_existing_atom(t)
      end

    sources_used =
      Enum.uniq((investigation.successful_sources || []) ++ (investigation.failed_sources || []))

    if case_id && findings != [] do
      case Prismatic.DecisionBridge.from_dd(case_id, findings,
             subject_name: subject,
             entity_type: entity_type,
             sources_used: sources_used
           ) do
        {:ok, decision} -> decision
        {:error, _} -> nil
      end
    end
  rescue
    # ZERO:BOUNDARY - Report generation boundary catches specific exception types
    e in [RuntimeError, Ecto.QueryError, DBConnection.ConnectionError, ArgumentError, KeyError] ->
      Logger.warning("[DdSessionReport] Decision compute failed: #{Exception.message(e)}")
      nil
  end

  # -- Report Builder --

  defp build_report(investigation, findings, decision) do
    date = Date.to_iso8601(Date.utc_today())
    subject = investigation.target_display_name || investigation.target_query || "Unknown"
    entity_type = (investigation.target_type || "unknown") |> to_string() |> String.capitalize()

    # Risk breakdown
    risk_counts = Enum.frequencies_by(findings, & &1.risk_level)
    critical = Map.get(risk_counts, "critical", 0)
    high = Map.get(risk_counts, "high", 0)
    medium = Map.get(risk_counts, "medium", 0)
    low = Map.get(risk_counts, "low", 0)

    overall_risk =
      cond do
        critical > 0 -> "CRITICAL"
        high > 0 -> "HIGH"
        medium > 0 -> "MEDIUM"
        low > 0 -> "LOW"
        true -> "CLEAN"
      end

    # Confidence tiers
    {high_conf, med_conf, low_conf, unverified} = confidence_tiers(findings)

    # Category breakdown with risk-sorted findings
    by_category =
      findings
      |> Enum.group_by(& &1.category)
      |> Enum.sort_by(fn {cat, _} -> cat end)

    category_sections =
      Enum.map_join(by_category, "\n\n", fn {category, cat_findings} ->
        sorted = Enum.sort_by(cat_findings, &risk_sort_key/1, :desc)

        items =
          Enum.map_join(sorted, "\n", fn f ->
            risk = (f.risk_level || "unknown") |> String.upcase()
            conf_pct = if f.confidence, do: Float.round(f.confidence * 100, 1)
            conf_label = confidence_label(conf_pct)
            title = f.title || "Untitled"
            snippet = if f.snippet, do: "\n  > #{String.slice(f.snippet, 0, 200)}", else: ""
            source = if f.source_ref, do: " | Source: #{f.source_ref}", else: ""
            conf_str = if conf_pct, do: " [#{conf_label} #{conf_pct}%]", else: ""
            "- **[#{risk}]** #{title}#{conf_str}#{source}#{snippet}"
          end)

        "### #{String.capitalize(category || "general")}\n\n#{items}"
      end)

    # Enhanced sources table with findings count per source
    sources_table = build_sources_table(investigation, findings)

    duration =
      if investigation.duration_ms do
        "#{Float.round(investigation.duration_ms / 1000, 1)}s"
      else
        "N/A"
      end

    started = format_datetime(investigation.started_at)
    completed = format_datetime(investigation.completed_at)

    """
    # Due Diligence Report - #{subject}

    **Date**: #{date}
    **Subject**: #{subject}
    **Entity Type**: #{entity_type}
    **Case ID**: #{investigation.case_id || "N/A"}
    **Report ID**: #{investigation.id}

    ---

    ## 1. Executive Summary

    Automated due diligence investigation of **#{subject}** completed with **#{length(findings)} findings** across **#{length(by_category)} categories**.

    | Metric | Value |
    |--------|-------|
    | Overall Risk | **#{overall_risk}** |
    | Critical Findings | #{critical} |
    | High Risk Findings | #{high} |
    | Medium Risk Findings | #{medium} |
    | Low Risk Findings | #{low} |
    | Investigation Duration | #{duration} |
    | Sources Queried | #{investigation.sources_queried || length(Enum.uniq((investigation.successful_sources || []) ++ (investigation.failed_sources || [])))} |

    ---

    ## 2. Confidence Assessment

    | Tier | Range | Count | Description |
    |------|-------|-------|-------------|
    | High | 90-100% | #{high_conf} | Strong evidence from authoritative sources |
    | Medium | 70-89% | #{med_conf} | Good evidence, minor verification gaps |
    | Low | 50-69% | #{low_conf} | Preliminary evidence, requires verification |
    | Unverified | <50% | #{unverified} | Requires manual validation |

    ---

    ## 3. Findings by Category

    #{category_sections}

    ---

    ## 4. Sources & Coverage

    #{sources_table}

    ---

    ## 5. Risk Matrix

    | Risk Level | Count | Action Required |
    |------------|-------|-----------------|
    | Critical | #{critical} | Immediate review required |
    | High | #{high} | Review before proceeding |
    | Medium | #{medium} | Monitor and document |
    | Low | #{low} | No immediate action |
    | Clean/Unknown | #{length(findings) - critical - high - medium - low} | Informational |

    ---

    #{build_decision_section(decision)}

    ## 7. Methodology & Limitations

    **Investigation Window**: #{started} to #{completed}
    **Methodology**: Automated multi-source OSINT scan using #{investigation.sources_queried || 0} intelligence sources.
    All findings are sourced from publicly available databases and registries.

    **Known Limitations**:
    - Some sources may require manual authentication for full data access
    - Data freshness varies by source (typically 0-90 days)
    - International sources may have jurisdiction-specific delays
    - Sanctions and PEP lists are updated periodically; this is a point-in-time snapshot

    **Recommended Follow-Up**:
    - Verify high-risk findings with primary sources
    - Confirm beneficial ownership independently
    - Review any court cases or insolvency records in detail
    - Check latest sanctions lists for time-sensitive compliance

    ---

    _Report generated: #{date} by Prismatic Platform_
    _Report ID: #{investigation.id}_
    _Classification: CONFIDENTIAL - For authorized use only_
    """
  end

  defp build_decision_section(nil) do
    """
    ## 6. Decision Intelligence

    _Decision scoring unavailable for this investigation. Ensure the investigation has a linked case ID with sufficient evidence._
    """
  end

  defp build_decision_section(decision) do
    status = Map.get(decision, :status, :unknown) |> to_string() |> String.capitalize()
    confidence = Map.get(decision, :confidence, 0.0)
    conf_pct = Float.round(confidence * 100, 1)

    selected = Map.get(decision, :selected, %{})
    hypothesis = Map.get(selected, :label, "N/A")

    evidence_summary = Map.get(decision, :evidence_summary, %{})
    evidence_count = Map.get(evidence_summary, :total_items, 0)

    conf_tier =
      cond do
        conf_pct >= 90 -> "HIGH"
        conf_pct >= 70 -> "MEDIUM"
        conf_pct >= 50 -> "LOW"
        true -> "INSUFFICIENT"
      end

    """
    ## 6. Decision Intelligence

    | Metric | Value |
    |--------|-------|
    | Status | **#{status}** |
    | Selected Assessment | #{hypothesis} |
    | Confidence | **#{conf_pct}%** (#{conf_tier}) |
    | Evidence Items | #{evidence_count} |
    | Pipeline | DD Investigation |

    #{if conf_pct >= 70, do: "The decision engine has **#{conf_tier}** confidence in the assessment based on #{evidence_count} evidence items.", else: "Decision confidence is **#{conf_tier}** (#{conf_pct}%). Additional evidence sources recommended before final determination."}
    """
  end

  defp build_sources_table(investigation, findings) do
    successful = investigation.successful_sources || []
    failed = investigation.failed_sources || []
    all_sources = Enum.uniq(successful ++ failed)

    if all_sources == [] do
      "_#{investigation.sources_queried || 0} sources queried (source-level details not recorded)._"
    else
      # Count findings per source
      findings_by_source =
        findings
        |> Enum.group_by(fn f -> f.source_ref || f.source_module || "unknown" end)

      rows =
        Enum.map_join(all_sources, "\n", fn src ->
          status = if src in failed, do: "FAILED", else: "OK"
          # Match source name against finding source_ref or source_module
          count = find_source_findings_count(src, findings_by_source)
          "| #{src} | #{status} | #{count} |"
        end)

      """
      | Source | Status | Findings |
      |--------|--------|----------|
      #{rows}
      """
    end
  end

  defp find_source_findings_count(source_name, findings_by_source) do
    # Try exact match first, then partial match
    case Map.get(findings_by_source, source_name) do
      nil ->
        # Try partial matching (source_ref might contain the source name)
        downcased = String.downcase(source_name)

        Enum.reduce(findings_by_source, 0, fn {key, findings_list}, acc ->
          if String.contains?(String.downcase(key || ""), downcased) do
            acc + length(findings_list)
          else
            acc
          end
        end)

      findings_list ->
        length(findings_list)
    end
  end

  defp confidence_tiers(findings) do
    Enum.reduce(findings, {0, 0, 0, 0}, fn f, {h, m, l, u} ->
      case f.confidence do
        c when is_number(c) and c >= 0.9 -> {h + 1, m, l, u}
        c when is_number(c) and c >= 0.7 -> {h, m + 1, l, u}
        c when is_number(c) and c >= 0.5 -> {h, m, l + 1, u}
        _ -> {h, m, l, u + 1}
      end
    end)
  end

  defp confidence_label(nil), do: ""
  defp confidence_label(pct) when pct >= 90, do: "HIGH"
  defp confidence_label(pct) when pct >= 70, do: "MED"
  defp confidence_label(pct) when pct >= 50, do: "LOW"
  defp confidence_label(_), do: "UNVERIFIED"

  defp risk_sort_key(%{risk_level: "critical"}), do: 4
  defp risk_sort_key(%{risk_level: "high"}), do: 3
  defp risk_sort_key(%{risk_level: "medium"}), do: 2
  defp risk_sort_key(%{risk_level: "low"}), do: 1
  defp risk_sort_key(_), do: 0

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M UTC")
  end

  defp format_datetime(%NaiveDateTime{} = ndt) do
    case DateTime.from_naive(ndt, "Etc/UTC") do
      {:ok, dt} -> format_datetime(dt)
      _ -> "N/A"
    end
  end

  defp format_datetime(_), do: "N/A"

  # -- Export Formats --

  defp export_markdown(conn, subject, markdown) do
    conn
    |> put_resp_content_type("text/markdown; charset=utf-8")
    |> put_resp_header("content-disposition", "attachment; filename=\"#{filename(subject, "md")}\"")
    |> send_resp(200, markdown)
  end

  defp export_json(conn, investigation, findings, markdown, decision) do
    decision_data =
      if decision do
        %{
          status: Map.get(decision, :status),
          confidence: Map.get(decision, :confidence),
          selected_hypothesis: get_in(decision, [:selected, :label]),
          evidence_items: get_in(decision, [:evidence_summary, :total_items])
        }
      end

    data = %{
      investigation: %{
        id: investigation.id,
        target_query: investigation.target_query,
        target_type: investigation.target_type,
        target_display_name: investigation.target_display_name,
        status: investigation.status,
        case_id: investigation.case_id,
        total_findings: investigation.total_findings,
        duration_ms: investigation.duration_ms,
        started_at: investigation.started_at,
        completed_at: investigation.completed_at
      },
      decision: decision_data,
      findings:
        Enum.map(findings, fn f ->
          %{
            title: f.title,
            category: f.category,
            risk_level: f.risk_level,
            confidence: f.confidence,
            source_ref: f.source_ref,
            snippet: f.snippet
          }
        end),
      report_markdown: markdown,
      exported_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    conn
    |> put_resp_content_type("application/json; charset=utf-8")
    |> put_resp_header(
      "content-disposition",
      "attachment; filename=\"#{filename(investigation.target_display_name || "report", "json")}\""
    )
    |> send_resp(200, Jason.encode!(data, pretty: true))
  end

  defp export_html(conn, subject, markdown) do
    html_body = markdown_to_html(markdown)
    risk_bar = build_risk_bar(markdown)

    html = build_full_html(subject, html_body, risk_bar)

    conn
    |> put_resp_content_type("text/html; charset=utf-8")
    |> put_resp_header("content-disposition", "attachment; filename=\"#{filename(subject, "html")}\"")
    |> send_resp(200, html)
  end

  defp build_full_html(subject, html_body, risk_bar) do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>DD Report - #{escape_html(subject)}</title>
      <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { font-family: 'Inter', system-ui, -apple-system, sans-serif; background: #0a0a0a; color: #d1d5db; max-width: 900px; margin: 0 auto; padding: 2rem; line-height: 1.6; }
        h1 { font-size: 1.5rem; font-weight: 700; color: #f9fafb; margin: 1.5rem 0 0.75rem; }
        h2 { font-size: 1.25rem; font-weight: 600; color: #e5e7eb; margin: 1.25rem 0 0.5rem; border-bottom: 1px solid #374151; padding-bottom: 0.25rem; }
        h3 { font-size: 1rem; font-weight: 600; color: #d1d5db; margin: 1rem 0 0.375rem; }
        p { margin: 0.5rem 0; }
        strong { color: #e5e7eb; }
        em { color: #9ca3af; }
        hr { border: none; border-top: 1px solid #374151; margin: 1.5rem 0; }
        table { border-collapse: collapse; width: 100%; margin: 0.75rem 0; }
        th { background: #1f2937; color: #f9fafb; font-weight: 600; text-align: left; padding: 0.5rem 0.75rem; border: 1px solid #374151; font-size: 0.875rem; }
        td { padding: 0.5rem 0.75rem; border: 1px solid #374151; color: #d1d5db; font-size: 0.875rem; }
        tr:nth-child(even) td { background: #111827; }
        ul, ol { padding-left: 1.5rem; margin: 0.5rem 0; }
        li { margin: 0.25rem 0; font-size: 0.9375rem; }
        blockquote { border-left: 3px solid #4b5563; padding: 0.5rem 0.75rem; color: #9ca3af; margin: 0.5rem 0; font-size: 0.875rem; background: #111827; border-radius: 0 0.25rem 0.25rem 0; }
        .header { border-bottom: 2px solid #3b82f6; padding-bottom: 1.25rem; margin-bottom: 1.5rem; }
        .header-top { display: flex; justify-content: space-between; align-items: flex-start; }
        .brand { display: flex; align-items: center; gap: 0.75rem; }
        .brand-icon { width: 2.5rem; height: 2.5rem; background: linear-gradient(135deg, #3b82f6, #8b5cf6); border-radius: 0.5rem; display: flex; align-items: center; justify-content: center; font-weight: 800; font-size: 1.25rem; color: white; }
        .brand-name { font-size: 1.125rem; font-weight: 700; color: #f9fafb; letter-spacing: -0.025em; }
        .brand-sub { font-size: 0.75rem; color: #6b7280; font-weight: 400; }
        .header-date { font-size: 0.75rem; color: #6b7280; text-align: right; }
        .header-date span { display: block; }
        .risk-banner { display: flex; gap: 1rem; margin-top: 1rem; padding: 0.75rem 1rem; border-radius: 0.5rem; }
        .risk-banner.critical { background: rgba(239, 68, 68, 0.1); border: 1px solid rgba(239, 68, 68, 0.3); }
        .risk-banner.high { background: rgba(249, 115, 22, 0.1); border: 1px solid rgba(249, 115, 22, 0.3); }
        .risk-banner.medium { background: rgba(234, 179, 8, 0.1); border: 1px solid rgba(234, 179, 8, 0.3); }
        .risk-banner.low { background: rgba(34, 197, 94, 0.1); border: 1px solid rgba(34, 197, 94, 0.3); }
        .risk-banner.clean { background: rgba(34, 197, 94, 0.1); border: 1px solid rgba(34, 197, 94, 0.3); }
        .risk-level { font-size: 0.75rem; font-weight: 600; text-transform: uppercase; letter-spacing: 0.05em; }
        .risk-level.critical { color: #ef4444; }
        .risk-level.high { color: #f97316; }
        .risk-level.medium { color: #eab308; }
        .risk-level.low { color: #22c55e; }
        .risk-level.clean { color: #22c55e; }
        .risk-bar { display: flex; height: 0.5rem; border-radius: 999px; overflow: hidden; flex: 1; align-self: center; }
        .risk-bar > div { height: 100%; }
        .risk-bar .seg-critical { background: #ef4444; }
        .risk-bar .seg-high { background: #f97316; }
        .risk-bar .seg-medium { background: #eab308; }
        .risk-bar .seg-low { background: #22c55e; }
        .risk-bar .seg-clean { background: #374151; }
        .risk-counts { display: flex; gap: 1rem; font-size: 0.75rem; color: #9ca3af; }
        .risk-counts span { display: flex; align-items: center; gap: 0.25rem; }
        .risk-counts .dot { width: 0.5rem; height: 0.5rem; border-radius: 999px; display: inline-block; }
        .footer { margin-top: 2rem; padding: 1rem; border-top: 2px solid #1f2937; font-size: 0.75rem; color: #4b5563; display: flex; justify-content: space-between; }
        .footer-legal { max-width: 60%; }
        @media print {
          body { background: white; color: #1f2937; max-width: 100%; padding: 1rem; }
          th { background: #e5e7eb; color: #1f2937; }
          td { color: #374151; border-color: #d1d5db; }
          tr:nth-child(even) td { background: #f9fafb; }
          strong { color: #111827; }
          h1,h2,h3 { color: #111827; }
          hr { border-color: #d1d5db; }
          .brand-icon { print-color-adjust: exact; -webkit-print-color-adjust: exact; }
          .risk-banner { print-color-adjust: exact; -webkit-print-color-adjust: exact; }
          .risk-bar > div { print-color-adjust: exact; -webkit-print-color-adjust: exact; }
          .risk-counts .dot { print-color-adjust: exact; -webkit-print-color-adjust: exact; }
          blockquote { background: #f3f4f6; border-color: #9ca3af; color: #4b5563; }
        }
      </style>
    </head>
    <body>
      <div class="header">
        <div class="header-top">
          <div class="brand">
            <div class="brand-icon">P</div>
            <div>
              <div class="brand-name">Prismatic</div>
              <div class="brand-sub">Due Diligence Intelligence Report</div>
            </div>
          </div>
          <div class="header-date">
            <span>#{Calendar.strftime(DateTime.utc_now(), "%Y-%m-%d")}</span>
            <span>#{Calendar.strftime(DateTime.utc_now(), "%H:%M UTC")}</span>
          </div>
        </div>
        #{risk_bar}
      </div>
      #{html_body}
      <div class="footer">
        <div class="footer-legal">
          This report was generated by the Prismatic Platform automated DD investigation system.
          All findings are sourced from publicly available information and should be independently verified.
          <strong>Confidential</strong> - For authorized use only.
        </div>
        <div>
          <strong>prismatic.io</strong>
        </div>
      </div>
    </body>
    </html>
    """
  end

  defp export_pdf(conn, subject, markdown) do
    html_body = markdown_to_html(markdown)
    risk_bar = build_risk_bar(markdown)

    html = build_full_html(subject, html_body, risk_bar)

    case generate_pdf(html) do
      {:ok, pdf_binary} ->
        conn
        |> put_resp_content_type("application/pdf")
        |> put_resp_header(
          "content-disposition",
          "attachment; filename=\"#{filename(subject, "pdf")}\""
        )
        |> send_resp(200, pdf_binary)

      {:error, reason} ->
        Logger.warning("[DdSessionReport] PDF generation failed: #{inspect(reason)}, falling back to HTML")
        export_html(conn, subject, markdown)
    end
  end

  @spec generate_pdf(String.t()) :: {:ok, binary()} | {:error, term()}
  defp generate_pdf(html) do
    if Code.ensure_loaded?(ChromicPDF) and chromic_pdf_running?() do
      ChromicPDF.print_to_pdf({:html, html},
        print_to_pdf: %{
          paperWidth: 8.27,
          paperHeight: 11.69,
          marginTop: 0.6,
          marginBottom: 0.6,
          marginLeft: 0.5,
          marginRight: 0.5,
          printBackground: true
        }
      )
    else
      {:error, :chromic_pdf_not_available}
    end
  end

  defp chromic_pdf_running? do
    case Process.whereis(ChromicPDF) do
      nil -> false
      pid when is_pid(pid) -> Process.alive?(pid)
    end
  end

  # Extract risk level and counts from the report markdown to build a visual risk banner
  # Matches table format: | Overall Risk | **CRITICAL** | and | Critical Findings | 3 |
  defp build_risk_bar(markdown) do
    risk_level =
      case Regex.run(~r/Overall Risk\s*\|\s*\*\*(\w+)\*\*/, markdown) do
        [_, level] -> String.downcase(level)
        _ -> "clean"
      end

    counts =
      Enum.map(["critical", "high", "medium", "low"], fn level ->
        pattern = ~r/#{String.capitalize(level)}[^|]*\|\s*(\d+)\s*\|/

        case Regex.run(pattern, markdown) do
          [_, n] -> {level, String.to_integer(n)}
          _ -> {level, 0}
        end
      end)

    total = Enum.reduce(counts, 0, fn {_, n}, acc -> acc + n end)
    total = max(total, 1)

    segments =
      Enum.map_join(counts, "", fn {level, n} ->
        pct = Float.round(n / total * 100, 1)
        if n > 0, do: "<div class=\"seg-#{level}\" style=\"width: #{pct}%\"></div>", else: ""
      end)

    remaining_pct = 100 - Enum.reduce(counts, 0.0, fn {_, n}, acc -> acc + n / total * 100 end)

    clean_seg =
      if remaining_pct > 0,
        do: "<div class=\"seg-clean\" style=\"width: #{Float.round(remaining_pct, 1)}%\"></div>",
        else: ""

    dots =
      Enum.map_join(counts, "", fn {level, n} ->
        color =
          case level do
            "critical" -> "#ef4444"
            "high" -> "#f97316"
            "medium" -> "#eab308"
            "low" -> "#22c55e"
          end

        "<span><span class=\"dot\" style=\"background: #{color}\"></span>#{String.capitalize(level)}: #{n}</span>"
      end)

    """
    <div class="risk-banner #{risk_level}">
      <div>
        <div style="font-size: 0.625rem; color: #6b7280; text-transform: uppercase; letter-spacing: 0.1em;">Overall Risk</div>
        <div class="risk-level #{risk_level}">#{String.upcase(risk_level)}</div>
      </div>
      <div style="flex: 1; display: flex; flex-direction: column; gap: 0.375rem; justify-content: center;">
        <div class="risk-bar">#{segments}#{clean_seg}</div>
        <div class="risk-counts">#{dots}</div>
      </div>
    </div>
    """
  end

  # -- Markdown to HTML Converter --

  defp markdown_to_html(markdown) do
    markdown
    |> String.split("\n")
    |> Enum.reduce({[], false}, fn line, {acc, in_table} ->
      trimmed = String.trim(line)

      cond do
        Regex.match?(~r/^\|[\s\-\|]+\|$/, trimmed) ->
          {acc, in_table}

        String.starts_with?(trimmed, "|") && String.ends_with?(trimmed, "|") ->
          cells =
            trimmed |> String.trim("|") |> String.split("|") |> Enum.map(&String.trim/1)

          tag = if in_table, do: "td", else: "th"
          row = "<tr>" <> Enum.map_join(cells, "", &"<#{tag}>#{inline(&1)}</#{tag}>") <> "</tr>"

          if in_table do
            {[row | acc], true}
          else
            {["<table>", row | acc], true}
          end

        in_table && trimmed == "" ->
          {["</table>" | acc], false}

        String.starts_with?(trimmed, "### ") ->
          close = if in_table, do: ["</table>"], else: []
          {["<h3>#{inline(String.trim_leading(trimmed, "### "))}</h3>" | close ++ acc], false}

        String.starts_with?(trimmed, "## ") ->
          close = if in_table, do: ["</table>"], else: []
          {["<h2>#{inline(String.trim_leading(trimmed, "## "))}</h2>" | close ++ acc], false}

        String.starts_with?(trimmed, "# ") ->
          close = if in_table, do: ["</table>"], else: []
          {["<h1>#{inline(String.trim_leading(trimmed, "# "))}</h1>" | close ++ acc], false}

        String.starts_with?(trimmed, "- ") ->
          close = if in_table, do: ["</table>"], else: []
          {["<li>#{inline(String.trim_leading(trimmed, "- "))}</li>" | close ++ acc], false}

        String.starts_with?(trimmed, "> ") ->
          close = if in_table, do: ["</table>"], else: []
          {["<blockquote>#{inline(String.trim_leading(trimmed, "> "))}</blockquote>" | close ++ acc], false}

        trimmed == "---" ->
          close = if in_table, do: ["</table>"], else: []
          {["<hr>" | close ++ acc], false}

        trimmed == "" ->
          {acc, in_table}

        true ->
          close = if in_table, do: ["</table>"], else: []
          {["<p>#{inline(trimmed)}</p>" | close ++ acc], false}
      end
    end)
    |> then(fn {lines, in_table} ->
      final = if in_table, do: ["</table>" | lines], else: lines
      final |> Enum.reverse() |> Enum.join("\n")
    end)
  end

  defp inline(text) do
    text
    |> escape_html()
    |> String.replace(~r/\*\*(.+?)\*\*/, "<strong>\\1</strong>")
    |> String.replace(~r/_(.+?)_/, "<em>\\1</em>")
  end

  defp escape_html(text) do
    # OWASP-compliant: escape all 5 dangerous characters
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp filename(subject, ext) do
    safe =
      (subject || "report")
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")
      |> String.slice(0, 40)

    "dd-report-#{safe}-#{Date.utc_today()}.#{ext}"
  end
end
