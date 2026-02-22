defmodule PrismaticWeb.UserSocket do
  @moduledoc """
  Phoenix Socket for real-time channels with JWT authentication.

  Mounts channels for:
  - `audio:*` - Voice I/O Gateway (AudioChannel)
  - `mirror:*` - Diagnostic mirror for bidirectional echo with chaos engineering
  - Future: Chat, notifications, etc.

  ## Connection

  ```javascript
  import {Socket} from "phoenix"

  const socket = new Socket("/socket", {
    params: {token: window.userToken}
  });

  socket.connect();

  const channel = socket.channel("audio:session123", {
    client_type: "web"
  });

  channel.join()
    .receive("ok", resp => console.log("Joined", resp))
    .receive("error", resp => console.error("Failed", resp));
  ```

  ## Security

  - JWT token authentication with full validation
  - Automatic token expiry and revocation checking
  - Session validation per channel
  - Comprehensive security logging
  - Telemetry metrics for auth events
  """

  use Phoenix.Socket

  alias PrismaticCore.Auth.JWT

  require Logger

  # ============================================================================
  # Channel Routes
  # ============================================================================

  ## Channels
  channel "audio:*", PrismaticWeb.AudioChannel
  channel "mirror:*", PrismaticWeb.MirrorChannel
  channel "session_collaboration:*", PrismaticWeb.SessionCollaborationChannel
  channel "streaming:*", PrismaticWeb.StreamingChannel

  # Note: Chat and notification channels will be added in Phase 2+
  # when the corresponding LiveView components are finalized.
  # See PLAT-301 for implementation details.

  # ============================================================================
  # Socket Connection
  # ============================================================================

  @doc """
  Connect to socket with JWT token authentication.

  Validates JWT token and extracts user_id for session management.
  Implements comprehensive security logging and telemetry.

  ## Parameters

    * `params` - Connection parameters including "token"
    * `socket` - Phoenix.Socket struct
    * `_connect_info` - Connection metadata (unused)

  ## Returns

    * `{:ok, socket}` - Successfully authenticated with user_id in assigns
    * `:error` - Authentication failed

  ## Security

  - Validates JWT signature and expiration
  - Checks token revocation status
  - Logs all authentication attempts
  - Emits telemetry for monitoring
  """
  @impl true
  @spec connect(term(), term(), term()) :: term()
  def connect(params, socket, _connect_info) do
    start_time = System.monotonic_time(:microsecond)

    Logger.debug("[UserSocket] Connection attempt",
      params: Map.keys(params),
      transport: socket.transport
    )

    result =
      case authenticate_token(params["token"]) do
        {:ok, user_id} ->
          Logger.info("[UserSocket] Authentication successful",
            user_id: user_id,
            transport: socket.transport
          )

          emit_auth_telemetry(:success, start_time, %{user_id: user_id})

          socket =
            socket
            |> assign(:user_id, user_id)
            |> assign(:authenticated_at, System.system_time(:millisecond))
            |> assign(:auth_method, :jwt)

          {:ok, socket}

        {:error, reason} ->
          Logger.warning("[UserSocket] Authentication failed",
            reason: reason,
            transport: socket.transport
          )

          emit_auth_telemetry(:failure, start_time, %{reason: reason})
          :error
      end

    result
  end

  @doc """
  Socket ID for presence tracking and session management.

  Returns unique identifier for this socket connection based on authenticated user_id.
  This enables proper presence tracking and allows the system to terminate all
  sockets for a specific user when needed (e.g., on logout or security events).

  ## Returns

    * `"user_socket:{user_id}"` - For authenticated connections
    * `nil` - For unauthenticated connections (should not happen post-auth)
  """
  @impl true
  @spec id(term()) :: term()
  def id(socket) do
    case Map.get(socket.assigns, :user_id) do
      nil ->
        Logger.error("[UserSocket] Socket ID requested but user_id not found in assigns")
        nil

      user_id ->
        "user_socket:#{user_id}"
    end
  end

  # ============================================================================
  # Private Authentication Helpers
  # ============================================================================

  @doc false
  @spec authenticate_token(String.t() | nil) :: {:ok, String.t()} | {:error, atom()}
  defp authenticate_token(nil) do
    Logger.warning("[UserSocket] Authentication attempt with missing token")
    {:error, :missing_token}
  end

  defp authenticate_token("") do
    Logger.warning("[UserSocket] Authentication attempt with empty token")
    {:error, :empty_token}
  end

  defp authenticate_token(token) when is_binary(token) do
    case JWT.verify_token(token) do
      {:ok, claims} ->
        extract_user_id(claims)

      {:error, :mcp_disabled} ->
        Logger.error("[UserSocket] JWT authentication disabled - MCP feature flag not enabled")
        {:error, :auth_disabled}

      {:error, :token_expired} ->
        Logger.info("[UserSocket] Token verification failed - token expired")
        {:error, :token_expired}

      {:error, :token_revoked} ->
        Logger.warning("[UserSocket] Token verification failed - token revoked")
        {:error, :token_revoked}

      {:error, :invalid_issuer} ->
        Logger.warning("[UserSocket] Token verification failed - invalid issuer")
        {:error, :invalid_token}

      {:error, :invalid_audience} ->
        Logger.warning("[UserSocket] Token verification failed - invalid audience")
        {:error, :invalid_token}

      {:error, :signature_verification_failed} ->
        Logger.warning("[UserSocket] Token verification failed - invalid signature")
        {:error, :invalid_signature}

      {:error, :invalid_format} ->
        Logger.warning("[UserSocket] Token verification failed - malformed token format")
        {:error, :malformed_token}

      {:error, reason} ->
        Logger.error("[UserSocket] Token verification failed",
          reason: reason,
          error_type: :unexpected_jwt_error
        )

        {:error, :verification_failed}
    end
  end

  defp authenticate_token(_invalid) do
    Logger.warning("[UserSocket] Authentication attempt with invalid token type")
    {:error, :invalid_token_type}
  end

  @doc false
  @spec extract_user_id(map()) :: {:ok, String.t()} | {:error, atom()}
  defp extract_user_id(claims) when is_map(claims) do
    case claims do
      %{user_id: user_id} when is_binary(user_id) and byte_size(user_id) > 0 ->
        {:ok, user_id}

      %{user_id: user_id} when is_integer(user_id) ->
        {:ok, Integer.to_string(user_id)}

      %{user_id: nil} ->
        Logger.error("[UserSocket] Claims contain nil user_id", claims: inspect(claims))
        {:error, :nil_user_id}

      %{user_id: invalid} ->
        Logger.error("[UserSocket] Claims contain invalid user_id type",
          user_id: inspect(invalid),
          type: invalid.__struct__
        )

        {:error, :invalid_user_id_type}

      _missing ->
        Logger.error("[UserSocket] Claims missing user_id field", claims: inspect(claims))
        {:error, :missing_user_id}
    end
  end

  @doc false
  @spec emit_auth_telemetry(atom(), integer(), map()) :: :ok
  defp emit_auth_telemetry(status, start_time, metadata) do
    end_time = System.monotonic_time(:microsecond)
    duration = end_time - start_time

    :telemetry.execute(
      [:prismatic_web, :user_socket, :authentication, status],
      %{duration: duration, count: 1},
      Map.merge(metadata, %{
        timestamp: System.system_time(:millisecond),
        transport: :websocket
      })
    )

    :ok
  end
end
