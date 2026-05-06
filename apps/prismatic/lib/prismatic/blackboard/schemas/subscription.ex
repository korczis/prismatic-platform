defmodule Prismatic.Blackboard.Schemas.Subscription do
  @moduledoc """
  Ecto schema for `blackboard_subscriptions`. Durable subscriber registrations
  for asynchronous consumers (background agents, webhooks). Live LiveView
  socket subscriptions are ephemeral and not stored here.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  schema "blackboard_subscriptions" do
    field :board_id, Ecto.UUID
    field :subscriber_id, :string
    field :filter, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(struct, attrs) do
    struct
    |> cast(attrs, [:board_id, :subscriber_id, :filter])
    |> validate_required([:board_id, :subscriber_id])
    |> validate_length(:subscriber_id, min: 1, max: 200)
  end
end
