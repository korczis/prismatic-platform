defmodule AppAiDrift.Schemas.WebhookDelivery do
  @moduledoc """
  Schema for tracking webhook delivery attempts.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_webhook_deliveries" do
    field(:webhook_url, :string)
    field(:payload, :map)
    # sent, failed, retrying
    field(:status, :string)
    field(:response_code, :integer)
    field(:attempts, :integer, default: 0)
    field(:last_error, :string)
    field(:delivered_at, :utc_datetime_usec)
    field(:retry_after, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(webhook_url payload status attempts)a
  @optional_fields ~w(response_code last_error delivered_at retry_after)a
  @statuses ~w(sent failed retrying pending)

  @doc """
  Creates a changeset for webhook delivery.
  """
  def changeset(delivery, attrs) do
    delivery
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:attempts, greater_than_or_equal_to: 0, less_than_or_equal_to: 10)
    |> validate_number(:response_code, greater_than_or_equal_to: 100, less_than: 600)
  end

  @doc """
  Updates delivery with success status.
  """
  def success_changeset(delivery, response_code) do
    delivery
    |> change(%{
      status: "sent",
      response_code: response_code,
      delivered_at: DateTime.utc_now(),
      last_error: nil
    })
  end

  @doc """
  Updates delivery with failure status.
  """
  def failure_changeset(delivery, error_message, retry_after_seconds \\ nil) do
    retry_after =
      if retry_after_seconds do
        DateTime.add(DateTime.utc_now(), retry_after_seconds, :second)
      end

    delivery
    |> change(%{
      status: if(delivery.attempts >= 3, do: "failed", else: "retrying"),
      attempts: delivery.attempts + 1,
      last_error: error_message,
      retry_after: retry_after
    })
  end
end
