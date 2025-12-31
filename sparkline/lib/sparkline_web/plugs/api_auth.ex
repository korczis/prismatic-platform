defmodule SparklineWeb.Plugs.ApiAuth do
  @moduledoc """
  Authentication plug for API endpoints using API keys.
  """

  import Plug.Conn
  import Phoenix.Controller

  alias Sparkline.Auth

  def init(opts), do: opts

  def call(conn, _opts) do
    # DEVELOPMENT ONLY: Check for bypass mode
    if dev_bypass_enabled?() do
      conn
      |> assign(:current_api_key, %{
        id: "00000000-0000-0000-0000-000000000000",
        workspace_id: "00000000-0000-0000-0000-000000000000",
        name: "Development Bypass Key",
        permissions: ["*"]
      })
      |> assign(:current_workspace_id, "00000000-0000-0000-0000-000000000000")
      |> put_resp_header("x-dev-bypass", "true")
    else
      # Normal authentication flow
      authenticate_with_api_key(conn)
    end
  end

  defp authenticate_with_api_key(conn) do
    with {:ok, api_key} <- extract_api_key(conn),
         {:ok, key_data} <- Auth.validate_api_key(api_key),
         :ok <- check_rate_limit(key_data) do
      # Log API key usage
      Task.start(fn -> Auth.log_api_usage(key_data, conn) end)

      conn
      |> assign(:current_api_key, key_data)
      |> assign(:current_workspace_id, key_data.workspace_id)
    else
      {:error, :missing_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Missing API key. Include 'Authorization: Bearer YOUR_API_KEY' header"})
        |> halt()

      {:error, :invalid_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Invalid API key"})
        |> halt()

      {:error, :expired_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "API key has expired"})
        |> halt()

      {:error, :revoked_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "API key has been revoked"})
        |> halt()

      {:error, :rate_limit_exceeded} ->
        conn
        |> put_status(:too_many_requests)
        |> put_resp_header("retry-after", "60")
        |> json(%{error: "Rate limit exceeded. Please try again later"})
        |> halt()

      {:error, reason} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Authentication failed: #{reason}"})
        |> halt()
    end
  end

  defp extract_api_key(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> api_key] ->
        {:ok, String.trim(api_key)}

      ["bearer " <> api_key] ->
        {:ok, String.trim(api_key)}

      [api_key] ->
        # Also accept raw API key without "Bearer" prefix
        {:ok, String.trim(api_key)}

      [] ->
        # Check for API key in query params as fallback
        case conn.params["api_key"] do
          nil -> {:error, :missing_api_key}
          key -> {:ok, key}
        end

      _ ->
        {:error, :missing_api_key}
    end
  end

  defp check_rate_limit(key_data) do
    case Auth.check_rate_limit(key_data.id) do
      :ok -> :ok
      {:error, _} = error -> error
    end
  end

  # DEVELOPMENT ONLY: Check if bypass is enabled
  # This will ONLY be true in dev environment with SPARKLINE_DEV_BYPASS_AUTH=true
  defp dev_bypass_enabled? do
    Application.get_env(:sparkline, :dev_api_bypass, false)
  end
end
