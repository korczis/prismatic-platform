defmodule SparklineWeb.Plugs.ApiAuth do
  @moduledoc """
  Authentication plug for API endpoints using API keys.
  """

  import Plug.Conn
  alias SparklineWeb.JsonUtils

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
         :ok <- check_rate_limit(key_data),
         {:ok, workspace} <- load_workspace(key_data.workspace_id) do
      # Log API key usage
      Task.start(fn -> Auth.log_api_usage(key_data, conn) end)

      conn
      |> assign(:current_api_key, key_data)
      |> assign(:current_workspace_id, key_data.workspace_id)
      |> assign(:current_workspace, workspace)
    else
      {:error, :missing_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "missing_api_key",
            message:
              "Missing API key. Include 'Authorization: Bearer sk_YOUR_KEY' or 'Authorization: ApiKey sk_YOUR_KEY' or 'X-API-Key: sk_YOUR_KEY' header"
          }
        })
        |> halt()

      {:error, :invalid_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_api_key",
            message: "Invalid API key"
          }
        })
        |> halt()

      {:error, :expired_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "expired_api_key",
            message: "API key has expired"
          }
        })
        |> halt()

      {:error, :revoked_api_key} ->
        conn
        |> put_status(:unauthorized)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "revoked_api_key",
            message: "API key has been revoked"
          }
        })
        |> halt()

      {:error, :rate_limit_exceeded} ->
        conn
        |> put_status(:too_many_requests)
        |> put_resp_header("retry-after", "60")
        |> JsonUtils.safe_json(%{
          error: %{
            code: "rate_limit_exceeded",
            message: "Rate limit exceeded. Please try again later"
          }
        })
        |> halt()

      {:error, :workspace_not_found} ->
        conn
        |> put_status(:unauthorized)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_api_key",
            message: "Invalid API key"
          }
        })
        |> halt()

      {:error, reason} ->
        conn
        |> put_status(:unauthorized)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "authentication_failed",
            message: "Authentication failed: #{reason}"
          }
        })
        |> halt()
    end
  end

  defp extract_api_key(conn) do
    # API keys can use either "ApiKey" or "Bearer" scheme
    case get_req_header(conn, "authorization") do
      ["ApiKey " <> api_key] ->
        {:ok, String.trim(api_key)}

      ["apikey " <> api_key] ->
        # Case-insensitive fallback
        {:ok, String.trim(api_key)}

      ["API-Key " <> api_key] ->
        # Alternative format
        {:ok, String.trim(api_key)}

      # Support Bearer scheme for API keys (used by Swagger UI)
      # API keys always start with "sk_" prefix
      ["Bearer " <> token] ->
        trimmed = String.trim(token)
        # Check if it looks like an API key vs a JWT
        if String.starts_with?(trimmed, "sk_") do
          {:ok, trimmed}
        else
          # Not an API key - this endpoint doesn't support JWT
          {:error, :missing_api_key}
        end

      ["bearer " <> token] ->
        # Case-insensitive Bearer support
        trimmed = String.trim(token)

        if String.starts_with?(trimmed, "sk_") do
          {:ok, trimmed}
        else
          {:error, :missing_api_key}
        end

      [] ->
        # Check X-API-Key header as alternative
        case get_req_header(conn, "x-api-key") do
          [api_key] ->
            {:ok, String.trim(api_key)}

          [] ->
            # Last resort: Check query params (less secure, should be avoided)
            case conn.params["api_key"] do
              nil -> {:error, :missing_api_key}
              key -> {:ok, key}
            end
        end

      _ ->
        {:error, :missing_api_key}
    end
  end

  defp check_rate_limit(key_data) do
    case Auth.check_rate_limit(key_data.id) do
      :ok -> :ok
      # Handle new RateLimiter response format
      {:ok, :allowed} -> :ok
      {:error, :rate_limited, _retry_after} -> {:error, :rate_limit_exceeded}
      {:error, _} = error -> error
    end
  end

  # DEVELOPMENT ONLY: Check if bypass is enabled
  # This will ONLY be true in dev environment with SPARKLINE_DEV_BYPASS_AUTH=true
  defp dev_bypass_enabled? do
    Application.get_env(:sparkline, :dev_api_bypass, false)
  end

  defp load_workspace(workspace_id) do
    case Sparkline.Repo.get(Sparkline.Workspace.Workspace, workspace_id) do
      nil -> {:error, :workspace_not_found}
      workspace -> {:ok, workspace}
    end
  end
end
