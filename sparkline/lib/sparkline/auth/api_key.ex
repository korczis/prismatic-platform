defmodule Sparkline.Auth.ApiKey do
  @moduledoc """
  Schema for API keys.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "api_keys" do
    field :workspace_id, :binary_id
    field :created_by_id, :binary_id
    field :name, :string
    field :description, :string
    field :key_hash, :string
    field :key_prefix, :string
    field :last_used_at, :utc_datetime_usec
    field :last_used_ip, :string
    field :usage_count, :integer, default: 0
    field :expires_at, :utc_datetime_usec
    field :revoked_at, :utc_datetime_usec
    field :revoked_by_id, :binary_id
    field :revoked_reason, :string
    field :permissions, {:array, :string}, default: []
    field :rate_limit_per_minute, :integer, default: 60
    field :rate_limit_per_hour, :integer, default: 1000
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  def changeset(api_key, attrs) do
    # Ecto.Changeset.cast handles both string and atom keys
    api_key
    |> cast(attrs, [
      :workspace_id,
      :created_by_id,
      :name,
      :description,
      :key_hash,
      :key_prefix,
      :last_used_at,
      :last_used_ip,
      :usage_count,
      :expires_at,
      :revoked_at,
      :revoked_by_id,
      :revoked_reason,
      :permissions,
      :rate_limit_per_minute,
      :rate_limit_per_hour,
      :metadata
    ])
    |> validate_required([:workspace_id, :name, :key_hash, :key_prefix])
    |> validate_length(:name, min: 1, max: 100)
    |> validate_number(:rate_limit_per_minute, greater_than: 0)
    |> validate_number(:rate_limit_per_hour, greater_than: 0)
    |> unique_constraint(:key_hash)
    |> unique_constraint([:workspace_id, :name],
      name: :api_keys_workspace_id_name_unique_when_active,
      message: "An active API key with this name already exists for the workspace"
    )
  end
end
