defmodule Sparkline.Workspace.Membership do
  @moduledoc """
  User-Workspace relationship with role-based permissions.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "workspace_memberships" do
    field :role, :string, default: "member"
    field :permissions, {:array, :string}, default: []
    field :invited_at, :utc_datetime
    field :accepted_at, :utc_datetime
    # Map to the actual database column name
    field :revoked_at, :utc_datetime, source: :deactivated_at

    belongs_to :user, Sparkline.Auth.User
    belongs_to :workspace, Sparkline.Workspace.Workspace
    belongs_to :invited_by, Sparkline.Auth.User
    # Note: No revoked_by_id column in the database migration

    timestamps(type: :utc_datetime_usec)
  end

  @roles ["owner", "admin", "member", "viewer"]
  @permissions [
    "workspace.manage",
    "members.manage",
    "api_keys.manage",
    "analyses.create",
    "analyses.view",
    "analyses.delete",
    "billing.manage",
    "settings.manage"
  ]

  @doc false
  def changeset(membership, attrs) do
    membership
    |> cast(attrs, [
      :role,
      :permissions,
      :user_id,
      :workspace_id,
      :invited_by_id,
      :invited_at,
      :accepted_at,
      :revoked_at
    ])
    |> validate_required([:role, :user_id, :workspace_id])
    |> validate_inclusion(:role, @roles)
    |> validate_subset(:permissions, @permissions)
    |> foreign_key_constraint(:user_id)
    |> foreign_key_constraint(:workspace_id)
    |> unique_constraint([:user_id, :workspace_id])
    |> set_default_permissions()
  end

  defp set_default_permissions(changeset) do
    role = get_field(changeset, :role)

    default_perms =
      case role do
        "owner" ->
          @permissions

        "admin" ->
          [
            "members.manage",
            "api_keys.manage",
            "analyses.create",
            "analyses.view",
            "analyses.delete",
            "settings.manage"
          ]

        "member" ->
          [
            "analyses.create",
            "analyses.view",
            "analyses.delete"
          ]

        "viewer" ->
          [
            "analyses.view"
          ]

        _ ->
          []
      end

    case get_change(changeset, :permissions) do
      nil -> put_change(changeset, :permissions, default_perms)
      _ -> changeset
    end
  end

  @doc """
  Checks if a membership has a specific permission.
  """
  @spec has_permission?(t(), String.t()) :: boolean()
  def has_permission?(%__MODULE__{permissions: perms}, permission) do
    permission in perms
  end

  @doc """
  Checks if a membership has any of the given permissions.
  """
  @spec has_any_permission?(t(), list(String.t())) :: boolean()
  def has_any_permission?(%__MODULE__{permissions: perms}, permissions) do
    Enum.any?(permissions, &(&1 in perms))
  end

  @doc """
  Checks if a membership has all of the given permissions.
  """
  @spec has_all_permissions?(t(), list(String.t())) :: boolean()
  def has_all_permissions?(%__MODULE__{permissions: perms}, permissions) do
    Enum.all?(permissions, &(&1 in perms))
  end
end
