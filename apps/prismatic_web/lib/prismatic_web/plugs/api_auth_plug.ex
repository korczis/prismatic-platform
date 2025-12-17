defmodule PrismaticWeb.Plugs.ApiAuthPlug do
  @moduledoc """
  Plug for API key authentication. Validates Bearer token format API keys
  and assigns customer_id to conn.assigns.
  """
  import Phoenix.Controller, only: [json: 2]
  import Plug.Conn

  alias Prismatic.Auth.ApiKey

  def init(opts), do: opts

  def call(conn, _opts) do
    with {:ok, api_key} <- extract_api_key(conn),
         {:ok, api_key_record} <- ApiKey.validate_key(api_key) do
      conn
      |> assign(:api_key, api_key_record)
      |> assign(:customer_id, api_key_record.customer_id)
    else
      _ ->
        conn
        |> put_status(401)
        |> json(%{error: "Invalid or missing API key"})
        |> halt()
    end
  end

  defp extract_api_key(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> api_key] -> {:ok, api_key}
      _ -> {:error, :missing_api_key}
    end
  end
end
