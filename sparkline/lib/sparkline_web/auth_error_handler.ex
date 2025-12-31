defmodule SparklineWeb.AuthErrorHandler do
  @moduledoc """
  Error handler for authentication failures.
  """
  import Plug.Conn
  import Phoenix.Controller, only: [json: 2]

  @behaviour Guardian.Plug.ErrorHandler

  @impl Guardian.Plug.ErrorHandler
  def auth_error(conn, {type, _reason}, _opts) do
    body = to_string(type)

    conn
    |> put_status(401)
    |> put_resp_content_type("application/json")
    |> json(%{error: "Authentication failed", message: body})
  end
end
