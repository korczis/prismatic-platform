defmodule AppAiDriftWeb.Plugs.APIAuth do
  @moduledoc """
  API Authentication plug for AI Drift.

  Provides API key authentication with support for:
  - Bearer token authentication
  - API key validation
  - Token blacklisting
  - Environment-based configuration
  """

  import Plug.Conn
  require Logger

  @type conn :: Plug.Conn.t()
  @type opts :: keyword()

  def init(opts), do: opts

  @spec call(conn(), opts()) :: conn()
  def call(conn, _opts) do
    # Get environment configuration
    env = System.get_env("MIX_ENV") || "prod"
    require_auth = System.get_env("AI_DRIFT_REQUIRE_AUTH") != "false"

    # Bypass auth in test/dev if configured
    if env in ["test", "dev"] and not require_auth do
      assign_anonymous_user(conn)
    else
      authenticate(conn)
    end
  end

  @spec authenticate(conn()) :: conn()
  defp authenticate(conn) do
    case get_authorization_header(conn) do
      {:ok, token} ->
        validate_token(conn, token)

      {:error, reason} ->
        reject_unauthorized(conn, reason)
    end
  end

  @spec get_authorization_header(conn()) :: {:ok, String.t()} | {:error, String.t()}
  defp get_authorization_header(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] when byte_size(token) > 0 ->
        {:ok, token}

      [_invalid] ->
        {:error, "Invalid Authorization header format"}

      [] ->
        # Also check for X-API-Key header
        case get_req_header(conn, "x-api-key") do
          [key] when byte_size(key) > 0 ->
            {:ok, key}

          _ ->
            {:error, "Missing or invalid Authorization header"}
        end

      _ ->
        {:error, "Multiple Authorization headers"}
    end
  end

  @spec validate_token(conn(), String.t()) :: conn()
  defp validate_token(conn, token) do
    # Check blacklist first
    if token_blacklisted?(token) do
      reject_unauthorized(conn, "Token has been revoked")
    else
      case verify_api_token(token) do
        {:ok, user_context} ->
          # Log successful authentication
          log_authentication(token, user_context, :success)

          conn
          |> assign(:current_user, user_context.user)
          |> assign(:api_scopes, user_context.scopes)
          |> assign(:tenant_id, user_context.tenant_id)

        {:error, reason} ->
          # Log failed authentication
          log_authentication(token, nil, {:failure, reason})
          reject_unauthorized(conn, reason)
      end
    end
  end

  @spec verify_api_token(String.t()) :: {:ok, map()} | {:error, String.t()}
  defp verify_api_token(token) do
    # Get API keys from environment or database
    api_keys = get_api_keys()

    case Map.get(api_keys, token) do
      nil ->
        {:error, "Invalid or expired token"}

      context when is_map(context) ->
        # Check expiration if present
        if token_expired?(context) do
          {:error, "Token expired"}
        else
          {:ok, context}
        end
    end
  end

  @spec get_api_keys() :: map()
  defp get_api_keys do
    # Load from environment variables first
    env_keys = load_env_api_keys()

    # In production, also load from database
    db_keys =
      if System.get_env("MIX_ENV") == "prod" do
        load_database_api_keys()
      else
        %{}
      end

    Map.merge(env_keys, db_keys)
  end

  @spec load_env_api_keys() :: map()
  defp load_env_api_keys do
    # Support multiple API keys from environment
    # Format: AI_DRIFT_API_KEYS=key1:user1:tenant1,key2:user2:tenant2
    case System.get_env("AI_DRIFT_API_KEYS") do
      nil ->
        # Default development key if nothing configured
        if System.get_env("MIX_ENV") in ["dev", "test"] do
          %{
            "dev-token-123" => %{
              user: "dev-user",
              tenant_id: "default",
              scopes: [:read, :write],
              expires_at: nil
            }
          }
        else
          %{}
        end

      keys_string ->
        parse_api_keys_string(keys_string)
    end
  end

  @spec parse_api_keys_string(String.t()) :: map()
  defp parse_api_keys_string(keys_string) do
    keys_string
    |> String.split(",", trim: true)
    |> Enum.reduce(%{}, fn key_entry, acc ->
      case String.split(key_entry, ":", parts: 4) do
        [key, user, tenant, scopes] ->
          Map.put(acc, key, %{
            user: user,
            tenant_id: tenant,
            scopes: parse_scopes(scopes),
            expires_at: nil
          })

        [key, user, tenant] ->
          Map.put(acc, key, %{
            user: user,
            tenant_id: tenant,
            scopes: [:read, :write],
            expires_at: nil
          })

        _ ->
          Logger.warning("Invalid API key format: #{key_entry}")
          acc
      end
    end)
  end

  @valid_scopes ~w(read write admin analyze manage audit monitor export)a

  @spec parse_scopes(String.t()) :: list(atom())
  defp parse_scopes(scopes_string) do
    scopes_string
    |> String.split("|", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.flat_map(fn scope_str ->
      case Enum.find(@valid_scopes, fn s -> Atom.to_string(s) == scope_str end) do
        nil -> []
        valid_scope -> [valid_scope]
      end
    end)
  end

  @spec load_database_api_keys() :: map()
  defp load_database_api_keys do
    # Database-backed API keys: awaiting ai_drift_api_keys schema migration
    # Will query ai_drift_api_keys table when schema is available
    %{}
  end

  @spec token_blacklisted?(String.t()) :: boolean()
  defp token_blacklisted?(token) do
    # Check ETS blacklist cache first
    case :ets.lookup(:ai_drift_token_blacklist, token) do
      [{^token, _}] -> true
      [] -> false
    end
  rescue
    ArgumentError ->
      # Table doesn't exist yet
      false
  end

  @spec token_expired?(map()) :: boolean()
  defp token_expired?(%{expires_at: nil}), do: false

  defp token_expired?(%{expires_at: expires_at}) do
    DateTime.compare(expires_at, DateTime.utc_now()) == :lt
  end

  @spec assign_anonymous_user(conn()) :: conn()
  defp assign_anonymous_user(conn) do
    conn
    |> assign(:current_user, "anonymous")
    |> assign(:api_scopes, [:read, :write, :analyze, :audit, :admin])
    |> assign(:tenant_id, "default")
  end

  @spec reject_unauthorized(conn(), String.t()) :: conn()
  defp reject_unauthorized(conn, reason) do
    conn
    |> put_status(401)
    |> put_resp_content_type("application/json")
    |> send_resp(
      401,
      Jason.encode!(%{
        error: "Unauthorized",
        message: reason,
        timestamp: DateTime.utc_now()
      })
    )
    |> halt()
  end

  @spec log_authentication(String.t(), map() | nil, :success | {:failure, String.t()}) :: :ok
  defp log_authentication(token, user_context, result) do
    # Mask token for security
    masked_token = mask_token(token)

    case result do
      :success ->
        Logger.info("API authentication successful",
          token: masked_token,
          user: user_context.user,
          tenant: user_context.tenant_id
        )

      {:failure, reason} ->
        Logger.warning("API authentication failed",
          token: masked_token,
          reason: reason
        )
    end

    :ok
  end

  @spec mask_token(String.t()) :: String.t()
  defp mask_token(token) when byte_size(token) <= 8 do
    "***"
  end

  defp mask_token(token) do
    visible = String.slice(token, 0..3)
    "#{visible}...***"
  end
end
