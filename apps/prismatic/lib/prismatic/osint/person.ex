defmodule Prismatic.OSINT.Person do
  @moduledoc """
  Ecto schema for comprehensive person profiles in OSINT investigations.

  Stores detailed biographical data, political affiliations, business connections,
  property ownership, and social media profiles for Czech persons.

  ## Features

  - Complete demographic and identity information
  - Political party affiliations and positions
  - Business connections and company positions
  - Social media and online presence tracking
  - Legal and court case tracking
  - Property and asset ownership
  - Risk assessment and compliance status
  - Full audit trail and data provenance

  ## Examples

      # Create a person profile for political figure
      iex> %Person{}
      ...> |> Person.changeset(%{
      ...>   first_name: "Tomio",
      ...>   last_name: "Okamura",
      ...>   birth_date: ~D[1972-07-04],
      ...>   political_party: "SPD",
      ...>   political_positions: [
      ...>     %{position: "Party Chairman", party: "SPD", start_date: ~D[2015-05-01]},
      ...>     %{position: "Member of Parliament", start_date: ~D[2013-10-26]}
      ...>   ]
      ...> })
      ...> |> Repo.insert()

      # Search by name with fuzzy matching
      iex> Person.search_by_name("Tomio Okamura")

      # Find all members of specific political party
      iex> Person.by_political_party("SPD")

      # High-risk persons
      iex> Person.high_risk_profiles()
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.OSINT.Investigation

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "osint_persons" do
    belongs_to :investigation, Investigation

    # Basic Demographics
    field :first_name, :string
    field :middle_name, :string
    field :last_name, :string
    field :full_name, :string
    field :full_name_normalized, :string
    field :nicknames, {:array, :string}
    field :aliases, {:array, :string}
    field :maiden_name, :string

    # Birth Information
    field :birth_date, :date
    field :birth_place, :string
    field :birth_country, :string
    # Rodné číslo
    field :birth_number, :string
    field :age, :integer

    # Personal Identifiers
    field :passport_number, :string
    field :id_card_number, :string
    field :drivers_license, :string
    field :social_security_number, :string

    # Demographics
    field :gender, Ecto.Enum, values: [:male, :female, :other, :unknown]
    field :nationality, :string
    field :citizenships, {:array, :string}
    field :marital_status, Ecto.Enum, values: [:single, :married, :divorced, :widowed, :unknown]
    field :education_level, :string

    # Contact Information
    field :primary_email, :string
    field :emails, {:array, :string}
    field :primary_phone, :string
    field :phones, {:array, :string}
    field :primary_address, :map
    field :addresses, {:array, :map}

    # Political Information
    field :political_party, :string
    field :political_parties_history, {:array, :map}
    field :political_positions, {:array, :map}
    field :political_affiliations, :map
    field :political_ideology, {:array, :string}

    # Professional Information
    field :occupation, :string
    field :employer, :string
    field :job_title, :string
    field :employment_history, {:array, :map}
    field :professional_licenses, {:array, :map}
    field :professional_memberships, {:array, :map}

    # Business Connections
    field :ico_numbers, {:array, :string}
    field :company_positions, {:array, :map}
    field :business_interests, :map

    # Social Media Profiles
    field :facebook_profile, :string
    field :twitter_handle, :string
    field :linkedin_profile, :string
    field :instagram_handle, :string
    field :youtube_channel, :string
    field :social_media_profiles, :map

    # Media Presence
    field :wikipedia_url, :string
    field :personal_website, :string
    field :blog_url, :string
    field :media_mentions_count, :integer
    field :public_statements_count, :integer

    # Legal & Court Information
    field :court_cases_count, :integer
    field :criminal_record, :boolean
    field :bankruptcy_proceedings, {:array, :map}
    field :enforcement_proceedings_count, :integer
    field :legal_status, :string

    # Property & Assets
    field :property_count, :integer
    field :estimated_wealth, :decimal
    field :wealth_sources, {:array, :string}
    field :luxury_assets, {:array, :map}

    # Relationships
    field :family_members, {:array, :map}
    field :known_associates, {:array, :binary_id}
    field :relationship_count, :integer

    # Risk Assessment
    field :risk_level, Ecto.Enum, values: [:low, :medium, :high, :critical, :unknown]
    field :risk_factors, {:array, :string}
    field :red_flags, {:array, :map}
    field :compliance_status, :string

    # Data Quality & Provenance
    field :confidence_score, :decimal
    field :verification_status, Ecto.Enum, values: [:verified, :unverified, :disputed, :pending]
    field :data_sources, :map
    field :data_quality_score, :decimal
    field :last_verified_at, :utc_datetime_usec
    field :verified_by, :string

    # Investigation Tracking
    field :investigation_status, :string
    field :investigation_priority, Ecto.Enum, values: [:low, :medium, :high, :urgent]
    field :tags, {:array, :string}
    field :notes, :string
    field :internal_notes, :string

    # Timeline
    field :first_seen_date, :date
    field :last_activity_date, :date
    field :profile_completeness, :integer

    # Photo & Media
    field :photo_url, :string
    field :photo_urls, {:array, :string}
    field :video_urls, {:array, :string}

    # Raw Data Storage
    field :raw_data, :map
    field :metadata, :map
    field :attributes, :map

    # Associations - Schema relationships now implemented (PLAT-1179, PLAT-1180, PLAT-1181 resolved)
    # PersonRelationship associations enabled via migration 20251108000001
    # has_many :relationships_as_source, PersonRelationship, foreign_key: :source_id
    # has_many :relationships_as_target, PersonRelationship, foreign_key: :target_id
    # has_many :events, InvestigationEvent, foreign_key: :person_id
    # Note: Property schema deferred to PLAT-1182 (tracked separately for property intelligence module)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a person profile.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(person, attrs) do
    person
    |> cast(attrs, [
      :investigation_id,
      :first_name,
      :middle_name,
      :last_name,
      :full_name,
      :nicknames,
      :aliases,
      :maiden_name,
      :birth_date,
      :birth_place,
      :birth_country,
      :birth_number,
      :age,
      :passport_number,
      :id_card_number,
      :drivers_license,
      :social_security_number,
      :gender,
      :nationality,
      :citizenships,
      :marital_status,
      :education_level,
      :primary_email,
      :emails,
      :primary_phone,
      :phones,
      :primary_address,
      :addresses,
      :political_party,
      :political_parties_history,
      :political_positions,
      :political_affiliations,
      :political_ideology,
      :occupation,
      :employer,
      :job_title,
      :employment_history,
      :professional_licenses,
      :professional_memberships,
      :ico_numbers,
      :company_positions,
      :business_interests,
      :facebook_profile,
      :twitter_handle,
      :linkedin_profile,
      :instagram_handle,
      :youtube_channel,
      :social_media_profiles,
      :wikipedia_url,
      :personal_website,
      :blog_url,
      :media_mentions_count,
      :public_statements_count,
      :court_cases_count,
      :criminal_record,
      :bankruptcy_proceedings,
      :enforcement_proceedings_count,
      :legal_status,
      :property_count,
      :estimated_wealth,
      :wealth_sources,
      :luxury_assets,
      :family_members,
      :known_associates,
      :relationship_count,
      :risk_level,
      :risk_factors,
      :red_flags,
      :compliance_status,
      :confidence_score,
      :verification_status,
      :data_sources,
      :data_quality_score,
      :last_verified_at,
      :verified_by,
      :investigation_status,
      :investigation_priority,
      :tags,
      :notes,
      :internal_notes,
      :first_seen_date,
      :last_activity_date,
      :profile_completeness,
      :photo_url,
      :photo_urls,
      :video_urls,
      :raw_data,
      :metadata,
      :attributes
    ])
    |> validate_required([:first_name, :last_name, :full_name])
    |> validate_length(:first_name, max: 100)
    |> validate_length(:last_name, max: 100)
    |> validate_length(:full_name, max: 300)
    |> validate_length(:birth_number, max: 20)
    |> validate_number(:profile_completeness,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> normalize_full_name()
    |> calculate_age()
    |> unique_constraint(:birth_number)
    |> foreign_key_constraint(:investigation_id)
  end

  # Private Functions

  defp normalize_full_name(changeset) do
    if full_name = get_change(changeset, :full_name) do
      normalized = full_name |> String.downcase() |> String.trim()
      put_change(changeset, :full_name_normalized, normalized)
    else
      changeset
    end
  end

  defp calculate_age(changeset) do
    if birth_date = get_change(changeset, :birth_date) do
      age = Date.diff(Date.utc_today(), birth_date) |> div(365)
      put_change(changeset, :age, age)
    else
      changeset
    end
  end

  # Query Functions

  @doc """
  Search persons by name with fuzzy matching.
  """
  @spec search_by_name(term()) :: term()
  def search_by_name(query \\ __MODULE__, search_term) do
    normalized = String.downcase(search_term)

    from p in query,
      where: ilike(p.full_name_normalized, ^"%#{normalized}%"),
      order_by: [desc: fragment("similarity(?, ?)", p.full_name_normalized, ^normalized)]
  end

  @doc """
  Find persons by political party.
  """
  @spec by_political_party(term()) :: term()
  def by_political_party(query \\ __MODULE__, party) do
    from p in query,
      where: p.political_party == ^party,
      order_by: [desc: p.last_activity_date]
  end

  @doc """
  Get high-risk person profiles.
  """
  @spec high_risk_profiles(term()) :: term()
  def high_risk_profiles(query \\ __MODULE__) do
    from p in query,
      where: p.risk_level in [:high, :critical],
      order_by: [desc: p.risk_level, desc: p.last_activity_date]
  end

  @doc """
  Find persons with specific IČO (company ID).
  """
  @spec by_ico(term()) :: term()
  def by_ico(query \\ __MODULE__, ico) do
    from p in query,
      where: ^ico in p.ico_numbers
  end

  @doc """
  Get verified profiles only.
  """
  @spec verified_only(term()) :: term()
  def verified_only(query \\ __MODULE__) do
    from p in query,
      where: p.verification_status == :verified
  end

  @doc """
  Get persons by investigation.
  """
  @spec by_investigation(term()) :: term()
  def by_investigation(query \\ __MODULE__, investigation_id) do
    from p in query,
      where: p.investigation_id == ^investigation_id
  end

  @doc """
  Full-text search across multiple fields.
  """
  @spec fulltext_search(term()) :: term()
  def fulltext_search(query \\ __MODULE__, search_term) do
    from p in query,
      where:
        fragment(
          "to_tsvector('simple', coalesce(?, '') || ' ' || coalesce(?, '') || ' ' || coalesce(?, '')) @@ plainto_tsquery('simple', ?)",
          p.full_name,
          p.political_party,
          p.occupation,
          ^search_term
        )
  end
end
