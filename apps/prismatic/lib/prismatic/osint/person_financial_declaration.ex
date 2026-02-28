defmodule Prismatic.OSINT.PersonFinancialDeclaration do
  @moduledoc """
  Ecto schema for annual financial declarations by public officials.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_financial_declarations" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :declaration_year, :integer
    field :declaration_date, :date
    field :filing_deadline, :date
    field :declared_income, :decimal
    field :income_sources, {:array, :map}, default: []
    field :real_estate, {:array, :map}, default: []
    field :vehicles, {:array, :map}, default: []
    field :securities, {:array, :map}, default: []
    field :bank_accounts, {:array, :map}, default: []
    field :other_assets, {:array, :map}, default: []
    field :total_assets_value, :decimal
    field :loans, {:array, :map}, default: []
    field :mortgages, {:array, :map}, default: []
    field :other_liabilities, {:array, :map}, default: []
    field :total_liabilities_value, :decimal
    field :gifts_received, {:array, :map}, default: []
    field :travel_benefits, {:array, :map}, default: []
    field :other_benefits, {:array, :map}, default: []
    field :net_worth, :decimal
    field :year_over_year_change, :decimal
    field :anomaly_flags, {:array, :string}, default: []
    field :filing_status, :string, default: "filed"
    field :verification_status, :string, default: "unverified"
    field :source_url, :string
    field :source_document_id, :binary_id

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(declaration, attrs) do
    declaration
    |> cast(attrs, [
      :person_id,
      :declaration_year,
      :declaration_date,
      :filing_deadline,
      :declared_income,
      :income_sources,
      :real_estate,
      :vehicles,
      :securities,
      :bank_accounts,
      :other_assets,
      :total_assets_value,
      :loans,
      :mortgages,
      :other_liabilities,
      :total_liabilities_value,
      :gifts_received,
      :travel_benefits,
      :other_benefits,
      :net_worth,
      :year_over_year_change,
      :anomaly_flags,
      :filing_status,
      :verification_status,
      :source_url,
      :source_document_id
    ])
    |> validate_required([:person_id, :declaration_year])
    |> unique_constraint([:person_id, :declaration_year])
    |> foreign_key_constraint(:person_id)
  end
end
