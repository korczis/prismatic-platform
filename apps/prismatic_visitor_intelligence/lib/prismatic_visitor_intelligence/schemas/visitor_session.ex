defmodule PrismaticVisitorIntelligence.Schemas.VisitorSession do
  @moduledoc """
  Ecto schema for visitor sessions - matches actual database schema.

  A session represents a unique visitor identified by IP + User Agent fingerprint.
  Sessions aggregate multiple events and enrichment data.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticVisitorIntelligence.Schemas.{
    VisitorEvent,
    CompanyProfile,
    VisitorEnrichment,
    VisitorCandidate,
    VisitorInference
  }

  @primary_key {:session_id, :binary_id, autogenerate: false}
  @foreign_key_type :binary_id

  schema "visitor_sessions" do
    field :fingerprint, :string
    field :visitor_id, :binary_id
    field :company_profile_id, :binary_id
    field :ip_address, EctoNetwork.INET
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
    field :company_data, :map, default: %{}  # JSONB field for enriched company data
    field :utm_source, :string
    field :utm_medium, :string
    field :utm_campaign, :string
    field :utm_term, :string
    field :utm_content, :string
    field :referrer_url, :string
    field :referrer_domain, :string
    field :traffic_source, :string
    field :consent_given, :boolean, default: false
    field :consent_timestamp, :naive_datetime
    field :data_retention_expires_at, :naive_datetime
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []
    field :first_seen_at, :naive_datetime
    field :last_activity_at, :naive_datetime
    field :session_ended_at, :naive_datetime
    field :is_active, :boolean, default: true

    # Epistemic metadata (HAWKEYE)
    field :enrichment_status, :string, default: "pending"  # pending, enriching, enriched, failed
    field :abstention_state, :string  # null, insufficient_data, low_confidence

    belongs_to :company_profile, CompanyProfile, define_field: false
    has_many :events, VisitorEvent, foreign_key: :session_id, references: :session_id
    has_one :enrichment, VisitorEnrichment, foreign_key: :session_id, references: :session_id
    has_many :candidates, VisitorCandidate, foreign_key: :session_id, references: :session_id
    has_many :inferences, VisitorInference, foreign_key: :session_id, references: :session_id

    timestamps(type: :naive_datetime)
  end

  @required_fields [:session_id, :fingerprint, :ip_address, :first_seen_at, :last_activity_at]
  @optional_fields [
    :visitor_id,
    :company_profile_id,
    :user_agent,
    :country_code,
    :region,
    :city,
    :timezone,
    :latitude,
    :longitude,
    :device_type,
    :os,
    :browser,
    :screen_resolution,
    :page_views,
    :total_duration_ms,
    :bounce_rate,
    :engagement_score,
    :intent_score,
    :intent_classification,
    :company_name,
    :company_domain,
    :company_industry,
    :company_size,
    :company_revenue_range,
    :company_confidence,
    :company_data,
    :utm_source,
    :utm_medium,
    :utm_campaign,
    :utm_term,
    :utm_content,
    :referrer_url,
    :referrer_domain,
    :traffic_source,
    :consent_given,
    :consent_timestamp,
    :data_retention_expires_at,
    :metadata,
    :tags,
    :session_ended_at,
    :is_active,
    :enrichment_status,
    :abstention_state
  ]

  @doc """
  Creates a changeset for a new session.
  """
  def changeset(session, attrs) do
    session
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:engagement_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:page_views, greater_than_or_equal_to: 0)
    |> validate_number(:latitude, greater_than_or_equal_to: -90.0, less_than_or_equal_to: 90.0)
    |> validate_number(:longitude, greater_than_or_equal_to: -180.0, less_than_or_equal_to: 180.0)
    |> validate_length(:country_code, is: 2)
    |> validate_number(:company_confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_inclusion(:enrichment_status, ["pending", "enriching", "enriched", "failed"])
    |> validate_inclusion(:abstention_state, ["insufficient_data", "low_confidence", nil])
    |> unique_constraint(:session_id, name: :visitor_sessions_pkey)
  end

  @doc """
  Creates a changeset for updating session metrics.
  """
  def update_metrics_changeset(session, attrs) do
    session
    |> cast(attrs, [
      :page_views,
      :total_duration_ms,
      :engagement_score,
      :intent_score,
      :last_activity_at,
      :is_active,
      :bounce_rate
    ])
    |> validate_number(:engagement_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Creates a changeset for associating a company.
  """
  def associate_company_changeset(session, company_id) do
    session
    |> cast(%{company_profile_id: company_id}, [:company_profile_id])
  end

  # Query helpers

  @doc """
  Returns active sessions (seen in last 30 minutes).
  """
  def active_sessions_query do
    import Ecto.Query
    threshold = NaiveDateTime.utc_now() |> NaiveDateTime.add(-30 * 60, :second)

    from(s in __MODULE__,
      where: s.last_activity_at > ^threshold and s.is_active == true
    )
  end

  @doc """
  Returns sessions for a company.
  """
  def company_sessions_query(company_id) do
    import Ecto.Query

    from(s in __MODULE__,
      where: s.company_profile_id == ^company_id,
      order_by: [desc: s.last_activity_at]
    )
  end

  @doc """
  Returns high-intent sessions.
  """
  def high_intent_sessions_query(threshold \\ 0.7) do
    import Ecto.Query

    from(s in __MODULE__,
      where: s.intent_score >= ^threshold,
      order_by: [desc: s.intent_score]
    )
  end
end
