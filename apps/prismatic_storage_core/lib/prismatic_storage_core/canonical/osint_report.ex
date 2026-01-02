defmodule PrismaticStorageCore.Canonical.OsintReport do
  @moduledoc """
  Canonical OSINT report structure for persistent intelligence analysis.

  Designed to store comprehensive OSINT investigation reports with full
  persistence, versioning, search capabilities, and audit trails.

  ## Structure Features

  This structure supports:
  - Multi-source intelligence consolidation
  - Report lifecycle management (draft, active, archived)
  - Comprehensive metadata and tagging
  - Version control and audit trails
  - Relationship mapping to intelligence entities
  - Search-optimized content structure
  - Export and sharing capabilities
  - Compliance and retention policies
  """

  alias PrismaticStorageCore.Canonical

  @typedoc """
  Source information for intelligence data.
  """
  @type source_info :: %{
          type: String.t(),
          url: String.t() | nil,
          name: String.t(),
          reliability: :high | :medium | :low | :unknown,
          confidence: float(),
          collected_at: DateTime.t(),
          collection_method: String.t()
        }

  @typedoc """
  Intelligence finding with confidence and source tracking.
  """
  @type intelligence_finding :: %{
          id: String.t(),
          category: String.t(),
          title: String.t(),
          description: String.t(),
          confidence: float(),
          severity: :critical | :high | :medium | :low | :info,
          tags: [String.t()],
          sources: [source_info()],
          evidence: [String.t()],
          related_entities: [String.t()],
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @typedoc """
  Report metadata for organization and discoverability.
  """
  @type report_metadata :: %{
          title: String.t(),
          summary: String.t(),
          classification: :unclassified | :restricted | :confidential | :secret,
          target_entities: [String.t()],
          investigation_type: String.t(),
          analyst: String.t(),
          organization: String.t(),
          priority: :critical | :high | :medium | :low,
          deadline: DateTime.t() | nil,
          tags: [String.t()],
          keywords: [String.t()],
          geographical_scope: [String.t()],
          temporal_scope: %{
            start_date: Date.t() | nil,
            end_date: Date.t() | nil
          }
        }

  @typedoc """
  Report status and lifecycle information.
  """
  @type report_status :: %{
          current_status: :draft | :in_review | :active | :archived | :deleted,
          completion_percentage: float(),
          last_activity: DateTime.t(),
          assigned_analysts: [String.t()],
          reviewers: [String.t()],
          approval_status: :pending | :approved | :rejected | :revision_required | nil,
          retention_policy: String.t() | nil,
          expiry_date: DateTime.t() | nil
        }

  @typedoc """
  Version control information for report changes.
  """
  @type version_info :: %{
          version: String.t(),
          previous_version: String.t() | nil,
          change_summary: String.t(),
          changed_by: String.t(),
          changed_at: DateTime.t(),
          change_type: :major | :minor | :patch | :emergency,
          approval_required: boolean()
        }

  @typedoc """
  Export and sharing configuration.
  """
  @type sharing_config :: %{
          shareable: boolean(),
          share_with: [String.t()],
          export_formats: [String.t()],
          redaction_level: :none | :partial | :full,
          sharing_restrictions: String.t() | nil,
          external_references: [String.t()]
        }

  @typedoc """
  Complete OSINT report structure.
  """
  @type t :: %__MODULE__{
          # Core identification
          id: String.t(),
          report_number: String.t(),
          canonical_id: String.t(),

          # Report content
          metadata: report_metadata(),
          findings: [intelligence_finding()],
          executive_summary: String.t(),
          detailed_analysis: String.t(),
          recommendations: [String.t()],
          appendices: %{String.t() => String.t()},

          # Status and lifecycle
          status: report_status(),
          version: version_info(),
          sharing: sharing_config(),

          # Audit trail
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          created_by: String.t(),
          last_modified_by: String.t(),

          # Search optimization
          search_vectors: %{String.t() => [String.t()]},
          full_text_content: String.t(),

          # Storage metadata
          storage_backend: String.t(),
          storage_options: map(),

          # Relationships
          related_reports: [String.t()],
          source_intelligence: [String.t()],
          derived_reports: [String.t()]
        }

  @enforce_keys [
    :id,
    :report_number,
    :canonical_id,
    :metadata,
    :status,
    :version,
    :created_at,
    :created_by
  ]

  defstruct [
    :id,
    :report_number,
    :canonical_id,
    :metadata,
    :findings,
    :executive_summary,
    :detailed_analysis,
    :recommendations,
    :appendices,
    :status,
    :version,
    :sharing,
    :created_at,
    :updated_at,
    :created_by,
    :last_modified_by,
    :search_vectors,
    :full_text_content,
    :storage_backend,
    :storage_options,
    :related_reports,
    :source_intelligence,
    :derived_reports
  ]

  @doc """
  Creates a new OSINT report with default values.

  ## Parameters

  - `title` - Report title
  - `analyst` - Analyst creating the report
  - `investigation_type` - Type of investigation
  - `opts` - Optional parameters

  ## Examples

      iex> report = PrismaticStorageCore.Canonical.OsintReport.new(
      ...>   "Domain Analysis: suspicious-site.com",
      ...>   "analyst@org.com",
      ...>   "domain_intelligence"
      ...> )
      iex> report.metadata.title
      "Domain Analysis: suspicious-site.com"
      iex> report.status.current_status
      :draft

  """
  @spec new(String.t(), String.t(), String.t(), keyword()) :: t()
  def new(title, analyst, investigation_type, opts \\ []) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    id = generate_report_id()
    report_number = generate_report_number(now)
    canonical_id = Canonical.generate_canonical_id(:osint_report, %{id: id})

    %__MODULE__{
      id: id,
      report_number: report_number,
      canonical_id: canonical_id,
      metadata: %{
        title: title,
        summary: Keyword.get(opts, :summary, ""),
        classification: Keyword.get(opts, :classification, :unclassified),
        target_entities: Keyword.get(opts, :target_entities, []),
        investigation_type: investigation_type,
        analyst: analyst,
        organization: Keyword.get(opts, :organization, ""),
        priority: Keyword.get(opts, :priority, :medium),
        deadline: Keyword.get(opts, :deadline),
        tags: Keyword.get(opts, :tags, []),
        keywords: Keyword.get(opts, :keywords, []),
        geographical_scope: Keyword.get(opts, :geographical_scope, []),
        temporal_scope: %{
          start_date: Keyword.get(opts, :start_date),
          end_date: Keyword.get(opts, :end_date)
        }
      },
      findings: [],
      executive_summary: "",
      detailed_analysis: "",
      recommendations: [],
      appendices: %{},
      status: %{
        current_status: :draft,
        completion_percentage: 0.0,
        last_activity: now,
        assigned_analysts: [analyst],
        reviewers: [],
        approval_status: nil,
        retention_policy: nil,
        expiry_date: nil
      },
      version: %{
        version: "1.0.0",
        previous_version: nil,
        change_summary: "Initial report creation",
        changed_by: analyst,
        changed_at: now,
        change_type: :major,
        approval_required: false
      },
      sharing: %{
        shareable: false,
        share_with: [],
        export_formats: ["pdf", "json"],
        redaction_level: :none,
        sharing_restrictions: nil,
        external_references: []
      },
      created_at: now,
      updated_at: now,
      created_by: analyst,
      last_modified_by: analyst,
      search_vectors: %{
        "title" => String.split(title),
        "type" => [investigation_type],
        "analyst" => [analyst]
      },
      full_text_content: build_full_text_content(title, "", "", []),
      storage_backend: "ets",
      storage_options: %{},
      related_reports: [],
      source_intelligence: [],
      derived_reports: []
    }
  end

  @doc """
  Adds a new finding to the report.
  """
  @spec add_finding(t(), String.t(), String.t(), String.t(), keyword()) :: t()
  @doc """
  Adds finding given report and given category and given title and given description.

    iex> PrismaticStorageCore.Canonical.OsintReport.add_finding(arg_1, arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticStorageCore.Canonical.OsintReport.add_finding(arg_2, arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticStorageCore.Canonical.OsintReport.add_finding(arg_3, arg_3, arg_3, arg_3, arg_3)
    result
  """
  def add_finding(report, category, title, description, opts \\ []) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    finding_id = "finding_#{:crypto.strong_rand_bytes(8) |> Base.url_encode64()}"

    finding = %{
      id: finding_id,
      category: category,
      title: title,
      description: description,
      confidence: Keyword.get(opts, :confidence, 0.8),
      severity: Keyword.get(opts, :severity, :medium),
      tags: Keyword.get(opts, :tags, []),
      sources: Keyword.get(opts, :sources, []),
      evidence: Keyword.get(opts, :evidence, []),
      related_entities: Keyword.get(opts, :related_entities, []),
      created_at: now,
      updated_at: now
    }

    updated_findings = [finding | report.findings]

    completion =
      calculate_completion_percentage(
        updated_findings,
        report.executive_summary,
        report.detailed_analysis
      )

    %{
      report
      | findings: updated_findings,
        updated_at: now,
        status: %{report.status | completion_percentage: completion, last_activity: now},
        search_vectors: update_search_vectors(report.search_vectors, finding),
        full_text_content:
          build_full_text_content(
            report.metadata.title,
            report.executive_summary,
            report.detailed_analysis,
            updated_findings
          )
    }
  end

  @doc """
  Updates the report status.
  """
  @spec update_status(t(), atom(), String.t()) :: t()
  @doc """
  Updates status given report and given new status and given modified by.

    iex> PrismaticStorageCore.Canonical.OsintReport.update_status(arg_1, arg_1, arg_1)
    {:ok, updated}

    iex> PrismaticStorageCore.Canonical.OsintReport.update_status(arg_2, arg_2, arg_2)
    {:ok, updated}

    iex> PrismaticStorageCore.Canonical.OsintReport.update_status(arg_3, arg_3, arg_3)
    {:ok, updated}
  """
  def update_status(report, new_status, modified_by) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      report
      | status: %{report.status | current_status: new_status, last_activity: now},
        updated_at: now,
        last_modified_by: modified_by
    }
  end

  @doc """
  Creates a new version of the report.
  """
  @spec create_version(t(), String.t(), String.t(), String.t()) :: t()
  @doc """
  Creates version given report and given new version and given change summary and given changed by.

    iex> PrismaticStorageCore.Canonical.OsintReport.create_version(arg_1, arg_1, arg_1, arg_1)
    {:ok, struct}

    iex> PrismaticStorageCore.Canonical.OsintReport.create_version(arg_2, arg_2, arg_2, arg_2)
    {:ok, struct}

    iex> PrismaticStorageCore.Canonical.OsintReport.create_version(arg_3, arg_3, arg_3, arg_3)
    {:ok, struct}
  """
  def create_version(report, new_version, change_summary, changed_by) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      report
      | version: %{
          version: new_version,
          previous_version: report.version.version,
          change_summary: change_summary,
          changed_by: changed_by,
          changed_at: now,
          change_type: determine_change_type(report.version.version, new_version),
          approval_required: requires_approval?(new_version)
        },
        updated_at: now,
        last_modified_by: changed_by
    }
  end

  @doc """
  Searches for reports matching given criteria.
  """
  @spec search_criteria() :: %{
          text: String.t() | nil,
          status: atom() | nil,
          analyst: String.t() | nil,
          classification: atom() | nil,
          priority: atom() | nil,
          date_range: {Date.t(), Date.t()} | nil,
          tags: [String.t()],
          investigation_type: String.t() | nil
        }
  def search_criteria do
    %{
      text: nil,
      status: nil,
      analyst: nil,
      classification: nil,
      priority: nil,
      date_range: nil,
      tags: [],
      investigation_type: nil
    }
  end

  # Private functions

  defp generate_report_id do
    "osint_report_#{:crypto.strong_rand_bytes(12) |> Base.url_encode64()}"
  end

  defp generate_report_number(datetime) do
    date_string = datetime |> DateTime.to_date() |> Date.to_string() |> String.replace("-", "")
    sequence = :crypto.strong_rand_bytes(4) |> Base.url_encode64() |> String.slice(0..3)
    "RPT-#{date_string}-#{sequence}"
  end

  defp build_full_text_content(title, summary, analysis, findings) do
    findings_text = Enum.map_join(findings, " ", fn f -> "#{f.title} #{f.description}" end)

    "#{title} #{summary} #{analysis} #{findings_text}"
    |> String.downcase()
  end

  defp calculate_completion_percentage(findings, summary, analysis) do
    base_score = if String.length(summary) > 50, do: 0.3, else: 0.0
    analysis_score = if String.length(analysis) > 100, do: 0.4, else: 0.0
    findings_score = min(length(findings) * 0.1, 0.3)

    (base_score + analysis_score + findings_score) * 100
  end

  defp update_search_vectors(current_vectors, finding) do
    %{
      current_vectors
      | "findings" => [finding.title | Map.get(current_vectors, "findings", [])],
        "categories" => [finding.category | Map.get(current_vectors, "categories", [])],
        "tags" => finding.tags ++ Map.get(current_vectors, "tags", [])
    }
  end

  defp determine_change_type(old_version, new_version) do
    [old_major, old_minor, old_patch] = parse_version(old_version)
    [new_major, new_minor, new_patch] = parse_version(new_version)

    cond do
      new_major > old_major -> :major
      new_minor > old_minor -> :minor
      new_patch > old_patch -> :patch
      true -> :patch
    end
  end

  defp parse_version(version) do
    version
    |> String.split(".")
    |> Enum.map(&String.to_integer/1)
  end

  defp requires_approval?(version) do
    [major, _minor, _patch] = parse_version(version)
    major >= 2
  end
end
