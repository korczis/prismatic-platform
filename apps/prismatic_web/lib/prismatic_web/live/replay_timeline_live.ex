defmodule PrismaticWeb.ReplayTimelineLive do
  @moduledoc """
  Replay Timeline LiveView for session visualization and playback.

  Provides a comprehensive interface for viewing, analyzing, and replaying recorded
  sessions from the Knowledge system. Features interactive timeline, event filtering,
  state reconstruction, and performance analytics.

  ## Features

  - **Interactive Timeline**: Visual timeline with event markers and navigation
  - **Session Replay**: Step-by-step or real-time session playback
  - **Event Filtering**: Filter events by type, time range, or content
  - **State Inspection**: View session state at any point in time
  - **Performance Analysis**: Response times, token counts, provider metrics
  - **Export Options**: Export session data in various formats
  - **Search Capability**: Search events by content or metadata
  - **Multi-Session Comparison**: Compare multiple sessions side-by-side

  ## Usage

      # Navigate to /replay
      # Select a session from the list
      # Use timeline controls to navigate through events
      # Filter events by type or search content
      # Export session data or insights

  ## Architecture

  - Integrates with `Prismatic.KnowledgeLoader` for session data
  - Uses Phoenix PubSub for real-time replay updates
  - Maintains replay state in LiveView assigns
  - Provides JavaScript hooks for timeline interaction
  - Streams events for large sessions
  """
  use PrismaticWeb, :live_view

  alias Prismatic.KnowledgeLoader

  require Logger

  # ZERO: Bounded allowlists for safe atom conversion from user input
  @known_replay_modes %{"realtime" => :realtime, "step" => :step, "fast" => :fast, "slow" => :slow}
  @known_timeline_views %{"timeline" => :timeline, "table" => :table, "graph" => :graph, "compact" => :compact}
  @known_event_types %{
    "query" => :query,
    "response" => :response,
    "error" => :error,
    "info" => :info,
    "warning" => :warning,
    "debug" => :debug,
    "system" => :system,
    "user" => :user,
    "tool_call" => :tool_call,
    "tool_result" => :tool_result,
    "thinking" => :thinking
  }

  @event_types [
    %{id: :user_message, name: "User Messages", icon: "user", color: "blue"},
    %{id: :llm_response, name: "LLM Responses", icon: "cpu-chip", color: "green"},
    %{id: :ui_event, name: "UI Events", icon: "cursor-arrow-ripple", color: "gray"},
    %{id: :system_event, name: "System Events", icon: "cog-6-tooth", color: "purple"},
    %{id: :error_event, name: "Errors", icon: "exclamation-triangle", color: "red"}
  ]

  @replay_modes [
    %{id: :live, name: "Live", description: "Real-time playback with original timing"},
    %{id: :debug, name: "Debug", description: "Step-by-step with detailed inspection"},
    %{id: :fast, name: "Fast", description: "Accelerated playback for overview"},
    %{id: :analysis, name: "Analysis", description: "Playback with performance metrics"}
  ]

  @items_per_page 50

  ## LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Session Replay")
      |> assign(:sessions, [])
      |> assign(:selected_session, nil)
      |> assign(:session_data, nil)
      |> assign(:events, [])
      |> assign(:filtered_events, [])
      |> assign(:current_event, nil)
      |> assign(:current_position, 0)
      |> assign(:replay_id, nil)
      |> assign(:replay_state, nil)
      |> assign(:is_playing, false)
      |> assign(:replay_mode, :debug)
      |> assign(:replay_speed, 1.0)
      |> assign(:event_filter, [])
      |> assign(:search_query, "")
      |> assign(:show_event_details, false)
      |> assign(:selected_event, nil)
      |> assign(:timeline_view, :timeline)
      |> assign(:page, 1)
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:event_types, @event_types)
      |> assign(:replay_modes, @replay_modes)
      |> assign(:items_per_page, @items_per_page)
      |> load_sessions()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"session_id" => session_id}, _uri, socket) do
    socket =
      socket
      |> assign(:selected_session, session_id)
      |> load_session_data(session_id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  ## Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_session", %{"session_id" => session_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/replay/#{session_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_replay", %{"mode" => mode}, socket) do
    replay_mode = Map.get(@known_replay_modes, mode, :realtime)

    case KnowledgeLoader.start_replay(socket.assigns.selected_session, %{
           mode: replay_mode,
           speed: socket.assigns.replay_speed,
           subscriber: self(),
           event_filter: socket.assigns.event_filter
         }) do
      {:ok, replay_id} ->
        socket =
          socket
          |> assign(:replay_id, replay_id)
          |> assign(:replay_mode, replay_mode)
          |> assign(:is_playing, true)
          |> assign(:error, nil)

        {:noreply, socket}

      {:error, reason} ->
        error_msg = "Failed to start replay: #{inspect(reason)}"
        {:noreply, assign(socket, :error, error_msg)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_replay", _params, socket) do
    if socket.assigns.replay_id do
      KnowledgeLoader.stop_replay(socket.assigns.replay_id)
    end

    socket =
      socket
      |> assign(:replay_id, nil)
      |> assign(:replay_state, nil)
      |> assign(:is_playing, false)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("next_event", _params, socket) do
    if socket.assigns.replay_id do
      case KnowledgeLoader.next_event(socket.assigns.replay_id) do
        {:ok, event} ->
          socket =
            socket
            |> assign(:current_event, event)
            |> assign(:current_position, socket.assigns.current_position + 1)
            |> update_replay_state()

          {:noreply, socket}

        {:error, :end_of_session} ->
          {:noreply, assign(socket, :error, "End of session reached")}

        {:error, reason} ->
          error_msg = "Failed to get next event: #{inspect(reason)}"
          {:noreply, assign(socket, :error, error_msg)}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("previous_event", _params, socket) do
    if socket.assigns.replay_id do
      case KnowledgeLoader.previous_event(socket.assigns.replay_id) do
        {:ok, event} ->
          socket =
            socket
            |> assign(:current_event, event)
            |> assign(:current_position, max(0, socket.assigns.current_position - 1))
            |> update_replay_state()

          {:noreply, socket}

        {:error, :beginning_of_session} ->
          {:noreply, assign(socket, :error, "Beginning of session reached")}

        {:error, reason} ->
          error_msg = "Failed to get previous event: #{inspect(reason)}"
          {:noreply, assign(socket, :error, error_msg)}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("seek_to_position", %{"position" => position_str}, socket) do
    case Integer.parse(position_str) do
      {position, ""} when position >= 0 ->
        do_seek(socket, position)

      _ ->
        {:noreply, assign(socket, :error, "Invalid position")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_event_filter", %{"event_type" => event_type_str}, socket) do
    event_type = Map.get(@known_event_types, event_type_str, :unknown)
    current_filter = socket.assigns.event_filter

    updated_filter =
      if event_type in current_filter do
        List.delete(current_filter, event_type)
      else
        [event_type | current_filter]
      end

    socket =
      socket
      |> assign(:event_filter, updated_filter)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_search", %{"search" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_event", %{"event_id" => event_id}, socket) do
    selected_event =
      Enum.find(socket.assigns.filtered_events, fn event ->
        event["id"] == event_id
      end)

    socket =
      socket
      |> assign(:selected_event, selected_event)
      |> assign(:show_event_details, true)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_event_details", _params, socket) do
    socket =
      socket
      |> assign(:show_event_details, false)
      |> assign(:selected_event, nil)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_timeline_view", %{"view" => view}, socket) do
    timeline_view = Map.get(@known_timeline_views, view, :timeline)
    {:noreply, assign(socket, :timeline_view, timeline_view)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_session", %{"format" => format}, socket) do
    if socket.assigns.session_data do
      case export_session_data(socket.assigns.session_data, format) do
        {:ok, _content} ->
          # In a real implementation, this would trigger a download
          Logger.info("Session exported", format: format, session_id: socket.assigns.selected_session)
          {:noreply, socket}

        {:error, reason} ->
          error_msg = "Export failed: #{inspect(reason)}"
          {:noreply, assign(socket, :error, error_msg)}
      end
    else
      {:noreply, assign(socket, :error, "No session data to export")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_more", _params, socket) do
    socket =
      socket
      |> assign(:page, socket.assigns.page + 1)
      |> load_more_events()

    {:noreply, socket}
  end

  @spec do_seek(Phoenix.LiveView.Socket.t(), non_neg_integer()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  defp do_seek(%{assigns: %{replay_id: nil}} = socket, _position) do
    {:noreply, socket}
  end

  defp do_seek(socket, position) do
    case KnowledgeLoader.seek_to_event(socket.assigns.replay_id, position) do
      {:ok, state} ->
        {:noreply,
         socket
         |> assign(:current_position, position)
         |> assign(:replay_state, state)
         |> assign(:error, nil)}

      {:error, reason} ->
        {:noreply, assign(socket, :error, "Failed to seek: #{inspect(reason)}")}
    end
  end

  ## Info Handlers (PubSub from Replay)

  @impl true
  def handle_info({:replay_event, event}, socket) do
    socket =
      socket
      |> assign(:current_event, event)
      |> assign(:current_position, event["sequence"])
      |> update_replay_state()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:replay_seek, position, state}, socket) do
    socket =
      socket
      |> assign(:current_position, position)
      |> assign(:replay_state, state)

    {:noreply, socket}
  end

  ## Private Functions

  defp load_sessions(socket) do
    case KnowledgeLoader.list_sessions(limit: 100) do
      {:ok, sessions} ->
        assign(socket, :sessions, sessions)

      {:error, reason} ->
        error_msg = "Failed to load sessions: #{inspect(reason)}"
        assign(socket, :error, error_msg)
    end
  end

  defp load_session_data(socket, session_id) do
    assign(socket, :loading, true)

    case KnowledgeLoader.load_session(session_id) do
      {:ok, session_data} ->
        filtered_events =
          apply_event_filters(session_data.events, socket.assigns.event_filter, socket.assigns.search_query)

        socket
        |> assign(:session_data, session_data)
        |> assign(:events, session_data.events)
        |> assign(:filtered_events, filtered_events)
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:error, reason} ->
        error_msg = "Failed to load session: #{inspect(reason)}"

        socket
        |> assign(:loading, false)
        |> assign(:error, error_msg)
    end
  end

  defp apply_filters(socket) do
    if socket.assigns.session_data do
      filtered_events =
        apply_event_filters(
          socket.assigns.events,
          socket.assigns.event_filter,
          socket.assigns.search_query
        )

      assign(socket, :filtered_events, filtered_events)
    else
      socket
    end
  end

  defp apply_event_filters(events, event_filter, search_query) do
    events
    |> filter_by_types(event_filter)
    |> filter_by_search(search_query)
  end

  defp filter_by_types(events, []), do: events

  defp filter_by_types(events, event_filter) do
    Enum.filter(events, fn event ->
      Map.get(@known_event_types, event["type"], :unknown) in event_filter
    end)
  end

  defp filter_by_search(events, ""), do: events

  defp filter_by_search(events, search_query) do
    query_lower = String.downcase(search_query)

    Enum.filter(events, fn event ->
      event_text = event["data"] |> inspect() |> String.downcase()
      String.contains?(event_text, query_lower)
    end)
  end

  defp update_replay_state(socket) do
    if socket.assigns.replay_id do
      case KnowledgeLoader.get_replay_state(socket.assigns.replay_id) do
        {:ok, replay_state} ->
          assign(socket, :replay_state, replay_state)

        {:error, _reason} ->
          socket
      end
    else
      socket
    end
  end

  defp load_more_events(socket) do
    # Implement pagination for large sessions
    # For now, just return the socket unchanged
    socket
  end

  defp export_session_data(session_data, format) do
    case format do
      "json" ->
        {:ok, Jason.encode!(session_data, pretty: true)}

      "csv" ->
        {:ok, export_events_as_csv(session_data.events)}

      "timeline" ->
        {:ok, export_timeline_html(session_data)}

      _ ->
        {:error, :unsupported_format}
    end
  end

  defp export_events_as_csv(events) do
    headers = "sequence,type,timestamp,content\n"

    rows =
      Enum.map_join(events, "\n", fn event ->
        content =
          case event["data"] do
            %{"content" => text} when is_binary(text) ->
              String.replace(text, ~r/["\n\r]/, " ")

            _ ->
              inspect(event["data"])
          end

        "#{event["sequence"]},#{event["type"]},#{event["timestamp"]},\"#{content}\""
      end)

    headers <> rows
  end

  # FLLM:CSS_OK — standalone HTML timeline export served as a download. The
  # output is rendered outside the platform layout (no Tailwind available),
  # so inline <style> is required for self-contained export.
  defp export_timeline_html(session_data) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Session Timeline - #{session_data.session_id}</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .event { margin: 10px 0; padding: 10px; border-left: 4px solid #ccc; }
        .user-message { border-left-color: #3b82f6; }
        .llm-response { border-left-color: #10b981; }
        .timestamp { color: #666; font-size: 0.9em; }
      </style>
    </head>
    <body>
      <h1>Session Timeline</h1>
      <p>Session ID: #{session_data.session_id}</p>
      <p>Events: #{length(session_data.events)}</p>

      #{Enum.map_join(session_data.events, "\n", &format_event_html/1)}
    </body>
    </html>
    """
  end

  defp format_event_html(event) do
    class =
      case event["type"] do
        "user_message" -> "user-message"
        "llm_response" -> "llm-response"
        _ -> ""
      end

    content =
      case event["data"] do
        %{"content" => text} when is_binary(text) -> text
        _ -> inspect(event["data"])
      end

    """
    <div class="event #{class}">
      <div class="timestamp">#{event["timestamp"]} - #{event["type"]}</div>
      <div>#{content}</div>
    </div>
    """
  end

  defp format_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> Calendar.strftime(dt, "%H:%M:%S")
      _ -> timestamp
    end
  end

  defp format_timestamp(_), do: ""

  defp format_duration(start_time, end_time) when is_binary(start_time) and is_binary(end_time) do
    with {:ok, start_dt, _} <- DateTime.from_iso8601(start_time),
         {:ok, end_dt, _} <- DateTime.from_iso8601(end_time) do
      diff_ms = DateTime.diff(end_dt, start_dt, :millisecond)
      format_duration_ms(diff_ms)
    else
      _ -> ""
    end
  end

  defp format_duration(_, _), do: ""

  defp format_duration_ms(duration_ms) when is_number(duration_ms) do
    cond do
      duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms < 60_000 -> "#{Float.round(duration_ms / 1000, 1)}s"
      true -> "#{Float.round(duration_ms / 60_000, 1)}m"
    end
  end

  defp format_duration_ms(_), do: ""

  defp event_type_info(event_type) do
    Enum.find(@event_types, fn type -> type.id == event_type end) ||
      %{id: event_type, name: to_string(event_type), icon: "document", color: "gray"}
  end

  defp calculate_progress(current_position, total_events) when total_events > 0 do
    Float.round(current_position / total_events * 100, 1)
  end

  defp calculate_progress(_, _), do: 0.0

  defp truncate_text(text, max_length) when is_binary(text) and is_integer(max_length) do
    if String.length(text) > max_length do
      String.slice(text, 0, max_length) <> "..."
    else
      text
    end
  end

  defp truncate_text(_, _), do: ""

  defp format_event_content(event) do
    case event["data"] do
      %{"content" => content} when is_binary(content) ->
        truncate_text(content, 150)

      %{"type" => type} ->
        "#{type} event"

      data when is_map(data) ->
        keys = data |> Map.keys() |> Enum.take(3) |> Enum.join(", ")
        "Event with: #{keys}"

      _ ->
        "Event data"
    end
  end

  defp session_duration(session_data) do
    case session_data.metadata do
      %{"started_at" => started, "completed_at" => completed} ->
        format_duration(started, completed)

      %{"started_at" => started} ->
        # Session might still be running or incomplete
        now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        format_duration(started, now)

      _ ->
        ""
    end
  end

  defp event_icon_class(event_type) do
    type_info = event_type_info(event_type)
    "text-#{type_info.color}-500"
  end

  defp progress_bar_color(progress) do
    cond do
      progress < 25 -> "bg-red-500"
      progress < 50 -> "bg-yellow-500"
      progress < 75 -> "bg-blue-500"
      true -> "bg-green-500"
    end
  end
end
