defmodule PrismaticWeb.Schemas.Investigation do
  @moduledoc """
  Ecto schema for OSINT investigations.

  Stores comprehensive investigation data including due diligence, email investigations,
  and other OSINT analysis types with full persistence and audit trail.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigations" do
    # Core investigation fields
    field(:investigation_id, :string)  # External UUID for API/UI references
    field(:target, :string)           # Investigation target (email, domain, company, etc.)
    field(:type, :string)             # Investigation type: email, domain, due_diligence, etc.
    field(:subject, :map)             # Subject details (can be string or structured data)
    field(:description, :string)      # Investigation description

    # Status and progress tracking
    field(:status, :string, default: "active")                    # active, completed, failed, archived, deleted
    field(:verification_status, :string, default: "pending")      # pending, verified, failed
    field(:progress, :integer, default: 0)                        # 0-100 progress percentage
    field(:priority, :string, default: "normal")                  # low, normal, high, critical

    # Investigation configuration
    field(:operation_profile, :string)     # comprehensive, quick, targeted, etc.
    field(:selected_modules, {:array, :string})  # List of enabled investigation modules
    field(:providers_used, {:array, :string})    # List of providers/sources used

    # Results and findings
    field(:results, :map)               # Complete investigation results
    field(:findings, :map)              # Structured findings data
    field(:summary, :map)               # Investigation summary
    field(:recommendations, :map)       # Strategic recommendations
    field(:risk_assessment, :map)       # Risk analysis results
    field(:confidence_score, :float)    # Overall confidence score (0.0-1.0)
    field(:quality_score, :integer)     # Investigation quality score (0-100)

    # Specific investigation type results
    field(:company_data, :map)          # Due diligence company intelligence
    field(:financial_analysis, :map)    # Financial performance data
    field(:market_analysis, :map)       # Market position assessment
    field(:strategic_recommendation, :map)  # Strategic merger recommendations

    # Email investigation specific fields
    field(:social_profiles, :map)       # Social media profiles found
    field(:breach_records, :map)        # Data breach information
    field(:domain_info, :map)           # Domain analysis results
    field(:corporate_links, :map)       # Corporate connections
    field(:geolocation, :map)           # Geographic information
    field(:reputation_score, :map)      # Reputation analysis

    # Metadata and tracking
    field(:metadata, :map)              # Additional metadata
    field(:investigation_metadata, :map) # Investigation-specific metadata
    field(:sources, :map)               # Data sources and references
    field(:raw_data, :map)              # Raw investigation data
    field(:notes, :string)              # Investigation notes
    field(:tags, {:array, :string})     # Classification tags

    # Timing and execution
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)
    field(:duration_seconds, :integer)
    field(:deadline, :utc_datetime)

    # Audit and versioning
    field(:version, :integer, default: 1)
    field(:created_by, :string)         # User who created the investigation
    field(:modified_by, :string)        # User who last modified
    field(:deleted_at, :utc_datetime)   # Soft delete timestamp
    field(:archived_at, :utc_datetime)  # Archive timestamp

    # Analysis session tracking (for compatibility with existing code)
    field(:analysis_id, :string)        # Legacy analysis ID for email investigations

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :investigation_id,
      :target,
      :type,
      :subject,
      :description,
      :status,
      :verification_status,
      :progress,
      :priority,
      :operation_profile,
      :selected_modules,
      :providers_used,
      :results,
      :findings,
      :summary,
      :recommendations,
      :risk_assessment,
      :confidence_score,
      :quality_score,
      :company_data,
      :financial_analysis,
      :market_analysis,
      :strategic_recommendation,
      :social_profiles,
      :breach_records,
      :domain_info,
      :corporate_links,
      :geolocation,
      :reputation_score,
      :metadata,
      :investigation_metadata,
      :sources,
      :raw_data,
      :notes,
      :tags,
      :started_at,
      :completed_at,
      :duration_seconds,
      :deadline,
      :version,
      :created_by,
      :modified_by,
      :deleted_at,
      :archived_at,
      :analysis_id
    ])
    |> validate_required([:investigation_id, :target, :type, :status])
    |> validate_inclusion(:status, ["active", "completed", "failed", "archived", "deleted", "running", "queued", "stopped"])
    |> validate_inclusion(:verification_status, ["pending", "verified", "failed"])
    |> validate_inclusion(:type, ["email", "domain", "ip", "due_diligence", "fraud", "legal", "social", "phone", "text"])
    |> validate_inclusion(:priority, ["low", "normal", "high", "critical"])
    |> validate_number(:progress, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:quality_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:version, greater_than: 0)
    |> unique_constraint(:investigation_id)
    |> unique_constraint(:analysis_id)
  end

  @doc """
  Creates a changeset for a new investigation.
  """
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("investigation_id", generate_investigation_id())
      |> Map.put_new("created_by", "system")
      |> Map.put_new("version", 1)

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Updates investigation progress and status.
  """
  def update_progress_changeset(investigation, progress, data \\ %{}) do
    # Ensure all keys are strings for consistency
    string_data =
      data
      |> Enum.map(fn
        {k, v} when is_atom(k) -> {to_string(k), v}
        {k, v} when is_binary(k) -> {k, v}
      end)
      |> Map.new()

    attrs = %{
      "progress" => progress,
      "status" => if(progress >= 100, do: "completed", else: "running"),
      "modified_by" => Map.get(string_data, "modified_by", "system")
    }

    # Merge investigation data
    attrs =
      attrs
      |> Map.merge(string_data)
      |> maybe_set_completion_time(progress)

    changeset(investigation, attrs)
  end

  @doc """
  Starts an investigation by updating status and timestamps.
  """
  def start_investigation_changeset(investigation, started_by \\ "system") do
    changeset(investigation, %{
      status: "running",
      started_at: DateTime.utc_now(),
      modified_by: started_by
    })
  end

  @doc """
  Completes an investigation with final results.
  """
  def complete_investigation_changeset(investigation, final_data, completed_by \\ "system") do
    duration =
      if investigation.started_at do
        DateTime.diff(DateTime.utc_now(), investigation.started_at)
      else
        0
      end

    # Ensure all keys are strings for consistency
    string_final_data =
      final_data
      |> Enum.map(fn
        {k, v} when is_atom(k) -> {to_string(k), v}
        {k, v} when is_binary(k) -> {k, v}
      end)
      |> Map.new()

    attrs =
      Map.merge(string_final_data, %{
        "status" => "completed",
        "progress" => 100,
        "completed_at" => DateTime.utc_now(),
        "duration_seconds" => duration,
        "modified_by" => completed_by
      })

    changeset(investigation, attrs)
  end

  @doc """
  Marks an investigation as failed with error information.
  """
  def fail_investigation_changeset(investigation, error_reason, failed_by \\ "system") do
    metadata = Map.put(investigation.investigation_metadata || %{}, :error, error_reason)

    changeset(investigation, %{
      status: "failed",
      investigation_metadata: metadata,
      modified_by: failed_by
    })
  end

  @doc """
  Archives an investigation (soft delete).
  """
  def archive_changeset(investigation, archived_by \\ "system") do
    changeset(investigation, %{
      status: "archived",
      archived_at: DateTime.utc_now(),
      modified_by: archived_by
    })
  end

  @doc """
  Soft deletes an investigation.
  """
  def soft_delete_changeset(investigation, deleted_by \\ "system") do
    changeset(investigation, %{
      status: "deleted",
      deleted_at: DateTime.utc_now(),
      modified_by: deleted_by
    })
  end

  @doc """
  Updates investigation version for audit trail.
  """
  def version_changeset(investigation, change_summary, changed_by \\ "system") do
    new_version = (investigation.version || 1) + 1

    # Store version history in metadata
    version_history = get_in(investigation.metadata, ["version_history"]) || []
    version_entry = %{
      version: investigation.version,
      changed_at: DateTime.utc_now(),
      changed_by: changed_by,
      summary: change_summary
    }
    updated_history = [version_entry | version_history]

    metadata =
      (investigation.metadata || %{})
      |> Map.put("version_history", updated_history)

    changeset(investigation, %{
      version: new_version,
      metadata: metadata,
      modified_by: changed_by
    })
  end

  # Private helper functions

  defp maybe_set_completion_time(attrs, progress) when progress >= 100 do
    Map.put(attrs, "completed_at", DateTime.utc_now())
  end

  defp maybe_set_completion_time(attrs, _progress), do: attrs

  defp generate_investigation_id do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
  end
end
