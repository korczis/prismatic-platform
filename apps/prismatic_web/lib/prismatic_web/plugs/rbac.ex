defmodule PrismaticWeb.Plugs.RBAC do
  @moduledoc """
  Plug for RBAC enforcement.
  """

  import Plug.Conn

  alias PrismaticWeb.Accounts.Policy

  def init(opts), do: opts

  def call(conn, opts) do
    action = Keyword.get(opts, :action)
    resource = Keyword.get(opts, :resource, nil)
    user = conn.assigns[:current_user]

    if user && Policy.can?(user, action, resource) do
      conn
    else
      conn
      |> put_status(403)
      |> Phoenix.Controller.json(%{error: "Forbidden"})
      |> halt()
    end
  end
end
