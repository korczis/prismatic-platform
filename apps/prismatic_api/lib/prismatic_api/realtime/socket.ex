defmodule PrismaticApi.Realtime.Socket do
  @moduledoc """
  Phoenix Socket for WebSocket connections to the Prismatic API.

  Provides real-time communication channels for:
  - API endpoint call notifications
  - System event broadcasting
  - Live data subscriptions

  ## Configuration

      config :prismatic_api, PrismaticApi.Realtime.Socket,
        timeout: 45_000,
        transport_log: :debug,
        max_channels_per_connection: 10

  ## Connection

  Connect via WebSocket at:

      ws://localhost:4004/api/socket/websocket

  With optional parameters:
  - `token` - Authentication token (Bearer token)
  - `vsn` - Protocol version (default: "2.0.0")

  ## Channel Topics

  Available channel topics:
  - `api:*` - Subscribe to all API events
  - `api:<app>` - Subscribe to specific app events (e.g., `api:storage`)
  - `api:<app>:<action>` - Subscribe to specific action events
  - `system:*` - System-wide events
  - `system:health` - Health status updates

  ## Events

  Incoming events:
  - `subscribe` - Subscribe to a topic pattern
  - `unsubscribe` - Unsubscribe from a topic
  - `call` - Execute an API call via WebSocket

  Outgoing events:
  - `api_call` - API endpoint was called
  - `api_result` - API call completed (for `call` requests)
  - `api_error` - API call failed
  - `system_event` - System-level event
  """

  use Phoenix.Socket

  require Logger

  # Note: ChannelRegistry and SubscriptionManager used at runtime via ApiChannel
  # alias PrismaticApi.Realtime.{ChannelRegistry, SubscriptionManager}

  # Maximum age of a socket with no activity
  @socket_timeout Application.compile_env(:prismatic_api, [:realtime, :socket_timeout], 45_000)

  # Channels
  channel "api:*", PrismaticApi.Realtime.ApiChannel
  channel "system:*", PrismaticApi.Realtime.SystemChannel

  @impl true
  @spec connect(map(), Phoenix.Socket.t(), map()) :: {:ok, Phoenix.Socket.t()} | {:error, term()}
  def connect(params, socket, connect_info) do
    start_time = System.monotonic_time(:microsecond)

    with {:ok, user_context} <- authenticate(params, connect_info) do
      socket =
        socket
        |> assign(:user_id, user_context.user_id)
        |> assign(:user_context, user_context)
        |> assign(:connected_at, DateTime.utc_now())
        |> assign(:client_ip, get_client_ip(connect_info))
        |> assign(:subscriptions, MapSet.new())

      duration = System.monotonic_time(:microsecond) - start_time

      emit_connect_telemetry(socket, duration, :success)

      Logger.debug(
        "WebSocket connected: user_id=#{user_context.user_id}, ip=#{socket.assigns.client_ip}"
      )

      {:ok, socket}
    else
      {:error, reason} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_connect_telemetry(nil, duration, :failed)
        Logger.warning("WebSocket connection rejected: #{inspect(reason)}")
        {:error, :unauthorized}
    end
  end

  @impl true
  @spec id(Phoenix.Socket.t()) :: String.t() | nil
  def id(socket) do
    case Map.get(socket.assigns, :user_id) do
      nil -> nil
      user_id -> "user_socket:#{user_id}"
    end
  end

  @doc """
  Returns the socket timeout configuration.
  """
  @spec socket_timeout() :: non_neg_integer()
  def socket_timeout, do: @socket_timeout

  # Private functions

  defp authenticate(%{"token" => token}, _connect_info) when is_binary(token) do
    # Validate Bearer token
    case validate_token(token) do
      {:ok, user_context} -> {:ok, user_context}
      {:error, reason} -> {:error, reason}
    end
  end

  defp authenticate(%{}, connect_info) do
    # Try session-based auth from cookies
    case get_in(connect_info, [:session, "user_id"]) do
      nil ->
        # Allow anonymous connections with limited capabilities
        {:ok,
         %{user_id: "anonymous:#{generate_anonymous_id()}", roles: [:viewer], anonymous: true}}

      user_id ->
        {:ok, %{user_id: user_id, roles: [:user], anonymous: false}}
    end
  end

  defp validate_token(token) do
    # Check if it's a Prismatic API token
    cond do
      String.starts_with?(token, "prism_") ->
        # Validate API token
        # In a real implementation, this would check against the token store
        {:ok,
         %{user_id: "api_user:#{String.slice(token, 6..13)}", roles: [:api], anonymous: false}}

      String.starts_with?(token, "test_") ->
        # Test token for development
        {:ok, %{user_id: "test_user", roles: [:admin], anonymous: false}}

      true ->
        {:error, :invalid_token}
    end
  end

  defp generate_anonymous_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp get_client_ip(connect_info) do
    case connect_info[:x_headers] do
      headers when is_list(headers) ->
        case List.keyfind(headers, "x-forwarded-for", 0) do
          {"x-forwarded-for", value} ->
            value |> String.split(",") |> List.first() |> String.trim()

          nil ->
            case connect_info[:peer_data] do
              %{address: addr} -> addr |> Tuple.to_list() |> Enum.join(".")
              _ -> "unknown"
            end
        end

      _ ->
        case connect_info[:peer_data] do
          %{address: addr} -> addr |> Tuple.to_list() |> Enum.join(".")
          _ -> "unknown"
        end
    end
  end

  defp emit_connect_telemetry(socket, duration, status) do
    metadata =
      if socket do
        %{
          user_id: Map.get(socket.assigns, :user_id),
          client_ip: Map.get(socket.assigns, :client_ip),
          status: status
        }
      else
        %{status: status}
      end

    :telemetry.execute(
      [:prismatic_api, :realtime, :socket_connect],
      %{duration: duration},
      metadata
    )
  end
end
