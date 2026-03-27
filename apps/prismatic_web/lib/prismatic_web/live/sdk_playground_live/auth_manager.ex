# REAL:SIMULATION_OK - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.SdkPlaygroundLive.AuthManager do
  @moduledoc """
  Authentication management for the SDK Playground.

  Handles testing various authentication methods including Bearer tokens,
  API keys, and OAuth 2.0 flows with the Prismatic API.
  """

  require Logger

  @type auth_config :: %{
          method: :bearer | :api_key | :oauth,
          token: String.t(),
          api_key: String.t(),
          oauth: map()
        }

  @type auth_result :: %{
          valid: boolean(),
          user_info: map() | nil,
          permissions: list(String.t()),
          expires_at: DateTime.t() | nil,
          error: String.t() | nil
        }

  @doc """
  Tests the provided authentication configuration.
  """
  @spec test_authentication(auth_config()) :: {:ok, auth_result()} | {:error, String.t()}
  def test_authentication(auth_config) do
    case auth_config.method do
      :bearer -> test_bearer_token(auth_config.token)
      :api_key -> test_api_key(auth_config.api_key)
      :oauth -> test_oauth_token(auth_config.oauth)
      _ -> {:error, "Unknown authentication method"}
    end
  end

  @doc """
  Starts an OAuth 2.0 authorization flow.
  """
  @spec start_oauth_flow() :: {:ok, String.t()} | {:error, String.t()}
  def start_oauth_flow do
    # In a real implementation, this would redirect to the OAuth provider
    # For the playground, we'll simulate the flow

    state = generate_oauth_state()
    client_id = get_oauth_client_id()

    auth_url = build_oauth_authorization_url(client_id, state)

    case store_oauth_state(state) do
      :ok -> {:ok, auth_url}
      {:error, reason} -> {:error, "Failed to initialize OAuth flow: #{reason}"}
    end
  end

  @doc """
  Handles OAuth callback and exchanges code for access token.
  """
  @spec handle_oauth_callback(String.t(), String.t()) :: {:ok, map()} | {:error, String.t()}
  def handle_oauth_callback(code, state) do
    case validate_oauth_state(state) do
      :ok ->
        exchange_oauth_code(code)

      {:error, reason} ->
        {:error, "Invalid OAuth state: #{reason}"}
    end
  end

  @doc """
  Refreshes an OAuth access token using a refresh token.
  """
  @spec refresh_oauth_token(String.t()) :: {:ok, map()} | {:error, String.t()}
  def refresh_oauth_token(refresh_token) do
    case make_oauth_refresh_request(refresh_token) do
      {:ok, token_response} ->
        {:ok,
         %{
           access_token: token_response["access_token"],
           refresh_token: token_response["refresh_token"] || refresh_token,
           expires_in: token_response["expires_in"] || 3600,
           token_type: token_response["token_type"] || "Bearer"
         }}

      {:error, reason} ->
        {:error, "Token refresh failed: #{reason}"}
    end
  end

  @doc """
  Validates authentication permissions for specific scopes.
  """
  @spec validate_permissions(auth_config(), list(String.t())) :: {:ok, list(String.t())} | {:error, String.t()}
  def validate_permissions(auth_config, required_scopes) do
    case test_authentication(auth_config) do
      {:ok, %{valid: true, permissions: permissions}} ->
        granted_scopes = Enum.filter(required_scopes, &(&1 in permissions))
        missing_scopes = required_scopes -- granted_scopes

        if Enum.empty?(missing_scopes) do
          {:ok, granted_scopes}
        else
          {:error, "Missing required permissions: #{Enum.join(missing_scopes, ", ")}"}
        end

      {:ok, %{valid: false, error: error}} ->
        {:error, "Authentication failed: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private Functions

  @spec test_bearer_token(String.t()) :: {:ok, auth_result()} | {:error, String.t()}
  defp test_bearer_token(""), do: {:error, "Bearer token is empty"}

  defp test_bearer_token(token) do
    headers = [{"Authorization", "Bearer #{token}"}]

    case make_auth_test_request(headers) do
      {:ok, response} ->
        {:ok,
         %{
           valid: true,
           user_info: extract_user_info(response),
           permissions: extract_permissions(response),
           expires_at: extract_token_expiry(response),
           error: nil
         }}

      {:error, %{status_code: 401}} ->
        {:ok,
         %{
           valid: false,
           user_info: nil,
           permissions: [],
           expires_at: nil,
           error: "Invalid or expired Bearer token"
         }}

      {:error, reason} ->
        {:error, "Bearer token test failed: #{inspect(reason)}"}
    end
  end

  @spec test_api_key(String.t()) :: {:ok, auth_result()} | {:error, String.t()}
  defp test_api_key(""), do: {:error, "API key is empty"}

  defp test_api_key(api_key) do
    headers = [{"X-API-Key", api_key}]

    case make_auth_test_request(headers) do
      {:ok, response} ->
        {:ok,
         %{
           valid: true,
           user_info: extract_user_info(response),
           permissions: extract_permissions(response),
           # API keys typically don't expire
           expires_at: nil,
           error: nil
         }}

      {:error, %{status_code: 401}} ->
        {:ok,
         %{
           valid: false,
           user_info: nil,
           permissions: [],
           expires_at: nil,
           error: "Invalid API key"
         }}

      {:error, %{status_code: 403}} ->
        {:ok,
         %{
           valid: false,
           user_info: nil,
           permissions: [],
           expires_at: nil,
           error: "API key lacks required permissions"
         }}

      {:error, reason} ->
        {:error, "API key test failed: #{inspect(reason)}"}
    end
  end

  @spec test_oauth_token(map()) :: {:ok, auth_result()} | {:error, String.t()}
  defp test_oauth_token(%{access_token: token}) when token != "" do
    test_bearer_token(token)
  end

  defp test_oauth_token(_), do: {:error, "OAuth access token is missing"}

  @spec make_auth_test_request(list()) :: {:ok, map()} | {:error, term()}
  defp make_auth_test_request(auth_headers) do
    url = "http://localhost:4004/api/v1/auth/verify"

    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"},
      {"User-Agent", "Prismatic-SDK-Playground/1.0"}
      | auth_headers
    ]

    case HTTPoison.get(url, headers, timeout: 30_000) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, _} -> {:ok, %{"raw" => body}}
        end

      {:ok, %HTTPoison.Response{status_code: status, body: body}} ->
        error_data =
          case Jason.decode(body) do
            {:ok, parsed} -> parsed
            {:error, _} -> %{"error" => body}
          end

        {:error, %{status_code: status, error: error_data}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        # If auth endpoint doesn't exist, simulate a basic validation
        Logger.info("Auth endpoint not available, simulating validation", reason: reason)
        simulate_auth_validation(auth_headers)
    end
  end

  @spec simulate_auth_validation(list()) :: {:ok, map()} | {:error, term()}
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_auth_validation(auth_headers) do
    case Enum.find(auth_headers, &(elem(&1, 0) in ["Authorization", "X-API-Key"])) do
      {"Authorization", "Bearer " <> token} ->
        simulate_bearer_validation(token)

      {"X-API-Key", api_key} ->
        simulate_api_key_validation(api_key)

      _ ->
        {:error, %{status_code: 401, error: "No valid authentication provided"}}
    end
  end

  @spec simulate_bearer_validation(String.t()) :: {:ok, map()}
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_bearer_validation(token) do
    # Basic simulation: tokens starting with "valid" are considered valid
    if String.starts_with?(token, "valid") or String.length(token) > 20 do
      {:ok,
       %{
         "valid" => true,
         "user" => %{
           "id" => "playground-user",
           "email" => "playground@prismatic.dev",
           "name" => "SDK Playground User"
         },
         "permissions" => [
           "api:read",
           "api:write",
           "intelligence:search",
           "storage:read",
           "storage:write"
         ],
         "expires_at" => DateTime.utc_now() |> DateTime.add(3600, :second) |> DateTime.to_iso8601()
       }}
    else
      {:error, %{status_code: 401, error: "Invalid Bearer token"}}
    end
  end

  @spec simulate_api_key_validation(String.t()) :: {:ok, map()}
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_api_key_validation(api_key) do
    # Basic simulation: keys starting with "pk_" are considered valid
    if String.starts_with?(api_key, "pk_") or String.length(api_key) > 15 do
      {:ok,
       %{
         "valid" => true,
         "user" => %{
           "id" => "api-user-" <> String.slice(api_key, -8..-1),
           "type" => "api_key",
           "name" => "API Key User"
         },
         "permissions" => [
           "api:read",
           "intelligence:search",
           "storage:read"
         ]
       }}
    else
      {:error, %{status_code: 401, error: "Invalid API key"}}
    end
  end

  @spec extract_user_info(map()) :: map()
  defp extract_user_info(%{"user" => user}), do: user
  defp extract_user_info(_), do: %{}

  @spec extract_permissions(map()) :: list(String.t())
  defp extract_permissions(%{"permissions" => permissions}) when is_list(permissions), do: permissions
  defp extract_permissions(%{"scopes" => scopes}) when is_list(scopes), do: scopes
  defp extract_permissions(_), do: []

  @spec extract_token_expiry(map()) :: DateTime.t() | nil
  defp extract_token_expiry(%{"expires_at" => expires_at}) when is_binary(expires_at) do
    case DateTime.from_iso8601(expires_at) do
      {:ok, datetime, _} -> datetime
      _ -> nil
    end
  end

  defp extract_token_expiry(%{"exp" => exp}) when is_integer(exp) do
    exp
    |> DateTime.from_unix()
    |> case do
      {:ok, datetime} -> datetime
      _ -> nil
    end
  end

  defp extract_token_expiry(_), do: nil

  @spec generate_oauth_state() :: String.t()
  defp generate_oauth_state do
    32 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
  end

  @spec get_oauth_client_id() :: String.t()
  defp get_oauth_client_id do
    # In a real implementation, this would come from configuration
    "prismatic_sdk_playground"
  end

  @spec build_oauth_authorization_url(String.t(), String.t()) :: String.t()
  defp build_oauth_authorization_url(client_id, state) do
    params = %{
      "response_type" => "code",
      "client_id" => client_id,
      "redirect_uri" => "http://localhost:4000/sdk/playground/oauth/callback",
      "scope" => "api:read api:write intelligence:search storage:read storage:write",
      "state" => state
    }

    query_string = URI.encode_query(params)
    "http://localhost:4004/oauth/authorize?#{query_string}"
  end

  @spec store_oauth_state(String.t()) :: :ok | {:error, String.t()}
  defp store_oauth_state(state) do
    # In a real implementation, this would store in a secure session store or database
    # For the playground, we'll use ETS or process memory
    if :ets.insert(:oauth_states, {state, DateTime.utc_now()}) do
      :ok
    else
      {:error, "Failed to store OAuth state"}
    end
  rescue
    ArgumentError ->
      # Create ETS table if it doesn't exist
      :ets.new(:oauth_states, [:named_table, :public, :set])
      :ets.insert(:oauth_states, {state, DateTime.utc_now()})
      :ok
  end

  @spec validate_oauth_state(String.t()) :: :ok | {:error, String.t()}
  defp validate_oauth_state(state) do
    case :ets.lookup(:oauth_states, state) do
      [{^state, created_at}] ->
        # Check if state is not too old (5 minutes max)
        if DateTime.diff(DateTime.utc_now(), created_at) <= 300 do
          :ets.delete(:oauth_states, state)
          :ok
        else
          :ets.delete(:oauth_states, state)
          {:error, "OAuth state expired"}
        end

      [] ->
        {:error, "Invalid OAuth state"}
    end
  rescue
    ArgumentError ->
      {:error, "OAuth state storage not available"}
  end

  @spec exchange_oauth_code(String.t()) :: {:ok, map()} | {:error, String.t()}
  defp exchange_oauth_code(code) do
    # In a real implementation, this would make a POST request to the OAuth token endpoint
    # For the playground, we'll simulate the token exchange

    if String.length(code) > 10 do
      {:ok,
       %{
         "access_token" =>
           Base.url_encode64("playground_access_token_" <> :crypto.strong_rand_bytes(16), padding: false),
         "token_type" => "Bearer",
         "expires_in" => 3600,
         "refresh_token" =>
           Base.url_encode64("playground_refresh_token_" <> :crypto.strong_rand_bytes(16), padding: false),
         "scope" => "api:read api:write intelligence:search storage:read storage:write"
       }}
    else
      {:error, "Invalid authorization code"}
    end
  end

  @spec make_oauth_refresh_request(String.t()) :: {:ok, map()} | {:error, String.t()}
  defp make_oauth_refresh_request(refresh_token) do
    # In a real implementation, this would make a POST request to refresh the token
    # For the playground, we'll simulate the refresh

    if String.starts_with?(refresh_token, "playground_refresh_token_") do
      {:ok,
       %{
         "access_token" =>
           Base.url_encode64("playground_access_token_" <> :crypto.strong_rand_bytes(16), padding: false),
         "token_type" => "Bearer",
         "expires_in" => 3600,
         # Reuse the same refresh token
         "refresh_token" => refresh_token,
         "scope" => "api:read api:write intelligence:search storage:read storage:write"
       }}
    else
      {:error, "Invalid refresh token"}
    end
  end
end
