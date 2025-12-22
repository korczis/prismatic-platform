defmodule Prismatic.VisitorIntelligence.VisitorSession do
  @moduledoc """
  Schema for visitor sessions with B2B intelligence tracking.

  This schema represents a visitor session with comprehensive tracking including:
  - Company identification and enrichment
  - Behavioral scoring (engagement and intent)
  - Geographic and device information
  - UTM and traffic source tracking
  - GDPR compliance fields

  Backed by TimescaleDB hypertable for time-series optimization.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:session_id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @required_fields ~w(fingerprint ip_address first_seen_at last_activity_at)a
  @optional_fields ~w(
    visitor_id company_profile_id user_agent
    country_code region city timezone latitude longitude
    device_type os browser screen_resolution
    page_views total_duration_ms bounce_rate engagement_score intent_score intent_classification
    company_name company_domain company_industry company_size company_revenue_range company_confidence
    person_name person_email person_role person_department person_seniority
    person_linkedin_url person_phone person_confidence person_source
    person_enriched_at person_enrichment_provider person_verified person_verification_method
    utm_source utm_medium utm_campaign utm_term utm_content
    referrer_url referrer_domain traffic_source
    consent_given consent_timestamp data_retention_expires_at
    metadata tags session_ended_at is_active
  )a

  @intent_classifications ~w(hot warm cool cold)
  @device_types ~w(desktop mobile tablet bot unknown)
  @traffic_sources ~w(direct organic paid social referral email unknown)

  schema "visitor_sessions" do
    # Core identification
    field :fingerprint, :string
    field :visitor_id, :binary_id
    field :company_profile_id, :binary_id

    # Network data
    field :ip_address, EctoNetwork.INET
    field :user_agent, :string

    # Geographic data
    field :country_code, :string
    field :region, :string
    field :city, :string
    field :timezone, :string
    field :latitude, :float
    field :longitude, :float

    # Device data
    field :device_type, :string
    field :os, :string
    field :browser, :string
    field :screen_resolution, :string

    # Session metrics
    field :page_views, :integer, default: 0
    field :total_duration_ms, :integer, default: 0
    field :bounce_rate, :float
    field :engagement_score, :float, default: 0.0
    field :intent_score, :float, default: 0.0
    field :intent_classification, :string

    # Company identification (RB2B-style)
    field :company_name, :string
    field :company_domain, :string
    field :company_industry, :string
    field :company_size, :string
    field :company_revenue_range, :string
    field :company_confidence, :float

    # Person identification
    field :person_name, :string
    field :person_email, :string
    field :person_role, :string
    field :person_department, :string
    field :person_seniority, :string
    field :person_linkedin_url, :string
    field :person_phone, :string

    # Person enrichment metadata
    field :person_confidence, :float, default: 0.0
    field :person_source, :string
    field :person_enriched_at, :utc_datetime
    field :person_enrichment_provider, :string

    # Person verification
    field :person_verified, :boolean, default: false
    field :person_verification_method, :string

    # UTM tracking
    field :utm_source, :string
    field :utm_medium, :string
    field :utm_campaign, :string
    field :utm_term, :string
    field :utm_content, :string

    # Traffic source
    field :referrer_url, :string
    field :referrer_domain, :string
    field :traffic_source, :string

    # GDPR compliance
    field :consent_given, :boolean, default: false
    field :consent_timestamp, :utc_datetime
    field :data_retention_expires_at, :utc_datetime

    # Metadata
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []

    # Session lifecycle
    field :first_seen_at, :utc_datetime
    field :last_activity_at, :utc_datetime
    field :session_ended_at, :utc_datetime
    field :is_active, :boolean, default: true

    # Associations
    has_many :events, Prismatic.VisitorIntelligence.SessionEvent,
      foreign_key: :session_id,
      references: :session_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating or updating a visitor session.
  """
  def changeset(session, attrs) do
    session
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:intent_classification, @intent_classifications)
    |> validate_inclusion(:device_type, @device_types)
    |> validate_inclusion(:traffic_source, @traffic_sources)
    |> validate_number(:engagement_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:company_confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:person_confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:bounce_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:page_views, greater_than_or_equal_to: 0)
    |> validate_number(:total_duration_ms, greater_than_or_equal_to: 0)
    |> validate_coordinates()
    |> classify_intent()
    |> determine_traffic_source()
    |> set_data_retention()
  end

  @doc """
  Updates session metrics (engagement score, intent score, etc.)
  """
  def update_metrics(session, attrs) do
    session
    |> cast(attrs, [
      :page_views,
      :total_duration_ms,
      :bounce_rate,
      :engagement_score,
      :intent_score
    ])
    |> validate_number(:engagement_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> classify_intent()
    |> put_change(:last_activity_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Marks a session as ended.
  """
  def end_session(session) do
    session
    |> change()
    |> put_change(:is_active, false)
    |> put_change(:session_ended_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Updates company enrichment data.
  """
  def update_company_data(session, company_data) do
    session
    |> cast(company_data, [
      :company_name,
      :company_domain,
      :company_industry,
      :company_size,
      :company_revenue_range,
      :company_confidence,
      :company_profile_id
    ])
    |> validate_number(:company_confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
  end

  @doc """
  Updates person identification data.
  """
  def update_person_data(session, person_data) do
    session
    |> cast(person_data, [
      :person_name,
      :person_email,
      :person_role,
      :person_department,
      :person_seniority,
      :person_linkedin_url,
      :person_phone,
      :person_confidence,
      :person_source,
      :person_enriched_at,
      :person_enrichment_provider,
      :person_verified,
      :person_verification_method
    ])
    |> validate_number(:person_confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> put_change(:person_enriched_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  # Private functions

  defp validate_coordinates(changeset) do
    changeset
    |> validate_number(:latitude, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:longitude, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
  end

  defp classify_intent(changeset) do
    case get_field(changeset, :intent_score) do
      nil -> changeset
      score when score >= 0.8 -> put_change(changeset, :intent_classification, "hot")
      score when score >= 0.6 -> put_change(changeset, :intent_classification, "warm")
      score when score >= 0.4 -> put_change(changeset, :intent_classification, "cool")
      _ -> put_change(changeset, :intent_classification, "cold")
    end
  end

  defp determine_traffic_source(changeset) do
    cond do
      # Already set
      get_field(changeset, :traffic_source) != nil ->
        changeset

      # Direct traffic (no referrer)
      get_field(changeset, :referrer_url) in [nil, ""] ->
        put_change(changeset, :traffic_source, "direct")

      # Check UTM parameters
      get_field(changeset, :utm_source) != nil ->
        put_change(changeset, :traffic_source, "paid")

      # Check referrer domain
      true ->
        domain = get_field(changeset, :referrer_domain)
        classify_referrer(changeset, domain)
    end
  end

  defp classify_referrer(changeset, domain) when is_binary(domain) do
    cond do
      String.contains?(domain, ["google.", "bing.", "yahoo.", "duckduckgo.", "baidu."]) ->
        put_change(changeset, :traffic_source, "organic")

      String.contains?(domain, ["facebook.", "twitter.", "linkedin.", "instagram.", "youtube."]) ->
        put_change(changeset, :traffic_source, "social")

      String.contains?(domain, ["gmail.", "outlook.", "yahoo.mail"]) ->
        put_change(changeset, :traffic_source, "email")

      true ->
        put_change(changeset, :traffic_source, "referral")
    end
  end

  defp classify_referrer(changeset, _), do: put_change(changeset, :traffic_source, "unknown")

  defp set_data_retention(changeset) do
    if get_field(changeset, :data_retention_expires_at) == nil do
      # Default 90 days retention per GDPR
      expires_at =
        DateTime.utc_now()
        |> DateTime.add(90 * 24 * 60 * 60, :second)
        |> DateTime.truncate(:second)

      put_change(changeset, :data_retention_expires_at, expires_at)
    else
      changeset
    end
  end
end
