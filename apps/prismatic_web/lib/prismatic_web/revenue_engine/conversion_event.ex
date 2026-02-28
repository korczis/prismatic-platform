defmodule PrismaticWeb.RevenueEngine.ConversionEvent do
  @moduledoc """
  Schema for tracking conversion events in the revenue optimization funnel.

  Tracks all user interactions and conversion events to enable:
  - Funnel analysis and optimization
  - Attribution tracking
  - A/B testing measurement
  - Customer journey mapping
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "conversion_events" do
    belongs_to(:user, PrismaticWeb.Accounts.User)

    field(:event_type, Ecto.Enum,
      values: [
        :page_view,
        :lead_capture,
        :trial_start,
        :subscription_create,
        :upgrade,
        :pricing_page_view,
        :feature_engagement,
        :support_interaction,
        :trial_extension,
        :cancellation,
        :reactivation
      ]
    )

    field(:page_path, :string)
    field(:referrer, :string)
    field(:utm_source, :string)
    field(:utm_medium, :string)
    field(:utm_campaign, :string)
    field(:utm_content, :string)

    field(:session_id, :string)
    field(:ip_address, :string)
    field(:user_agent, :string)

    field(:metadata, :map)
    field(:occurred_at, :utc_datetime)

    timestamps()
  end

  @type t :: %__MODULE__{
          id: binary() | nil,
          user_id: binary() | nil,
          event_type: atom() | nil,
          page_path: String.t() | nil,
          referrer: String.t() | nil,
          utm_source: String.t() | nil,
          utm_medium: String.t() | nil,
          utm_campaign: String.t() | nil,
          utm_content: String.t() | nil,
          session_id: String.t() | nil,
          ip_address: String.t() | nil,
          user_agent: String.t() | nil,
          metadata: map() | nil,
          occurred_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Creates a conversion event changeset for insertion.
  """
  @spec create(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> PrismaticWeb.Repo.insert()
  end

  @doc """
  Updates a conversion event with additional metadata.
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update(%__MODULE__{} = event, attrs) do
    event
    |> changeset(attrs)
    |> PrismaticWeb.Repo.update()
  end

  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = event, attrs) do
    event
    |> cast(attrs, [
      :user_id,
      :event_type,
      :page_path,
      :referrer,
      :utm_source,
      :utm_medium,
      :utm_campaign,
      :utm_content,
      :session_id,
      :ip_address,
      :user_agent,
      :metadata,
      :occurred_at
    ])
    |> validate_required([:event_type, :occurred_at])
    |> validate_inclusion(:event_type, [
      :page_view,
      :lead_capture,
      :trial_start,
      :subscription_create,
      :upgrade,
      :pricing_page_view,
      :feature_engagement,
      :support_interaction,
      :trial_extension,
      :cancellation,
      :reactivation
    ])
    |> validate_format(:utm_source, ~r/^[a-zA-Z0-9_.-]+$/,
      message: "must contain only alphanumeric characters, underscores, dots, and hyphens"
    )
    |> foreign_key_constraint(:user_id)
    |> prepare_changes(&add_default_occurred_at/1)
  end

  defp add_default_occurred_at(changeset) do
    case get_field(changeset, :occurred_at) do
      nil ->
        put_change(changeset, :occurred_at, DateTime.truncate(DateTime.utc_now(), :second))

      _ ->
        changeset
    end
  end
end
