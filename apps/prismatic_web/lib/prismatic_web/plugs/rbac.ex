defmodule PrismaticWeb.Plugs.RBAC do
  @moduledoc """
  Plug for RBAC enforcement.
  """

  import Plug.Conn

  alias PrismaticWeb.Accounts.Policy

  def init(opts), do: opts

  # Compile-time environment check - cannot be spoofed at runtime
  @dev_or_test Mix.env() in [:dev, :test]

  @spec call(term(), term()) :: term()
  def call(conn, opts) do
    # Bypass RBAC in test/dev environment when MCP auth is disabled
    if @dev_or_test and Application.get_env(:prismatic, :mcp)[:require_auth] == false do
      conn
    else
      enforce_rbac(conn, opts)
    end
  end

  defp enforce_rbac(conn, opts) do
    action = Keyword.get(opts, :action)
    resource = Keyword.get(opts, :resource, nil)
    user = Map.get(conn.assigns, :current_user)

    # Combine action and resource into a permission tuple for Policy.can?/2
    permission = if resource, do: {action, resource}, else: action

    if user && Policy.can?(user, permission) do
      conn
    else
      conn
      |> put_status(403)
      |> Phoenix.Controller.json(%{error: "Forbidden"})
      |> halt()
    end
  end
end
