defmodule Prismatic.OSINT.PersonPropertyOwnership do
  @moduledoc """
  Ecto schema for property ownership records from Czech cadastral office (ČÚZK).
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_property_ownership" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :cadastral_unit, :string
    field :parcel_number, :string
    field :building_number, :string
    field :property_type, :string
    field :address, :string
    field :city, :string
    field :postal_code, :string
    field :ownership_type, :string
    field :ownership_share, :string
    field :acquisition_date, :date
    field :acquisition_method, :string
    field :purchase_price, :decimal
    field :current_valuation, :decimal
    field :valuation_date, :date
    field :property_size_m2, :decimal
    field :encumbrances, {:array, :string}, default: []
    field :legal_restrictions, {:array, :string}, default: []
    field :source_type, :string, default: "cuzk"
    field :source_url, :string
    field :source_document_id, :binary_id
    field :last_verified, :date

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(property, attrs) do
    property
    |> cast(attrs, [
      :person_id,
      :cadastral_unit,
      :parcel_number,
      :building_number,
      :property_type,
      :address,
      :city,
      :postal_code,
      :ownership_type,
      :ownership_share,
      :acquisition_date,
      :acquisition_method,
      :purchase_price,
      :current_valuation,
      :valuation_date,
      :property_size_m2,
      :encumbrances,
      :legal_restrictions,
      :source_type,
      :source_url,
      :source_document_id,
      :last_verified
    ])
    |> validate_required([
      :person_id,
      :cadastral_unit,
      :parcel_number,
      :property_type,
      :ownership_type
    ])
    |> foreign_key_constraint(:person_id)
  end
end
