defmodule Prismatic.OSINT.Investigation do
  @moduledoc """
  Temporary legacy Investigation schema to match existing osint_investigations table.
  This allows tests to run while we work on the full implementation.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "osint_investigations" do
    field :investigation_id, :string
    field :target_name, :string
    field :target_location, :string
    field :investigation_type, :string
    field :status, :string, default: "pending"
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :error_message, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :investigation_id,
      :target_name,
      :target_location,
      :investigation_type,
      :status,
      :started_at,
      :completed_at,
      :error_message,
      :metadata
    ])
    |> validate_required([:investigation_id, :target_name, :investigation_type])
    |> unique_constraint(:investigation_id)
  end
end