defmodule Prismatic.Accounts.WorkspaceTrackingKey do
  @moduledoc """
  Schema for workspace-specific tracking keys used to authenticate
  visitor intelligence beacon endpoints.

  Each workspace can have multiple tracking keys for different purposes
  (e.g., production, staging, different domains).
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer(),
          workspace_id: String.t(),
          tracking_key: String.t(),
          name: String.t() | nil,
          active: boolean(),
          last_used_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "workspace_tracking_keys" do
    field :workspace_id, :string
    field :tracking_key, :string
    field :name, :string
    field :active, :boolean, default: true
    field :last_used_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a workspace tracking key.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(workspace_tracking_key, attrs) do
    workspace_tracking_key
    |> cast(attrs, [:workspace_id, :tracking_key, :name, :active, :last_used_at])
    |> validate_required([:workspace_id, :tracking_key])
    |> validate_length(:workspace_id, min: 1, max: 255)
    |> validate_length(:tracking_key, min: 32, max: 255)
    |> validate_length(:name, max: 255)
    |> unique_constraint(:tracking_key)
  end

  @doc """
  Generates a secure random tracking key.
  """
  @spec generate_tracking_key() :: String.t()
  def generate_tracking_key do
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
    |> String.replace(~r/[^A-Za-z0-9]/, "")
    |> String.slice(0, 48)
  end

  @doc """
  Updates the last_used_at timestamp for tracking usage.
  """
  @spec touch(t()) :: Ecto.Changeset.t()
  def touch(workspace_tracking_key) do
    change(workspace_tracking_key, %{last_used_at: DateTime.utc_now()})
  end
end
