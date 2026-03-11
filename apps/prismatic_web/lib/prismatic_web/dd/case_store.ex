defmodule PrismaticWeb.DD.CaseStore do
  @moduledoc """
  File-based persistence for Due Diligence cases.

  Each case is stored as a folder with:
  - README.md - Case summary and findings
  - AGENTS.md - Agents used in investigation
  - CLAUDE.md - Instructions for Claude
  - metadata.json - Structured metadata

  Storage path: priv/dd_cases/{case_id}/
  """

  @type case_metadata :: %{
          id: String.t(),
          name: String.t(),
          subject: String.t(),
          subject_type: String.t(),
          status: String.t(),
          risk_level: String.t(),
          created_at: String.t(),
          updated_at: String.t(),
          tags: [String.t()]
        }

  @type case_data :: %{
          metadata: case_metadata(),
          readme: String.t(),
          agents: String.t(),
          claude: String.t()
        }

  @doc """
  Returns the base directory for DD cases.
  Checks runtime config first, falls back to priv/dd_cases in app directory.
  """
  @spec cases_dir() :: String.t()
  def cases_dir do
    case Application.get_env(:prismatic_web, :dd_cases_dir) do
      nil -> Path.join(Application.app_dir(:prismatic_web), "priv/dd_cases")
      dir when is_binary(dir) -> dir
    end
  end

  @doc """
  List all cases with their metadata.
  """
  @spec list_cases() :: {:ok, [case_metadata()]} | {:error, term()}
  def list_cases do
    dir = cases_dir()

    case File.ls(dir) do
      {:ok, entries} ->
        cases =
          entries
          |> Enum.filter(&File.dir?(Path.join(dir, &1)))
          |> Enum.map(&load_case_metadata/1)
          |> Enum.reject(&is_nil/1)
          |> Enum.sort_by(& &1.updated_at, :desc)

        {:ok, cases}

      {:error, :enoent} ->
        File.mkdir_p!(dir)
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get a single case by ID.
  """
  @spec get_case(String.t()) :: {:ok, case_data()} | {:error, :not_found}
  def get_case(case_id) do
    case_dir = Path.join(cases_dir(), case_id)

    if File.dir?(case_dir) do
      metadata = load_case_metadata(case_id)
      readme = read_file(case_dir, "README.md")
      agents = read_file(case_dir, "AGENTS.md")
      claude = read_file(case_dir, "CLAUDE.md")

      {:ok,
       %{
         metadata: metadata,
         readme: readme,
         agents: agents,
         claude: claude
       }}
    else
      {:error, :not_found}
    end
  end

  @doc """
  Create a new case with initial files.
  """
  @spec create_case(map()) :: {:ok, case_metadata()} | {:error, term()}
  def create_case(attrs) do
    case_id = generate_case_id(attrs[:name] || attrs["name"] || "case")
    case_dir = Path.join(cases_dir(), case_id)

    with :ok <- File.mkdir_p(case_dir) do
      now = DateTime.to_iso8601(DateTime.utc_now())
      subject_type = attrs[:subject_type] || attrs["subject_type"] || "company"

      metadata = %{
        id: case_id,
        name: attrs[:name] || attrs["name"] || "New Case",
        subject: attrs[:subject] || attrs["subject"] || "",
        subject_type: subject_type,
        status: "active",
        risk_level: "unknown",
        created_at: now,
        updated_at: now,
        tags: attrs[:tags] || attrs["tags"] || [],
        entity_ids: [],
        investigation_scope: attrs[:investigation_scope] || attrs["investigation_scope"] || %{}
      }

      # Create subdirectories for structured investigation output
      for subdir <- ~w(findings reports evidence network) do
        File.mkdir_p!(Path.join(case_dir, subdir))
      end

      # Write metadata
      write_metadata(case_dir, metadata)

      # Write initial README.md
      readme_content = generate_readme(metadata)
      File.write!(Path.join(case_dir, "README.md"), readme_content)

      # Write initial AGENTS.md
      agents_content = generate_agents(metadata)
      File.write!(Path.join(case_dir, "AGENTS.md"), agents_content)

      # Write initial CLAUDE.md (type-specific)
      claude_content = generate_claude(metadata)
      File.write!(Path.join(case_dir, "CLAUDE.md"), claude_content)

      # Write initial investigation plan report
      plan_content = generate_initial_plan(metadata)
      plan_file = "#{Date.to_iso8601(Date.utc_today())}-initial-report.md"
      File.write!(Path.join([case_dir, "reports", plan_file]), plan_content)

      {:ok, metadata}
    end
  end

  @doc """
  Update case files.
  """
  @spec update_case(String.t(), map()) :: {:ok, case_metadata()} | {:error, term()}
  def update_case(case_id, attrs) do
    case_dir = Path.join(cases_dir(), case_id)

    if File.dir?(case_dir) do
      metadata = load_case_metadata(case_id)

      updated_metadata =
        metadata
        |> Map.merge(atomize_keys(attrs))
        |> Map.put(:updated_at, DateTime.to_iso8601(DateTime.utc_now()))

      write_metadata(case_dir, updated_metadata)

      # Update files if provided
      if attrs[:readme] || attrs["readme"] do
        File.write!(Path.join(case_dir, "README.md"), attrs[:readme] || attrs["readme"])
      end

      if attrs[:agents] || attrs["agents"] do
        File.write!(Path.join(case_dir, "AGENTS.md"), attrs[:agents] || attrs["agents"])
      end

      if attrs[:claude] || attrs["claude"] do
        File.write!(Path.join(case_dir, "CLAUDE.md"), attrs[:claude] || attrs["claude"])
      end

      {:ok, updated_metadata}
    else
      {:error, :not_found}
    end
  end

  @doc """
  Delete a case.
  """
  @spec delete_case(String.t()) :: :ok | {:error, term()}
  def delete_case(case_id) do
    case_dir = Path.join(cases_dir(), case_id)

    if File.dir?(case_dir) do
      File.rm_rf!(case_dir)
      :ok
    else
      {:error, :not_found}
    end
  end

  @doc """
  Save a finding report to the case's findings/ directory.
  """
  @spec save_finding(String.t(), String.t(), String.t()) :: :ok | {:error, term()}
  def save_finding(case_id, filename, content) do
    case_dir = Path.join(cases_dir(), case_id)
    findings_dir = Path.join(case_dir, "findings")

    if File.dir?(case_dir) do
      File.mkdir_p!(findings_dir)
      File.write!(Path.join(findings_dir, filename), content)
      touch_updated_at(case_id)
      :ok
    else
      {:error, :not_found}
    end
  end

  @doc """
  Save a report to the case's reports/ directory.
  """
  @spec save_report(String.t(), String.t(), String.t()) :: :ok | {:error, term()}
  def save_report(case_id, filename, content) do
    case_dir = Path.join(cases_dir(), case_id)
    reports_dir = Path.join(case_dir, "reports")

    if File.dir?(case_dir) do
      File.mkdir_p!(reports_dir)
      File.write!(Path.join(reports_dir, filename), content)
      touch_updated_at(case_id)
      :ok
    else
      {:error, :not_found}
    end
  end

  @doc """
  Save a network relationship file to the case's network/ directory.
  """
  @spec save_network(String.t(), String.t(), String.t()) :: :ok | {:error, term()}
  def save_network(case_id, filename, content) do
    case_dir = Path.join(cases_dir(), case_id)
    network_dir = Path.join(case_dir, "network")

    if File.dir?(case_dir) do
      File.mkdir_p!(network_dir)
      File.write!(Path.join(network_dir, filename), content)
      touch_updated_at(case_id)
      :ok
    else
      {:error, :not_found}
    end
  end

  @doc """
  Save structured findings as JSON for programmatic access.
  """
  @spec save_findings_json(String.t(), [map()]) :: :ok | {:error, term()}
  def save_findings_json(case_id, findings) do
    case_dir = Path.join(cases_dir(), case_id)
    findings_dir = Path.join(case_dir, "findings")

    if File.dir?(case_dir) do
      File.mkdir_p!(findings_dir)
      content = Jason.encode!(findings, pretty: true)
      File.write!(Path.join(findings_dir, "findings.json"), content)
      touch_updated_at(case_id)
      :ok
    else
      {:error, :not_found}
    end
  end

  @doc """
  List all findings files for a case.
  """
  @spec list_findings(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def list_findings(case_id) do
    findings_dir = Path.join([cases_dir(), case_id, "findings"])

    case File.ls(findings_dir) do
      {:ok, files} -> {:ok, Enum.sort(files)}
      {:error, :enoent} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  List all report files for a case.
  """
  @spec list_reports(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def list_reports(case_id) do
    reports_dir = Path.join([cases_dir(), case_id, "reports"])

    case File.ls(reports_dir) do
      {:ok, files} -> {:ok, Enum.sort(files)}
      {:error, :enoent} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  defp touch_updated_at(case_id) do
    case_dir = Path.join(cases_dir(), case_id)
    metadata = load_case_metadata(case_id)

    if metadata do
      updated = Map.put(metadata, :updated_at, DateTime.to_iso8601(DateTime.utc_now()))
      write_metadata(case_dir, updated)
    end
  end

  # Private helpers

  defp load_case_metadata(case_id) do
    metadata_path = Path.join([cases_dir(), case_id, "metadata.json"])

    case File.read(metadata_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> atomize_keys(data)
          {:error, _} -> nil
        end

      {:error, _} ->
        nil
    end
  end

  defp write_metadata(case_dir, metadata) do
    content = Jason.encode!(metadata, pretty: true)
    File.write!(Path.join(case_dir, "metadata.json"), content)
  end

  defp read_file(case_dir, filename) do
    path = Path.join(case_dir, filename)

    case File.read(path) do
      {:ok, content} -> content
      {:error, _} -> ""
    end
  end

  defp generate_case_id(name) do
    date = Date.to_iso8601(Date.utc_today())
    slug = name |> String.downcase() |> String.replace(~r/[^a-z0-9]+/, "-") |> String.trim("-")
    "#{date}-#{slug}"
  end

  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_binary(k) -> {safe_atomize_key(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp safe_atomize_key(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> :"unknown_#{key}"
  end

  defp generate_readme(metadata) do
    """
    # Due Diligence: #{metadata.name}

    **Subject**: #{metadata.subject}
    **Type**: #{metadata.subject_type}
    **Status**: #{metadata.status}
    **Created**: #{metadata.created_at}

    ---

    ## Executive Summary

    _Investigation summary will be added here._

    ## Key Findings

    ### Risk Assessment

    | Category | Level | Notes |
    |----------|-------|-------|
    | Financial | TBD | |
    | Legal | TBD | |
    | Reputation | TBD | |
    | Operational | TBD | |

    ### Critical Flags

    _No critical flags identified yet._

    ## Recommendations

    _Recommendations will be added after investigation._

    ---

    ## Investigation Log

    ### #{metadata.created_at}
    - Case created

    """
  end

  defp generate_agents(metadata) do
    """
    # AGENTS.md - Due Diligence: #{metadata.name}

    ## Recommended Agents

    | Agent | Purpose | Priority |
    |-------|---------|----------|
    | `due-diligence-intelligence-commander` | Full DD orchestration | P0 |
    | `osint-intelligence-operative` | OSINT data gathering | P1 |
    | `network-intelligence-commander` | Network/relationship mapping | P1 |
    | `asset-intelligence-commander` | Asset discovery | P2 |

    ## Agent Execution Log

    _Record agent invocations here._

    ### Session 1: Initial Investigation

    ```
    # Example
    /investigate #{metadata.subject}
    ```

    """
  end

  defp generate_claude(%{subject_type: "person"} = metadata) do
    scope = Map.get(metadata, :investigation_scope, %{})
    region = scope[:location] || scope["location"] || "N/A"
    birth_year = scope[:birth_year] || scope["birth_year"] || "N/A"

    """
    # CLAUDE.md - Due Diligence Instructions

    ## Case Context

    **Subject**: #{metadata.subject}
    **Type**: #{metadata.subject_type} (natural person)
    **Case ID**: #{metadata.id}

    ## Investigation Scope

    - Identity verification via Czech public registries
    - Company registration and legal status (owner/director/stakeholder roles)
    - Financial performance of associated companies (if available)
    - Key personnel and ownership structure of associated entities
    - Network relationships and affiliations
    - Insolvency and court proceedings history
    - Sanctions and PEP screening
    - Property ownership in #{region} region
    - Risk indicators and red flags

    ## Data Sources

    ### Czech Sources (Priority)
    - Czech Business Registry (ARES) - search by surname + region #{region}
    - Justice.cz (Sbirka listin, Obchodni rejstrik) - company filings
    - ISIR (Insolvency Registry) - active/historical proceedings
    - RZP (Trade License Registry) - trade licenses
    - Registr smluv - state contracts involvement
    - CEDR - subsidies
    - Hlidac Statu - state contracts
    - Katastr nemovitosti (CUZK) - property records (CAPTCHA-protected, manual)

    ### Sanctions & PEP
    - EU Sanctions List
    - OFAC SDN List
    - UN Sanctions List
    - OpenSanctions PEP database

    ### Media & Reputation
    - Czech news sources
    - LinkedIn professional profile
    - Regional media (#{region})

    ## Output Requirements

    1. Update README.md with all findings progressively
    2. Create network relationship diagrams (Mermaid) in network/
    3. Store source-specific findings in findings/
    4. Generate dated reports in reports/
    5. Generate risk assessment matrix with scoring
    6. Provide actionable recommendations
    7. Document all source URLs and timestamps

    ## Investigation Protocol

    1. Start with ARES search for surname businesses in #{region}
    2. Check Justice.cz for subject in company director/shareholder roles
    3. Check ISIR for insolvency records
    4. Check RZP for trade licenses
    5. Screen against all sanctions lists
    6. Map company ownership/directorship network
    7. Search Hlidac Statu for state contract involvement
    8. Search news/media for mentions
    9. Compile comprehensive risk assessment
    10. Generate network relationship diagram

    ## Key Search Queries

    ```
    ARES: surname from subject, region #{region}
    Justice.cz: full name from subject
    ISIR: full name + birth year #{birth_year}
    Sanctions: full name
    Hlidac Statu: full name + associated ICOs
    ```

    ---

    _Last updated: #{metadata.created_at}_

    """
  end

  defp generate_claude(metadata) do
    """
    # CLAUDE.md - Due Diligence Instructions

    ## Case Context

    **Subject**: #{metadata.subject}
    **Type**: #{metadata.subject_type}
    **Case ID**: #{metadata.id}

    ## Investigation Scope

    - Company registration and legal status
    - Financial performance (if available)
    - Key personnel and ownership structure
    - Network relationships and affiliations
    - Risk indicators and red flags

    ## Data Sources

    - Czech Business Registry (ARES)
    - Justice.cz (Sbírka listin)
    - Kurzy.cz / Peníze.cz (company profiles)
    - Hlídač státu (state contracts)
    - LinkedIn (personnel)
    - News sources (reputation)

    ## Output Requirements

    1. Update README.md with findings
    2. Store source-specific findings in findings/
    3. Generate dated reports in reports/
    4. Create Mermaid diagrams for network relationships in network/
    5. Generate risk assessment matrix
    6. Provide actionable recommendations

    ## Investigation Protocol

    1. Start with public registry data (IČO verification)
    2. Map ownership structure (společníci, jednatelé)
    3. Identify key persons and their other entities
    4. Check for financial data (účetní závěrky)
    5. Search for news/media coverage
    6. Compile risk assessment

    ---

    _Last updated: #{metadata.created_at}_

    """
  end

  defp generate_initial_plan(metadata) do
    scope = Map.get(metadata, :investigation_scope, %{})
    region = scope[:location] || scope["location"]
    birth_year = scope[:birth_year] || scope["birth_year"]

    sources =
      case metadata.subject_type do
        "person" ->
          [
            {"ARES", "Czech Business Registry", "PENDING"},
            {"Justice.cz", "Commercial Register", "PENDING"},
            {"ISIR", "Insolvency Registry", "PENDING"},
            {"RZP", "Trade License Registry", "PENDING"},
            {"Registr smluv", "State Contracts", "PENDING"},
            {"CEDR", "Subsidies", "PENDING"},
            {"CUZK", "Land Registry", "PENDING (CAPTCHA)"},
            {"Hlidac Statu", "Government Watch", "PENDING"},
            {"EU Sanctions", "Sanctions", "PENDING"},
            {"OFAC SDN", "Sanctions", "PENDING"},
            {"UN Sanctions", "Sanctions", "PENDING"}
          ]

        _ ->
          [
            {"ARES", "Czech Business Registry", "PENDING"},
            {"Justice.cz", "Commercial Register", "PENDING"},
            {"ISIR", "Insolvency Registry", "PENDING"},
            {"Hlidac Statu", "Government Watch", "PENDING"},
            {"Verejne zakazky", "Public Procurement", "PENDING"},
            {"EU Sanctions", "Sanctions", "PENDING"}
          ]
      end

    sources_table =
      sources
      |> Enum.with_index(1)
      |> Enum.map(fn {{name, cat, status}, idx} ->
        "| #{idx} | #{name} | #{cat} | #{status} |"
      end)
      |> Enum.join("\n")

    """
    # Initial Investigation Report

    **Case**: #{metadata.name}
    **Subject**: #{metadata.subject}
    **Type**: #{metadata.subject_type}
    **Date**: #{Date.to_iso8601(Date.utc_today())}
    #{if region, do: "**Region**: #{region}", else: ""}
    #{if birth_year, do: "**Birth Year**: #{birth_year}", else: ""}

    ---

    ## Investigation Plan

    ### Phase 1: Registry Scan (Critical Sources)
    - ARES business registry search
    - Justice.cz commercial register
    - ISIR insolvency check

    ### Phase 2: Extended Sources
    - RZP trade licenses
    - State contracts (Registr smluv + Hlidac Statu)
    - Subsidies (CEDR)

    ### Phase 3: Sanctions & PEP
    - EU Sanctions screening
    - OFAC SDN screening
    - UN Sanctions screening

    ### Phase 4: Network Expansion
    - Identify related entities from Phase 1-2 results
    - Investigate company directors/owners
    - Map family/business relationships

    ### Phase 5: Report Generation
    - Risk assessment matrix
    - Network relationship diagram
    - Comprehensive OSINT report

    ## Data Sources

    | # | Source | Category | Status |
    |---|--------|----------|--------|
    #{sources_table}

    ---

    _Generated: #{Date.to_iso8601(Date.utc_today())}_
    _Case ID: #{metadata.id}_
    """
  end
end
