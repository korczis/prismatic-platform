defmodule AppAiDrift.Core.Event do
  @moduledoc """
  Ecto schema for AI decision audit events stored in the events table.

  Used by `AppAiDrift.Storage.EventStore` for persisting decision audit trail
  events with automatic TTL management and partitioning support.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @timestamps_opts [type: :utc_datetime_usec, updated_at: false]

  schema "ai_drift_events" do
    field(:event_type, :string)
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:timestamp, :utc_datetime_usec)
    field(:payload, :map)
    field(:features, :map)
    field(:metadata, :map, default: %{})
    field(:confidence, :float)
    field(:outcome, :string)
    field(:baseline_version, :string)

    # Legacy fields for compatibility
    field(:decision_id, :string, virtual: true)
    field(:decision_type, :string, virtual: true)
    field(:ai_confidence, :float, virtual: true)
    field(:ai_recommendation, :string, virtual: true)
    field(:final_decision, :string, virtual: true)
    field(:raw_data, :map, virtual: true)
    field(:archived_at, :utc_datetime, virtual: true)

    timestamps(updated_at: false, type: :utc_datetime_usec)
  end

  @required_fields [:tenant_id, :system_id, :event_type, :timestamp, :payload]
  @optional_fields [
    :features,
    :metadata,
    :confidence,
    :outcome,
    :baseline_version
  ]

  @doc """
  Creates a changeset for an event.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    # Handle legacy field mapping
    attrs = map_legacy_fields(attrs)

    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_inclusion(:event_type, ~w(inference decision feedback baseline drift))
  end

  defp map_legacy_fields(attrs) do
    attrs
    |> maybe_map_field(:decision_id, :system_id)
    |> maybe_map_field(:decision_type, :event_type)
    |> maybe_map_field(:ai_confidence, :confidence)
    |> maybe_map_field(:raw_data, :payload)
  end

  defp maybe_map_field(attrs, from_key, to_key) do
    case Map.fetch(attrs, from_key) do
      {:ok, value} when not is_nil(value) ->
        attrs
        |> Map.put(to_key, Map.get(attrs, to_key, value))
        |> Map.delete(from_key)

      _ ->
        attrs
    end
  end
end
