defmodule PrismaticWeb.Live.Helpers.RBAC do
  @moduledoc """
  Helpers for RBAC in LiveViews.
  """

  alias PrismaticWeb.Accounts.Policy

  @doc """
  Requires a role for the socket, redirects if not authorized.
  """
  @spec require_role(term(), term()) :: term()
  def require_role(socket, role) do
    user = Map.get(socket.assigns, :current_user)

    if Policy.can?(user, :admin) or has_role?(user, role) do
      socket
    else
      socket
      |> Phoenix.LiveView.put_flash(:error, "Unauthorized")
      |> Phoenix.LiveView.redirect(to: "/login")
    end
  end

  defp has_role?(user, role) do
    Enum.any?(user.role_bindings, &(&1.role.name == role))
  end
end
