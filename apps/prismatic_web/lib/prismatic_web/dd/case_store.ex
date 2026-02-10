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

      metadata = %{
        id: case_id,
        name: attrs[:name] || attrs["name"] || "New Case",
        subject: attrs[:subject] || attrs["subject"] || "",
        subject_type: attrs[:subject_type] || attrs["subject_type"] || "company",
        status: "active",
        risk_level: "unknown",
        created_at: now,
        updated_at: now,
        tags: attrs[:tags] || attrs["tags"] || []
      }

      # Write metadata
      write_metadata(case_dir, metadata)

      # Write initial README.md
      readme_content = generate_readme(metadata)
      File.write!(Path.join(case_dir, "README.md"), readme_content)

      # Write initial AGENTS.md
      agents_content = generate_agents(metadata)
      File.write!(Path.join(case_dir, "AGENTS.md"), agents_content)

      # Write initial CLAUDE.md
      claude_content = generate_claude(metadata)
      File.write!(Path.join(case_dir, "CLAUDE.md"), claude_content)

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

  @known_case_keys ~w(id name subject subject_type status risk_level created_at updated_at tags readme agents claude metadata notes)a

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

  defp generate_claude(metadata) do
    """
    # CLAUDE.md - Due Diligence Instructions

    ## Case Context

    **Subject**: #{metadata.subject}
    **Type**: #{metadata.subject_type}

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
    2. Create Mermaid diagrams for network relationships
    3. Generate risk assessment matrix
    4. Provide actionable recommendations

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
end
