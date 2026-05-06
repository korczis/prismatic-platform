defmodule Prismatic.Blackboard.Schemas.Entry do
  @moduledoc """
  Ecto schema for `blackboard_entries`.

  Entry type and status are stored as strings; the public domain layer
  converts to/from atoms with strict whitelisting.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @valid_types ~w(claim evidence hypothesis task decision conflict signal observation artifact human_note)
  @valid_statuses ~w(open resolved superseded rejected)

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  schema "blackboard_entries" do
    field :board_id, Ecto.UUID
    field :type, :string
    field :status, :string, default: "open"
    field :body, :map, default: %{}
    field :confidence, :float
    field :provenance, :map, default: %{}
    field :parent_entry_id, Ecto.UUID
    field :idempotency_key, :string
    field :resolved_at, :utc_datetime_usec
    field :resolution, :map

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(struct, attrs) do
    struct
    |> cast(attrs, [
      :board_id,
      :type,
      :status,
      :body,
      :confidence,
      :provenance,
      :parent_entry_id,
      :idempotency_key,
      :resolved_at,
      :resolution
    ])
    |> validate_required([:board_id, :type, :body])
    |> validate_inclusion(:type, @valid_types)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_confidence()
    |> validate_idempotency_key()
  end

  defp validate_confidence(changeset) do
    case get_change(changeset, :confidence) do
      nil ->
        changeset

      value when is_float(value) and value >= 0.0 and value <= 1.0 ->
        changeset

      _other ->
        add_error(changeset, :confidence, "must be a float between 0.0 and 1.0")
    end
  end

  defp validate_idempotency_key(changeset) do
    case get_change(changeset, :idempotency_key) do
      nil ->
        changeset

      "" ->
        add_error(changeset, :idempotency_key, "cannot be empty string")

      key when is_binary(key) and byte_size(key) > 200 ->
        add_error(changeset, :idempotency_key, "must be 200 chars or less")

      _other ->
        changeset
    end
  end

  def types, do: @valid_types
  def statuses, do: @valid_statuses
end
