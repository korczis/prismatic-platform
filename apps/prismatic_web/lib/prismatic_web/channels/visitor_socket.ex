defmodule PrismaticWeb.VisitorSocket do
  @moduledoc """
  Phoenix Socket for anonymous visitor tracking.

  This socket allows unauthenticated connections for visitor intelligence.
  It uses visitor_id and fingerprint for identification instead of JWT tokens.

  ## Features

  - Anonymous connection with visitor_id
  - Fingerprint-based identification
  - Real-time event streaming
  - Reverse channel for server-initiated commands
  - Evercookie coordination

  ## Connection

  ```javascript
  const socket = new Socket("/socket/visitor", {
    params: {
      visitor_id: visitorId,
      session_id: sessionId,
      fingerprint_hash: fingerprintHash
    }
  });

  socket.connect();

  const channel = socket.channel("visitor:lobby", {});
  channel.join();
  ```
  """

  use Phoenix.Socket

  require Logger

  # ============================================================================
  # Channel Routes
  # ============================================================================

  channel "visitor:*", PrismaticWeb.VisitorChannel

  # ============================================================================
  # Socket Connection
  # ============================================================================

  @doc """
  Connect to socket with visitor identification.

  Accepts anonymous connections using visitor_id for tracking.
  """
  @impl true
  @spec connect(map(), Phoenix.Socket.t(), map()) :: {:ok, Phoenix.Socket.t()} | :error
  def connect(params, socket, connect_info) do
    visitor_id = Map.get(params, "visitor_id")
    session_id = Map.get(params, "session_id")
    fingerprint_hash = Map.get(params, "fingerprint_hash")

    # Generate visitor_id if not provided
    visitor_id = visitor_id || generate_visitor_id()

    Logger.debug("[VisitorSocket] Connection",
      visitor_id: visitor_id,
      session_id: session_id,
      has_fingerprint: not is_nil(fingerprint_hash)
    )

    # Extract client info from connect_info
    client_ip = extract_client_ip(connect_info)
    user_agent = extract_user_agent(connect_info)

    socket =
      socket
      |> assign(:visitor_id, visitor_id)
      |> assign(:session_id, session_id)
      |> assign(:fingerprint_hash, fingerprint_hash)
      |> assign(:client_ip, client_ip)
      |> assign(:user_agent, user_agent)
      |> assign(:connected_at, DateTime.truncate(DateTime.utc_now(), :second))

    {:ok, socket}
  end

  @doc """
  Socket ID for presence tracking.

  Uses visitor_id for socket identification.
  """
  @impl true
  @spec id(Phoenix.Socket.t()) :: String.t() | nil
  def id(socket) do
    case Map.get(socket.assigns, :visitor_id) do
      nil -> nil
      visitor_id -> "visitor_socket:#{visitor_id}"
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp generate_visitor_id do
    timestamp = :microsecond |> System.system_time() |> Integer.to_string(36)
    random = 8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "anon_#{timestamp}_#{random}"
  end

  defp extract_client_ip(connect_info) do
    case connect_info do
      %{x_headers: headers} ->
        # Check X-Forwarded-For
        case Enum.find(headers, fn {k, _v} -> String.downcase(k) == "x-forwarded-for" end) do
          {_, ip} ->
            ip
            |> String.split(",")
            |> List.first()
            |> String.trim()

          nil ->
            extract_peer_ip(connect_info)
        end

      _ ->
        extract_peer_ip(connect_info)
    end
  end

  defp extract_peer_ip(connect_info) do
    case Map.get(connect_info, :peer_data) do
      %{address: address} -> address |> :inet.ntoa() |> to_string()
      _ -> "unknown"
    end
  end

  defp extract_user_agent(connect_info) do
    case connect_info do
      %{x_headers: headers} ->
        case Enum.find(headers, fn {k, _v} -> String.downcase(k) == "user-agent" end) do
          {_, ua} -> ua
          nil -> "Unknown"
        end

      _ ->
        "Unknown"
    end
  end
end
