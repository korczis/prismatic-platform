defmodule AppAiDrift.Alerting.Alert do
  @moduledoc """
  Alert schema for drift detection system
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "alerts" do
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:alert_type, :string)
    field(:severity, :string)
    field(:name, :string)
    field(:description, :string)
    field(:threshold, :map)
    field(:conditions, :map)
    field(:webhook_url, :string)
    field(:email_recipients, {:array, :string})
    field(:slack_channel, :string)
    field(:enabled, :boolean, default: true)
    field(:status, :string, default: "active")
    field(:last_triggered_at, :utc_datetime)
    field(:trigger_count, :integer, default: 0)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime)
  end

  @required_fields [:system_id, :tenant_id, :alert_type, :severity, :name]
  @optional_fields [
    :description,
    :threshold,
    :conditions,
    :webhook_url,
    :email_recipients,
    :slack_channel,
    :enabled,
    :status,
    :last_triggered_at,
    :trigger_count,
    :metadata
  ]

  @alert_types ~w(drift_detected anomaly_detected model_degradation threshold_exceeded pattern_change)
  @severities ~w(low medium high critical)
  @statuses ~w(active triggered acknowledged resolved disabled)

  @doc false
  def changeset(alert, attrs) do
    alert
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:alert_type, @alert_types)
    |> validate_inclusion(:severity, @severities)
    |> validate_inclusion(:status, @statuses)
    |> validate_url(:webhook_url)
    |> validate_email_list(:email_recipients)
  end

  defp validate_url(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if value == nil or value == "" do
        []
      else
        case URI.parse(value) do
          %URI{scheme: scheme, host: host}
          when scheme in ["http", "https"] and not is_nil(host) ->
            []

          _ ->
            [{field, "must be a valid HTTP(S) URL"}]
        end
      end
    end)
  end

  defp validate_email_list(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if value == nil or value == [] do
        []
      else
        invalid_emails =
          value
          |> Enum.reject(&valid_email?/1)

        if Enum.empty?(invalid_emails) do
          []
        else
          [{field, "contains invalid email addresses: #{Enum.join(invalid_emails, ", ")}"}]
        end
      end
    end)
  end

  defp valid_email?(email) when is_binary(email) do
    # Simple email validation regex
    Regex.match?(~r/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/, email)
  end

  defp valid_email?(_), do: false
end
