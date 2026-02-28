defmodule PerimeterStandalone.Discovery do
  @moduledoc """
  Ecto schema for perimeter discovery records.

  Stores asset discovery results with complete network analysis data.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "perimeter_discoveries" do
    field :discovery_id, :string
    field :domain, :string
    field :status, :string, default: "pending"
    field :error_message, :string
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :dns_analysis, :map, default: %{}
    field :tls_analysis, :map, default: %{}
    field :http_analysis, :map, default: %{}
    # Phase 5 Enhanced Discovery Fields
    field :certificate_transparency, :map, default: %{}
    field :rdap_analysis, :map, default: %{}
    field :asn_analysis, :map, default: %{}
    field :geoip_analysis, :map, default: %{}
    field :reverse_dns_analysis, :map, default: %{}

    has_many :assets, PerimeterStandalone.Asset,
      foreign_key: :discovery_id,
      references: :id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating a discovery record.
  """
  def changeset(discovery, attrs) do
    discovery
    |> cast(attrs, [
      :discovery_id,
      :domain,
      :status,
      :error_message,
      :started_at,
      :completed_at,
      :dns_analysis,
      :tls_analysis,
      :http_analysis,
      # Phase 5 Enhanced Discovery Fields
      :certificate_transparency,
      :rdap_analysis,
      :asn_analysis,
      :geoip_analysis,
      :reverse_dns_analysis
    ])
    |> validate_required([:discovery_id, :domain, :status])
    |> validate_inclusion(:status, ["pending", "running", "completed", "failed"])
    |> unique_constraint(:discovery_id)
  end
end