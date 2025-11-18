defmodule Prismatic.OSINT.PersonBusinessConnection do
  @moduledoc """
  Ecto schema for person-to-business connections in Czech OSINT investigations.

  Tracks all business relationships including ownership, directorship,
  and other corporate roles for investigated persons.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_business_connections" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    # Company Information
    field :company_ico, :string
    field :company_name, :string
    field :company_dic, :string

    # Role & Position
    field :position_type, :string
    field :position_title, :string
    field :ownership_percentage, :decimal

    # Dates
    field :start_date, :date
    field :end_date, :date
    field :is_current, :boolean, default: true

    # Financial Data
    field :declared_income, :decimal
    field :share_value, :decimal
    field :currency, :string, default: "CZK"

    # Source & Evidence
    field :source_type, :string
    field :source_url, :string
    field :source_document_id, :binary_id

    # Verification
    field :verified, :boolean, default: false
    field :verification_date, :utc_datetime

    # Metadata
    field :notes, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @position_types ~w(owner director statutory_representative shareholder board_member employee advisor consultant)

  @spec changeset(term(), term()) :: term()
  def changeset(connection, attrs) do
    connection
    |> cast(attrs, [
      :person_id,
      :company_ico,
      :company_name,
      :company_dic,
      :position_type,
      :position_title,
      :ownership_percentage,
      :start_date,
      :end_date,
      :is_current,
      :declared_income,
      :share_value,
      :currency,
      :source_type,
      :source_url,
      :source_document_id,
      :verified,
      :verification_date,
      :notes,
      :metadata
    ])
    |> validate_required([:person_id, :company_ico, :company_name, :position_type, :source_type])
    |> validate_inclusion(:position_type, @position_types)
    |> validate_number(:ownership_percentage,
      greater_than_or_equal_to: Decimal.new("0"),
      less_than_or_equal_to: Decimal.new("100")
    )
    |> foreign_key_constraint(:person_id)
  end
end
