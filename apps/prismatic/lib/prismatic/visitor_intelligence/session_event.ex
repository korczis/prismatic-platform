defmodule Prismatic.VisitorIntelligence.SessionEvent do
  @moduledoc """
  Schema for session events with behavioral tracking.

  This schema captures granular visitor behavior including:
  - Page views and navigation
  - User interactions (clicks, scrolls, form submissions)
  - Content engagement metrics
  - Conversion tracking
  - Performance metrics

  Backed by TimescaleDB hypertable optimized for high-volume time-series data.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:event_id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @required_fields ~w(session_id event_type timestamp)a
  @optional_fields ~w(
    visitor_id event_category event_action event_label event_value
    page_url page_path page_title page_category
    element_id element_class element_text click_x click_y
    time_on_page_ms scroll_depth_percentage page_load_time_ms dom_ready_time_ms
    form_id form_name form_fields_completed form_fields_total form_submission_success
    content_id content_type content_interaction_type content_consumption_percentage
    conversion_type conversion_value conversion_currency
    experiment_id experiment_variant
    viewport_width viewport_height screen_width screen_height
    connection_type connection_speed
    custom_properties metadata
  )a

  @event_types ~w(
    pageview click scroll form_submit form_start form_abandon
    download video_play video_pause video_complete
    search share bookmark print
    error conversion custom
  )

  @event_categories ~w(navigation engagement conversion interaction performance error custom)
  @content_types ~w(blog video whitepaper demo webinar ebook infographic case_study product)
  @connection_types ~w(4g 3g 2g wifi ethernet unknown)
  @connection_speeds ~w(slow medium fast)

  schema "session_events" do
    # Foreign keys
    belongs_to :session, Prismatic.VisitorIntelligence.VisitorSession,
      foreign_key: :session_id,
      references: :session_id,
      type: :binary_id

    field :visitor_id, :binary_id

    # Event data
    field :event_type, :string
    field :event_category, :string
    field :event_action, :string
    field :event_label, :string
    field :event_value, :float

    # Page data
    field :page_url, :string
    field :page_path, :string
    field :page_title, :string
    field :page_category, :string

    # Interaction data
    field :element_id, :string
    field :element_class, :string
    field :element_text, :string
    field :click_x, :integer
    field :click_y, :integer

    # Performance metrics
    field :time_on_page_ms, :integer
    field :scroll_depth_percentage, :integer
    field :page_load_time_ms, :integer
    field :dom_ready_time_ms, :integer

    # Form tracking
    field :form_id, :string
    field :form_name, :string
    field :form_fields_completed, :integer
    field :form_fields_total, :integer
    field :form_submission_success, :boolean

    # Content engagement
    field :content_id, :string
    field :content_type, :string
    field :content_interaction_type, :string
    field :content_consumption_percentage, :integer

    # E-commerce/conversion
    field :conversion_type, :string
    field :conversion_value, :decimal
    field :conversion_currency, :string

    # A/B testing
    field :experiment_id, :string
    field :experiment_variant, :string

    # Device context
    field :viewport_width, :integer
    field :viewport_height, :integer
    field :screen_width, :integer
    field :screen_height, :integer

    # Network context
    field :connection_type, :string
    field :connection_speed, :string

    # Custom properties
    field :custom_properties, :map, default: %{}
    field :metadata, :map, default: %{}

    # Timestamp - critical for time-series
    field :timestamp, :utc_datetime

    # Only inserted_at (no updated_at for immutable events)
    field :inserted_at, :utc_datetime
  end

  @doc """
  Changeset for creating a session event.
  Events are immutable once created.
  """
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:event_type, @event_types)
    |> validate_inclusion(:event_category, @event_categories)
    |> validate_inclusion(:content_type, @content_types)
    |> validate_inclusion(:connection_type, @connection_types)
    |> validate_inclusion(:connection_speed, @connection_speeds)
    |> validate_performance_metrics()
    |> validate_scroll_depth()
    |> validate_content_consumption()
    |> validate_form_tracking()
    |> validate_screen_dimensions()
    |> set_event_category()
    |> set_inserted_at()
  end

  @doc """
  Creates a pageview event.
  """
  def pageview_changeset(attrs) do
    base_attrs =
      Map.merge(attrs, %{
        event_type: "pageview",
        event_category: "navigation"
      })

    %__MODULE__{}
    |> changeset(base_attrs)
  end

  @doc """
  Creates a click event.
  """
  def click_changeset(attrs) do
    base_attrs =
      Map.merge(attrs, %{
        event_type: "click",
        event_category: "interaction"
      })

    %__MODULE__{}
    |> changeset(base_attrs)
  end

  @doc """
  Creates a conversion event.
  """
  def conversion_changeset(attrs) do
    base_attrs =
      Map.merge(attrs, %{
        event_type: "conversion",
        event_category: "conversion"
      })

    %__MODULE__{}
    |> changeset(base_attrs)
    |> validate_required([:conversion_type])
  end

  @doc """
  Creates a form submission event.
  """
  def form_submission_changeset(attrs) do
    base_attrs =
      Map.merge(attrs, %{
        event_type: "form_submit",
        event_category: "engagement"
      })

    %__MODULE__{}
    |> changeset(base_attrs)
    |> validate_required([:form_id])
  end

  # Private functions

  defp validate_performance_metrics(changeset) do
    changeset
    |> validate_number(:time_on_page_ms, greater_than_or_equal_to: 0)
    |> validate_number(:page_load_time_ms, greater_than_or_equal_to: 0)
    |> validate_number(:dom_ready_time_ms, greater_than_or_equal_to: 0)
  end

  defp validate_scroll_depth(changeset) do
    validate_number(changeset, :scroll_depth_percentage,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
  end

  defp validate_content_consumption(changeset) do
    validate_number(changeset, :content_consumption_percentage,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
  end

  defp validate_form_tracking(changeset) do
    changeset
    |> validate_number(:form_fields_completed, greater_than_or_equal_to: 0)
    |> validate_number(:form_fields_total, greater_than_or_equal_to: 0)
    |> validate_form_field_consistency()
  end

  defp validate_form_field_consistency(changeset) do
    completed = get_field(changeset, :form_fields_completed)
    total = get_field(changeset, :form_fields_total)

    if completed && total && completed > total do
      add_error(changeset, :form_fields_completed, "cannot be greater than form_fields_total")
    else
      changeset
    end
  end

  defp validate_screen_dimensions(changeset) do
    changeset
    |> validate_number(:viewport_width, greater_than: 0)
    |> validate_number(:viewport_height, greater_than: 0)
    |> validate_number(:screen_width, greater_than: 0)
    |> validate_number(:screen_height, greater_than: 0)
    |> validate_number(:click_x, greater_than_or_equal_to: 0)
    |> validate_number(:click_y, greater_than_or_equal_to: 0)
  end

  defp set_event_category(changeset) do
    if get_field(changeset, :event_category) == nil do
      event_type = get_field(changeset, :event_type)
      category = infer_category(event_type)
      put_change(changeset, :event_category, category)
    else
      changeset
    end
  end

  defp infer_category(event_type) when event_type in ~w(pageview navigation), do: "navigation"

  defp infer_category(event_type) when event_type in ~w(click scroll search share bookmark),
    do: "interaction"

  defp infer_category(event_type) when event_type in ~w(form_submit form_start form_abandon),
    do: "engagement"

  defp infer_category(event_type) when event_type in ~w(download video_play video_complete),
    do: "engagement"

  defp infer_category("conversion"), do: "conversion"
  defp infer_category("error"), do: "error"
  defp infer_category(_), do: "custom"

  defp set_inserted_at(changeset) do
    if get_field(changeset, :inserted_at) == nil do
      put_change(changeset, :inserted_at, DateTime.utc_now() |> DateTime.truncate(:second))
    else
      changeset
    end
  end
end
