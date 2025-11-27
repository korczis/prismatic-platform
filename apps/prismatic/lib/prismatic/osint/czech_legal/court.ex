defmodule Prismatic.OSINT.CzechLegal.Court do
  @moduledoc """
  Ecto schema for Czech courts.

  Represents one of the 106 courts in the Czech justice system, including:
  - 86 District Courts (Okresní soudy)
  - 8 Regional Courts (Krajské soudy)
  - 2 High Courts (Vrchní soudy)
  - 1 Supreme Court (Nejvyšší soud)
  - 1 Constitutional Court (Ústavní soud)

  ## Fields

  ### Official Identification
  - `subjkod` - Official court code (e.g., "KSOS" for Krajský soud v Ostravě)
  - `name` - Official court name in Czech
  - `name_normalized` - Normalized name for search (lowercase, no diacritics)
  - `short_name` - Abbreviated court name

  ### Classification
  - `court_type` - Type: district, regional, high, supreme, constitutional
  - `jurisdiction` - Primary jurisdiction: civil, criminal, commercial, administrative
  - `level` - Hierarchy level: 1 (district) to 5 (constitutional)

  ### Location
  - `city` - City where court is located
  - `region` - Czech region (kraj)
  - `district` - Czech district (okres) for district courts
  - `address` - Full address including GPS coordinates

  ### Contact
  - `phone` - Phone number
  - `email` - Email address
  - `website` - Official website URL
  - `data_box_id` - Czech "datová schránka" (data box) ID

  ### Operations
  - `status` - Court status: active, inactive, merged, closed
  - `opened_date` - When court opened
  - `closed_date` - When court closed (if applicable)
  - `parent_court_id` - Parent court if this court was merged

  ### Data Collection
  - `is_crawlable` - Whether court data can be crawled
  - `last_crawled_at` - Last successful crawl timestamp
  - `crawl_frequency_hours` - How often to crawl (default: 24 hours)
  - `case_count` - Total cases in system
  - `document_count` - Total documents in system

  ### Metadata
  - `metadata` - Flexible JSONB metadata
  - `source_url` - Source URL for court data
  - `api_endpoints` - Available API endpoints for this court

  ## Examples

      # Find court by code
      Repo.get_by(Court, subjkod: "KSOS")

      # Search courts by name
      from(c in Court,
        where: fragment("? @@ websearch_to_tsquery('czech', ?)",
                       c.search_vector, ^search_term))
      |> Repo.all()

      # Get all active courts in region
      from(c in Court,
        where: c.region == "Moravskoslezský kraj" and c.status == "active")
      |> Repo.all()

      # Get court hierarchy
      from(c in Court, order_by: [asc: c.level, asc: c.name])
      |> Repo.all()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          investigation_id: Ecto.UUID.t() | nil,
          subjkod: String.t(),
          name: String.t(),
          name_normalized: String.t(),
          short_name: String.t() | nil,
          court_type: court_type(),
          jurisdiction: String.t(),
          level: integer(),
          city: String.t(),
          region: String.t(),
          district: String.t() | nil,
          address: map(),
          phone: String.t() | nil,
          email: String.t() | nil,
          website: String.t() | nil,
          data_box_id: String.t() | nil,
          status: status(),
          opened_date: Date.t() | nil,
          closed_date: Date.t() | nil,
          parent_court_id: Ecto.UUID.t() | nil,
          is_crawlable: boolean(),
          last_crawled_at: DateTime.t() | nil,
          crawl_frequency_hours: integer(),
          case_count: integer(),
          document_count: integer(),
          metadata: map(),
          source_url: String.t() | nil,
          api_endpoints: list(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type court_type :: :district | :regional | :high | :supreme | :constitutional
  @type status :: :active | :inactive | :merged | :closed

  schema "czech_courts" do
    belongs_to :investigation, Prismatic.OSINT.Investigation

    # Official identification
    field :subjkod, :string
    field :name, :string
    field :name_normalized, :string
    field :short_name, :string

    # Court classification
    field :court_type, Ecto.Enum, values: [:district, :regional, :high, :supreme, :constitutional]

    field :jurisdiction, :string
    field :level, :integer

    # Location
    field :city, :string
    field :region, :string
    field :district, :string
    field :address, :map, default: %{}

    # Contact information
    field :phone, :string
    field :email, :string
    field :website, :string
    field :data_box_id, :string

    # Operational metadata
    field :status, Ecto.Enum, values: [:active, :inactive, :merged, :closed], default: :active
    field :opened_date, :date
    field :closed_date, :date
    field :parent_court_id, :binary_id

    # Data collection metadata
    field :is_crawlable, :boolean, default: true
    field :last_crawled_at, :utc_datetime_usec
    field :crawl_frequency_hours, :integer, default: 24
    field :case_count, :integer, default: 0
    field :document_count, :integer, default: 0

    # Raw data and metadata
    field :metadata, :map, default: %{}
    field :source_url, :string
    field :api_endpoints, {:array, :map}, default: []

    # Relationships
    has_many :cases, Prismatic.OSINT.CzechLegal.CourtCase, foreign_key: :court_id
    has_many :documents, Prismatic.OSINT.CzechLegal.CourtDocument, foreign_key: :court_id
    has_many :crawl_jobs, Prismatic.OSINT.CzechLegal.CrawlJob, foreign_key: :court_id
    has_many :alerts, Prismatic.OSINT.CzechLegal.Alert, foreign_key: :court_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a court.

  ## Required Fields
  - `subjkod` - Official court code
  - `name` - Official court name
  - `court_type` - Type of court
  - `jurisdiction` - Primary jurisdiction
  - `level` - Hierarchy level
  - `city` - City location
  - `region` - Czech region

  ## Examples

      iex> alias Prismatic.OSINT.CzechLegal.Court
      iex> cs = Court.changeset(%Court{}, %{
      ...>   subjkod: "KSOS",
      ...>   name: "Krajský soud v Ostravě",
      ...>   court_type: "regional",
      ...>   jurisdiction: "civil",
      ...>   level: 2,
      ...>   city: "Ostrava",
      ...>   region: "Moravskoslezský kraj"
      ...> })
      iex> cs.valid?
      true
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(court \\ %__MODULE__{}, attrs) do
    court
    |> cast(attrs, [
      :investigation_id,
      :subjkod,
      :name,
      :name_normalized,
      :short_name,
      :court_type,
      :jurisdiction,
      :level,
      :city,
      :region,
      :district,
      :address,
      :phone,
      :email,
      :website,
      :data_box_id,
      :status,
      :opened_date,
      :closed_date,
      :parent_court_id,
      :is_crawlable,
      :last_crawled_at,
      :crawl_frequency_hours,
      :case_count,
      :document_count,
      :metadata,
      :source_url,
      :api_endpoints
    ])
    |> validate_required([
      :subjkod,
      :name,
      :court_type,
      :jurisdiction,
      :level,
      :city,
      :region
    ])
    |> validate_length(:subjkod, min: 2, max: 10)
    |> validate_length(:name, min: 5, max: 255)
    |> validate_inclusion(:level, 1..5)
    |> validate_number(:crawl_frequency_hours, greater_than: 0)
    |> validate_number(:case_count, greater_than_or_equal_to: 0)
    |> validate_number(:document_count, greater_than_or_equal_to: 0)
    |> unique_constraint(:subjkod)
    |> foreign_key_constraint(:investigation_id)
    |> foreign_key_constraint(:parent_court_id)
    |> normalize_name()
    |> validate_closed_date()
  end

  # Normalize court name for search.
  # Converts to lowercase and removes diacritics for fuzzy matching.
  @spec normalize_name(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp normalize_name(changeset) do
    case get_change(changeset, :name) do
      nil ->
        changeset

      name ->
        normalized =
          name
          |> String.downcase()
          |> String.normalize(:nfd)
          |> String.replace(~r/[^\w\s]/u, "")

        put_change(changeset, :name_normalized, normalized)
    end
  end

  # Validate that closed_date is after opened_date if both present.
  @spec validate_closed_date(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_closed_date(changeset) do
    opened = get_field(changeset, :opened_date)
    closed = get_field(changeset, :closed_date)

    case {opened, closed} do
      {%Date{} = o, %Date{} = c} ->
        # Use Date.compare/2 for semantic date comparison
        if Date.compare(o, c) == :gt do
          add_error(changeset, :closed_date, "must be after opened_date")
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  @doc """
  Get all active courts.
  """
  @spec active_courts() :: Ecto.Query.t()
  def active_courts do
    import Ecto.Query

    from c in __MODULE__,
      where: c.status == :active,
      order_by: [asc: c.level, asc: c.name]
  end

  @doc """
  Get courts by region.
  """
  @spec by_region(String.t()) :: Ecto.Query.t()
  def by_region(region) do
    import Ecto.Query

    from c in __MODULE__,
      where: c.region == ^region and c.status == :active,
      order_by: [asc: c.level, asc: c.name]
  end

  @doc """
  Get courts by type.
  """
  @spec by_type(court_type()) :: Ecto.Query.t()
  def by_type(type) do
    import Ecto.Query

    from c in __MODULE__,
      where: c.court_type == ^type and c.status == :active,
      order_by: [asc: c.name]
  end

  @doc """
  Get courts that need crawling.

  Returns courts that:
  - Are crawlable
  - Haven't been crawled yet, or
  - Last crawl was more than `crawl_frequency_hours` ago
  """
  @spec needs_crawling() :: Ecto.Query.t()
  def needs_crawling do
    import Ecto.Query

    from c in __MODULE__,
      where:
        c.is_crawlable == true and
          (is_nil(c.last_crawled_at) or
             fragment(
               "? < NOW() - (? || ' hours')::interval",
               c.last_crawled_at,
               c.crawl_frequency_hours
             )),
      order_by: [asc: c.last_crawled_at]
  end

  @doc """
  Search courts by name (full-text search).
  """
  @spec search(String.t()) :: Ecto.Query.t()
  def search(search_term) do
    import Ecto.Query

    from c in __MODULE__,
      where:
        fragment(
          "to_tsvector('czech', coalesce(?, '') || ' ' || coalesce(?, '') || ' ' || coalesce(?, '')) @@ websearch_to_tsquery('czech', ?)",
          c.name,
          c.city,
          c.region,
          ^search_term
        ),
      order_by: [
        desc:
          fragment(
            "ts_rank(to_tsvector('czech', coalesce(?, '') || ' ' || coalesce(?, '')), websearch_to_tsquery('czech', ?))",
            c.name,
            c.city,
            ^search_term
          )
      ]
  end
end
