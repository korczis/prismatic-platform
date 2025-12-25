defmodule PrismaticVisitorIntelligence.Schemas.CompanyProfile do
  @moduledoc """
  Schema for company profile data.

  Represents a company identified from visitor IP intelligence
  with industry classification and lead scoring.
  """

  @enforce_keys [:company_id, :domain]
  defstruct [
    :company_id,
    :domain,
    :name,
    :industry,
    :employee_count,
    :revenue_range,
    :technologies,
    :lead_score,
    :metadata
  ]

  @type t :: %__MODULE__{
    company_id: String.t(),
    domain: String.t(),
    name: String.t() | nil,
    industry: String.t() | nil,
    employee_count: non_neg_integer() | nil,
    revenue_range: String.t() | nil,
    technologies: [String.t()],
    lead_score: float(),
    metadata: map() | nil
  }

  @doc """
  Generate a company ID from domain.
  """
  @spec generate_company_id(String.t()) :: String.t()
  def generate_company_id(domain) when is_binary(domain) do
    hash = :crypto.hash(:sha256, domain)
    "comp_" <> Base.encode16(binary_part(hash, 0, 12), case: :lower)
  end

  @doc """
  Create a new company profile from attributes.
  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    domain = Map.get(attrs, :domain, "unknown.com")

    %__MODULE__{
      company_id: Map.get(attrs, :company_id) || generate_company_id(domain),
      domain: domain,
      name: Map.get(attrs, :name),
      industry: Map.get(attrs, :industry),
      employee_count: Map.get(attrs, :employee_count),
      revenue_range: Map.get(attrs, :revenue_range),
      technologies: Map.get(attrs, :technologies, []),
      lead_score: Map.get(attrs, :lead_score, 0.0),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end
end
