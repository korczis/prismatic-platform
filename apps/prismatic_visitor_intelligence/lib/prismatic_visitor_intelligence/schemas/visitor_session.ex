defmodule PrismaticVisitorIntelligence.Schemas.VisitorSession do
  @moduledoc """
  Schema for visitor session data.

  Represents a single visitor session with engagement metrics,
  behavioral signals, and company association.
  """

  @enforce_keys [:session_id]
  defstruct [
    :session_id,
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
    :is_active,
    :referrer_domain,
    :company_profile_id,
    :company_domain,
    :company_name,
    :visitor_id,
    :started_at,
    :events,
    :metadata
  ]

  @type t :: %__MODULE__{
    session_id: String.t(),
    fingerprint: String.t() | nil,
    ip_address: String.t() | nil,
    user_agent: String.t() | nil,
    device_type: String.t() | nil,
    first_seen_at: NaiveDateTime.t() | nil,
    last_activity_at: NaiveDateTime.t() | nil,
    page_views: non_neg_integer(),
    total_duration_ms: non_neg_integer(),
    engagement_score: float(),
    intent_score: float(),
    is_active: boolean(),
    referrer_domain: String.t() | nil,
    company_profile_id: String.t() | nil,
    company_domain: String.t() | nil,
    company_name: String.t() | nil,
    visitor_id: String.t() | nil,
    started_at: NaiveDateTime.t() | nil,
    events: list() | nil,
    metadata: map() | nil
  }

  @doc """
  Create a new visitor session from attributes.
  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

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
      started_at: Map.get(attrs, :started_at, now),
      events: Map.get(attrs, :events, []),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  defp generate_session_id do
    "sess_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end
end
