defmodule PrismaticWeb.Accounts.Policy do
  @moduledoc """
  Authorization policy for users and actions.
  """

  alias PrismaticWeb.Accounts.Permissions

  @doc """
  Checks if a user can perform an action on a resource.
  """
  def can?(nil, _action, _resource), do: false

  def can?(user, action, _resource) do
    # Assume user has role_bindings preloaded
    roles = user.role_bindings |> Enum.map(& &1.role.name) |> Enum.uniq()

    Enum.any?(roles, fn role ->
      Permissions.has_capability?(role, action)
    end)
  end

  @doc """
  Authorizes a user for an action, raises if not allowed.
  """
  def authorize!(user, action, resource \\ nil) do
    if can?(user, action, resource) do
      :ok
    else
      raise PrismaticWeb.Security.AuthorizationError, action: action, resource: resource
    end
  end
end
