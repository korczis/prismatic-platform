defmodule Sparkline.WebhookEvent do
  @moduledoc """
  Schema for tracking processed webhook events to ensure idempotency.
  """

  use Ecto.Schema
  import Ecto.Changeset

  schema "webhook_events" do
    field :event_id, :string
    field :provider, :string
    field :processed_at, :utc_datetime

    timestamps()
  end

  @doc false
  def changeset(webhook_event, attrs) do
    webhook_event
    |> cast(attrs, [:event_id, :provider, :processed_at])
    |> validate_required([:event_id, :provider, :processed_at])
    |> unique_constraint([:event_id, :provider])
  end

  @doc """
  Create a new webhook event record for tracking.
  """
  def new(event_id, provider) do
    %__MODULE__{
      event_id: event_id,
      provider: provider,
      processed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end
end
