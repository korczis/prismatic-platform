defmodule Prismatic.VisitorIntelligence.Schemas.IpEnrichment do
  @moduledoc """
  Schema for storing IP enrichment data from various providers.

  Stores geolocation, organization, and other metadata about IP addresses.
  Used by enrichment providers to cache and persist enrichment results.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer() | nil,
          ip_address: String.t(),
          city: String.t() | nil,
          region: String.t() | nil,
          country: String.t() | nil,
          country_name: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          org: String.t() | nil,
          asn: String.t() | nil,
          postal: String.t() | nil,
          timezone: String.t() | nil,
          hostname: String.t() | nil,
          bogon: boolean(),
          provider: String.t(),
          raw_response: map(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "ip_enrichments" do
    field :ip_address, :string
    field :city, :string
    field :region, :string
    field :country, :string
    field :country_name, :string
    field :latitude, :float
    field :longitude, :float
    field :org, :string
    field :asn, :string
    field :postal, :string
    field :timezone, :string
    field :hostname, :string
    field :bogon, :boolean, default: false
    field :provider, :string
    field :raw_response, :map

    timestamps()
  end

  @required_fields [:ip_address, :provider]
  @optional_fields [
    :city,
    :region,
    :country,
    :country_name,
    :latitude,
    :longitude,
    :org,
    :asn,
    :postal,
    :timezone,
    :hostname,
    :bogon,
    :raw_response
  ]

  @doc """
  Creates a changeset for IP enrichment data.
  """
  def changeset(enrichment, attrs) do
    enrichment
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_ip_address()
    |> validate_coordinates()
    |> unique_constraint(:ip_address, name: :ip_enrichments_ip_address_index)
  end

  defp validate_ip_address(changeset) do
    validate_change(changeset, :ip_address, fn :ip_address, ip ->
      case :inet.parse_address(String.to_charlist(ip)) do
        {:ok, _} -> []
        {:error, _} -> [ip_address: "must be a valid IP address"]
      end
    end)
  end

  defp validate_coordinates(changeset) do
    changeset
    |> validate_number(:latitude, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:longitude, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
  end
end
