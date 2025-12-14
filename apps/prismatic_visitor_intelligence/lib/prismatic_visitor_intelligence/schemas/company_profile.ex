defmodule PrismaticVisitorIntelligence.Schemas.CompanyProfile do
  @moduledoc """
  Ecto schema for company profiles.

  Companies are identified from visitor IP addresses using reverse DNS,
  IP-to-company databases, and enrichment APIs.

  ## Fields

  - `company_id` - Unique company identifier (deterministic hash)
  - `name` - Company name
  - `domain` - Primary domain
  - `industry` - Industry classification
  - `employee_count` - Number of employees
  - `revenue_range` - Revenue range
  - `location` - Headquarters location
  - `technologies` - Tech stack (if detected)
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticVisitorIntelligence.Schemas.VisitorSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          company_id: String.t(),
          name: String.t(),
          domain: String.t(),
          domains: [String.t()],
          industry: String.t() | nil,
          industry_group: String.t() | nil,
          sub_industry: String.t() | nil,
          employee_count: non_neg_integer() | nil,
          employee_range: String.t() | nil,
          revenue_range: String.t() | nil,
          estimated_revenue: non_neg_integer() | nil,
          founded_year: non_neg_integer() | nil,
          company_type: String.t() | nil,
          headquarters_city: String.t() | nil,
          headquarters_state: String.t() | nil,
          headquarters_country: String.t() | nil,
          headquarters_country_code: String.t() | nil,
          description: String.t() | nil,
          logo_url: String.t() | nil,
          website_url: String.t() | nil,
          linkedin_url: String.t() | nil,
          twitter_handle: String.t() | nil,
          facebook_url: String.t() | nil,
          technologies: [String.t()],
          technology_categories: [String.t()],
          phone: String.t() | nil,
          email_patterns: [String.t()],
          ip_ranges: [String.t()],
          alexa_rank: non_neg_integer() | nil,
          is_b2b: boolean(),
          is_b2c: boolean(),
          lead_score: float(),
          confidence_score: float(),
          enrichment_source: String.t() | nil,
          enriched_at: DateTime.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "visitor_company_profiles" do
    field :company_id, :string
    field :name, :string
    field :domain, :string
    field :domains, {:array, :string}, default: []
    field :industry, :string
    field :industry_group, :string
    field :sub_industry, :string
    field :employee_count, :integer
    field :employee_range, :string
    field :revenue_range, :string
    field :estimated_revenue, :integer
    field :founded_year, :integer
    field :company_type, :string
    field :headquarters_city, :string
    field :headquarters_state, :string
    field :headquarters_country, :string
    field :headquarters_country_code, :string
    field :description, :string
    field :logo_url, :string
    field :website_url, :string
    field :linkedin_url, :string
    field :twitter_handle, :string
    field :facebook_url, :string
    field :technologies, {:array, :string}, default: []
    field :technology_categories, {:array, :string}, default: []
    field :phone, :string
    field :email_patterns, {:array, :string}, default: []
    field :ip_ranges, {:array, :string}, default: []
    field :alexa_rank, :integer
    field :is_b2b, :boolean, default: false
    field :is_b2c, :boolean, default: false
    field :lead_score, :float, default: 0.0
    field :confidence_score, :float, default: 0.0
    field :enrichment_source, :string
    field :enriched_at, :utc_datetime
    field :metadata, :map, default: %{}

    has_many :visitor_sessions, VisitorSession

    timestamps(type: :utc_datetime)
  end

  @required_fields [:company_id, :name, :domain]
  @optional_fields [
    :domains,
    :industry,
    :industry_group,
    :sub_industry,
    :employee_count,
    :employee_range,
    :revenue_range,
    :estimated_revenue,
    :founded_year,
    :company_type,
    :headquarters_city,
    :headquarters_state,
    :headquarters_country,
    :headquarters_country_code,
    :description,
    :logo_url,
    :website_url,
    :linkedin_url,
    :twitter_handle,
    :facebook_url,
    :technologies,
    :technology_categories,
    :phone,
    :email_patterns,
    :ip_ranges,
    :alexa_rank,
    :is_b2b,
    :is_b2c,
    :lead_score,
    :confidence_score,
    :enrichment_source,
    :enriched_at,
    :metadata
  ]

  @doc """
  Creates a changeset for a new company profile.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(company, attrs) do
    company
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:company_id, min: 5, max: 100)
    |> validate_format(:domain, ~r/^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z]{2,})+$/i, message: "must be a valid domain")
    |> validate_number(:lead_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:employee_count, greater_than_or_equal_to: 0)
    |> unique_constraint(:company_id, name: :visitor_company_profiles_company_id_index)
    |> unique_constraint(:domain, name: :visitor_company_profiles_domain_index)
    |> normalize_domain()
  end

  @doc """
  Creates a changeset for enrichment updates.
  """
  @spec enrichment_changeset(t(), map()) :: Ecto.Changeset.t()
  def enrichment_changeset(company, attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    company
    |> cast(Map.put(attrs, :enriched_at, now), @optional_fields)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Generates a deterministic company ID from domain.
  """
  @spec generate_company_id(String.t()) :: String.t()
  def generate_company_id(domain) do
    normalized = normalize_domain_string(domain)
    hash = :crypto.hash(:sha256, normalized)
    "company_" <> Base.encode16(binary_part(hash, 0, 8), case: :lower)
  end

  @doc """
  Determines employee range from count.
  """
  @spec employee_count_to_range(non_neg_integer()) :: String.t()
  def employee_count_to_range(count) when is_integer(count) do
    cond do
      count < 10 -> "1-9"
      count < 50 -> "10-49"
      count < 200 -> "50-199"
      count < 500 -> "200-499"
      count < 1000 -> "500-999"
      count < 5000 -> "1000-4999"
      count < 10000 -> "5000-9999"
      true -> "10000+"
    end
  end

  def employee_count_to_range(_), do: "Unknown"

  # Private functions

  defp normalize_domain(changeset) do
    case get_field(changeset, :domain) do
      nil -> changeset
      domain -> put_change(changeset, :domain, normalize_domain_string(domain))
    end
  end

  defp normalize_domain_string(domain) do
    domain
    |> String.downcase()
    |> String.replace(~r/^(www\.)/, "")
    |> String.trim()
  end
end
