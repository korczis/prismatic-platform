defmodule Prismatic.OSINT.PersonProfile do
  @moduledoc """
  Ecto schema for person profiles in Czech OSINT investigations.

  Represents comprehensive biographical and investigation data for persons of interest,
  particularly focused on Czech political figures and public persons.

  ## Example: Tomio Okamura Investigation

      iex> {:ok, profile} = PersonProfile.create(%{
      ...>   full_name: "Tomio Okamura",
      ...>   political_party: "SPD",
      ...>   political_position: "Party Chairman",
      ...>   parliamentary_status: "Member of Parliament"
      ...> })
      iex> profile.full_name
      "Tomio Okamura"
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          full_name: String.t(),
          first_name: String.t() | nil,
          last_name: String.t() | nil,
          birth_name: String.t() | nil,
          date_of_birth: Date.t() | nil,
          birth_place: String.t() | nil,
          nationality: [String.t()],
          rodne_cislo: String.t() | nil,
          passport_number: String.t() | nil,
          id_card_number: String.t() | nil,
          political_party: String.t() | nil,
          political_position: String.t() | nil,
          parliamentary_status: String.t() | nil,
          elected_date: Date.t() | nil,
          residential_address: map() | nil,
          mailing_address: map() | nil,
          email_addresses: [String.t()],
          phone_numbers: [String.t()],
          occupation: String.t() | nil,
          employer: String.t() | nil,
          education: [map()],
          bio_summary: String.t() | nil,
          public_profile_url: String.t() | nil,
          social_media_links: map() | nil,
          investigation_status: String.t(),
          risk_score: integer(),
          confidence_score: integer(),
          created_by: Ecto.UUID.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "person_profiles" do
    # Core Identity
    field :full_name, :string
    field :first_name, :string
    field :last_name, :string
    field :birth_name, :string
    field :date_of_birth, :date
    field :birth_place, :string
    field :nationality, {:array, :string}, default: []

    # Czech Identification
    field :rodne_cislo, :string
    field :passport_number, :string
    field :id_card_number, :string

    # Political
    field :political_party, :string
    field :political_position, :string
    field :parliamentary_status, :string
    field :elected_date, :date

    # Contact
    field :residential_address, :map
    field :mailing_address, :map
    field :email_addresses, {:array, :string}, default: []
    field :phone_numbers, {:array, :string}, default: []

    # Professional
    field :occupation, :string
    field :employer, :string
    field :education, {:array, :map}, default: []

    # Public
    field :bio_summary, :string
    field :public_profile_url, :string
    field :social_media_links, :map

    # Investigation
    field :investigation_status, :string, default: "active"
    field :risk_score, :integer, default: 0
    field :confidence_score, :integer, default: 0

    # Audit
    field :created_by, :binary_id

    # Associations
    # TODO(PLAT-1183): Add person_profile_id to PersonBusinessConnection schema and migration [priority:medium, misc]
    #     has_many :business_connections, Prismatic.OSINT.PersonBusinessConnection, foreign_key: :person_profile_id
    # TODO(PLAT-1184): Add person_profile_id to PersonPropertyOwnership schema and migration [priority:medium, misc]
    #     has_many :property_ownerships, Prismatic.OSINT.PersonPropertyOwnership, foreign_key: :person_profile_id
    # TODO(PLAT-1185): Add person_profile_id to PersonCourtInvolvement schema and migration [priority:medium, misc]
    #     has_many :court_involvements, Prismatic.OSINT.PersonCourtInvolvement, foreign_key: :person_profile_id
    # TODO(PLAT-1186): Add person_profile_id to PersonMediaMention schema and migration [priority:medium, misc]
    #     has_many :media_mentions, Prismatic.OSINT.PersonMediaMention, foreign_key: :person_profile_id
    # TODO(PLAT-1187): Add person_profile_id to PersonPoliticalActivity schema and migration [priority:medium, misc]
    #     has_many :political_activities, Prismatic.OSINT.PersonPoliticalActivity, foreign_key: :person_profile_id
    # TODO(PLAT-1188): Add person_profile_id to PersonFinancialDeclaration schema and migration [priority:medium, misc]
    #     has_many :financial_declarations, Prismatic.OSINT.PersonFinancialDeclaration, foreign_key: :person_profile_id
    # TODO(PLAT-1189): Add person_profile_id to PersonTimelineEvent schema and migration [priority:medium, misc]
    #     has_many :timeline_events, Prismatic.OSINT.PersonTimelineEvent, foreign_key: :person_profile_id
    # TODO(PLAT-1190): Add person_profile_id to PersonInvestigationEvidence schema and migration [priority:medium, misc]
    #     has_many :evidence, Prismatic.OSINT.PersonInvestigationEvidence, foreign_key: :person_profile_id
    # TODO(PLAT-1191): Add person_profile_id to PersonMonitoringAlert schema and migration [priority:medium, observability]
    #     has_many :alerts, Prismatic.OSINT.PersonMonitoringAlert, foreign_key: :person_profile_id

    many_to_many :related_persons, __MODULE__,
      join_through: Prismatic.OSINT.PersonRelationship,
      join_keys: [person_a_id: :id, person_b_id: :id]

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for creating or updating a person profile.

  ## Required fields
  - `:full_name` - Full name of the person

  ## Optional fields
  - All other fields are optional but recommended for comprehensive profiles

  ## Examples

      iex> changeset(%PersonProfile{}, %{
      ...>   full_name: "Tomio Okamura",
      ...>   political_party: "SPD"
      ...> })
  """
  def changeset(profile, attrs) do
    profile
    |> cast(attrs, [
      :full_name,
      :first_name,
      :last_name,
      :birth_name,
      :date_of_birth,
      :birth_place,
      :nationality,
      :rodne_cislo,
      :passport_number,
      :id_card_number,
      :political_party,
      :political_position,
      :parliamentary_status,
      :elected_date,
      :residential_address,
      :mailing_address,
      :email_addresses,
      :phone_numbers,
      :occupation,
      :employer,
      :education,
      :bio_summary,
      :public_profile_url,
      :social_media_links,
      :investigation_status,
      :risk_score,
      :confidence_score,
      :created_by
    ])
    |> validate_required([:full_name])
    |> validate_length(:full_name, min: 2, max: 200)
    |> validate_number(:risk_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:confidence_score,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_inclusion(:investigation_status, ~w(active inactive archived))
    |> unique_constraint(:full_name)
    |> maybe_parse_name()
  end

  @doc """
  Parse a person's name into components.

  Handles Czech naming conventions and political party affiliations.

  ## Examples

      iex> parse_name("Tomio Okamura - SPD")
      %{full_name: "Tomio Okamura", political_party: "SPD"}

      iex> parse_name("Andrej Babiš (ANO)")
      %{full_name: "Andrej Babiš", political_party: "ANO"}
  """
  def parse_name(name_string) when is_binary(name_string) do
    # Handle format: "Name - PARTY" or "Name (PARTY)"
    cond do
      String.contains?(name_string, " - ") ->
        [name, party] = String.split(name_string, " - ", parts: 2)
        %{full_name: String.trim(name), political_party: String.trim(party)}

      String.contains?(name_string, "(") and String.contains?(name_string, ")") ->
        [name, party_with_paren] = String.split(name_string, "(", parts: 2)
        party = String.trim_trailing(party_with_paren, ")")
        %{full_name: String.trim(name), political_party: String.trim(party)}

      true ->
        %{full_name: String.trim(name_string)}
    end
  end

  defp maybe_parse_name(changeset) do
    case get_change(changeset, :full_name) do
      nil ->
        changeset

      full_name ->
        parsed = parse_name(full_name)

        changeset
        |> put_change(:full_name, parsed.full_name)
        |> maybe_put_change(:political_party, Map.get(parsed, :political_party))
    end
  end

  defp maybe_put_change(changeset, _field, nil), do: changeset

  defp maybe_put_change(changeset, field, value) do
    if get_field(changeset, field) == nil do
      put_change(changeset, field, value)
    else
      changeset
    end
  end

  @doc """
  Calculate risk score based on investigation findings.

  Factors considered:
  - Number of court cases
  - Financial irregularities
  - Media sentiment
  - Political controversies
  """
  def calculate_risk_score(profile) do
    # This would be implemented with actual scoring logic
    # For now, return the current score
    profile.risk_score
  end

  @doc """
  Generate a summary string for the person profile.
  """
  def summary(%__MODULE__{} = profile) do
    parts = [
      profile.full_name,
      if(profile.political_party, do: "(#{profile.political_party})", else: nil),
      if(profile.political_position, do: "- #{profile.political_position}", else: nil)
    ]

    parts
    |> Enum.filter(&(&1 != nil))
    |> Enum.join(" ")
  end
end
