defmodule PrismaticWeb.Plugs.APIAuth do
  @moduledoc """
  Plug for API authentication via bearer tokens.
  """

  import Plug.Conn

  alias PrismaticWeb.Accounts.ApiTokens

  def init(opts), do: opts

  # Compile-time environment check - cannot be spoofed at runtime
  @dev_or_test Mix.env() in [:dev, :test]

  @spec call(term(), term()) :: term()
  def call(conn, _opts) do
    # Bypass authentication in test/dev environment when configured
    if @dev_or_test and Application.get_env(:prismatic, :mcp)[:require_auth] == false do
      conn
    else
      authenticate(conn)
    end
  end

  defp authenticate(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        # PLAT-2001: Check token blacklist before verification
        if PrismaticWeb.Auth.TokenBlacklist.blacklisted?(token) do
          conn
          |> put_status(401)
          |> put_resp_content_type("application/json")
          |> send_resp(401, Jason.encode!(%{error: "Token has been revoked"}))
          |> halt()
        else
          case ApiTokens.verify_token(token) do
            {user, scopes} ->
              user = PrismaticWeb.Repo.preload(user, role_bindings: :role)

              conn
              |> assign(:current_user, user)
              |> assign(:current_scopes, scopes)

            nil ->
              conn
              |> put_status(401)
              |> put_resp_content_type("application/json")
              |> send_resp(401, Jason.encode!(%{error: "Invalid or expired token"}))
              |> halt()
          end
        end

      _ ->
        conn
        |> put_status(401)
        |> put_resp_content_type("application/json")
        |> send_resp(401, Jason.encode!(%{error: "Missing or invalid Authorization header"}))
        |> halt()
    end
  end
end
