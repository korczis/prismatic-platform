defmodule Prismatic.VisitorIntelligence.Schemas.SessionEvent do
  @moduledoc """
  Ecto schema for session events.

  Tracks individual events within a visitor session, such as
  page views, clicks, form submissions, and other interactions.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @timestamps_opts [type: :utc_datetime]

  schema "visitor_session_events" do
    field :session_id, :string
    field :event_type, :string
    field :event_name, :string
    field :page_url, :string
    field :page_title, :string
    field :referrer_url, :string
    field :time_on_page_ms, :integer
    field :scroll_depth, :integer
    field :event_data, :map, default: %{}
    field :metadata, :map, default: %{}
    field :timestamp, :utc_datetime

    timestamps()
  end

  @required_fields [:session_id, :event_type]
  @optional_fields [
    :event_name,
    :page_url,
    :page_title,
    :referrer_url,
    :time_on_page_ms,
    :scroll_depth,
    :event_data,
    :metadata,
    :timestamp
  ]

  @doc """
  Creates a changeset for a session event.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:session_id, max: 255)
    |> validate_length(:event_type, max: 100)
    |> validate_number(:time_on_page_ms, greater_than_or_equal_to: 0)
    |> validate_number(:scroll_depth, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> set_default_timestamp()
  end

  defp set_default_timestamp(changeset) do
    case get_field(changeset, :timestamp) do
      nil -> put_change(changeset, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
      _ -> changeset
    end
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          session_id: String.t(),
          event_type: String.t(),
          event_name: String.t() | nil,
          page_url: String.t() | nil,
          page_title: String.t() | nil,
          referrer_url: String.t() | nil,
          time_on_page_ms: non_neg_integer() | nil,
          scroll_depth: non_neg_integer() | nil,
          event_data: map(),
          metadata: map(),
          timestamp: DateTime.t() | nil
        }
end
