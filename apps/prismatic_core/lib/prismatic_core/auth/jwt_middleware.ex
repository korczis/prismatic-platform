defmodule PrismaticCore.Auth.JWTMiddleware do
  @moduledoc """
  Phoenix Plug middleware for JWT authentication in MCP infrastructure.

  This plug provides:
  - Automatic JWT token extraction from Authorization header
  - Token verification and claims validation
  - User context injection into connection assigns
  - Flexible authentication requirements (required/optional)
  - Comprehensive error handling and logging

  ## Usage

      # In router or pipeline
      plug PrismaticCore.Auth.JWTMiddleware, required: true

      # In controller
      @spec protected_action(term(), term()) :: term()
      def protected_action(conn, _params) do
        user_id = conn.assigns.current_user_id
        role = conn.assigns.current_user_role
        # ... handle authenticated request
      end

  ## Configuration

      # Required authentication (default)
      plug JWTMiddleware

      # Optional authentication
      plug JWTMiddleware, required: false

      # Custom error handler
      plug JWTMiddleware, error_handler: MyApp.AuthErrorHandler

      # Skip authentication for certain actions
      plug JWTMiddleware when action not in [:public_action]

  ## Connection Assigns

  When authentication succeeds, the following assigns are set:

  - `current_user_id` - User ID from JWT claims
  - `current_user_role` - User role from JWT claims
  - `jwt_claims` - Full JWT claims map
  - `jwt_token` - Original JWT token string

  ## Error Handling

  When authentication fails:

  - **Required=true**: Returns 401 Unauthorized JSON response
  - **Required=false**: Continues with assigns set to nil
  - **Custom handler**: Calls configured error handler function

  ## Security Features

  - **Bearer token extraction**: Supports "Bearer <token>" format
  - **Feature flag integration**: Respects MCP feature flags
  - **Token blacklist checking**: Validates against revoked tokens
  - **Claims validation**: Validates all standard JWT claims
  - **Request logging**: Logs authentication attempts and failures
  """

  import Plug.Conn
  require Logger

  alias PrismaticCore.Auth.JWT
  alias PrismaticCore.FeatureFlags

  @behaviour Plug

  @typedoc "Middleware configuration options"
  @type opts :: [
          required: boolean(),
          error_handler: module(),
          realm: String.t()
        ]

  @doc """
  Initializes the JWT middleware with configuration options.

  ## Options

    * `:required` - Whether authentication is required (default: true)
    * `:error_handler` - Custom error handler module (default: built-in)
    * `:realm` - Authentication realm for WWW-Authenticate header

  ## Examples

      iex> PrismaticCore.Auth.JWTMiddleware.init([])
      [required: true, error_handler: nil, realm: "MCP API"]

      iex> PrismaticCore.Auth.JWTMiddleware.init(required: false)
      [required: false, error_handler: nil, realm: "MCP API"]
  """
  @impl true
  @spec init(opts()) :: opts()
  def init(opts) do
    [
      required: Keyword.get(opts, :required, true),
      error_handler: Keyword.get(opts, :error_handler),
      realm: Keyword.get(opts, :realm, "MCP API")
    ]
  end

  @doc """
  Authenticates the request using JWT tokens.

  Extracts JWT token from Authorization header, verifies it,
  and sets user context in connection assigns.

  ## Examples

      # Successful authentication
      conn = call(conn, required: true)
      assert conn.assigns.current_user_id == "user-123"

      # Failed authentication (required=true)
      conn = call(conn_with_invalid_token, required: true)
      assert conn.status == 401

      # Failed authentication (required=false)
      conn = call(conn_with_invalid_token, required: false)
      assert is_nil(conn.assigns.current_user_id)
  """
  @impl true
  @spec call(Plug.Conn.t(), opts()) :: Plug.Conn.t()
  @doc """
  Executes call.

    iex> PrismaticCore.Auth.JWTMiddleware.call(conn, [])
    result

    iex> PrismaticCore.Auth.JWTMiddleware.call(conn, [])
    result

    iex> PrismaticCore.Auth.JWTMiddleware.call(conn, [])
    result
  """
  def call(conn, opts) do
    # Check if MCP is enabled via feature flags
    unless FeatureFlags.enabled?(:mcp) do
      handle_mcp_disabled(conn, opts)
    else
      authenticate_request(conn, opts)
    end
  end

  ## Private Functions

  # Handles requests when MCP is disabled
  defp handle_mcp_disabled(conn, opts) do
    if Keyword.get(opts, :required) do
      Logger.warning("JWT authentication attempted but MCP is disabled")

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(503, Jason.encode!(%{
        error: "service_unavailable",
        message: "MCP infrastructure is currently disabled"
      }))
      |> halt()
    else
      # Continue without authentication when not required
      assign_anonymous_user(conn)
    end
  end

  # Main authentication logic
  defp authenticate_request(conn, opts) do
    case extract_token(conn) do
      {:ok, token} ->
        verify_and_authenticate(conn, token, opts)

      {:error, :missing_token} ->
        handle_missing_token(conn, opts)

      {:error, reason} ->
        handle_auth_error(conn, opts, reason, "Invalid authorization header")
    end
  end

  # Extracts JWT token from Authorization header
  defp extract_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] when byte_size(token) > 0 ->
        {:ok, String.trim(token)}

      ["bearer " <> token] when byte_size(token) > 0 ->
        {:ok, String.trim(token)}

      [header] when is_binary(header) ->
        Logger.debug("Invalid authorization header format", header: header)
        {:error, :invalid_format}

      [] ->
        {:error, :missing_token}

      headers when is_list(headers) ->
        Logger.warning("Multiple authorization headers present", count: length(headers))
        {:error, :multiple_headers}
    end
  end

  # Verifies token and sets user context
  defp verify_and_authenticate(conn, token, opts) do
    case JWT.verify_token(token) do
      {:ok, claims} ->
        Logger.debug("JWT authentication successful",
          user_id: Map.get(claims, :user_id),
          role: Map.get(claims, :role)
        )

        conn
        |> assign(:current_user_id, Map.get(claims, :user_id))
        |> assign(:current_user_role, Map.get(claims, :role))
        |> assign(:jwt_claims, claims)
        |> assign(:jwt_token, token)

      {:error, reason} ->
        Logger.info("JWT verification failed", reason: reason, token_prefix: String.slice(token, 0, 10))
        if Keyword.get(opts, :required) do
          handle_auth_error(conn, opts, reason, "Token verification failed")
        else
          # For optional auth, just set anonymous user on invalid token
          assign_anonymous_user(conn)
        end
    end
  end

  # Handles missing authentication token
  defp handle_missing_token(conn, opts) do
    if Keyword.get(opts, :required) do
      Logger.debug("Missing JWT token for protected endpoint")
      handle_auth_error(conn, opts, :missing_token, "Authentication required")
    else
      assign_anonymous_user(conn)
    end
  end

  # Sets anonymous user context
  defp assign_anonymous_user(conn) do
    conn
    |> assign(:current_user_id, nil)
    |> assign(:current_user_role, nil)
    |> assign(:jwt_claims, nil)
    |> assign(:jwt_token, nil)
  end

  # Handles authentication errors
  defp handle_auth_error(conn, opts, reason, message) do
    if handler = Keyword.get(opts, :error_handler) do
      handler.handle_auth_error(conn, reason, message)
    else
      send_auth_error_response(conn, opts, reason, message)
    end
  end

  # Sends standard authentication error response
  defp send_auth_error_response(conn, opts, reason, message) do
    {status, error_code} = map_error_to_http(reason)
    realm = Keyword.get(opts, :realm) || "MCP API"

    response = %{
      error: error_code,
      message: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header("www-authenticate", "Bearer realm=\"#{realm}\"")
    |> send_resp(status, Jason.encode!(response))
    |> halt()
  end

  # Maps JWT errors to HTTP status codes
  defp map_error_to_http(reason) do
    case reason do
      :missing_token -> {401, "missing_token"}
      :invalid_token -> {401, "invalid_token"}
      :token_expired -> {401, "token_expired"}
      :token_revoked -> {401, "token_revoked"}
      :invalid_issuer -> {401, "invalid_issuer"}
      :invalid_audience -> {401, "invalid_audience"}
      :signature_verification_failed -> {401, "invalid_signature"}
      :mcp_disabled -> {503, "service_unavailable"}
      :invalid_format -> {401, "invalid_format"}
      :multiple_headers -> {401, "multiple_headers"}
      _ -> {401, "authentication_failed"}
    end
  end

  @doc """
  Helper function to check if current request is authenticated.

  Returns `true` if the connection has a `:current_user_id` assign, `false` otherwise.
  """
  @spec authenticated?(Plug.Conn.t()) :: boolean()
  def authenticated?(conn) do
    not is_nil(Map.get(conn.assigns, :current_user_id))
  end

  @doc """
  Helper function to get current user ID from connection.

  Returns the user ID from the connection assigns, or `nil` if not authenticated.
  """
  @spec current_user_id(Plug.Conn.t()) :: String.t() | nil
  @doc """
  Executes current user id.

    iex> PrismaticCore.Auth.JWTMiddleware.current_user_id(conn)
    result

    iex> PrismaticCore.Auth.JWTMiddleware.current_user_id(conn)
    result

    iex> PrismaticCore.Auth.JWTMiddleware.current_user_id(conn)
    result
  """
  def current_user_id(conn) do
    Map.get(conn.assigns, :current_user_id)
  end

  @doc """
  Helper function to get current user role from connection.

  Returns the user role from the connection assigns, or `nil` if not authenticated.
  """
  @spec current_user_role(Plug.Conn.t()) :: String.t() | nil
  @doc """
  Executes current user role.

    iex> PrismaticCore.Auth.JWTMiddleware.current_user_role(conn)
    result

    iex> PrismaticCore.Auth.JWTMiddleware.current_user_role(conn)
    result

    iex> PrismaticCore.Auth.JWTMiddleware.current_user_role(conn)
    result
  """
  def current_user_role(conn) do
    Map.get(conn.assigns, :current_user_role)
  end

  @doc """
  Helper function to check if current user has specific role.

  Returns `true` if the user's role matches the specified role, `false` otherwise.
  """
  @spec has_role?(Plug.Conn.t(), String.t()) :: boolean()
  def has_role?(conn, role) when is_binary(role) do
    current_user_role(conn) == role
  end

  @doc """
  Helper function to check if current user has any of the specified roles.

  Returns `true` if the user's role is in the list of roles, `false` otherwise.
  """
  @spec has_any_role?(Plug.Conn.t(), [String.t()]) :: boolean()
  def has_any_role?(conn, roles) when is_list(roles) do
    user_role = current_user_role(conn)
    user_role in roles
  end

  @doc """
  Helper function to require authentication and halt if not authenticated.

  ## Examples

      # In controller action
      @spec protected_action(term(), term()) :: term()
      def protected_action(conn, _params) do
        conn = JWTMiddleware.require_auth!(conn)
        # ... continue with authenticated logic
      end
  """
  @spec require_auth!(Plug.Conn.t()) :: Plug.Conn.t()
  def require_auth!(conn) do
    unless authenticated?(conn) do
      send_auth_error_response(conn, [realm: "MCP API"], :missing_token, "Authentication required")
    else
      conn
    end
  end

  @doc """
  Helper function to require specific role and halt if not authorized.

  ## Examples

      # In controller action
      @spec admin_action(term(), term()) :: term()
      def admin_action(conn, _params) do
        conn = JWTMiddleware.require_role!(conn, "admin")
        # ... continue with admin logic
      end
  """
  @spec require_role!(Plug.Conn.t(), String.t()) :: Plug.Conn.t()
  def require_role!(conn, required_role) when is_binary(required_role) do
    conn = require_auth!(conn)

    if conn.halted do
      conn
    else
      unless has_role?(conn, required_role) do
      response = %{
        error: "insufficient_permissions",
        message: "Required role: #{required_role}",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(403, Jason.encode!(response))
      |> halt()
      else
        conn
      end
    end
  end
end
