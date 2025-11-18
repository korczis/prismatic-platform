defmodule Prismatic.OSINT.CzechLegal.ISIRProceeding do
  @moduledoc """
  Ecto schema for Czech ISIR insolvency proceedings.

  Stores insolvency case information retrieved from https://isir.justice.cz
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "czech_isir_proceedings" do
    belongs_to :investigation, Prismatic.OSINT.Investigation

    # Case identification
    field :case_number, :string
    field :court, :string
    field :file_reference, :string

    # Debtor information
    field :debtor_name, :string
    field :debtor_ico, :string
    field :debtor_address, :string
    field :debtor_type, :string

    # Proceeding details
    field :proceeding_type, :string
    field :filing_date, :date
    field :publication_date, :date
    field :status, :string
    field :phase, :string

    # Administrator
    field :administrator_name, :string
    field :administrator_contact, :string

    # Financial details
    field :total_claims_amount, :decimal
    field :secured_claims_amount, :decimal
    field :unsecured_claims_amount, :decimal
    field :creditor_claims, {:array, :map}, default: []

    # Outcomes
    field :outcome, :string
    field :conclusion_date, :date
    field :distribution_percentage, :decimal

    # Documents
    field :documents, {:array, :map}, default: []

    # Raw data and metadata
    field :raw_data, :map, default: %{}
    field :source_url, :string
    field :fetched_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating ISIR proceeding.
  """
  @spec changeset(term()) :: term()
  def changeset(proceeding \\ %__MODULE__{}, attrs) do
    proceeding
    |> cast(attrs, [
      :investigation_id,
      :case_number,
      :court,
      :file_reference,
      :debtor_name,
      :debtor_ico,
      :debtor_address,
      :debtor_type,
      :proceeding_type,
      :filing_date,
      :publication_date,
      :status,
      :phase,
      :administrator_name,
      :administrator_contact,
      :total_claims_amount,
      :secured_claims_amount,
      :unsecured_claims_amount,
      :creditor_claims,
      :outcome,
      :conclusion_date,
      :distribution_percentage,
      :documents,
      :raw_data,
      :source_url,
      :fetched_at
    ])
    |> validate_required([
      :investigation_id,
      :case_number,
      :court,
      :debtor_name,
      :proceeding_type
    ])
    |> validate_inclusion(:proceeding_type, [
      "bankruptcy",
      "restructuring",
      "debt_relief",
      "moratorium"
    ])
    |> foreign_key_constraint(:investigation_id)
  end
end
