defmodule PrismaticWeb.Schemas.Investigation do
  @moduledoc """
  Ecto schema for OSINT investigations.

  Stores comprehensive investigation data including due diligence, email investigations,
  and other OSINT analysis types with full persistence and audit trail.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @type status :: String.t()
  @type verification_status :: String.t()
  @type investigation_type :: String.t()
  @type priority :: String.t()

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          investigation_id: String.t() | nil,
          target: String.t() | nil,
          type: investigation_type() | nil,
          subject: map() | nil,
          description: String.t() | nil,
          status: status(),
          verification_status: verification_status(),
          progress: integer(),
          priority: priority(),
          operation_profile: String.t() | nil,
          selected_modules: list(String.t()) | nil,
          providers_used: list(String.t()) | nil,
          results: map() | nil,
          findings: map() | nil,
          summary: map() | nil,
          recommendations: map() | nil,
          risk_assessment: map() | nil,
          confidence_score: float() | nil,
          quality_score: integer() | nil,
          company_data: map() | nil,
          financial_analysis: map() | nil,
          market_analysis: map() | nil,
          strategic_recommendation: map() | nil,
          social_profiles: map() | nil,
          breach_records: map() | nil,
          domain_info: map() | nil,
          corporate_links: map() | nil,
          geolocation: map() | nil,
          reputation_score: map() | nil,
          metadata: map() | nil,
          investigation_metadata: map() | nil,
          sources: map() | nil,
          raw_data: map() | nil,
          notes: String.t() | nil,
          tags: list(String.t()) | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_seconds: integer() | nil,
          deadline: DateTime.t() | nil,
          version: integer(),
          created_by: String.t() | nil,
          modified_by: String.t() | nil,
          deleted_at: DateTime.t() | nil,
          archived_at: DateTime.t() | nil,
          analysis_id: String.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigations" do
    # Core investigation fields
    # External UUID for API/UI references
    field(:investigation_id, :string)
    # Investigation target (email, domain, company, etc.)
    field(:target, :string)
    # Investigation type: email, domain, due_diligence, etc.
    field(:type, :string)
    # Subject details (can be string or structured data)
    field(:subject, :map)
    # Investigation description
    field(:description, :string)

    # Status and progress tracking
    # active, completed, failed, archived, deleted
    field(:status, :string, default: "active")
    # pending, verified, failed
    field(:verification_status, :string, default: "pending")
    # 0-100 progress percentage
    field(:progress, :integer, default: 0)
    # low, normal, high, critical
    field(:priority, :string, default: "normal")

    # Investigation configuration
    # comprehensive, quick, targeted, etc.
    field(:operation_profile, :string)
    # List of enabled investigation modules
    field(:selected_modules, {:array, :string})
    # List of providers/sources used
    field(:providers_used, {:array, :string})

    # Results and findings
    # Complete investigation results
    field(:results, :map)
    # Structured findings data
    field(:findings, :map)
    # Investigation summary
    field(:summary, :map)
    # Strategic recommendations
    field(:recommendations, :map)
    # Risk analysis results
    field(:risk_assessment, :map)
    # Overall confidence score (0.0-1.0)
    field(:confidence_score, :float)
    # Investigation quality score (0-100)
    field(:quality_score, :integer)

    # Specific investigation type results
    # Due diligence company intelligence
    field(:company_data, :map)
    # Financial performance data
    field(:financial_analysis, :map)
    # Market position assessment
    field(:market_analysis, :map)
    # Strategic merger recommendations
    field(:strategic_recommendation, :map)

    # Email investigation specific fields
    # Social media profiles found
    field(:social_profiles, :map)
    # Data breach information
    field(:breach_records, :map)
    # Domain analysis results
    field(:domain_info, :map)
    # Corporate connections
    field(:corporate_links, :map)
    # Geographic information
    field(:geolocation, :map)
    # Reputation analysis
    field(:reputation_score, :map)

    # Metadata and tracking
    # Additional metadata
    field(:metadata, :map)
    # Investigation-specific metadata
    field(:investigation_metadata, :map)
    # Data sources and references
    field(:sources, :map)
    # Raw investigation data
    field(:raw_data, :map)
    # Investigation notes
    field(:notes, :string)
    # Classification tags
    field(:tags, {:array, :string})

    # Timing and execution
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)
    field(:duration_seconds, :integer)
    field(:deadline, :utc_datetime)

    # Audit and versioning
    field(:version, :integer, default: 1)
    # User who created the investigation
    field(:created_by, :string)
    # User who last modified
    field(:modified_by, :string)
    # Soft delete timestamp
    field(:deleted_at, :utc_datetime)
    # Archive timestamp
    field(:archived_at, :utc_datetime)

    # Analysis session tracking (for compatibility with existing code)
    # Legacy analysis ID for email investigations
    field(:analysis_id, :string)

    timestamps(type: :utc_datetime)
  end

  @doc false
<<<<<<< HEAD
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
=======
  @spec changeset(term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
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
    |> validate_inclusion(:status, [
      "active",
      "completed",
      "failed",
      "archived",
      "deleted",
      "running",
      "queued",
      "stopped"
    ])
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
<<<<<<< HEAD
  @spec create_changeset(map()) :: Ecto.Changeset.t()
=======
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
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
<<<<<<< HEAD
  @spec update_progress_changeset(t(), integer(), map()) :: Ecto.Changeset.t()
=======
  @spec update_progress_changeset(term(), term(), term()) :: {:ok, term()} | {:error, term()}
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
  def update_progress_changeset(investigation, progress, data \\ %{}) do
    # Ensure all keys are strings for consistency
    string_data =
      Map.new(data, fn
        {k, v} when is_atom(k) -> {to_string(k), v}
        {k, v} when is_binary(k) -> {k, v}
      end)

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
<<<<<<< HEAD
  @spec start_investigation_changeset(t(), String.t()) :: Ecto.Changeset.t()
=======
  @spec start_investigation_changeset(term(), term()) :: {:ok, pid()} | {:error, term()}
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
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
<<<<<<< HEAD
  @spec complete_investigation_changeset(t(), map(), String.t()) :: Ecto.Changeset.t()
=======
  @spec complete_investigation_changeset(term(), term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
  def complete_investigation_changeset(investigation, final_data, completed_by \\ "system") do
    duration =
      if investigation.started_at do
        DateTime.diff(DateTime.utc_now(), investigation.started_at)
      else
        0
      end

    # Ensure all keys are strings for consistency
    string_final_data =
      Map.new(final_data, fn
        {k, v} when is_atom(k) -> {to_string(k), v}
        {k, v} when is_binary(k) -> {k, v}
      end)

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
<<<<<<< HEAD
  @spec fail_investigation_changeset(t(), String.t(), String.t()) :: Ecto.Changeset.t()
=======
  @spec fail_investigation_changeset(term(), term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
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
<<<<<<< HEAD
  @spec archive_changeset(t(), String.t()) :: Ecto.Changeset.t()
=======
  @spec archive_changeset(term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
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
<<<<<<< HEAD
  @spec soft_delete_changeset(t(), String.t()) :: Ecto.Changeset.t()
=======
  @spec soft_delete_changeset(term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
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
<<<<<<< HEAD
  @spec version_changeset(t(), String.t(), String.t()) :: Ecto.Changeset.t()
=======
  @spec version_changeset(term(), term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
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

    metadata = Map.put(investigation.metadata || %{}, "version_history", updated_history)

    changeset(investigation, %{
      version: new_version,
      metadata: metadata,
      modified_by: changed_by
    })
  end

  # Private helper functions

  @spec maybe_set_completion_time(map(), integer()) :: map()
  defp maybe_set_completion_time(attrs, progress) when progress >= 100 do
    Map.put(attrs, "completed_at", DateTime.utc_now())
  end

  defp maybe_set_completion_time(attrs, _progress), do: attrs

  @spec generate_investigation_id() :: String.t()
  defp generate_investigation_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end
end
