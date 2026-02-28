defmodule PrismaticWeb.Accounts.Policy do
  @moduledoc """
  Authorization policy for user accounts and permissions.

  This module provides centralized authorization logic for all user actions
  and resource access control.
  """

  @doc """
  Check if a user can perform an action on a resource.

  ## Examples

      iex> PrismaticWeb.Accounts.Policy.can?(%{role: :admin}, :manage_users)
      true

      iex> PrismaticWeb.Accounts.Policy.can?(%{role: :user}, :manage_users)
      false
  """
  def can?(user, action) when is_map(user) and is_atom(action) do
    case {user.role, action} do
      {:admin, _} -> true
      {:user, :view_own_data} -> true
      {:user, :edit_own_profile} -> true
      _ -> false
    end
  end

  def can?(_, _), do: false
end
