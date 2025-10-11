defmodule PrismaticWeb.UserSocket do
  @moduledoc """
  Phoenix Socket for real-time channels.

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

  - Token-based authentication (Phase 2)
  - Session validation per channel
  - Rate limiting (Phase 2)
  """

  use Phoenix.Socket

  require Logger

  # ============================================================================
  # Channel Routes
  # ============================================================================

  ## Channels
  channel "audio:*", PrismaticWeb.AudioChannel
  channel "mirror:*", PrismaticWeb.MirrorChannel

  # TODO Phase 2+: Add more channels
  # channel "chat:*", PrismaticWeb.ChatChannel
  # channel "notifications:*", PrismaticWeb.NotificationChannel

  # ============================================================================
  # Socket Connection
  # ============================================================================

  @doc """
  Connect to socket with optional token authentication.

  Phase 1: Allow all connections
  Phase 2: Validate token and session
  """
  @impl true
  def connect(params, socket, _connect_info) do
    Logger.debug("[UserSocket] Connection attempt",
      params: Map.keys(params),
      transport: socket.transport
    )

    # TODO Phase 2: Implement token validation
    # case authenticate_token(params["token"]) do
    #   {:ok, user_id} ->
    #     {:ok, assign(socket, :user_id, user_id)}
    #   {:error, reason} ->
    #     Logger.warning("[UserSocket] Auth failed", reason: reason)
    #     :error
    # end

    # Phase 1: Allow all connections (development)
    {:ok, assign(socket, :connected_at, System.system_time(:millisecond))}
  end

  @doc """
  Socket ID for presence tracking and session management.

  Returns unique identifier for this socket connection.
  """
  @impl true
  def id(socket) do
    # TODO Phase 2: Use user_id for authenticated connections
    # "user_socket:#{socket.assigns.user_id}"

    # Phase 1: Use connection timestamp
    "user_socket:#{socket.assigns.connected_at}"
  end

  # ============================================================================
  # Private Helpers (Phase 2+)
  # ============================================================================

  # TODO Phase 2: Implement token authentication
  # defp authenticate_token(nil), do: {:error, :missing_token}
  #
  # defp authenticate_token(token) do
  #   case Phoenix.Token.verify(
  #     PrismaticWeb.Endpoint,
  #     "user socket",
  #     token,
  #     max_age: 86400  # 24 hours
  #   ) do
  #     {:ok, user_id} -> {:ok, user_id}
  #     {:error, reason} -> {:error, reason}
  #   end
  # end
end
