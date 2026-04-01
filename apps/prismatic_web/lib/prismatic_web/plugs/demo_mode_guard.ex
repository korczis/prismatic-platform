defmodule PrismaticWeb.Plugs.DemoModeGuard do
  @moduledoc """
  Blocks dangerous routes and redirects to safe alternatives in demo mode.

  When `Prismatic.Demo.enabled?()` returns true, this plug:
  - Blocks access to admin, billing, and other dangerous routes
  - Redirects OSINT/DD/investigation routes to `/demo/*` simulations
  - Passes through safe public routes unchanged

  ## Usage

      plug PrismaticWeb.Plugs.DemoModeGuard
  """

  import Plug.Conn

  require Logger

  @blocked_prefixes [
    "/admin",
    "/hub/billing",
    "/hub/revenue-dashboard",
    "/hub/browser-tasks",
    "/hub/visitor-intelligence"
  ]

  @simulated_redirects %{
    "/hub/dd" => "/demo/dd",
    "/hub/osint" => "/demo/osint/email",
    "/investigate" => "/demo/investigate",
    "/osint/public/email" => "/demo/osint/email"
  }

  @doc """
  Initialize the plug with options.
  """
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @doc """
  Check the request path against blocked and redirected routes in demo mode.
  """
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, _opts) do
    if Prismatic.Demo.enabled?() do
      path = conn.request_path
      handle_demo_mode(conn, path)
    else
      conn
    end
  end

  defp handle_demo_mode(conn, path) do
    cond do
      blocked?(path) ->
        Logger.info("Demo mode: blocked access to #{path}")

        :telemetry.execute(
          [:prismatic, :demo, :route_blocked],
          %{count: 1},
          %{path: path, ip: to_string(:inet_parse.ntoa(conn.remote_ip))}
        )

        conn
        |> put_status(403)
        |> put_resp_content_type("application/json")
        |> send_resp(
          403,
          Jason.encode!(%{
            error: "blocked_in_demo",
            message: "This feature is not available in demo mode",
            demo_url: "/demo"
          })
        )
        |> halt()

      redirect_path = find_redirect(path) ->
        Logger.debug("Demo mode: redirecting #{path} to #{redirect_path}")

        conn
        |> Phoenix.Controller.redirect(to: redirect_path)
        |> halt()

      true ->
        conn
    end
  end

  defp blocked?(path) do
    Enum.any?(@blocked_prefixes, &String.starts_with?(path, &1))
  end

  defp find_redirect(path) do
    Enum.find_value(@simulated_redirects, fn {prefix, redirect} ->
      if String.starts_with?(path, prefix), do: redirect
    end)
  end
end
