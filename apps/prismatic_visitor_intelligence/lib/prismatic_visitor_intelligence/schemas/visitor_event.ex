defmodule PrismaticVisitorIntelligence.Schemas.VisitorEvent do
  @moduledoc """
  Ecto schema for visitor events.

  Events represent individual actions (page views, clicks, form submissions).
  Multiple events are aggregated into a session.

  ## Fields

  - `event_id` - Unique event identifier
  - `session_id` - Reference to parent session
  - `event_type` - Type of event (pageview, click, form, scroll, etc.)
  - `page_url` - URL of the page
  - `page_title` - Title of the page
  - `referrer` - Referrer URL
  - `timestamp` - Event timestamp
  - `metadata` - Additional event data
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticVisitorIntelligence.Schemas.VisitorSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          event_id: String.t(),
          session_id: String.t(),
          event_type: atom(),
          page_url: String.t(),
          page_path: String.t() | nil,
          page_title: String.t() | nil,
          referrer: String.t() | nil,
          referrer_domain: String.t() | nil,
          timestamp: DateTime.t(),
          time_on_page_seconds: non_neg_integer() | nil,
          scroll_depth_percent: non_neg_integer() | nil,
          click_target: String.t() | nil,
          form_id: String.t() | nil,
          utm_source: String.t() | nil,
          utm_medium: String.t() | nil,
          utm_campaign: String.t() | nil,
          utm_term: String.t() | nil,
          utm_content: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t()
        }

  @event_types [:pageview, :click, :form_submit, :form_start, :scroll, :video_play, :download, :outbound_click, :custom]

  schema "visitor_events" do
    field :event_id, :string
    field :session_id, :binary_id
    field :event_type, Ecto.Enum, values: @event_types, default: :pageview
    field :page_url, :string
    field :page_path, :string
    field :page_title, :string
    field :referrer, :string
    field :referrer_domain, :string
    field :timestamp, :utc_datetime
    field :time_on_page_seconds, :integer
    field :scroll_depth_percent, :integer
    field :click_target, :string
    field :form_id, :string
    field :utm_source, :string
    field :utm_medium, :string
    field :utm_campaign, :string
    field :utm_term, :string
    field :utm_content, :string
    field :metadata, :map, default: %{}

    # Add association to VisitorSession
    belongs_to :visitor_session, VisitorSession,
               foreign_key: :session_id,
               references: :session_id,
               define_field: false

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @required_fields [:event_id, :session_id, :page_url, :timestamp]
  @optional_fields [
    :event_type,
    :page_path,
    :page_title,
    :referrer,
    :referrer_domain,
    :time_on_page_seconds,
    :scroll_depth_percent,
    :click_target,
    :form_id,
    :utm_source,
    :utm_medium,
    :utm_campaign,
    :utm_term,
    :utm_content,
    :metadata
  ]

  @doc """
  Creates a changeset for a new event.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:event_id, min: 10, max: 50)
    |> validate_length(:session_id, min: 10, max: 100)
    |> validate_url(:page_url)
    |> validate_number(:scroll_depth_percent, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:time_on_page_seconds, greater_than_or_equal_to: 0)
    |> unique_constraint(:event_id, name: :visitor_events_event_id_index)
    |> extract_utm_params()
    |> extract_page_path()
    |> extract_referrer_domain()
  end

  @doc """
  Creates a pageview event struct.
  """
  @spec new_pageview(map()) :: map()
  def new_pageview(attrs) do
    attrs
    |> Map.put(:event_type, :pageview)
    |> Map.put_new(:event_id, generate_event_id())
    |> Map.put_new(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Creates a click event struct.
  """
  @spec new_click(map()) :: map()
  def new_click(attrs) do
    attrs
    |> Map.put(:event_type, :click)
    |> Map.put_new(:event_id, generate_event_id())
    |> Map.put_new(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Creates a form submission event struct.
  """
  @spec new_form_submit(map()) :: map()
  def new_form_submit(attrs) do
    attrs
    |> Map.put(:event_type, :form_submit)
    |> Map.put_new(:event_id, generate_event_id())
    |> Map.put_new(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  # Private functions

  defp validate_url(changeset, field) do
    validate_change(changeset, field, fn _field, value ->
      case URI.parse(value) do
        %URI{scheme: scheme} when scheme in ["http", "https"] -> []
        %URI{host: host} when not is_nil(host) -> []
        _ -> [{field, "must be a valid URL"}]
      end
    end)
  end

  defp extract_utm_params(changeset) do
    case get_field(changeset, :page_url) do
      nil ->
        changeset

      url ->
        uri = URI.parse(url)
        params = URI.decode_query(uri.query || "")

        changeset
        |> put_change_if_present(:utm_source, Map.get(params, "utm_source"))
        |> put_change_if_present(:utm_medium, Map.get(params, "utm_medium"))
        |> put_change_if_present(:utm_campaign, Map.get(params, "utm_campaign"))
        |> put_change_if_present(:utm_term, Map.get(params, "utm_term"))
        |> put_change_if_present(:utm_content, Map.get(params, "utm_content"))
    end
  end

  defp extract_page_path(changeset) do
    case get_field(changeset, :page_url) do
      nil ->
        changeset

      url ->
        uri = URI.parse(url)
        put_change(changeset, :page_path, uri.path || "/")
    end
  end

  defp extract_referrer_domain(changeset) do
    case get_field(changeset, :referrer) do
      nil ->
        changeset

      referrer ->
        uri = URI.parse(referrer)
        put_change(changeset, :referrer_domain, uri.host)
    end
  end

  defp put_change_if_present(changeset, _field, nil), do: changeset
  defp put_change_if_present(changeset, field, value), do: put_change(changeset, field, value)

  defp generate_event_id do
    "evt_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end
end
