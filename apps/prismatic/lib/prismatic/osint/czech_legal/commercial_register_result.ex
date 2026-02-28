defmodule Prismatic.OSINT.CzechLegal.CommercialRegisterResult do
  @moduledoc """
  Ecto schema for Czech Commercial Register (Obchodní rejstřík) results.

  Stores company information retrieved from https://or.justice.cz
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "czech_commercial_register_results" do
    belongs_to :investigation, Prismatic.OSINT.Investigation

    # Company identification
    field :company_name, :string
    field :ico, :string
    field :dic, :string
    field :legal_form, :string
    field :registration_date, :date
    field :registration_number, :string
    field :registration_court, :string

    # Company details
    field :registered_office, :string
    field :business_activities, :string
    field :share_capital, :decimal
    field :share_capital_paid, :decimal

    # Structured data
    field :statutory_body, :map, default: %{}
    field :shareholders, :map, default: %{}

    # Document references
    field :sbirka_listin_url, :string

    # Status
    field :status, :string
    field :liquidator, :map

    # Raw data and metadata
    field :raw_data, :map, default: %{}
    field :source_url, :string
    field :fetched_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating commercial register result.
  """
  @spec changeset(term()) :: term()
  def changeset(result \\ %__MODULE__{}, attrs) do
    result
    |> cast(attrs, [
      :investigation_id,
      :company_name,
      :ico,
      :dic,
      :legal_form,
      :registration_date,
      :registration_number,
      :registration_court,
      :registered_office,
      :business_activities,
      :share_capital,
      :share_capital_paid,
      :statutory_body,
      :shareholders,
      :sbirka_listin_url,
      :status,
      :liquidator,
      :raw_data,
      :source_url,
      :fetched_at
    ])
    |> validate_required([:investigation_id, :company_name])
    |> foreign_key_constraint(:investigation_id)
  end
end
