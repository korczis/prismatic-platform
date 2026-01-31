defmodule PrismaticPerimeter.Security.Authentication do
  @moduledoc """
  Production-ready authentication and authorization for Prismatic Perimeter.

  Implements JWT-based authentication with role-based access control (RBAC)
  and API key management for M2M authentication.

  ## Features
  - JWT token validation and generation
  - API key authentication
  - Role-based access control
  - Rate limiting integration
  - Audit logging
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.Security.{RateLimiter, InputValidator, Token}

  @type auth_method :: :jwt | :api_key | :basic_auth
  @type permission :: :read | :write | :admin | :monitor
  @type role :: :viewer | :analyst | :admin | :service

  @type auth_context :: %{
    user_id: String.t() | nil,
    tenant_id: String.t(),
    roles: [role()],
    permissions: [permission()],
    method: auth_method(),
    metadata: map()
  }

  # JWT configuration (now handled by Token module)
  @jwt_expiry 3600  # 1 hour

  # API key prefix for identification
  @api_key_prefix "psp_"

  # Rate limiting defaults
  @default_rate_limit 100  # requests per minute
  @burst_limit 20          # burst allowance

  # --- Public API ---

  @doc """
  Starts the authentication service.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Authenticates a request using the provided credentials.
  """
  @spec authenticate(String.t(), keyword()) :: {:ok, auth_context()} | {:error, atom()}
  def authenticate(token, opts \\ []) do
    method = detect_auth_method(token)

    with :ok <- check_rate_limit(token, opts),
         {:ok, context} <- validate_credentials(token, method, opts),
         :ok <- audit_auth_attempt(context, :success) do
      :telemetry.execute([:prismatic_perimeter, :auth, :success], %{count: 1}, %{method: method})
      {:ok, context}
    else
      {:error, reason} = error ->
        audit_auth_attempt(%{token: token, method: method}, :failure, reason)
        :telemetry.execute([:prismatic_perimeter, :auth, :failure], %{count: 1}, %{method: method, reason: reason})
        error
    end
  end

  @doc """
  Authorizes an action based on the authentication context.
  """
  @spec authorize(auth_context(), permission()) :: :ok | {:error, :unauthorized}
  def authorize(%{permissions: permissions} = context, required_permission) do
    if required_permission in permissions do
      :telemetry.execute([:prismatic_perimeter, :auth, :authorized], %{count: 1}, %{permission: required_permission})
      :ok
    else
      :telemetry.execute([:prismatic_perimeter, :auth, :unauthorized], %{count: 1}, %{permission: required_permission})
      Logger.warning("Authorization failed for #{inspect(context.user_id)}: missing #{required_permission}")
      {:error, :unauthorized}
    end
  end

  @doc """
  Generates a JWT token for the given user context.
  """
  @spec generate_token(map()) :: {:ok, String.t()} | {:error, atom()}
  def generate_token(claims) do
    with {:ok, validated_claims} <- validate_claims(claims) do
      # Use the Token module with default signer from config
      {:ok, token, _claims} = Token.generate_and_sign(validated_claims)
      {:ok, token}
    end
  end

  @doc """
  Creates a new API key for service-to-service authentication.
  """
  @spec create_api_key(String.t(), keyword()) :: {:ok, String.t()} | {:error, atom()}
  def create_api_key(service_name, opts \\ []) do
    with :ok <- validate_service_name(service_name) do
      key = generate_api_key()
      store_api_key(key, service_name, opts)
      {:ok, key}
    end
  end

  @doc """
  Revokes an API key or JWT token.
  """
  @spec revoke(String.t()) :: :ok | {:error, atom()}
  def revoke(token) do
    GenServer.call(__MODULE__, {:revoke, token})
  end

  @doc """
  Validates input against security rules.
  """
  @spec validate_input(any(), atom()) :: {:ok, any()} | {:error, String.t()}
  def validate_input(input, type) do
    InputValidator.validate(input, type)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    # Initialize ETS tables for token/key storage - only if they don't exist
    unless :ets.whereis(:api_keys) != :undefined do
      :ets.new(:api_keys, [:set, :named_table, :public])
    end

    unless :ets.whereis(:revoked_tokens) != :undefined do
      :ets.new(:revoked_tokens, [:set, :named_table, :public])
    end

    # Schedule cleanup of expired tokens
    schedule_cleanup()

    {:ok, %{
      api_keys: %{},
      revoked_tokens: MapSet.new(),
      stats: %{
        auth_attempts: 0,
        auth_successes: 0,
        auth_failures: 0
      }
    }}
  end

  @impl true
  def handle_call({:revoke, token}, _from, state) do
    new_state = %{state | revoked_tokens: MapSet.put(state.revoked_tokens, token)}
    :ets.insert(:prismatic_perimeter_revoked_tokens, {token, DateTime.utc_now()})
    Logger.info("Token revoked: #{String.slice(token, 0..10)}...")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    cleanup_expired_tokens()
    schedule_cleanup()
    {:noreply, state}
  end

  # --- Private Functions ---

  defp detect_auth_method(token) do
    cond do
      String.starts_with?(token, @api_key_prefix) -> :api_key
      String.contains?(token, ".") -> :jwt
      true -> :basic_auth
    end
  end

  defp check_rate_limit(token, opts) do
    limit = Keyword.get(opts, :rate_limit, @default_rate_limit)
    burst = Keyword.get(opts, :burst_limit, @burst_limit)

    case RateLimiter.check(token, limit, burst) do
      :ok -> :ok
      {:error, :rate_limited} -> {:error, :rate_limited}
    end
  end

  defp validate_credentials(token, :jwt, _opts) do
    # Use the Token module for verification
    case Token.verify_and_validate(token) do
      {:ok, claims} ->
        if token_revoked?(token) do
          {:error, :token_revoked}
        else
          build_auth_context(claims, :jwt)
        end
      {:error, _} ->
        {:error, :invalid_token}
    end
  end

  defp validate_credentials(token, :api_key, _opts) do
    case :ets.lookup(:prismatic_perimeter_api_keys, token) do
      [{^token, service_info}] ->
        build_auth_context(service_info, :api_key)
      [] ->
        {:error, :invalid_api_key}
    end
  end

  defp validate_credentials(_token, :basic_auth, _opts) do
    # Basic auth not implemented for MVP
    {:error, :unsupported_auth_method}
  end

  defp token_revoked?(token) do
    case :ets.lookup(:prismatic_perimeter_revoked_tokens, token) do
      [{^token, _}] -> true
      [] -> false
    end
  end

  defp build_auth_context(data, method) do
    context = %{
      user_id: Map.get(data, "user_id") || Map.get(data, :service_name),
      tenant_id: Map.get(data, "tenant_id", "default"),
      roles: parse_roles(Map.get(data, "roles", [])),
      permissions: derive_permissions(Map.get(data, "roles", [])),
      method: method,
      metadata: Map.drop(data, ["user_id", "tenant_id", "roles"])
    }
    {:ok, context}
  end

  defp parse_roles(roles) when is_list(roles) do
    Enum.map(roles, &String.to_existing_atom/1)
  rescue
    _ -> [:viewer]
  end

  defp parse_roles(_), do: [:viewer]

  defp derive_permissions(roles) do
    roles
    |> Enum.flat_map(&role_permissions/1)
    |> Enum.uniq()
  end

  defp role_permissions("admin"), do: [:read, :write, :admin, :monitor]
  defp role_permissions("analyst"), do: [:read, :write, :monitor]
  defp role_permissions("viewer"), do: [:read, :monitor]
  defp role_permissions("service"), do: [:read, :write]
  defp role_permissions(_), do: [:read]

  defp validate_claims(claims) do
    required_fields = ["user_id", "tenant_id"]

    if Enum.all?(required_fields, &Map.has_key?(claims, &1)) do
      {:ok, Map.put(claims, "exp", System.system_time(:second) + @jwt_expiry)}
    else
      {:error, :invalid_claims}
    end
  end

  defp validate_service_name(name) when is_binary(name) and byte_size(name) > 0, do: :ok
  defp validate_service_name(_), do: {:error, :invalid_service_name}

  defp generate_api_key do
    @api_key_prefix <> Base.url_encode64(:crypto.strong_rand_bytes(32))
  end

  defp store_api_key(key, service_name, opts) do
    info = %{
      service_name: service_name,
      created_at: DateTime.utc_now(),
      roles: Keyword.get(opts, :roles, ["service"]),
      tenant_id: Keyword.get(opts, :tenant_id, "default")
    }
    :ets.insert(:prismatic_perimeter_api_keys, {key, info})
  end

  defp audit_auth_attempt(context, status, reason \\ nil) do
    Logger.info("Auth attempt: #{status} - #{inspect(context)} #{if reason, do: "- #{reason}"}")
    # In production, this would write to audit log
    :ok
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_expired, :timer.hours(1))
  end

  defp cleanup_expired_tokens do
    cutoff = DateTime.add(DateTime.utc_now(), -24, :hour)

    :ets.select_delete(:prismatic_perimeter_revoked_tokens, [
      {
        {:"$1", :"$2"},
        [{:<, :"$2", cutoff}],
        [true]
      }
    ])

    Logger.debug("Cleaned up expired revoked tokens")
  end

  defp create_table_if_not_exists(table_name) do
    case :ets.whereis(table_name) do
      :undefined -> :ets.new(table_name, [:set, :named_table, :public])
      _ref -> table_name
    end
  end
end