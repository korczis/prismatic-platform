defmodule PrismaticVisitorIntelligence.Schemas.VisitorSession do
  @moduledoc """
  Ecto schema for visitor session data.

  Represents a single visitor session with engagement metrics,
  behavioral signals, and company association.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:session_id, :binary_id, autogenerate: false}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          session_id: Ecto.UUID.t(),
          fingerprint: String.t() | nil,
          visitor_id: Ecto.UUID.t() | nil,
          company_profile_id: Ecto.UUID.t() | nil,
          ip_address: String.t() | nil,
          user_agent: String.t() | nil,
          country_code: String.t() | nil,
          region: String.t() | nil,
          city: String.t() | nil,
          timezone: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          device_type: String.t() | nil,
          os: String.t() | nil,
          browser: String.t() | nil,
          screen_resolution: String.t() | nil,
          page_views: non_neg_integer(),
          total_duration_ms: non_neg_integer(),
          bounce_rate: float() | nil,
          engagement_score: float(),
          intent_score: float(),
          intent_classification: String.t() | nil,
          company_name: String.t() | nil,
          company_domain: String.t() | nil,
          company_industry: String.t() | nil,
          company_size: String.t() | nil,
          company_revenue_range: String.t() | nil,
          company_confidence: float() | nil,
          utm_source: String.t() | nil,
          utm_medium: String.t() | nil,
          utm_campaign: String.t() | nil,
          utm_term: String.t() | nil,
          utm_content: String.t() | nil,
          referrer_url: String.t() | nil,
          referrer_domain: String.t() | nil,
          traffic_source: String.t() | nil,
          consent_given: boolean(),
          consent_timestamp: DateTime.t() | nil,
          data_retention_expires_at: DateTime.t() | nil,
          enrichment_status: String.t() | nil,
          abstention_state: String.t() | nil,
          metadata: map(),
          tags: [String.t()],
          first_seen_at: DateTime.t() | nil,
          last_activity_at: DateTime.t() | nil,
          session_ended_at: DateTime.t() | nil,
          is_active: boolean(),
          person_verified: boolean(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "visitor_sessions" do
    field :fingerprint, :string
    field :visitor_id, :binary_id
    field :company_profile_id, :binary_id
    field :ip_address, :string
    field :user_agent, :string
    field :country_code, :string
    field :region, :string
    field :city, :string
    field :timezone, :string
    field :latitude, :float
    field :longitude, :float
    field :device_type, :string
    field :os, :string
    field :browser, :string
    field :screen_resolution, :string
    field :page_views, :integer, default: 0
    field :total_duration_ms, :integer, default: 0
    field :bounce_rate, :float
    field :engagement_score, :float, default: 0.0
    field :intent_score, :float, default: 0.0
    field :intent_classification, :string
    field :company_name, :string
    field :company_domain, :string
    field :company_industry, :string
    field :company_size, :string
    field :company_revenue_range, :string
    field :company_confidence, :float
    field :utm_source, :string
    field :utm_medium, :string
    field :utm_campaign, :string
    field :utm_term, :string
    field :utm_content, :string
    field :referrer_url, :string
    field :referrer_domain, :string
    field :traffic_source, :string
    field :consent_given, :boolean, default: false
    field :consent_timestamp, :utc_datetime
    field :data_retention_expires_at, :utc_datetime
    field :enrichment_status, :string, default: "pending"
    field :abstention_state, :string
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []
    field :first_seen_at, :utc_datetime
    field :last_activity_at, :utc_datetime
    field :session_ended_at, :utc_datetime
    field :is_active, :boolean, default: true
    field :person_verified, :boolean, default: false

    timestamps(type: :utc_datetime)
  end

  @required_fields [:session_id]
  @optional_fields [
    :fingerprint, :visitor_id, :company_profile_id, :ip_address, :user_agent,
    :country_code, :region, :city, :timezone, :latitude, :longitude,
    :device_type, :os, :browser, :screen_resolution, :page_views, :total_duration_ms,
    :bounce_rate, :engagement_score, :intent_score, :intent_classification,
    :company_name, :company_domain, :company_industry, :company_size, :company_revenue_range,
    :company_confidence, :utm_source, :utm_medium, :utm_campaign, :utm_term, :utm_content,
    :referrer_url, :referrer_domain, :traffic_source, :consent_given, :consent_timestamp,
    :data_retention_expires_at, :enrichment_status, :abstention_state, :metadata, :tags,
    :first_seen_at, :last_activity_at, :session_ended_at, :is_active, :person_verified
  ]

  @doc """
  Creates a changeset for a visitor session.
  """
  def changeset(session, attrs) do
    session
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:engagement_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:page_views, greater_than_or_equal_to: 0)
    |> validate_number(:total_duration_ms, greater_than_or_equal_to: 0)
  end

  @doc """
  Create a new visitor session from attributes (legacy compatibility).
  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      session_id: Map.get(attrs, :session_id) || generate_session_id(),
      fingerprint: Map.get(attrs, :fingerprint),
      ip_address: Map.get(attrs, :ip_address),
      user_agent: Map.get(attrs, :user_agent),
      device_type: Map.get(attrs, :device_type, "unknown"),
      first_seen_at: Map.get(attrs, :first_seen_at, now),
      last_activity_at: Map.get(attrs, :last_activity_at, now),
      page_views: Map.get(attrs, :page_views, 0),
      total_duration_ms: Map.get(attrs, :total_duration_ms, 0),
      engagement_score: Map.get(attrs, :engagement_score, 0.0),
      intent_score: Map.get(attrs, :intent_score, 0.0),
      is_active: Map.get(attrs, :is_active, true),
      referrer_domain: Map.get(attrs, :referrer_domain),
      company_profile_id: Map.get(attrs, :company_profile_id),
      company_domain: Map.get(attrs, :company_domain),
      company_name: Map.get(attrs, :company_name),
      visitor_id: Map.get(attrs, :visitor_id),
      metadata: Map.get(attrs, :metadata, %{}),
      person_verified: Map.get(attrs, :person_verified, false)
    }
  end

  defp generate_session_id do
    Ecto.UUID.generate()
  end
end
