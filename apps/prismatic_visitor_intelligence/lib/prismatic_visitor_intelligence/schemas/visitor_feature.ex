defmodule PrismaticVisitorIntelligence.Schemas.VisitorFeature do
  @moduledoc """
  Ecto schema for extracted visitor behavioral features.

  Stores the 25 behavioral features extracted by FeatureExtractor for
  database persistence and historical analysis.

  ## Feature Categories

  - **Page Intent** (12 features): Which types of pages were viewed
  - **Intensity** (5 features): Engagement depth and return behavior
  - **Timing** (3 features): When the visit occurred
  - **Company Context** (5 features): Company metadata

  ## Performance Target

  - Insert time: <5ms per record
  - Batch insert: <50ms for 100 records
  - Query by session: <2ms
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          session_id: Ecto.UUID.t(),
          visitor_id: Ecto.UUID.t() | nil,
          # Page Intent features (12)
          viewed_pricing: boolean(),
          viewed_demo: boolean(),
          viewed_enterprise: boolean(),
          viewed_security: boolean(),
          viewed_api_docs: boolean(),
          viewed_case_studies: boolean(),
          viewed_integrations: boolean(),
          viewed_about: boolean(),
          viewed_careers: boolean(),
          viewed_blog: boolean(),
          viewed_support: boolean(),
          viewed_contact: boolean(),
          # Intensity features (5)
          pages_viewed: non_neg_integer(),
          time_on_site_seconds: non_neg_integer(),
          depth_score: float(),
          return_visitor: boolean(),
          scroll_depth_avg: float(),
          # Timing features (3)
          business_hours_visit: boolean(),
          weekday_visit: boolean(),
          time_of_day: String.t(),
          # Company Context features (5)
          company_size: String.t() | nil,
          company_industry: String.t() | nil,
          company_revenue: String.t() | nil,
          company_location: String.t() | nil,
          company_is_tech: boolean(),
          # Metadata
          extraction_version: String.t(),
          confidence_score: float(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "visitor_features" do
    field :session_id, :binary_id
    field :visitor_id, :binary_id

    # Page Intent features (12)
    field :viewed_pricing, :boolean, default: false
    field :viewed_demo, :boolean, default: false
    field :viewed_enterprise, :boolean, default: false
    field :viewed_security, :boolean, default: false
    field :viewed_api_docs, :boolean, default: false
    field :viewed_case_studies, :boolean, default: false
    field :viewed_integrations, :boolean, default: false
    field :viewed_about, :boolean, default: false
    field :viewed_careers, :boolean, default: false
    field :viewed_blog, :boolean, default: false
    field :viewed_support, :boolean, default: false
    field :viewed_contact, :boolean, default: false

    # Intensity features (5)
    field :pages_viewed, :integer, default: 0
    field :time_on_site_seconds, :integer, default: 0
    field :depth_score, :float, default: 0.0
    field :return_visitor, :boolean, default: false
    field :scroll_depth_avg, :float, default: 0.0

    # Timing features (3)
    field :business_hours_visit, :boolean, default: false
    field :weekday_visit, :boolean, default: false
    field :time_of_day, :string, default: "unknown"

    # Company Context features (5)
    field :company_size, :string
    field :company_industry, :string
    field :company_revenue, :string
    field :company_location, :string
    field :company_is_tech, :boolean, default: false

    # Metadata
    field :extraction_version, :string, default: "2.1"
    field :confidence_score, :float, default: 0.0
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @page_intent_fields [
    :viewed_pricing, :viewed_demo, :viewed_enterprise, :viewed_security,
    :viewed_api_docs, :viewed_case_studies, :viewed_integrations, :viewed_about,
    :viewed_careers, :viewed_blog, :viewed_support, :viewed_contact
  ]

  # Safe mapping to avoid String.to_atom/1
  @intent_field_mapping %{
    :viewed_pricing => :pricing,
    :viewed_demo => :demo,
    :viewed_enterprise => :enterprise,
    :viewed_security => :security,
    :viewed_api_docs => :api_docs,
    :viewed_case_studies => :case_studies,
    :viewed_integrations => :integrations,
    :viewed_about => :about,
    :viewed_careers => :careers,
    :viewed_blog => :blog,
    :viewed_support => :support,
    :viewed_contact => :contact
  }

  @intensity_fields [
    :pages_viewed, :time_on_site_seconds, :depth_score, :return_visitor, :scroll_depth_avg
  ]

  @timing_fields [:business_hours_visit, :weekday_visit, :time_of_day]

  @company_fields [
    :company_size, :company_industry, :company_revenue, :company_location, :company_is_tech
  ]

  @required_fields [:session_id]
  @optional_fields [:visitor_id, :extraction_version, :confidence_score, :metadata] ++
                     @page_intent_fields ++ @intensity_fields ++ @timing_fields ++ @company_fields

  @valid_time_of_day ~w(morning afternoon evening night unknown)
  @valid_company_sizes ~w(small medium large enterprise unknown)

  @doc """
  Creates a changeset for a visitor feature record.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(feature, attrs) do
    feature
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:depth_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:scroll_depth_avg, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:pages_viewed, greater_than_or_equal_to: 0)
    |> validate_number(:time_on_site_seconds, greater_than_or_equal_to: 0)
    |> validate_inclusion(:time_of_day, @valid_time_of_day)
    |> validate_company_size()
  end

  defp validate_company_size(changeset) do
    case get_field(changeset, :company_size) do
      nil -> changeset
      _size -> validate_inclusion(changeset, :company_size, @valid_company_sizes)
    end
  end

  @doc """
  Creates a new VisitorFeature struct from extracted features map.

  ## Examples

      iex> VisitorFeature.from_extraction("sess_123", %{viewed_pricing: true, pages_viewed: 5})
      %VisitorFeature{session_id: "sess_123", viewed_pricing: true, pages_viewed: 5, ...}
  """
  @spec from_extraction(String.t(), map()) :: t()
  def from_extraction(session_id, features) when is_binary(session_id) and is_map(features) do
    %__MODULE__{
      session_id: session_id,
      visitor_id: Map.get(features, :visitor_id),
      # Page Intent
      viewed_pricing: Map.get(features, :viewed_pricing, false),
      viewed_demo: Map.get(features, :viewed_demo, false),
      viewed_enterprise: Map.get(features, :viewed_enterprise, false),
      viewed_security: Map.get(features, :viewed_security, false),
      viewed_api_docs: Map.get(features, :viewed_api_docs, false),
      viewed_case_studies: Map.get(features, :viewed_case_studies, false),
      viewed_integrations: Map.get(features, :viewed_integrations, false),
      viewed_about: Map.get(features, :viewed_about, false),
      viewed_careers: Map.get(features, :viewed_careers, false),
      viewed_blog: Map.get(features, :viewed_blog, false),
      viewed_support: Map.get(features, :viewed_support, false),
      viewed_contact: Map.get(features, :viewed_contact, false),
      # Intensity
      pages_viewed: Map.get(features, :pages_viewed, 0),
      time_on_site_seconds: Map.get(features, :time_on_site_seconds, 0),
      depth_score: Map.get(features, :depth_score, 0.0),
      return_visitor: Map.get(features, :return_visitor, false),
      scroll_depth_avg: Map.get(features, :scroll_depth_avg, 0.0),
      # Timing
      business_hours_visit: Map.get(features, :business_hours_visit, false),
      weekday_visit: Map.get(features, :weekday_visit, false),
      time_of_day: Map.get(features, :time_of_day, "unknown"),
      # Company
      company_size: Map.get(features, :company_size),
      company_industry: Map.get(features, :company_industry),
      company_revenue: Map.get(features, :company_revenue),
      company_location: Map.get(features, :company_location),
      company_is_tech: Map.get(features, :company_is_tech, false),
      # Meta
      extraction_version: "2.1",
      confidence_score: calculate_confidence(features),
      metadata: Map.get(features, :metadata, %{})
    }
  end

  @doc """
  Calculates intent score based on high-value page views.
  """
  @spec calculate_intent_score(t()) :: float()
  def calculate_intent_score(%__MODULE__{} = feature) do
    weights = %{
      viewed_pricing: 0.25,
      viewed_demo: 0.20,
      viewed_enterprise: 0.15,
      viewed_contact: 0.15,
      viewed_case_studies: 0.10,
      viewed_security: 0.10,
      viewed_api_docs: 0.05
    }

    Enum.reduce(weights, 0.0, fn {field, weight}, acc ->
      if Map.get(feature, field, false), do: acc + weight, else: acc
    end)
  end

  @doc """
  Returns the page intent feature summary as a list of viewed categories.
  """
  @spec intent_categories(t()) :: [atom()]
  def intent_categories(%__MODULE__{} = feature) do
    @page_intent_fields
    |> Enum.filter(fn field -> Map.get(feature, field, false) end)
    |> Enum.map(fn field ->
      # Safe: Use predefined mapping instead of String.to_atom/1
      Map.get(@intent_field_mapping, field, field)
    end)
  end

  # Calculate confidence based on feature completeness
  defp calculate_confidence(features) do
    total_fields = length(@page_intent_fields) + length(@intensity_fields) +
                   length(@timing_fields) + length(@company_fields)

    filled_fields =
      Enum.count(@page_intent_fields ++ @intensity_fields ++ @timing_fields ++ @company_fields, fn field ->
        value = Map.get(features, field)
        not is_nil(value) and value != false and value != 0 and value != 0.0 and value != ""
      end)

    Float.round(filled_fields / total_fields, 2)
  end
end
