defmodule Prismatic.OSINT.CzechLegal.Alert do
  @moduledoc """
  Ecto schema for Czech legal alerts.

  Monitors Czech court cases, entities, and courts for specified conditions and triggers
  notifications when conditions are met. Supports multiple alert types including new case
  notifications, case updates, document filings, entity mentions, deadlines, and custom alerts.

  ## Alert Types

  - `:new_case` - Alert when a new case is filed
  - `:case_update` - Alert when an existing case is updated
  - `:document_filed` - Alert when a new document is filed
  - `:entity_mentioned` - Alert when a specific entity is mentioned
  - `:deadline` - Alert for upcoming deadlines
  - `:custom` - Custom alert based on complex conditions

  ## Priority Levels

  - `:low` - Non-urgent informational alerts
  - `:normal` - Standard priority alerts (default)
  - `:high` - Important alerts requiring attention
  - `:critical` - Urgent alerts requiring immediate action

  ## Fields

  ### Alert Configuration
  - `alert_type` - Type of alert (see alert types above)
  - `alert_name` - Human-readable name for the alert
  - `description` - Detailed description of what the alert monitors
  - `conditions` - Map of conditions that trigger the alert
  - `priority` - Priority level of the alert

  ### Alert Targets
  - `case_id` - Optional reference to specific court case
  - `entity_id` - Optional reference to specific entity
  - `court_id` - Optional reference to specific court
  - `investigation_id` - Required reference to parent investigation

  ### Alert State
  - `is_active` - Whether the alert is currently active
  - `is_fired` - Whether the alert has been fired
  - `fired_at` - When the alert was first fired
  - `fired_count` - Number of times the alert has been fired
  - `last_fired_at` - When the alert was last fired

  ### Alert Results
  - `matched_data` - Data that matched the alert conditions
  - `result_message` - Human-readable message about the alert result

  ### Notification Settings
  - `notification_channels` - Map of notification channels (email, SMS, etc.)
  - `notification_recipients` - Map of recipients per channel
  - `notified_at` - When notifications were last sent

  ### Scheduling
  - `check_frequency_minutes` - How often to check conditions (default: 60)
  - `last_checked_at` - When conditions were last checked
  - `next_check_at` - When to check conditions next

  ### Metadata
  - `metadata` - Additional flexible metadata

  ## Examples

      # Create new case alert
      %Alert{}
      |> Alert.changeset(%{
        investigation_id: investigation.id,
        alert_type: "new_case",
        alert_name: "New bankruptcy cases",
        conditions: %{
          "case_type" => "bankruptcy",
          "debtor_name_contains" => "ACME Corp"
        },
        priority: "high",
        check_frequency_minutes: 30
      })
      |> Repo.insert()

      # Create entity mention alert
      %Alert{}
      |> Alert.changeset(%{
        investigation_id: investigation.id,
        entity_id: entity.id,
        alert_type: "entity_mentioned",
        alert_name: "John Doe mentions",
        conditions: %{
          "entity_name" => "John Doe",
          "document_types" => ["ruling", "judgment"]
        },
        priority: "critical"
      })
      |> Repo.insert()

      # Query active alerts
      from(a in Alert,
        where: a.is_active == true and a.next_check_at <= ^DateTime.utc_now() |> DateTime.truncate(:second))
      |> Repo.all()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          investigation_id: Ecto.UUID.t(),
          alert_type: alert_type(),
          alert_name: String.t(),
          description: String.t() | nil,
          conditions: map(),
          priority: priority(),
          case_id: Ecto.UUID.t() | nil,
          # entity_id: Ecto.UUID.t() | nil,
          # Note: CourtEntity schema integration pending - see migration 20251107000002
          court_id: Ecto.UUID.t() | nil,
          is_active: boolean(),
          is_fired: boolean(),
          fired_at: DateTime.t() | nil,
          fired_count: integer(),
          last_fired_at: DateTime.t() | nil,
          matched_data: map() | nil,
          result_message: String.t() | nil,
          notification_channels: map(),
          notification_recipients: map(),
          notified_at: DateTime.t() | nil,
          check_frequency_minutes: integer(),
          last_checked_at: DateTime.t() | nil,
          next_check_at: DateTime.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type alert_type ::
          :new_case | :case_update | :document_filed | :entity_mentioned | :deadline | :custom
  @type priority :: :low | :normal | :high | :critical

  schema "czech_alerts" do
    belongs_to :investigation, Prismatic.OSINT.Investigation
    belongs_to :case, Prismatic.OSINT.CzechLegal.CourtCase
    # NOTE: CourtEntity schema needs to be created - migration exists but schema is missing
    # belongs_to :entity, Prismatic.OSINT.CzechLegal.CourtEntity
    belongs_to :court, Prismatic.OSINT.CzechLegal.Court

    # Alert configuration
    field :alert_type, Ecto.Enum,
      values: [:new_case, :case_update, :document_filed, :entity_mentioned, :deadline, :custom]

    field :alert_name, :string
    field :description, :string

    # Alert conditions
    field :conditions, :map, default: %{}

    field :priority, Ecto.Enum,
      values: [:low, :normal, :high, :critical],
      default: :normal

    # Alert state
    field :is_active, :boolean, default: true
    field :is_fired, :boolean, default: false
    field :fired_at, :utc_datetime_usec
    field :fired_count, :integer, default: 0
    field :last_fired_at, :utc_datetime_usec

    # Alert result
    field :matched_data, :map
    field :result_message, :string

    # Notification settings
    field :notification_channels, :map, default: %{}
    field :notification_recipients, :map, default: %{}
    field :notified_at, :utc_datetime_usec

    # Scheduling
    field :check_frequency_minutes, :integer, default: 60
    field :last_checked_at, :utc_datetime_usec
    field :next_check_at, :utc_datetime_usec

    # Metadata
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating an alert.

  ## Required Fields
  - `investigation_id` - Parent investigation
  - `alert_type` - Type of alert to create
  - `alert_name` - Name for the alert
  - `conditions` - Conditions that trigger the alert

  ## Optional Fields
  - `description` - Alert description
  - `priority` - Alert priority (default: :normal)
  - `case_id` - Specific case to monitor
  - `entity_id` - Specific entity to monitor
  - `court_id` - Specific court to monitor
  - `check_frequency_minutes` - Check frequency (default: 60)
  - `notification_channels` - How to notify
  - `notification_recipients` - Who to notify

  ## Examples

      iex> alias Prismatic.OSINT.CzechLegal.Alert
      iex> cs = Alert.changeset(%Alert{}, %{
      ...>   investigation_id: "123e4567-e89b-12d3-a456-426614174000",
      ...>   alert_type: "new_case",
      ...>   alert_name: "Bankruptcy alerts",
      ...>   conditions: %{"case_type" => "bankruptcy"}
      ...> })
      iex> cs.valid?
      true
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(alert \\ %__MODULE__{}, attrs) do
    alert
    |> cast(attrs, [
      :investigation_id,
      :case_id,
      # :entity_id,  # Note: CourtEntity schema integration pending
      :court_id,
      :alert_type,
      :alert_name,
      :description,
      :conditions,
      :priority,
      :is_active,
      :is_fired,
      :fired_at,
      :fired_count,
      :last_fired_at,
      :matched_data,
      :result_message,
      :notification_channels,
      :notification_recipients,
      :notified_at,
      :check_frequency_minutes,
      :last_checked_at,
      :next_check_at,
      :metadata
    ])
    |> validate_required([
      :investigation_id,
      :alert_type,
      :alert_name,
      :conditions
    ])
    |> validate_length(:alert_name, min: 3, max: 255)
    |> validate_number(:check_frequency_minutes, greater_than: 0)
    |> validate_number(:fired_count, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:investigation_id)
    |> foreign_key_constraint(:case_id)
    # |> foreign_key_constraint(:entity_id)
    # Note: CourtEntity schema integration pending
    |> foreign_key_constraint(:court_id)
    |> set_next_check_if_needed()
  end

  # Set next_check_at if not already set.
  # Calculates next check time based on check_frequency_minutes.
  @spec set_next_check_if_needed(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp set_next_check_if_needed(changeset) do
    case {get_field(changeset, :next_check_at), get_change(changeset, :is_active)} do
      {nil, true} ->
        frequency = get_field(changeset, :check_frequency_minutes, 60)

        next_check =
          DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), frequency * 60, :second)

        put_change(changeset, :next_check_at, next_check)

      {nil, _} ->
        put_change(changeset, :next_check_at, DateTime.utc_now() |> DateTime.truncate(:second))

      _ ->
        changeset
    end
  end

  @doc """
  Get all active alerts that need checking.

  Returns alerts where:
  - Alert is active
  - next_check_at is in the past or null
  """
  @spec needs_checking() :: Ecto.Query.t()
  def needs_checking do
    import Ecto.Query

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    from a in __MODULE__,
      where: a.is_active == true and (is_nil(a.next_check_at) or a.next_check_at <= ^now),
      order_by: [desc: a.priority, asc: a.next_check_at]
  end

  @doc """
  Get alerts by priority.
  """
  @spec by_priority(priority()) :: Ecto.Query.t()
  def by_priority(priority) do
    import Ecto.Query

    from a in __MODULE__,
      where: a.priority == ^priority and a.is_active == true,
      order_by: [desc: a.fired_count, asc: a.last_checked_at]
  end

  @doc """
  Get fired alerts.
  """
  @spec fired_alerts() :: Ecto.Query.t()
  def fired_alerts do
    import Ecto.Query

    from a in __MODULE__,
      where: a.is_fired == true,
      order_by: [desc: a.last_fired_at]
  end

  @doc """
  Get alerts for a specific investigation.
  """
  @spec for_investigation(Ecto.UUID.t()) :: Ecto.Query.t()
  def for_investigation(investigation_id) do
    import Ecto.Query

    from a in __MODULE__,
      where: a.investigation_id == ^investigation_id,
      order_by: [desc: a.priority, asc: a.alert_name]
  end
end
