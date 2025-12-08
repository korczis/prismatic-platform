defmodule PrismaticWeb.Plugs.CerUploadAuth do
  @moduledoc """
  Authentication plug for CER report upload endpoint.

  Validates Bearer token from Authorization header against CER_UPLOAD_API_KEY environment variable.

  ## Usage

      plug PrismaticWeb.Plugs.CerUploadAuth

  ## Authorization Header Format

      Authorization: Bearer <CER_UPLOAD_API_KEY>

  ## Responses

  - **401 Unauthorized** - Missing or invalid API key
  - **Passes through** - Valid API key

  """

  import Plug.Conn
  import Phoenix.Controller, only: [json: 2]

  require Logger

  @doc """
  Initialize the plug with options.
  """
  def init(opts), do: opts

  @doc """
  Call function for the plug.

  Extracts Bearer token from Authorization header and validates it.
  """
  def call(conn, _opts) do
    with {:ok, token} <- extract_bearer_token(conn),
         :ok <- validate_token(token) do
      conn
    else
      {:error, reason} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{
          status: "error",
          error: "unauthorized",
          message: format_error_message(reason)
        })
        |> halt()
    end
  end

  # Extract Bearer token from Authorization header
  defp extract_bearer_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        {:ok, String.trim(token)}

      ["bearer " <> token] ->
        # Case-insensitive support
        {:ok, String.trim(token)}

      [] ->
        {:error, :missing_auth_header}

      [_other] ->
        {:error, :invalid_auth_format}

      _ ->
        {:error, :invalid_auth_header}
    end
  end

  # Validate token against environment variable
  defp validate_token(token) do
    expected_token = get_expected_token()

    cond do
      is_nil(expected_token) or expected_token == "" ->
        Logger.error("CER_UPLOAD_API_KEY not configured")
        {:error, :server_misconfigured}

      token == expected_token ->
        :ok

      true ->
        Logger.warning("Invalid CER upload API key attempt")
        {:error, :invalid_token}
    end
  end

  # Get expected token from environment
  defp get_expected_token do
    System.get_env("CER_UPLOAD_API_KEY") ||
      Application.get_env(:prismatic_web, :cer_upload_api_key)
  end

  # Format error messages for client
  defp format_error_message(:missing_auth_header),
    do: "Missing Authorization header. Expected: Authorization: Bearer <token>"

  defp format_error_message(:invalid_auth_format),
    do: "Invalid Authorization format. Expected: Authorization: Bearer <token>"

  defp format_error_message(:invalid_auth_header),
    do: "Invalid Authorization header"

  defp format_error_message(:server_misconfigured),
    do: "Server authentication not configured"

  defp format_error_message(:invalid_token),
    do: "Invalid API key"

  defp format_error_message(_),
    do: "Authentication failed"
end
