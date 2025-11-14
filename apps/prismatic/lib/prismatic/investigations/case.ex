defmodule Prismatic.Investigations.Case do
  @moduledoc """
  Case schema for Epistemic OSINT Report investigations.

  A Case represents a specific investigation target with a unique identifier
  (IČO, email, URL, etc.) and tracks the lifecycle of epistemic runs performed
  on that target.

  ## Fields

  - `id` - UUID primary key
  - `identifier` - The target identifier (email, IČO, URL, etc.)
  - `identifier_type` - Type of identifier (:email, :ico, :url, :person, :organization, :phone, :domain, :ip)
  - `status` - Current case status (:initialized, :running, :completed, :failed)
  - `priority` - Case priority (:low, :normal, :high, :critical)
  - `title` - Optional human-readable title
  - `description` - Optional case description
  - `metadata` - Additional metadata as JSON
  - `tags` - Array of tags for categorization (e.g., ["osint", "email-investigation"])
  - `assigned_to` - Optional assignee identifier
  - `inserted_at` - Case creation timestamp
  - `updated_at` - Last update timestamp

  ## Associations

  - `has_many :epistemic_runs` - All epistemic runs performed for this case
  - `has_many :epistemic_reports` - All reports generated for this case

  ## Examples

      # Create email case with tags
      %Case{}
      |> Case.changeset(%{
        identifier: "john@example.com",
        identifier_type: :email,
        title: "Email Investigation - John Doe",
        tags: ["osint", "email"],
        priority: :high
      })
      |> Repo.insert()

      # Create IČO case with assignment
      %Case{}
      |> Case.changeset(%{
        identifier: "12345678",
        identifier_type: :ico,
        title: "Company Investigation",
        tags: ["czech", "business"],
        assigned_to: "analyst-1"
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type identifier_type :: :email | :ico | :url | :person | :organization | :phone | :domain | :ip
  @type status :: :initialized | :running | :completed | :failed
  @type priority :: :low | :normal | :high | :critical

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          identifier: String.t(),
          identifier_type: identifier_type(),
          status: status(),
          priority: priority(),
          title: String.t() | nil,
          description: String.t() | nil,
          metadata: map(),
          tags: [String.t()],
          assigned_to: String.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigation_cases" do
    field :identifier, :string

    field :identifier_type, Ecto.Enum,
      values: [:email, :ico, :url, :person, :organization, :phone, :domain, :ip]

    field :status, Ecto.Enum,
      values: [:initialized, :running, :completed, :failed],
      default: :initialized

    field :priority, Ecto.Enum,
      values: [:low, :normal, :high, :critical],
      default: :normal

    field :title, :string
    field :description, :string
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []
    field :assigned_to, :string

    # Associations
    has_many :epistemic_runs, Prismatic.Investigations.EpistemicRun, foreign_key: :case_id
    has_many :epistemic_reports, Prismatic.Investigations.EpistemicReport, foreign_key: :case_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for a Case.

  ## Validations

  - `identifier` - required, 1-255 characters
  - `identifier_type` - required
  - `title` - optional, max 255 characters
  - `description` - optional, max 2000 characters
  - `status` - optional, defaults to :initialized
  - `priority` - optional, defaults to :normal
  - `tags` - optional, array of strings
  - `assigned_to` - optional, string identifier

  ## Examples

      iex> Case.changeset(%Case{}, %{identifier: "test@example.com", identifier_type: :email})
      %Ecto.Changeset{valid?: true}

      iex> Case.changeset(%Case{}, %{identifier: "", tags: ["osint"]})
      %Ecto.Changeset{valid?: false}
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(case_struct, attrs) do
    case_struct
    |> cast(attrs, [
      :identifier,
      :identifier_type,
      :status,
      :priority,
      :title,
      :description,
      :metadata,
      :tags,
      :assigned_to
    ])
    |> validate_required([:identifier, :identifier_type])
    |> validate_length(:identifier, min: 1, max: 255)
    |> validate_length(:title, max: 255)
    |> validate_length(:description, max: 2000)
    |> validate_identifier_format()
    |> unique_constraint([:identifier, :identifier_type],
      name: :investigation_cases_identifier_type_index
    )
  end

  @doc """
  Update case status.

  ## Examples

      iex> Case.update_status(case, :running)
      %Ecto.Changeset{valid?: true}
  """
  @spec update_status(t(), status()) :: Ecto.Changeset.t()
  def update_status(case_struct, status) do
    case_struct
    |> change(status: status, updated_at: DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Add metadata to case.

  ## Examples

      iex> Case.add_metadata(case, %{source: "manual", priority_reason: "urgent"})
      %Ecto.Changeset{valid?: true}
  """
  @spec add_metadata(t(), map()) :: Ecto.Changeset.t()
  def add_metadata(case_struct, new_metadata) do
    updated_metadata = Map.merge(case_struct.metadata || %{}, new_metadata)

    case_struct
    |> change(
      metadata: updated_metadata,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    )
  end

  # Private Functions

  @spec validate_identifier_format(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_identifier_format(changeset) do
    case get_field(changeset, :identifier_type) do
      :email -> validate_email_format(changeset)
      :ico -> validate_ico_format(changeset)
      :url -> validate_url_format(changeset)
      :phone -> validate_phone_format(changeset)
      :ip -> validate_ip_format(changeset)
      :domain -> validate_domain_format(changeset)
      _ -> changeset
    end
  end

  defp validate_email_format(changeset) do
    validate_format(changeset, :identifier, ~r/^[^\s]+@[^\s]+\.[^\s]+$/,
      message: "must be a valid email address"
    )
  end

  defp validate_ico_format(changeset) do
    validate_format(changeset, :identifier, ~r/^\d{8}$/, message: "must be 8 digits")
  end

  defp validate_url_format(changeset) do
    validate_format(changeset, :identifier, ~r/^https?:\/\/.+/,
      message: "must be a valid URL starting with http:// or https://"
    )
  end

  defp validate_phone_format(changeset) do
    validate_format(changeset, :identifier, ~r/^\+?[\d\s\-\(\)]+$/,
      message: "must be a valid phone number"
    )
  end

  defp validate_ip_format(changeset) do
    # Simple IPv4/IPv6 validation
    validate_format(changeset, :identifier, ~r/^[\d\.:a-fA-F]+$/,
      message: "must be a valid IP address"
    )
  end

  defp validate_domain_format(changeset) do
    validate_format(changeset, :identifier, ~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]+[a-zA-Z0-9]$/,
      message: "must be a valid domain name"
    )
  end
end
