defmodule Prismatic.Investigations.CompanyEntity do
  @moduledoc """
  Schema for company entities discovered and enriched through OSINT investigations.

  Stores normalized company data from various sources (ARES, LinkedIn, OpenCorporates, etc.)
  with a unified structure optimized for investigative analysis.

  ## Fields

    * `:case_id` - Associated investigation case
    * `:identifier` - Primary business identifier (IČO for CZ, company number, etc.)
    * `:name` - Official business name
    * `:legal_form` - Legal entity type
    * `:address` - Registered business address
    * `:establishment_date` - Date of incorporation
    * `:termination_date` - Date of dissolution (if applicable)
    * `:status` - Entity status (:active, :inactive, :in_liquidation)
    * `:source` - Primary OSINT source ("ares", "opencorporates", etc.)
    * `:metadata` - Additional source-specific data

  ## Examples

      # Create company entity from ARES data
      %CompanyEntity{}
      |> CompanyEntity.changeset(%{
        case_id: case.id,
        identifier: "12345678",
        name: "Example s.r.o.",
        legal_form: %{code: "112", name: "Společnost s ručením omezeným"},
        address: %{city: "Prague", country: "CZ"},
        status: :active,
        source: "ares"
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Investigations.Case

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          case_id: Ecto.UUID.t(),
          identifier: String.t(),
          name: String.t(),
          legal_form: map() | nil,
          address: map() | nil,
          establishment_date: Date.t() | nil,
          termination_date: Date.t() | nil,
          status: atom(),
          dic: String.t() | nil,
          vat_payer: boolean(),
          source: String.t(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "company_entities" do
    belongs_to :case, Case

    field :identifier, :string
    field :name, :string
    field :legal_form, :map
    field :address, :map
    field :establishment_date, :date
    field :termination_date, :date
    field :status, Ecto.Enum, values: [:active, :inactive, :in_liquidation, :dissolved, :unknown]
    field :dic, :string
    field :vat_payer, :boolean, default: false
    field :source, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating/updating company entities.

  ## Required Fields
    * `:case_id` - Investigation case
    * `:name` - Company name
    * `:source` - Data source

  ## Optional Fields
    * `:identifier` - Business registration number
    * `:legal_form` - Legal entity structure
    * `:address` - Registered address
    * `:establishment_date` - Incorporation date
    * `:termination_date` - Dissolution date
    * `:status` - Entity status (defaults to :unknown)
    * `:dic` - Tax ID
    * `:vat_payer` - VAT registration status
    * `:metadata` - Additional structured data
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(entity, attrs) do
    entity
    |> cast(attrs, [
      :case_id,
      :identifier,
      :name,
      :legal_form,
      :address,
      :establishment_date,
      :termination_date,
      :status,
      :dic,
      :vat_payer,
      :source,
      :metadata
    ])
    |> validate_required([:case_id, :name, :source])
    |> validate_length(:name, min: 2, max: 500)
    |> validate_length(:identifier, max: 50)
    |> validate_length(:source, min: 2, max: 50)
    |> validate_source_format()
    |> validate_identifier_format()
    |> validate_legal_form_structure()
    |> validate_address_structure()
    |> foreign_key_constraint(:case_id)
    |> unique_constraint([:case_id, :identifier, :source],
      name: :company_entities_case_identifier_source_index
    )
  end

  # Private Functions

  defp validate_source_format(changeset) do
    validate_format(changeset, :source, ~r/^[a-z0-9_-]+$/,
      message: "must be lowercase alphanumeric with hyphens or underscores"
    )
  end

  defp validate_identifier_format(changeset) do
    case get_change(changeset, :identifier) do
      nil ->
        changeset

      identifier ->
        # Czech IČO validation (8 digits)
        if get_field(changeset, :source) == "ares" and
             not String.match?(identifier, ~r/^\d{8}$/) do
          add_error(changeset, :identifier, "must be 8-digit IČO for ARES source")
        else
          changeset
        end
    end
  end

  defp validate_legal_form_structure(changeset) do
    case get_change(changeset, :legal_form) do
      nil ->
        changeset

      legal_form when is_map(legal_form) ->
        if Map.has_key?(legal_form, :code) or Map.has_key?(legal_form, "code") or
             Map.has_key?(legal_form, :name) or Map.has_key?(legal_form, "name") do
          changeset
        else
          add_error(
            changeset,
            :legal_form,
            "must contain at least 'code' or 'name' field"
          )
        end

      _other ->
        add_error(changeset, :legal_form, "must be a map")
    end
  end

  defp validate_address_structure(changeset) do
    case get_change(changeset, :address) do
      nil ->
        changeset

      address when is_map(address) ->
        changeset

      _other ->
        add_error(changeset, :address, "must be a map")
    end
  end
end
