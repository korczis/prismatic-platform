defmodule PrismaticVisitorIntelligence.Schemas.ComplianceConsent do
  @moduledoc """
  Ecto schema for GDPR/compliance consent tracking.

  Tracks consent status for visitor data processing, including:
  - Cookie consent
  - Analytics tracking consent
  - Marketing/personalization consent
  - Data retention preferences

  ## Consent Types

  - `:essential` - Essential cookies (always allowed)
  - `:analytics` - Analytics and performance
  - `:marketing` - Marketing and advertising
  - `:personalization` - Personalization features
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          visitor_fingerprint: String.t(),
          ip_address: String.t(),
          consent_analytics: boolean(),
          consent_marketing: boolean(),
          consent_personalization: boolean(),
          consent_essential: boolean(),
          consent_version: String.t(),
          consent_timestamp: DateTime.t(),
          consent_source: atom(),
          consent_string: String.t() | nil,
          geo_region: String.t() | nil,
          applies_gdpr: boolean(),
          applies_ccpa: boolean(),
          do_not_track: boolean(),
          global_privacy_control: boolean(),
          retention_days: non_neg_integer(),
          deletion_requested_at: DateTime.t() | nil,
          deletion_completed_at: DateTime.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @consent_sources [:banner, :api, :import, :default, :preference_center]

  schema "visitor_compliance_consents" do
    field :visitor_fingerprint, :string
    field :ip_address, :string
    field :consent_analytics, :boolean, default: false
    field :consent_marketing, :boolean, default: false
    field :consent_personalization, :boolean, default: false
    field :consent_essential, :boolean, default: true
    field :consent_version, :string, default: "1.0"
    field :consent_timestamp, :utc_datetime
    field :consent_source, Ecto.Enum, values: @consent_sources, default: :banner
    field :consent_string, :string
    field :geo_region, :string
    field :applies_gdpr, :boolean, default: false
    field :applies_ccpa, :boolean, default: false
    field :do_not_track, :boolean, default: false
    field :global_privacy_control, :boolean, default: false
    field :retention_days, :integer, default: 365
    field :deletion_requested_at, :utc_datetime
    field :deletion_completed_at, :utc_datetime
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @required_fields [:visitor_fingerprint, :ip_address, :consent_timestamp]
  @optional_fields [
    :consent_analytics,
    :consent_marketing,
    :consent_personalization,
    :consent_essential,
    :consent_version,
    :consent_source,
    :consent_string,
    :geo_region,
    :applies_gdpr,
    :applies_ccpa,
    :do_not_track,
    :global_privacy_control,
    :retention_days,
    :deletion_requested_at,
    :deletion_completed_at,
    :metadata
  ]

  @doc """
  Creates a changeset for a new consent record.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(consent, attrs) do
    consent
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:visitor_fingerprint, min: 10, max: 100)
    |> validate_number(:retention_days, greater_than: 0, less_than_or_equal_to: 3650)
    |> unique_constraint(:visitor_fingerprint, name: :visitor_compliance_consents_fingerprint_index)
    |> determine_applicable_regulations()
  end

  @doc """
  Creates a changeset for updating consent preferences.
  """
  @spec update_consent_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_consent_changeset(consent, attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    consent
    |> cast(Map.put(attrs, :consent_timestamp, now), [
      :consent_analytics,
      :consent_marketing,
      :consent_personalization,
      :consent_timestamp,
      :consent_source,
      :consent_string
    ])
  end

  @doc """
  Creates a changeset for requesting deletion (GDPR right to erasure).
  """
  @spec request_deletion_changeset(t()) :: Ecto.Changeset.t()
  def request_deletion_changeset(consent) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    consent
    |> change(%{
      deletion_requested_at: now,
      consent_analytics: false,
      consent_marketing: false,
      consent_personalization: false
    })
  end

  @doc """
  Creates a changeset for completing deletion.
  """
  @spec complete_deletion_changeset(t()) :: Ecto.Changeset.t()
  def complete_deletion_changeset(consent) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    consent
    |> change(%{deletion_completed_at: now})
  end

  @doc """
  Checks if analytics tracking is allowed.
  """
  @spec analytics_allowed?(t()) :: boolean()
  def analytics_allowed?(%__MODULE__{} = consent) do
    consent.consent_analytics and not consent.do_not_track and not consent.global_privacy_control
  end

  @doc """
  Checks if marketing tracking is allowed.
  """
  @spec marketing_allowed?(t()) :: boolean()
  def marketing_allowed?(%__MODULE__{} = consent) do
    consent.consent_marketing and not consent.do_not_track and not consent.global_privacy_control
  end

  @doc """
  Checks if full enrichment is allowed (requires analytics consent).
  """
  @spec enrichment_allowed?(t()) :: boolean()
  def enrichment_allowed?(%__MODULE__{} = consent) do
    analytics_allowed?(consent)
  end

  @doc """
  Generates a TCF-compatible consent string.
  """
  @spec generate_consent_string(t()) :: String.t()
  def generate_consent_string(%__MODULE__{} = consent) do
    # Simplified consent string format
    flags = [
      if(consent.consent_essential, do: "1", else: "0"),
      if(consent.consent_analytics, do: "1", else: "0"),
      if(consent.consent_marketing, do: "1", else: "0"),
      if(consent.consent_personalization, do: "1", else: "0")
    ]

    "PRISMATIC:v#{consent.consent_version}:#{Enum.join(flags, "")}"
  end

  @doc """
  Parses a consent string back to map.
  """
  @spec parse_consent_string(String.t()) :: {:ok, map()} | {:error, :invalid_format}
  def parse_consent_string("PRISMATIC:v" <> rest) do
    case String.split(rest, ":") do
      [_version, flags] when byte_size(flags) == 4 ->
        [e, a, m, p] = String.graphemes(flags)

        {:ok,
         %{
           consent_essential: e == "1",
           consent_analytics: a == "1",
           consent_marketing: m == "1",
           consent_personalization: p == "1"
         }}

      _ ->
        {:error, :invalid_format}
    end
  end

  def parse_consent_string(_), do: {:error, :invalid_format}

  # Private functions

  defp determine_applicable_regulations(changeset) do
    geo_region = get_field(changeset, :geo_region)

    gdpr_regions = ["EU", "EEA", "GB", "CH"]
    ccpa_regions = ["US-CA"]

    changeset
    |> put_change(:applies_gdpr, geo_region in gdpr_regions or String.starts_with?(geo_region || "", "EU-"))
    |> put_change(:applies_ccpa, geo_region in ccpa_regions)
  end
end
