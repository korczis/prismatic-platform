defmodule PrismaticVisitorIntelligence.Schemas.VisitorSession do
  @moduledoc """
  Ecto schema for visitor sessions.

  A session represents a unique visitor identified by IP + User Agent fingerprint.
  Sessions aggregate multiple events and enrichment data.

  ## Fields

  - `session_id` - Deterministic hash of IP + User Agent
  - `ip_address` - Visitor's IP address (normalized)
  - `ip_version` - IPv4 or IPv6
  - `user_agent` - Browser user agent string
  - `first_seen_at` - First event timestamp
  - `last_seen_at` - Last event timestamp
  - `page_views` - Total page views in session
  - `engagement_score` - Calculated engagement (0.0-1.0)
  - `intent_score` - Purchase/conversion intent (0.0-1.0)
  - `status` - Session status (active, idle, completed)
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticVisitorIntelligence.Schemas.{VisitorEvent, CompanyProfile, VisitorEnrichment}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          session_id: String.t(),
          ip_address: String.t(),
          ip_version: atom(),
          user_agent: String.t(),
          user_agent_parsed: map(),
          first_seen_at: DateTime.t(),
          last_seen_at: DateTime.t(),
          page_views: non_neg_integer(),
          unique_pages: non_neg_integer(),
          total_time_seconds: non_neg_integer(),
          engagement_score: float(),
          intent_score: float(),
          status: atom(),
          referrer_domain: String.t() | nil,
          entry_page: String.t() | nil,
          exit_page: String.t() | nil,
          country_code: String.t() | nil,
          region: String.t() | nil,
          city: String.t() | nil,
          metadata: map(),
          company_profile_id: Ecto.UUID.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @statuses [:active, :idle, :completed, :anonymous, :identified]
  @ip_versions [:ipv4, :ipv6]

  schema "visitor_sessions" do
    field :session_id, :string
    field :ip_address, :string
    field :ip_version, Ecto.Enum, values: @ip_versions, default: :ipv4
    field :user_agent, :string
    field :user_agent_parsed, :map, default: %{}
    field :first_seen_at, :utc_datetime
    field :last_seen_at, :utc_datetime
    field :page_views, :integer, default: 0
    field :unique_pages, :integer, default: 0
    field :total_time_seconds, :integer, default: 0
    field :engagement_score, :float, default: 0.0
    field :intent_score, :float, default: 0.0
    field :status, Ecto.Enum, values: @statuses, default: :active
    field :referrer_domain, :string
    field :entry_page, :string
    field :exit_page, :string
    field :country_code, :string
    field :region, :string
    field :city, :string
    field :metadata, :map, default: %{}

    belongs_to :company_profile, CompanyProfile
    has_many :events, VisitorEvent, foreign_key: :session_id, references: :session_id
    has_one :enrichment, VisitorEnrichment, foreign_key: :session_id, references: :session_id

    timestamps(type: :utc_datetime)
  end

  @required_fields [:session_id, :ip_address, :user_agent]
  @optional_fields [
    :ip_version,
    :user_agent_parsed,
    :first_seen_at,
    :last_seen_at,
    :page_views,
    :unique_pages,
    :total_time_seconds,
    :engagement_score,
    :intent_score,
    :status,
    :referrer_domain,
    :entry_page,
    :exit_page,
    :country_code,
    :region,
    :city,
    :metadata,
    :company_profile_id
  ]

  @doc """
  Creates a changeset for a new session.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(session, attrs) do
    session
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:session_id, min: 10, max: 100)
    |> validate_ip_address()
    |> validate_number(:engagement_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:page_views, greater_than_or_equal_to: 0)
    |> unique_constraint(:session_id, name: :visitor_sessions_session_id_index)
    |> set_defaults()
  end

  @doc """
  Creates a changeset for updating session metrics.
  """
  @spec update_metrics_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_metrics_changeset(session, attrs) do
    session
    |> cast(attrs, [
      :page_views,
      :unique_pages,
      :total_time_seconds,
      :engagement_score,
      :intent_score,
      :last_seen_at,
      :exit_page,
      :status
    ])
    |> validate_number(:engagement_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:intent_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Creates a changeset for associating a company.
  """
  @spec associate_company_changeset(t(), Ecto.UUID.t()) :: Ecto.Changeset.t()
  def associate_company_changeset(session, company_id) do
    session
    |> cast(%{company_profile_id: company_id, status: :identified}, [:company_profile_id, :status])
  end

  # Private functions

  defp validate_ip_address(changeset) do
    validate_change(changeset, :ip_address, fn :ip_address, ip ->
      case :inet.parse_address(String.to_charlist(ip)) do
        {:ok, _} -> []
        {:error, _} -> [ip_address: "is not a valid IP address"]
      end
    end)
  end

  defp set_defaults(changeset) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    changeset
    |> put_change_if_nil(:first_seen_at, now)
    |> put_change_if_nil(:last_seen_at, now)
    |> detect_ip_version()
  end

  defp detect_ip_version(changeset) do
    case get_field(changeset, :ip_address) do
      nil ->
        changeset

      ip ->
        version = if String.contains?(ip, ":"), do: :ipv6, else: :ipv4
        put_change(changeset, :ip_version, version)
    end
  end

  defp put_change_if_nil(changeset, field, value) do
    if is_nil(get_field(changeset, field)) do
      put_change(changeset, field, value)
    else
      changeset
    end
  end

  # Query helpers

  @doc """
  Returns active sessions (seen in last 30 minutes).
  """
  @spec active_sessions_query() :: Ecto.Query.t()
  def active_sessions_query do
    import Ecto.Query
    threshold = DateTime.add(DateTime.utc_now(), -30, :minute)

    from(s in __MODULE__,
      where: s.last_seen_at > ^threshold and s.status == :active
    )
  end

  @doc """
  Returns sessions for a company.
  """
  @spec company_sessions_query(Ecto.UUID.t()) :: Ecto.Query.t()
  def company_sessions_query(company_id) do
    import Ecto.Query

    from(s in __MODULE__,
      where: s.company_profile_id == ^company_id,
      order_by: [desc: s.last_seen_at]
    )
  end

  @doc """
  Returns high-intent sessions.
  """
  @spec high_intent_sessions_query(float()) :: Ecto.Query.t()
  def high_intent_sessions_query(threshold \\ 0.7) do
    import Ecto.Query

    from(s in __MODULE__,
      where: s.intent_score >= ^threshold,
      order_by: [desc: s.intent_score]
    )
  end
end
