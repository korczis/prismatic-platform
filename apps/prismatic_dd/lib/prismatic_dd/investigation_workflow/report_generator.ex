defmodule PrismaticDd.InvestigationWorkflow.ReportGenerator do
  @moduledoc """
  Generates structured investigation reports from finding records.

  Auto-generates the following report types:
  - Source-specific finding reports (findings/*.md)
  - Comprehensive OSINT scan report (reports/YYYY-MM-DD-*.md)
  - Network relationship diagram (network/relationships.md)
  - Risk assessment summary

  Learned from the REDACTED investigation (2026-03):
  - Reports should follow consistent table-based format
  - Each source gets its own finding file for audit trail
  - Network diagrams use Mermaid syntax with color-coded nodes
  - Risk assessment uses a standardized category matrix
  """

  alias PrismaticDd.InvestigationWorkflow.FindingRecord

  @risk_categories [
    %{category: "Financial", key: :financial},
    %{category: "Legal/Insolvency", key: :legal},
    %{category: "Sanctions", key: :sanctions},
    %{category: "PEP", key: :pep},
    %{category: "Reputation", key: :reputation},
    %{category: "State Contracts", key: :state_contracts},
    %{category: "Subsidy", key: :subsidy},
    %{category: "Property", key: :property},
    %{category: "Business Activity", key: :business_activity}
  ]

  @doc """
  Generates a finding report for a single source.
  """
  @spec generate_finding_report(FindingRecord.t()) :: String.t()
  def generate_finding_report(%FindingRecord{} = finding) do
    status_label = finding.status |> Atom.to_string() |> String.upcase()

    results_section =
      case finding.status do
        :clean ->
          "No records found.\n\n**Interpretation**: #{clean_interpretation(finding.category)}"

        :hit ->
          results_table(finding.results)

        :blocked ->
          "**BLOCKED**: #{finding.notes}\n\nRequires manual verification."

        :error ->
          "**ERROR**: #{finding.notes}"

        :pending ->
          "_Pending execution._"
      end

    """
    # #{finding.source_name} Results

    **Query**: #{finding.query}
    **Date**: #{Date.to_iso8601(DateTime.to_date(finding.queried_at))}
    **Source**: #{finding.source_name} (#{finding.category})
    **Duration**: #{finding.duration_ms}ms

    ---

    ## Result: #{status_label}

    #{results_section}

    **Status**: #{status_text(finding.status)}
    """
  end

  @doc """
  Generates a comprehensive multi-source OSINT report.
  """
  @spec generate_comprehensive_report(String.t(), String.t(), atom(), [FindingRecord.t()], keyword()) :: String.t()
  def generate_comprehensive_report(subject_name, case_id, entity_type, findings, opts \\ []) do
    region = Keyword.get(opts, :region)
    birth_year = Keyword.get(opts, :birth_year)

    date = Date.to_iso8601(Date.utc_today())

    completed = Enum.filter(findings, &(&1.status in [:clean, :hit]))
    blocked = Enum.filter(findings, &(&1.status == :blocked))
    failed = Enum.filter(findings, &(&1.status == :error))

    source_results =
      findings
      |> Enum.sort_by(& &1.source_id)
      |> Enum.with_index(1)
      |> Enum.map(fn {f, idx} ->
        status = f.status |> Atom.to_string() |> String.upcase()
        result_summary = finding_summary(f)
        "### #{idx}. #{f.source_name} (#{f.category}) - #{status}\n\n#{result_summary}\n"
      end)
      |> Enum.join("\n")

    risk_assessment = generate_risk_matrix(findings)

    sources_table =
      findings
      |> Enum.with_index(1)
      |> Enum.map(fn {f, idx} ->
        status = f.status |> Atom.to_string() |> String.upcase()
        "| #{idx} | #{f.source_name} | #{f.category} | #{status} | #{f.result_count} results |"
      end)
      |> Enum.join("\n")

    entity_type_label = entity_type |> Atom.to_string() |> String.capitalize()

    """
    # Complete OSINT Report - #{subject_name}

    **Case**: #{case_id}
    **Date**: #{date}
    **Report Type**: Comprehensive OSINT Scan
    **Subject**: #{subject_name}#{if region, do: ", #{region}", else: ""}#{if birth_year, do: " (born #{birth_year})", else: ""}
    **Entity Type**: #{entity_type_label}

    ---

    ## 1. Executive Summary

    Comprehensive scan of #{length(findings)} OSINT sources completed.
    - **Completed**: #{length(completed)} sources
    - **Blocked**: #{length(blocked)} sources (require manual verification)
    - **Failed**: #{length(failed)} sources
    - **Overall Risk**: #{FindingRecord.aggregate_risk(findings) |> Atom.to_string() |> String.upcase()}

    ---

    ## 2. Source-by-Source Results

    #{source_results}

    ---

    ## 3. Risk Assessment

    #{risk_assessment}

    ---

    ## 4. Sources Scanned

    | # | Source | Category | Status | Results |
    |---|--------|----------|--------|---------|
    #{sources_table}

    ---

    _Report generated: #{date}_
    _Case ID: #{case_id}_
    """
  end

  @doc """
  Generates a network relationship diagram in Mermaid format.
  """
  @spec generate_network_diagram(String.t(), atom(), [map()], [map()]) :: String.t()
  def generate_network_diagram(subject_name, subject_type, entities, relationships) do
    subject_id = "SUBJECT"
    subject_label = "#{String.upcase(subject_name)}\\n(#{subject_type})"

    entity_nodes =
      entities
      |> Enum.with_index(1)
      |> Enum.map(fn {entity, idx} ->
        node_id = "E#{idx}"
        label = Map.get(entity, :name, "Entity #{idx}")
        type = Map.get(entity, :type, :unknown)
        extra = Map.get(entity, :extra, "")
        "    #{node_id}[\"#{label}\\n#{type}#{if extra != "", do: "\\n#{extra}", else: ""}\"]"
      end)
      |> Enum.join("\n")

    entity_styles =
      entities
      |> Enum.with_index(1)
      |> Enum.map(fn {entity, idx} ->
        color = entity_color(Map.get(entity, :type, :unknown))
        "    style E#{idx} fill:#{color},stroke:#333,color:#fff"
      end)
      |> Enum.join("\n")

    relationship_edges =
      relationships
      |> Enum.map(fn rel ->
        from = Map.get(rel, :from, subject_id)
        to = Map.get(rel, :to, "E1")
        label = Map.get(rel, :label, "related")
        style = if Map.get(rel, :confirmed, true), do: "-->", else: "-.->"
        "    #{from} #{style}|\"#{label}\"| #{to}"
      end)
      |> Enum.join("\n")

    """
    # Network Relationships - #{subject_name}

    ## Relationship Graph

    ```mermaid
    graph TD
        #{subject_id}[\"#{subject_label}\"]

    #{entity_nodes}

    #{relationship_edges}

        style #{subject_id} fill:#f39c12,stroke:#e67e22,color:#fff
    #{entity_styles}
    ```

    ## Entity Registry

    | # | Type | Name | Relationship | Confidence |
    |---|------|------|-------------|------------|
    | 0 | #{subject_type} | #{subject_name} | SUBJECT | - |
    #{entities |> Enum.with_index(1) |> Enum.map(fn {e, idx} -> "| #{idx} | #{Map.get(e, :type, "unknown")} | #{Map.get(e, :name, "?")} | #{Map.get(e, :relationship, "unknown")} | #{Map.get(e, :confidence, "MEDIUM")} |" end) |> Enum.join("\n")}

    ---

    _Generated: #{Date.to_iso8601(Date.utc_today())}_
    """
  end

  @doc """
  Generates risk assessment matrix from findings.
  """
  @spec generate_risk_matrix([FindingRecord.t()]) :: String.t()
  def generate_risk_matrix(findings) do
    # Map source categories to risk categories
    category_mapping = %{
      "Business Registry" => :business_activity,
      "Commercial Register" => :business_activity,
      "Insolvency Registry" => :legal,
      "Trade License Registry" => :business_activity,
      "State Contracts" => :state_contracts,
      "Subsidies" => :subsidy,
      "Government Watch" => :state_contracts,
      "Land Registry" => :property,
      "Company Profiles" => :business_activity,
      "Sanctions" => :sanctions,
      "Financial" => :financial,
      "Tax" => :financial,
      "Legal" => :legal,
      "Public Procurement" => :state_contracts
    }

    # Determine risk level per category from findings
    risk_by_category =
      findings
      |> Enum.group_by(fn f -> Map.get(category_mapping, f.category, :unknown) end)
      |> Enum.map(fn {cat, cat_findings} ->
        level = FindingRecord.aggregate_risk(cat_findings)
        evidence = summarize_evidence(cat_findings)
        {cat, %{level: level, evidence: evidence}}
      end)
      |> Enum.into(%{})

    rows =
      @risk_categories
      |> Enum.map(fn %{category: cat, key: key} ->
        case Map.get(risk_by_category, key) do
          nil ->
            "| #{cat} | NOT SCREENED | Pending |"

          %{level: level, evidence: evidence} ->
            "| #{cat} | #{level |> Atom.to_string() |> String.upcase()} | #{evidence} |"
        end
      end)
      |> Enum.join("\n")

    overall = FindingRecord.aggregate_risk(findings)

    """
    | Category | Level | Evidence |
    |----------|-------|----------|
    #{rows}

    **Overall Risk**: #{overall |> Atom.to_string() |> String.upcase()}
    """
  end

  # Private helpers

  defp clean_interpretation("Insolvency Registry"),
    do: "No insolvency proceedings (past or present) found."

  defp clean_interpretation("Business Registry"),
    do: "No business registrations found under subject's name."

  defp clean_interpretation("Trade License Registry"),
    do: "No active trade licenses found."

  defp clean_interpretation("State Contracts"),
    do: "No state contracts found."

  defp clean_interpretation("Subsidies"),
    do: "No subsidy records found."

  defp clean_interpretation("Sanctions"),
    do: "Not found on sanctions list."

  defp clean_interpretation(category),
    do: "No records found in #{category}."

  defp results_table([]), do: "_No results to display._"

  defp results_table(results) do
    # Auto-detect columns from first result
    columns = results |> List.first() |> Map.keys() |> Enum.sort()

    header = "| " <> Enum.join(columns, " | ") <> " |"
    separator = "| " <> Enum.map_join(columns, " | ", fn _ -> "---" end) <> " |"

    rows =
      results
      |> Enum.map(fn row ->
        "| " <> Enum.map_join(columns, " | ", fn col -> to_string(Map.get(row, col, "")) end) <> " |"
      end)
      |> Enum.join("\n")

    "#{header}\n#{separator}\n#{rows}"
  end

  defp status_text(:clean), do: "PASS (no negative findings)"
  defp status_text(:hit), do: "RESULTS FOUND - review required"
  defp status_text(:blocked), do: "BLOCKED - manual verification required"
  defp status_text(:error), do: "ERROR - retry needed"
  defp status_text(:pending), do: "PENDING"

  defp finding_summary(%FindingRecord{status: :clean} = f) do
    "No records found for \"#{f.query}\".\n\n**Finding**: #{clean_interpretation(f.category)}"
  end

  defp finding_summary(%FindingRecord{status: :hit} = f) do
    "**#{f.result_count} result(s) found** for \"#{f.query}\".\n\n#{results_table(f.results)}"
  end

  defp finding_summary(%FindingRecord{status: :blocked} = f) do
    "**BLOCKED**: #{f.notes}\n\nRequires manual access."
  end

  defp finding_summary(%FindingRecord{status: :error} = f) do
    "**ERROR**: #{f.notes}"
  end

  defp finding_summary(%FindingRecord{status: :pending}) do
    "_Pending execution._"
  end

  defp summarize_evidence(findings) do
    statuses =
      findings
      |> Enum.map(fn f ->
        case f.status do
          :clean -> "clean"
          :hit -> "#{f.result_count} result(s)"
          :blocked -> "blocked"
          :error -> "error"
          :pending -> "pending"
        end
      end)
      |> Enum.join(", ")

    statuses
  end

  defp entity_color(:person), do: "#e74c3c"
  defp entity_color(:company), do: "#3498db"
  defp entity_color(:domain), do: "#9b59b6"
  defp entity_color(_), do: "#2ecc71"
end
