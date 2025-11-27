defmodule Prismatic.OSINT.CzechLegal.CourtCase do
  @moduledoc """
  Ecto schema for Czech court cases.

  Stores court case information from Czech justice system databases including
  civil, commercial, administrative, and criminal cases.

  ## Case Types

  - `civil` - Civil cases
  - `commercial` - Commercial/business cases
  - `administrative` - Administrative law cases
  - `criminal` - Criminal cases

  ## Fields

  ### Case Identification
  - `case_number` - Official case number (e.g., "12 C 234/2024")
  - `court_name` - Name of the court
  - `court_id` - Reference to Court entity
  - `file_reference` - File reference number
  - `senate` - Senate/chamber number
  - `case_hash` - SHA-256 hash for deduplication (auto-generated)
  - `ecli` - European Case Law Identifier

  ### Case Classification
  - `case_type` - Type of case (civil, commercial, administrative, criminal)
  - `proceeding_type` - Type of proceeding
  - `legal_area` - Area of law

  ### Dates
  - `filing_date` - When case was filed
  - `first_hearing_date` - First hearing date
  - `last_hearing_date` - Most recent hearing
  - `decision_date` - Final decision date

  ### Parties
  - `plaintiff` - Plaintiff/claimant name
  - `defendant` - Defendant name
  - `parties` - List of all parties involved

  ### Subject Matter
  - `subject` - Subject of the case
  - `claim_amount` - Amount claimed (if applicable)
  - `currency` - Currency (default: CZK)

  ### Status and Outcome
  - `status` - Current case status
  - `outcome` - Final outcome
  - `decision_summary` - Summary of decision

  ### Appeals
  - `appeal_filed` - Whether appeal was filed
  - `appeal_court` - Appeal court name
  - `appeal_outcome` - Appeal outcome

  ### Judgments
  - `judgments` - List of judgments

  ### Related Cases
  - `related_cases` - Related case numbers

  ### Privacy and Security
  - `is_public` - Whether case is public
  - `redaction_level` - Level of redaction applied

  ### Statistics
  - `hearing_count` - Number of hearings
  - `document_count` - Number of associated documents
  - `entity_count` - Number of entities mentioned

  ### Metadata
  - `tags` - Custom tags for categorization
  - `priority` - Priority level (0 = normal)
  - `notes` - Additional notes
  - `raw_data` - Raw data from source
  - `source_url` - Source URL
  - `fetched_at` - When data was fetched

  ## Examples

      # Create new court case
      %CourtCase{}
      |> CourtCase.changeset(%{
        investigation_id: investigation.id,
        court_id: court.id,
        case_number: "12 C 234/2024",
        court_name: "Krajský soud v Ostravě",
        case_type: "civil",
        plaintiff: "John Doe",
        defendant: "Jane Smith"
      })
      |> Repo.insert()

      # Query cases by court
      CourtCase.for_court(court_id)
      |> Repo.all()

      # Search cases
      CourtCase.search("John Doe")
      |> Repo.all()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          investigation_id: Ecto.UUID.t(),
          court_id: Ecto.UUID.t() | nil,
          case_number: String.t(),
          court_name: String.t(),
          file_reference: String.t() | nil,
          senate: String.t() | nil,
          case_hash: String.t() | nil,
          ecli: String.t() | nil,
          case_type: String.t(),
          proceeding_type: String.t() | nil,
          legal_area: String.t() | nil,
          filing_date: Date.t() | nil,
          first_hearing_date: Date.t() | nil,
          last_hearing_date: Date.t() | nil,
          decision_date: Date.t() | nil,
          plaintiff: String.t() | nil,
          defendant: String.t() | nil,
          parties: list(map()),
          subject: String.t() | nil,
          claim_amount: Decimal.t() | nil,
          currency: String.t(),
          status: String.t() | nil,
          outcome: String.t() | nil,
          decision_summary: String.t() | nil,
          appeal_filed: boolean(),
          appeal_court: String.t() | nil,
          appeal_outcome: String.t() | nil,
          judgments: list(map()),
          related_cases: list(String.t()),
          is_public: boolean(),
          redaction_level: String.t(),
          hearing_count: integer(),
          document_count: integer(),
          entity_count: integer(),
          tags: map(),
          priority: integer(),
          notes: String.t() | nil,
          raw_data: map(),
          source_url: String.t() | nil,
          fetched_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "czech_court_cases" do
    belongs_to :investigation, Prismatic.OSINT.Investigation
    belongs_to :court, Prismatic.OSINT.CzechLegal.Court

    # Case identification
    field :case_number, :string
    field :court_name, :string
    field :file_reference, :string
    field :senate, :string
    field :case_hash, :string
    field :ecli, :string

    # Case classification
    field :case_type, :string
    field :proceeding_type, :string
    field :legal_area, :string

    # Dates
    field :filing_date, :date
    field :first_hearing_date, :date
    field :last_hearing_date, :date
    field :decision_date, :date

    # Parties
    field :plaintiff, :string
    field :defendant, :string
    field :parties, {:array, :map}, default: []

    # Subject matter
    field :subject, :string
    field :claim_amount, :decimal
    field :currency, :string, default: "CZK"

    # Status and outcome
    field :status, :string
    field :outcome, :string
    field :decision_summary, :string

    # Appeals
    field :appeal_filed, :boolean, default: false
    field :appeal_court, :string
    field :appeal_outcome, :string

    # Judgments
    field :judgments, {:array, :map}, default: []

    # Related cases
    field :related_cases, {:array, :string}, default: []

    # Privacy and security
    field :is_public, :boolean, default: true
    field :redaction_level, :string, default: "none"

    # Statistics
    field :hearing_count, :integer, default: 0
    field :document_count, :integer, default: 0
    field :entity_count, :integer, default: 0

    # Metadata
    field :tags, :map, default: %{}
    field :priority, :integer, default: 0
    field :notes, :string

    # Raw data and metadata
    field :raw_data, :map, default: %{}
    field :source_url, :string
    field :fetched_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a court case.

  ## Required Fields
  - `investigation_id` - Parent investigation
  - `case_number` - Official case number
  - `court_name` - Name of court
  - `case_type` - Type of case (civil, commercial, administrative, criminal)

  ## Optional Fields
  - `court_id` - Reference to Court entity
  - All other fields

  ## Examples

      iex> alias Prismatic.OSINT.CzechLegal.CourtCase
      iex> cs = CourtCase.changeset(%CourtCase{}, %{
      ...>   investigation_id: "123e4567-e89b-12d3-a456-426614174000",
      ...>   case_number: "12 C 234/2024",
      ...>   court_name: "Krajský soud v Ostravě",
      ...>   case_type: "civil"
      ...> })
      iex> cs.valid?
      true
  """
  @spec changeset(term()) :: term()
  def changeset(court_case \\ %__MODULE__{}, attrs) do
    court_case
    |> cast(attrs, [
      :investigation_id,
      :court_id,
      :case_number,
      :court_name,
      :file_reference,
      :senate,
      :case_hash,
      :ecli,
      :case_type,
      :proceeding_type,
      :legal_area,
      :filing_date,
      :first_hearing_date,
      :last_hearing_date,
      :decision_date,
      :plaintiff,
      :defendant,
      :parties,
      :subject,
      :claim_amount,
      :currency,
      :status,
      :outcome,
      :decision_summary,
      :appeal_filed,
      :appeal_court,
      :appeal_outcome,
      :judgments,
      :related_cases,
      :is_public,
      :redaction_level,
      :hearing_count,
      :document_count,
      :entity_count,
      :tags,
      :priority,
      :notes,
      :raw_data,
      :source_url,
      :fetched_at
    ])
    |> validate_required([:investigation_id, :case_number, :court_name, :case_type])
    |> validate_inclusion(:case_type, ["civil", "commercial", "administrative", "criminal"])
    |> validate_length(:case_hash, is: 64)
    |> validate_length(:ecli, max: 100)
    |> validate_number(:hearing_count, greater_than_or_equal_to: 0)
    |> validate_number(:document_count, greater_than_or_equal_to: 0)
    |> validate_number(:entity_count, greater_than_or_equal_to: 0)
    |> validate_number(:priority, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:investigation_id)
    |> foreign_key_constraint(:court_id)
    |> unique_constraint(:case_hash)
  end

  @doc """
  Get cases for a specific court.
  """
  @spec for_court(Ecto.UUID.t()) :: Ecto.Query.t()
  def for_court(court_id) do
    import Ecto.Query

    from c in __MODULE__,
      where: c.court_id == ^court_id,
      order_by: [desc: c.filing_date]
  end

  @doc """
  Get cases for an investigation.
  """
  @spec for_investigation(Ecto.UUID.t()) :: Ecto.Query.t()
  def for_investigation(investigation_id) do
    import Ecto.Query

    from c in __MODULE__,
      where: c.investigation_id == ^investigation_id,
      order_by: [desc: c.priority, desc: c.filing_date]
  end

  @doc """
  Search cases by full-text.
  """
  @spec search(String.t()) :: Ecto.Query.t()
  def search(search_term) do
    import Ecto.Query

    from c in __MODULE__,
      where:
        fragment(
          "to_tsvector('simple', coalesce(?, '') || ' ' || coalesce(?, '') || ' ' || coalesce(?, '') || ' ' || coalesce(?, '')) @@ websearch_to_tsquery('simple', ?)",
          c.case_number,
          c.plaintiff,
          c.defendant,
          c.subject,
          ^search_term
        ),
      order_by: [
        desc:
          fragment(
            "ts_rank(to_tsvector('simple', coalesce(?, '') || ' ' || coalesce(?, '')), websearch_to_tsquery('simple', ?))",
            c.plaintiff,
            c.defendant,
            ^search_term
          )
      ]
  end

  @doc """
  Get high priority cases.
  """
  @spec high_priority() :: Ecto.Query.t()
  def high_priority do
    import Ecto.Query

    from c in __MODULE__,
      where: c.priority > 0,
      order_by: [desc: c.priority, desc: c.filing_date]
  end

  @doc """
  Get public cases.
  """
  @spec public_cases() :: Ecto.Query.t()
  def public_cases do
    import Ecto.Query

    from c in __MODULE__,
      where: c.is_public == true,
      order_by: [desc: c.filing_date]
  end
end
