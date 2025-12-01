defmodule PrismaticWeb.MirrorLive do
  @moduledoc """
  LiveView dashboard for Mirror diagnostic endpoints.

  Provides real-time monitoring and management interface for:
  - HTTP echo sessions
  - SSE streaming connections
  - WebSocket channels
  - Chaos engineering controls
  - Session history and statistics

  ## Features

  - **Real-time Session Tracking**: Live updates via Phoenix.PubSub
  - **Interactive Controls**: Chaos parameter adjustment
  - **Event Viewer**: Real-time event stream with filtering
  - **Session History**: Browsable history with TTL management
  - **Flowbite UI**: Modern, responsive interface

  ## Route

  ```elixir
  live "/mirror", PrismaticWeb.MirrorLive, :index
  ```
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub

  require Logger

  # ============================================================================
  # Lifecycle
  # ============================================================================

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to mirror events
      PubSub.subscribe(Prismatic.PubSub, "mirror:events")
      PubSub.subscribe(Prismatic.PubSub, "mirror:sessions")

      # Schedule periodic stats refresh
      schedule_stats_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Mirror Diagnostic Console")
      |> assign(:active_sessions, %{})
      |> assign(:recent_events, [])
      |> assign(:stats, initial_stats())
      |> assign(:chaos_config, default_chaos_config())
      |> assign(:selected_protocol, "all")
      |> assign(:auto_scroll, true)
      |> assign(:max_events, 100)

    {:ok, socket}
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_chaos_config", params, socket) do
    chaos_config = %{
      delay_ms: parse_integer(params["delay_ms"], 0),
      jitter_ms: parse_integer(params["jitter_ms"], 0),
      drop_rate: parse_float(params["drop_rate"], 0.0)
    }

    socket = assign(socket, :chaos_config, chaos_config)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_protocol", %{"protocol" => protocol}, socket) do
    {:noreply, assign(socket, :selected_protocol, protocol)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_auto_scroll", _params, socket) do
    {:noreply, assign(socket, :auto_scroll, !socket.assigns.auto_scroll)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_events", _params, socket) do
    {:noreply, assign(socket, :recent_events, [])}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("test_http", params, socket) do
    # Trigger HTTP echo test
    case test_http_echo(socket.assigns.chaos_config, params) do
      {:ok, response} ->
        event = create_event("http", "echo", response)
        socket = update_events(socket, event)
        {:noreply, put_flash(socket, :info, "HTTP echo successful")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "HTTP echo failed: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("test_websocket", params, socket) do
    session_id = params["session_id"] || generate_session_id()

    socket =
      socket
      |> put_flash(:info, "WebSocket test: Connect to mirror:#{session_id}")
      |> assign(:test_session_id, session_id)

    {:noreply, socket}
  end

  # ============================================================================
  # PubSub Handlers
  # ============================================================================

  @impl true
  def handle_info({:mirror_event, event}, socket) do
    socket = update_events(socket, event)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:session_joined, session_info}, socket) do
    sessions = Map.put(socket.assigns.active_sessions, session_info.id, session_info)
    socket = assign(socket, :active_sessions, sessions)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:session_left, session_id}, socket) do
    sessions = Map.delete(socket.assigns.active_sessions, session_id)
    socket = assign(socket, :active_sessions, sessions)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    stats = fetch_current_stats()
    socket = assign(socket, :stats, stats)

    schedule_stats_refresh()

    {:noreply, socket}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp schedule_stats_refresh do
    Process.send_after(self(), :refresh_stats, 5_000)
  end

  defp initial_stats do
    %{
      http_requests: 0,
      sse_connections: 0,
      websocket_channels: 0,
      total_events: 0,
      dropped_messages: 0,
      avg_latency_ms: 0
    }
  end

  defp default_chaos_config do
    %{
      delay_ms: 0,
      jitter_ms: 0,
      drop_rate: 0.0
    }
  end

  defp update_events(socket, event) do
    events = [event | socket.assigns.recent_events]
    events = Enum.take(events, socket.assigns.max_events)
    assign(socket, :recent_events, events)
  end

  defp create_event(protocol, type, data) do
    %{
      id: generate_event_id(),
      protocol: protocol,
      type: type,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp generate_session_id do
    "mirror-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp generate_event_id do
    "evt-" <> Base.encode16(:crypto.strong_rand_bytes(4), case: :lower)
  end

  defp test_http_echo(chaos_config, _params) do
    # Use Req for HTTP requests (modern HTTP client)
    url = "http://localhost:4000/api/mirror/echo"

    body = %{
      test: "data",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      chaos_delay_ms: chaos_config.delay_ms,
      chaos_jitter_ms: chaos_config.jitter_ms,
      chaos_drop_rate: chaos_config.drop_rate
    }

    case Req.post(url, json: body) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: status, body: response_body}} ->
        {:error, "HTTP #{status}: #{inspect(response_body)}"}

      {:error, reason} ->
        {:error, inspect(reason)}
    end
  rescue
    e ->
      {:error, "Exception: #{inspect(e)}"}
  end

  defp fetch_current_stats do
    # Returns mock stats for demo purposes - will be replaced with actual telemetry
    %{
      http_requests: :rand.uniform(1000),
      sse_connections: :rand.uniform(50),
      websocket_channels: :rand.uniform(100),
      total_events: :rand.uniform(10_000),
      dropped_messages: :rand.uniform(50),
      avg_latency_ms: :rand.uniform(100)
    }
  end

  defp parse_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> default
    end
  end

  defp parse_integer(value, _default) when is_integer(value), do: value
  defp parse_integer(_, default), do: default

  defp parse_float(value, default) when is_binary(value) do
    case Float.parse(value) do
      {float, _} -> float
      :error -> default
    end
  end

  defp parse_float(value, _default) when is_float(value), do: value
  defp parse_float(_, default), do: default

  # ============================================================================
  # Template Helpers
  # ============================================================================

  defp protocol_color("http"), do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20"
  defp protocol_color("sse"), do: "border-green-500 bg-green-50 dark:bg-green-900/20"
  defp protocol_color("websocket"), do: "border-purple-500 bg-purple-50 dark:bg-purple-900/20"
  defp protocol_color(_), do: "border-gray-500 bg-gray-50 dark:bg-gray-900/20"

  defp protocol_badge("http"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp protocol_badge("sse"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp protocol_badge("websocket"), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"

  defp protocol_badge(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
end
