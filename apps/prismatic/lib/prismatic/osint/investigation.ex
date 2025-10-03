defmodule Prismatic.OSINT.Investigation do
  @moduledoc """
  Ecto schema for investigations (cases) in the Prismatic OSINT system.

  An Investigation represents a central entity for all OSINT operations, providing:

  - **Unified case management** across all investigation types
  - **Auto-generated case numbers** (CASE-2025-000001)
  - **Real-time Meilisearch sync** via PostgreSQL triggers
  - **Comprehensive audit trail** via investigation_events
  - **Case correlation** via investigation_relations

  ## Target Types

  - `:email` - Email address investigation
  - `:domain` - Domain/website investigation
  - `:person` - Individual person investigation
  - `:company` - Business/organization investigation
  - `:ip` - IP address investigation
  - `:phone` - Phone number investigation
  - `:address` - Physical address investigation
  - `:social_profile` - Social media profile investigation
  - `:cryptocurrency` - Crypto wallet/transaction investigation
  - `:document` - Document analysis investigation
  - `:other` - Custom investigation type

  ## Status Lifecycle

  created → pending → in_progress → completed (or failed/cancelled)

  ## Example

      # Create new email investigation
      %Investigation{}
      |> Investigation.changeset(%{
        target_type: :email,
        target_value: "korczis@gmail.com",
        priority: :normal,
        operation_profile: :standard
      })
      |> Repo.insert()

      # Auto-generates: case_number = "CASE-2025-000123"
      # Auto-triggers: PostgreSQL NOTIFY → Meilisearch sync
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          case_number: String.t(),
          target_type: atom(),
          target_value: String.t(),
          target_metadata: map(),
          status: atom(),
          priority: atom(),
          classification: atom(),
          operation_profile: atom(),
          operation_depth: String.t() | nil,
          modules: [String.t()],
          results: map(),
          metadata: map(),
          risk_score: integer(),
          confidence_score: integer(),
          search_keywords: [String.t()],
          tags: [String.t()],
          created_by: Ecto.UUID.t() | nil,
          organization_id: Ecto.UUID.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "investigations" do
    field :case_number, :string
    field :target_type, Ecto.Enum,
      values: [
        :email,
        :domain,
        :person,
        :company,
        :ip,
        :phone,
        :address,
        :social_profile,
        :cryptocurrency,
        :document,
        :other
      ]

    field :target_value, :string
    field :target_metadata, :map, default: %{}

    field :status, Ecto.Enum,
      values: [
        :created,
        :pending,
        :in_progress,
        :completed,
        :failed,
        :cancelled,
        :archived
      ],
      default: :created

    field :priority, Ecto.Enum,
      values: [
        :low,
        :normal,
        :high,
        :critical,
        :emergency
      ],
      default: :normal

    field :classification, Ecto.Enum,
      values: [
        :public,
        :internal,
        :confidential,
        :secret,
        :top_secret
      ],
      default: :internal

    field :operation_profile, Ecto.Enum,
      values: [
        :quick,
        :standard,
        :comprehensive,
        :deep,
        :custom
      ],
      default: :standard

    field :operation_depth, :string
    field :modules, {:array, :string}, default: []

    field :results, :map, default: %{}
    field :metadata, :map, default: %{}

    field :risk_score, :integer, default: 0
    field :confidence_score, :integer, default: 0

    field :search_keywords, {:array, :string}, default: []
    field :tags, {:array, :string}, default: []

    field :created_by, :binary_id
    field :organization_id, :binary_id

    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime

    timestamps(type: :utc_datetime)

    # Associations
    has_many :commercial_register_results, Prismatic.OSINT.CzechLegal.CommercialRegisterResult
    has_many :isir_proceedings, Prismatic.OSINT.CzechLegal.ISIRProceeding
    has_many :court_cases, Prismatic.OSINT.CzechLegal.CourtCase
    has_many :enforcement_proceedings, Prismatic.OSINT.CzechLegal.EnforcementProceeding
  end

  @doc """
  Creates a changeset for a new investigation.

  ## Required fields

  - `:target_type` - Type of investigation target
  - `:target_value` - The actual target (email, domain, etc.)

  ## Optional fields

  - `:priority` - Investigation priority (default: :normal)
  - `:classification` - Security classification (default: :internal)
  - `:operation_profile` - Operation depth (default: :standard)
  - `:created_by` - User ID who created the investigation
  - `:organization_id` - Organization owning this investigation

  ## Example

      iex> changeset = Investigation.changeset(%Investigation{}, %{
      ...>   target_type: :email,
      ...>   target_value: "korczis@gmail.com",
      ...>   priority: :high
      ...> })
      iex> changeset.valid?
      true
  """
  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :case_number,
      :target_type,
      :target_value,
      :target_metadata,
      :status,
      :priority,
      :classification,
      :operation_profile,
      :operation_depth,
      :modules,
      :results,
      :metadata,
      :risk_score,
      :confidence_score,
      :search_keywords,
      :tags,
      :created_by,
      :organization_id,
      :started_at,
      :completed_at
    ])
    |> validate_required([:target_type, :target_value])
    |> validate_length(:target_value, min: 1, max: 500)
    |> validate_number(:risk_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:confidence_score,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> unique_constraint(:case_number)
    |> maybe_generate_search_keywords()
  end

  @doc """
  Updates an existing investigation.

  Allows updating status, results, scores, and metadata while preserving
  the original target information.
  """
  def update_changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :status,
      :priority,
      :classification,
      :operation_depth,
      :modules,
      :results,
      :metadata,
      :risk_score,
      :confidence_score,
      :search_keywords,
      :tags,
      :started_at,
      :completed_at
    ])
    |> validate_number(:risk_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:confidence_score,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_status_transition(investigation.status)
  end

  @doc """
  Marks an investigation as started.

  Sets status to :in_progress and records started_at timestamp.
  """
  def start_changeset(investigation) do
    investigation
    |> change(%{
      status: :in_progress,
      started_at: DateTime.utc_now()
    })
  end

  @doc """
  Marks an investigation as completed.

  Sets status to :completed and records completed_at timestamp.
  """
  def complete_changeset(investigation, results \\ %{}) do
    investigation
    |> change(%{
      status: :completed,
      completed_at: DateTime.utc_now(),
      results: results
    })
  end

  @doc """
  Marks an investigation as failed.

  Sets status to :failed and records completed_at timestamp.
  """
  def fail_changeset(investigation, error_info \\ %{}) do
    investigation
    |> change(%{
      status: :failed,
      completed_at: DateTime.utc_now(),
      metadata: Map.put(investigation.metadata, "error", error_info)
    })
  end

  ## Backward Compatibility Functions (for existing code)

  @doc "Backward compatibility: create_changeset/1"
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  @doc "Backward compatibility: status_changeset/2"
  def status_changeset(investigation, attrs) do
    update_changeset(investigation, attrs)
  end

  @doc "Backward compatibility: mark_running/1"
  def mark_running(investigation) do
    start_changeset(investigation)
  end

  @doc "Backward compatibility: mark_completed/1"
  def mark_completed(investigation) do
    complete_changeset(investigation)
  end

  @doc "Backward compatibility: mark_failed/2"
  def mark_failed(investigation, error_message) do
    fail_changeset(investigation, %{error: error_message})
  end

  ## Private Functions

  defp maybe_generate_search_keywords(changeset) do
    case get_change(changeset, :target_value) do
      nil ->
        changeset

      target_value ->
        keywords = extract_keywords(target_value)
        put_change(changeset, :search_keywords, keywords)
    end
  end

  defp extract_keywords(target_value) do
    target_value
    |> String.downcase()
    |> String.split(~r/[@\.\-\_\s]+/, trim: true)
    |> Enum.uniq()
  end

  defp validate_status_transition(changeset, current_status) do
    case get_change(changeset, :status) do
      nil ->
        changeset

      new_status ->
        if valid_transition?(current_status, new_status) do
          changeset
        else
          add_error(
            changeset,
            :status,
            "invalid status transition from #{current_status} to #{new_status}"
          )
        end
    end
  end

  # Status transition rules
  defp valid_transition?(:created, new_status)
       when new_status in [:pending, :in_progress, :cancelled],
       do: true

  defp valid_transition?(:pending, new_status) when new_status in [:in_progress, :cancelled],
    do: true

  defp valid_transition?(:in_progress, new_status)
       when new_status in [:completed, :failed, :cancelled],
       do: true

  defp valid_transition?(:completed, :archived), do: true
  defp valid_transition?(:failed, new_status) when new_status in [:pending, :archived], do: true
  defp valid_transition?(:cancelled, :archived), do: true
  defp valid_transition?(_, _), do: false
end
