defmodule Prismatic.OSINT.CzechLegal.CourtCase do
  @moduledoc """
  Ecto schema for Czech court cases.

  Stores court case information from Czech justice system databases.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "czech_court_cases" do
    belongs_to :investigation, Prismatic.OSINT.Investigation

    # Case identification
    field :case_number, :string
    field :court_name, :string
    field :file_reference, :string
    field :senate, :string

    # Case classification
    field :case_type, :string
    field :proceeding_type, :string
    field :legal_area, :string

    # Dates
    field :filing_date, :date
    field :first_hearing_date, :date
    field :last_hearing_date, :date
    field :decision_date, :date

    # Parties
    field :plaintiff, :string
    field :defendant, :string
    field :parties, {:array, :map}, default: []

    # Subject matter
    field :subject, :string
    field :claim_amount, :decimal
    field :currency, :string, default: "CZK"

    # Status and outcome
    field :status, :string
    field :outcome, :string
    field :decision_summary, :string

    # Appeals
    field :appeal_filed, :boolean, default: false
    field :appeal_court, :string
    field :appeal_outcome, :string

    # Judgments
    field :judgments, {:array, :map}, default: []

    # Related cases
    field :related_cases, {:array, :string}, default: []

    # Raw data and metadata
    field :raw_data, :map, default: %{}
    field :source_url, :string
    field :fetched_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating court case.
  """
  def changeset(court_case \\ %__MODULE__{}, attrs) do
    court_case
    |> cast(attrs, [
      :investigation_id,
      :case_number,
      :court_name,
      :file_reference,
      :senate,
      :case_type,
      :proceeding_type,
      :legal_area,
      :filing_date,
      :first_hearing_date,
      :last_hearing_date,
      :decision_date,
      :plaintiff,
      :defendant,
      :parties,
      :subject,
      :claim_amount,
      :currency,
      :status,
      :outcome,
      :decision_summary,
      :appeal_filed,
      :appeal_court,
      :appeal_outcome,
      :judgments,
      :related_cases,
      :raw_data,
      :source_url,
      :fetched_at
    ])
    |> validate_required([:investigation_id, :case_number, :court_name, :case_type])
    |> validate_inclusion(:case_type, ["civil", "commercial", "administrative", "criminal"])
    |> foreign_key_constraint(:investigation_id)
  end
end
