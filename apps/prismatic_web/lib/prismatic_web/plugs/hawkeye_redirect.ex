defmodule PrismaticWeb.Plugs.HawkeyeRedirect do
  @moduledoc """
  Redirect plug for HAWKEYE subdomain (hawkeye-prod.fly.dev)

  When users access hawkeye-prod.fly.dev, redirect them to the
  visitor intelligence dashboard on the main Prismatic platform.

  This allows HAWKEYE to have its own dedicated URL while sharing
  the same infrastructure and database with prismatic-prod.
  """

  import Plug.Conn
  import Phoenix.Controller, only: [redirect: 2]

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    case get_req_header(conn, "host") do
      ["hawkeye-prod.fly.dev" <> _rest] ->
        # Redirect to public visitor intelligence dashboard (no authentication required)
        conn
        |> put_status(:moved_permanently)
        |> redirect(external: "https://prismatic-prod.fly.dev/hawkeye")
        |> halt()

      _ ->
        # Not HAWKEYE subdomain, continue normally
        conn
    end
  end
end
