defmodule PrismaticWeb.Schemas.EnterpriseEntity do
  @moduledoc """
  Core enterprise entity schema representing business entities, companies, or organizations.
  Serves as the central hub for all enterprise-related data and relationships.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "enterprise_entities" do
    field(:name, :string)
    field(:legal_name, :string)

    field(:entity_type, Ecto.Enum,
      values: [:corporation, :llc, :partnership, :sole_proprietorship, :nonprofit, :government]
    )

    field(:industry_sector, :string)
    field(:business_description, :string)
    field(:registration_number, :string)
    field(:tax_id, :string)
    field(:website, :string)
    field(:email, :string)
    field(:phone, :string)

    field(:status, Ecto.Enum,
      values: [:active, :inactive, :suspended, :dissolved],
      default: :active
    )

    # Location and jurisdiction
    field(:headquarters_address, :map)
    field(:jurisdiction, :string)
    field(:country_code, :string)

    # Dates
    field(:founded_date, :date)
    field(:incorporated_date, :date)
    field(:fiscal_year_end, :string)

    # Size and scale indicators
    field(:employee_count, :integer)
    field(:annual_revenue, :decimal)
    field(:market_capitalization, :decimal)

    # Metadata
    field(:tags, {:array, :string}, default: [])
    field(:notes, :string)
    field(:risk_profile, :string)
    field(:compliance_status, :string)

    field(:data_classification, Ecto.Enum,
      values: [:public, :internal, :confidential, :restricted],
      default: :internal
    )

    # Relationships
    has_many(:financial_records, PrismaticWeb.Schemas.EnterpriseFinancial, foreign_key: :entity_id)

    has_many(:revenue_records, PrismaticWeb.Schemas.EnterpriseRevenue, foreign_key: :entity_id)
    has_many(:risk_assessments, PrismaticWeb.Schemas.EnterpriseRisk, foreign_key: :entity_id)
    has_many(:market_analyses, PrismaticWeb.Schemas.EnterpriseMarket, foreign_key: :entity_id)
    has_many(:dependencies, PrismaticWeb.Schemas.EnterpriseDependency, foreign_key: :entity_id)

    has_many(:consolidation_records, PrismaticWeb.Schemas.EnterpriseConsolidation, foreign_key: :entity_id)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(entity, attrs) do
    entity
    |> cast(attrs, [
      :name,
      :legal_name,
      :entity_type,
      :industry_sector,
      :business_description,
      :registration_number,
      :tax_id,
      :website,
      :email,
      :phone,
      :status,
      :headquarters_address,
      :jurisdiction,
      :country_code,
      :founded_date,
      :incorporated_date,
      :fiscal_year_end,
      :employee_count,
      :annual_revenue,
      :market_capitalization,
      :tags,
      :notes,
      :risk_profile,
      :compliance_status,
      :data_classification
    ])
    |> validate_required([:name, :entity_type, :industry_sector, :status])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:legal_name, max: 500)
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/, message: "must be a valid email")
    |> validate_format(:website, ~r/^https?:\/\/.+/, message: "must be a valid URL")
    |> validate_format(:country_code, ~r/^[A-Z]{2}$/, message: "must be a valid ISO country code")
    |> validate_number(:employee_count, greater_than_or_equal_to: 0)
    |> validate_number(:annual_revenue, greater_than_or_equal_to: 0)
    |> validate_number(:market_capitalization, greater_than_or_equal_to: 0)
    |> unique_constraint(:registration_number)
    |> unique_constraint(:tax_id)
  end

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(entity, attrs) do
    changeset(entity, attrs)
  end
end
