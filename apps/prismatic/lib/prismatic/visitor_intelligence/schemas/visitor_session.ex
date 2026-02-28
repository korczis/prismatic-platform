defmodule Prismatic.VisitorIntelligence.Schemas.VisitorSession do
  @moduledoc """
  Ecto schema for visitor session persistence to PostgreSQL.

  Tracks visitor sessions with engagement metrics, behavioral signals,
  and company/person identification data.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:session_id, :string, autogenerate: false}
  @timestamps_opts [type: :utc_datetime]

  schema "visitor_sessions" do
    field :fingerprint, :string
    field :ip_address, :string
    field :user_agent, :string
    field :device_type, :string
    field :first_seen_at, :utc_datetime
    field :last_activity_at, :utc_datetime
    field :page_views, :integer, default: 0
    field :total_duration_ms, :integer, default: 0
    field :engagement_score, :float, default: 0.0
    field :intent_score, :float, default: 0.0
    field :intent_classification, :string
    field :is_active, :boolean, default: true
    field :referrer_domain, :string

    # Company identification
    field :company_profile_id, :string
    field :company_domain, :string
    field :company_name, :string
    field :company_industry, :string
    field :company_size, :string

    # Person identification
    field :person_name, :string
    field :person_email, :string
    field :person_role, :string
    field :person_department, :string
    field :person_seniority, :string
    field :person_confidence, :float, default: 0.0
    field :person_source, :string
    field :person_verified, :boolean, default: false

    # Visitor tracking
    field :visitor_id, :string
    field :started_at, :utc_datetime

    # Flexible metadata (JSONB)
    field :metadata, :map, default: %{}

    # Events relationship
    has_many :events, Prismatic.VisitorIntelligence.Schemas.SessionEvent, foreign_key: :session_id

    timestamps()
  end

  @required_fields [:session_id]
  @optional_fields [
    :fingerprint,
    :ip_address,
    :user_agent,
    :device_type,
    :first_seen_at,
    :last_activity_at,
    :page_views,
    :total_duration_ms,
    :engagement_score,
    :intent_score,
    :intent_classification,
    :is_active,
    :referrer_domain,
    :company_profile_id,
    :company_domain,
    :company_name,
    :company_industry,
    :company_size,
    :person_name,
    :person_email,
    :person_role,
    :person_department,
    :person_seniority,
    :person_confidence,
    :person_source,
    :person_verified,
    :visitor_id,
    :started_at,
    :metadata
  ]

  @doc """
  Creates a changeset for a visitor session.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(session, attrs) do
    session
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:session_id, max: 255)
    |> validate_number(:engagement_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:person_confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:page_views, greater_than_or_equal_to: 0)
    |> validate_number(:total_duration_ms, greater_than_or_equal_to: 0)
    |> unique_constraint(:session_id, name: :visitor_sessions_pkey)
  end

  @type t :: %__MODULE__{
          session_id: String.t(),
          fingerprint: String.t() | nil,
          ip_address: String.t() | nil,
          user_agent: String.t() | nil,
          device_type: String.t() | nil,
          first_seen_at: DateTime.t() | nil,
          last_activity_at: DateTime.t() | nil,
          page_views: non_neg_integer(),
          total_duration_ms: non_neg_integer(),
          engagement_score: float(),
          intent_score: float(),
          intent_classification: String.t() | nil,
          is_active: boolean(),
          referrer_domain: String.t() | nil,
          company_profile_id: String.t() | nil,
          company_domain: String.t() | nil,
          company_name: String.t() | nil,
          company_industry: String.t() | nil,
          company_size: String.t() | nil,
          person_name: String.t() | nil,
          person_email: String.t() | nil,
          person_role: String.t() | nil,
          person_department: String.t() | nil,
          person_seniority: String.t() | nil,
          person_confidence: float(),
          person_source: String.t() | nil,
          person_verified: boolean(),
          visitor_id: String.t() | nil,
          started_at: DateTime.t() | nil,
          metadata: map()
        }
end
