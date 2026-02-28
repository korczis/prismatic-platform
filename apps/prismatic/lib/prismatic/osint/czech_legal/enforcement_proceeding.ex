defmodule Prismatic.OSINT.CzechLegal.EnforcementProceeding do
  @moduledoc """
  Ecto schema for Czech enforcement proceedings (exekuce).

  Stores enforcement/execution case information from Czech executor databases.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "czech_enforcement_proceedings" do
    belongs_to :investigation, Prismatic.OSINT.Investigation

    # Proceeding identification
    field :proceeding_number, :string
    field :executor_name, :string
    field :executor_office, :string
    field :executor_contact, :string

    # Parties
    field :creditor_name, :string
    field :creditor_ico, :string
    field :debtor_name, :string
    field :debtor_ico, :string
    field :debtor_address, :string

    # Financial details
    field :principal_amount, :decimal
    field :interest_amount, :decimal
    field :costs_amount, :decimal
    field :total_amount, :decimal
    field :currency, :string, default: "CZK"

    # Proceeding details
    field :enforcement_type, :string
    field :status, :string
    field :date_started, :date
    field :date_concluded, :date

    # Measures
    field :measures_taken, {:array, :map}, default: []
    field :seized_assets, {:array, :map}, default: []
    field :garnishment_rate, :decimal

    # Legal basis
    field :enforcement_title, :string
    field :title_reference, :string
    field :title_date, :date

    # Recovery
    field :amount_recovered, :decimal
    field :recovery_percentage, :decimal
    field :distribution_to_creditor, :decimal

    # Outcomes
    field :outcome, :string
    field :outcome_reason, :string

    # Related proceedings
    field :related_proceedings, {:array, :string}, default: []

    # Raw data and metadata
    field :raw_data, :map, default: %{}
    field :source_url, :string
    field :fetched_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating enforcement proceeding.
  """
  @spec changeset(term()) :: term()
  def changeset(proceeding \\ %__MODULE__{}, attrs) do
    proceeding
    |> cast(attrs, [
      :investigation_id,
      :proceeding_number,
      :executor_name,
      :executor_office,
      :executor_contact,
      :creditor_name,
      :creditor_ico,
      :debtor_name,
      :debtor_ico,
      :debtor_address,
      :principal_amount,
      :interest_amount,
      :costs_amount,
      :total_amount,
      :currency,
      :enforcement_type,
      :status,
      :date_started,
      :date_concluded,
      :measures_taken,
      :seized_assets,
      :garnishment_rate,
      :enforcement_title,
      :title_reference,
      :title_date,
      :amount_recovered,
      :recovery_percentage,
      :distribution_to_creditor,
      :outcome,
      :outcome_reason,
      :related_proceedings,
      :raw_data,
      :source_url,
      :fetched_at
    ])
    |> validate_required([
      :investigation_id,
      :proceeding_number,
      :executor_name,
      :creditor_name,
      :debtor_name,
      :status
    ])
    |> validate_inclusion(:enforcement_type, [
      "wage_garnishment",
      "asset_seizure",
      "real_estate_sale",
      "bank_account_freeze",
      "movable_property"
    ])
    |> foreign_key_constraint(:investigation_id)
  end
end
