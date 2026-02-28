defmodule PrismaticWeb.Plugs.CerApiAuth do
  @moduledoc """
  Authentication plug for CER API endpoints.

  Supports multiple authentication methods:
  1. X-API-Key header - Simple API key authentication
  2. Bearer token - JWT-based authentication
  3. Basic Auth - Username/password for legacy systems

  ## Configuration

  Configure API keys in your config:

      config :prismatic_cer, :api_keys, [
        %{
          key: "***REMOVED***",
          name: "Production Integration",
          client_id: "client-001",
          scopes: [:screen, :vet, :report],
          rate_limit: 1000  # requests per minute
        }
      ]

  Or use environment variables:

      CER_API_KEY=***REMOVED***

  ## Usage

  Add to your router pipeline:

      pipeline :cer_api do
        plug PrismaticWeb.Plugs.CerApiAuth
        plug PrismaticWeb.Plugs.CerRateLimiter
      end

  ## Headers

  - `X-API-Key: ***REMOVED***` - API key authentication
  - `Authorization: Bearer <jwt_token>` - JWT authentication
  - `Authorization: Basic <base64>` - Basic authentication

  ## Scopes

  API keys can be scoped to specific operations:
  - `:screen` - Employee screening
  - `:vet` - Supplier vetting
  - `:report` - Report generation
  - `:admin` - Administrative operations
  - `:read` - Read-only access
  - `:write` - Write access
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  @impl true
  def init(opts) do
    %{
      required_scopes: Keyword.get(opts, :scopes, []),
      allow_anonymous: Keyword.get(opts, :allow_anonymous, false)
    }
  end

  @impl true
  def call(conn, opts) do
    # Check if we're in development mode with auth disabled
    if skip_auth?() do
      assign_dev_user(conn)
    else
      authenticate(conn, opts)
    end
  end

  defp skip_auth? do
    # SECURITY: Never skip auth in production, regardless of config
    env =
      case System.get_env("MIX_ENV") do
        "prod" -> :prod
        "test" -> :test
        "dev" -> :dev
        _ -> :prod
      end

    dev_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)

    # Only allow skipping in development AND when explicitly configured
    # AND never if Mix.env() is :prod (double-check for safety)
    case env do
      # Always enforce auth in production
      :prod -> false
      # Allow skipping only if explicitly configured in dev
      :dev -> dev_skip
      # Allow skipping only in test environment with config
      :test -> dev_skip
      # Default to requiring auth for unknown environments
      _ -> false
    end
  end

  defp assign_dev_user(conn) do
    conn
    |> assign(:cer_client_id, "dev-client")
    |> assign(:cer_client_name, "Development")
    |> assign(:cer_scopes, [:screen, :vet, :report, :admin, :read, :write])
    |> assign(:cer_rate_limit, 10_000)
  end

  defp authenticate(conn, opts) do
    with {:ok, auth_method, credentials} <- extract_credentials(conn),
         {:ok, client} <- verify_credentials(auth_method, credentials),
         :ok <- check_scopes(client, opts.required_scopes) do
      conn
      |> assign(:cer_client_id, client.client_id)
      |> assign(:cer_client_name, client.name)
      |> assign(:cer_scopes, client.scopes)
      |> assign(:cer_rate_limit, client.rate_limit)
      |> log_access(client)
    else
      {:error, :no_credentials} when opts.allow_anonymous ->
        assign_anonymous(conn)

      {:error, :no_credentials} ->
        unauthorized(conn, "Missing authentication credentials")

      {:error, :invalid_api_key} ->
        unauthorized(conn, "Invalid API key")

      {:error, :invalid_token} ->
        unauthorized(conn, "Invalid or expired token")

      {:error, :invalid_basic_auth} ->
        unauthorized(conn, "Invalid credentials")

      {:error, :insufficient_scope} ->
        forbidden(conn, "Insufficient permissions for this operation")

      {:error, :expired} ->
        unauthorized(conn, "API key has expired")

      {:error, :disabled} ->
        forbidden(conn, "API key has been disabled")

      {:error, reason} ->
        Logger.warning("[CerApiAuth] Authentication failed: #{inspect(reason)}")
        unauthorized(conn, "Authentication failed")
    end
  end

  defp extract_credentials(conn) do
    cond do
      # Check X-API-Key header first (preferred for CER API)
      api_key = get_api_key_header(conn) ->
        {:ok, :api_key, api_key}

      # Check Bearer token
      bearer = get_bearer_token(conn) ->
        {:ok, :bearer, bearer}

      # Check Basic Auth
      basic = get_basic_auth(conn) ->
        {:ok, :basic, basic}

      true ->
        {:error, :no_credentials}
    end
  end

  defp get_api_key_header(conn) do
    case get_req_header(conn, "x-api-key") do
      [key] when is_binary(key) and byte_size(key) > 0 -> key
      _ -> nil
    end
  end

  defp get_bearer_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] when byte_size(token) > 0 -> token
      _ -> nil
    end
  end

  defp get_basic_auth(conn) do
    case get_req_header(conn, "authorization") do
      ["Basic " <> encoded] ->
        case Base.decode64(encoded) do
          {:ok, decoded} ->
            case String.split(decoded, ":", parts: 2) do
              [username, password] -> {username, password}
              _ -> nil
            end

          :error ->
            nil
        end

      _ ->
        nil
    end
  end

  defp verify_credentials(:api_key, key) do
    # Check configured API keys
    api_keys = get_configured_api_keys()

    case Enum.find(api_keys, fn k -> secure_compare(k.key, key) end) do
      nil ->
        # Also check environment variable
        env_key = System.get_env("CER_API_KEY")

        if env_key && secure_compare(env_key, key) do
          {:ok, default_env_client()}
        else
          {:error, :invalid_api_key}
        end

      %{disabled: true} ->
        {:error, :disabled}

      %{expires_at: expires_at} = client when not is_nil(expires_at) ->
        if DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.after?(expires_at) do
          {:error, :expired}
        else
          {:ok, client}
        end

      client ->
        {:ok, client}
    end
  end

  defp verify_credentials(:bearer, token) do
    # Delegate to existing token verification if available
    case verify_jwt_token(token) do
      {:ok, claims} ->
        {:ok, jwt_claims_to_client(claims)}

      :error ->
        {:error, :invalid_token}
    end
  end

  defp verify_credentials(:basic, {username, password}) do
    # Check configured basic auth credentials
    basic_auth = Application.get_env(:prismatic_cer, :basic_auth, [])

    case Enum.find(basic_auth, fn cred ->
           secure_compare(cred.username, username) and
             secure_compare(cred.password, password)
         end) do
      nil -> {:error, :invalid_basic_auth}
      cred -> {:ok, basic_auth_to_client(cred)}
    end
  end

  defp check_scopes(_client, []), do: :ok

  defp check_scopes(client, required_scopes) do
    client_scopes = MapSet.new(client.scopes)
    required = MapSet.new(required_scopes)

    if MapSet.subset?(required, client_scopes) do
      :ok
    else
      {:error, :insufficient_scope}
    end
  end

  defp get_configured_api_keys do
    :prismatic_cer
    |> Application.get_env(:api_keys, [])
    |> Enum.map(&normalize_api_key/1)
  end

  defp normalize_api_key(key) when is_map(key) do
    %{
      key: Map.get(key, :key) || Map.get(key, "key"),
      name: Map.get(key, :name) || Map.get(key, "name") || "Unknown",
      client_id: Map.get(key, :client_id) || Map.get(key, "client_id") || generate_client_id(),
      scopes: normalize_scopes(Map.get(key, :scopes) || Map.get(key, "scopes") || [:read]),
      rate_limit: Map.get(key, :rate_limit) || Map.get(key, "rate_limit") || 100,
      disabled: Map.get(key, :disabled) || Map.get(key, "disabled") || false,
      expires_at: Map.get(key, :expires_at) || Map.get(key, "expires_at")
    }
  end

  defp normalize_scopes(scopes) when is_list(scopes) do
    Enum.map(scopes, fn
      s when is_atom(s) -> s
      s when is_binary(s) -> String.to_existing_atom(s)
    end)
  rescue
    _ -> [:read]
  end

  defp normalize_scopes(_), do: [:read]

  defp default_env_client do
    %{
      client_id: "env-client",
      name: "Environment API Key",
      scopes: [:screen, :vet, :report, :read, :write],
      rate_limit: 1000
    }
  end

  defp jwt_claims_to_client(claims) do
    %{
      client_id: claims["sub"] || claims["client_id"] || "jwt-client",
      name: claims["name"] || "JWT Client",
      scopes: normalize_scopes(claims["scopes"] || claims["scope"] || [:read]),
      rate_limit: claims["rate_limit"] || 500
    }
  end

  defp basic_auth_to_client(cred) do
    %{
      client_id: Map.get(cred, :client_id) || cred.username,
      name: Map.get(cred, :name) || cred.username,
      scopes: Map.get(cred, :scopes, [:read]),
      rate_limit: Map.get(cred, :rate_limit, 100)
    }
  end

  defp verify_jwt_token(token) do
    # Use Joken for JWT verification if configured
    signer_key = Application.get_env(:prismatic_cer, :jwt_secret)

    if signer_key do
      case Joken.verify(token, Joken.Signer.create("HS256", signer_key)) do
        {:ok, claims} -> {:ok, claims}
        {:error, _} -> :error
      end
    else
      # Fall back to existing token verification
      try do
        case PrismaticWeb.Accounts.ApiTokens.verify_token(token) do
          {_user, scopes} -> {:ok, %{"scopes" => scopes}}
          nil -> :error
        end
      rescue
        _ -> :error
      end
    end
  end

  defp assign_anonymous(conn) do
    conn
    |> assign(:cer_client_id, "anonymous")
    |> assign(:cer_client_name, "Anonymous")
    |> assign(:cer_scopes, [:read])
    |> assign(:cer_rate_limit, 10)
  end

  defp unauthorized(conn, message) do
    conn
    |> put_status(401)
    |> put_resp_content_type("application/json")
    |> send_resp(
      401,
      Jason.encode!(%{
        error: "Unauthorized",
        message: message,
        code: "CER_AUTH_001"
      })
    )
    |> halt()
  end

  defp forbidden(conn, message) do
    conn
    |> put_status(403)
    |> put_resp_content_type("application/json")
    |> send_resp(
      403,
      Jason.encode!(%{
        error: "Forbidden",
        message: message,
        code: "CER_AUTH_002"
      })
    )
    |> halt()
  end

  defp log_access(conn, client) do
    Logger.info("[CerApiAuth] Access granted",
      client_id: client.client_id,
      client_name: client.name,
      path: conn.request_path,
      method: conn.method
    )

    conn
  end

  defp generate_client_id do
    "cer-#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  # Constant-time string comparison to prevent timing attacks
  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    byte_size(a) == byte_size(b) and :crypto.hash_equals(a, b)
  end

  defp secure_compare(_, _), do: false
end
