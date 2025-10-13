defmodule PrismaticWeb.IdeLive.Transcript do
  @moduledoc """
  Transcript component for IDE workspace.

  Live event stream showing:
  - Turn completions and streaming progress
  - Blackboard fact extractions
  - Agent runs and provider calls
  - Telemetry events and errors
  - Cost tracking and usage metrics

  Features:
  - Real-time event streaming
  - Filters by type, provider, model, error, cost threshold
  - Search functionality
  - Export to Markdown and NDJSON
  - Auto-scroll with manual override
  - Event details expansion
  """

  use PrismaticWeb, :live_component

  require Logger

  @impl true
  def mount(socket) do
    {:ok,
     assign(socket,
       events: [],
       filters: %{
         type: "all",
         provider: "all",
         model: "all",
         show_errors: true,
         min_cost: nil
       },
       search_query: "",
       auto_scroll: true,
       expanded_events: MapSet.new(),
       export_format: "markdown"
     )}
  end

  @impl true
  def update(%{action: :stream_chunk, data: %{stream_ref: stream_ref, chunk: chunk}}, socket) do
    event = %{
      id: generate_event_id(),
      type: "stream_chunk",
      timestamp: DateTime.utc_now(),
      stream_ref: stream_ref,
      content: chunk.content,
      metadata: %{
        turn_id: chunk.turn_id,
        done: chunk.done?
      }
    }

    socket = add_event(socket, event)
    {:ok, socket}
  end

  @impl true
  def update(%{action: :stream_done, data: %{stream_ref: stream_ref, response: response}}, socket) do
    event = %{
      id: generate_event_id(),
      type: "stream_done",
      timestamp: DateTime.utc_now(),
      stream_ref: stream_ref,
      content: "Stream completed",
      metadata: %{
        usage: response.usage,
        model: response.model,
        total_tokens: Map.get(response.usage, "total_tokens", 0)
      }
    }

    socket = add_event(socket, event)
    {:ok, socket}
  end

  @impl true
  def update(%{action: :stream_started, data: payload}, socket) do
    event = %{
      id: generate_event_id(),
      type: "stream_started",
      timestamp: DateTime.utc_now(),
      content: "Stream started",
      metadata: payload
    }

    socket = add_event(socket, event)
    {:ok, socket}
  end

  @impl true
  def update(%{action: :add_event, data: event_data}, socket) do
    event =
      Map.merge(
        %{
          id: generate_event_id(),
          timestamp: DateTime.utc_now()
        },
        event_data
      )

    socket = add_event(socket, event)
    {:ok, socket}
  end

  @impl true
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  @impl true
  def handle_event("filter:update", %{"field" => field, "value" => value}, socket) do
    filters = put_in(socket.assigns.filters[String.to_atom(field)], value)
    socket = assign(socket, filters: filters)
    socket = filter_events(socket)

    {:noreply, socket}
  end

  @impl true
  def handle_event("search:update", %{"query" => query}, socket) do
    socket = assign(socket, search_query: query)
    socket = filter_events(socket)

    {:noreply, socket}
  end

  @impl true
  def handle_event("event:expand", %{"event_id" => event_id}, socket) do
    expanded = MapSet.put(socket.assigns.expanded_events, event_id)
    {:noreply, assign(socket, expanded_events: expanded)}
  end

  @impl true
  def handle_event("event:collapse", %{"event_id" => event_id}, socket) do
    expanded = MapSet.delete(socket.assigns.expanded_events, event_id)
    {:noreply, assign(socket, expanded_events: expanded)}
  end

  @impl true
  def handle_event("auto_scroll:toggle", _params, socket) do
    {:noreply, assign(socket, auto_scroll: not socket.assigns.auto_scroll)}
  end

  @impl true
  def handle_event("export", %{"format" => format}, socket) do
    case export_events(socket.assigns.events, format) do
      {:ok, content} ->
        # TODO: Trigger download
        Logger.info("Export generated: #{byte_size(content)} bytes in #{format} format")
        {:noreply, put_flash(socket, :info, "Export generated successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{reason}")}
    end
  end

  @impl true
  def handle_event("clear", _params, socket) do
    {:noreply, assign(socket, events: [])}
  end

  # Private functions

  defp add_event(socket, event) do
    events = [event | socket.assigns.events]
    # Keep only last 1000 events to prevent memory issues
    events = Enum.take(events, 1000)

    socket = assign(socket, events: events)
    filter_events(socket)
  end

  defp filter_events(socket) do
    %{filters: filters, search_query: query, events: all_events} = socket.assigns

    filtered_events =
      all_events
      |> filter_by_type(filters.type)
      |> filter_by_provider(filters.provider)
      |> filter_by_model(filters.model)
      |> filter_by_errors(filters.show_errors)
      |> filter_by_cost(filters.min_cost)
      |> filter_by_search(query)

    assign(socket, filtered_events: filtered_events)
  end

  defp filter_by_type(events, "all"), do: events
  defp filter_by_type(events, type), do: Enum.filter(events, &(&1.type == type))

  defp filter_by_provider(events, "all"), do: events

  defp filter_by_provider(events, provider) do
    Enum.filter(events, fn event ->
      get_in(event, [:metadata, :provider]) == provider
    end)
  end

  defp filter_by_model(events, "all"), do: events

  defp filter_by_model(events, model) do
    Enum.filter(events, fn event ->
      get_in(event, [:metadata, :model]) == model
    end)
  end

  defp filter_by_errors(events, true), do: events

  defp filter_by_errors(events, false) do
    Enum.filter(events, &(&1.type != "error"))
  end

  defp filter_by_cost(events, nil), do: events

  defp filter_by_cost(events, min_cost) when is_binary(min_cost) do
    case Float.parse(min_cost) do
      {threshold, _} -> filter_by_cost(events, threshold)
      :error -> events
    end
  end

  defp filter_by_cost(events, min_cost) when is_number(min_cost) do
    Enum.filter(events, fn event ->
      case get_in(event, [:metadata, :cost]) do
        cost when is_number(cost) -> cost >= min_cost
        _ -> true
      end
    end)
  end

  defp filter_by_search(events, ""), do: events

  defp filter_by_search(events, query) do
    query_lower = String.downcase(query)

    Enum.filter(events, fn event ->
      content_match = String.contains?(String.downcase(event.content), query_lower)
      type_match = String.contains?(String.downcase(event.type), query_lower)
      content_match or type_match
    end)
  end

  defp export_events(events, "markdown") do
    content =
      events
      |> Enum.reverse()
      |> Enum.map_join("\n\n", &format_event_markdown/1)

    header = """
    # Prismatic IDE Transcript Export

    Generated at: #{DateTime.to_iso8601(DateTime.utc_now())}
    Total events: #{length(events)}

    ---

    """

    {:ok, header <> content}
  end

  defp export_events(events, "ndjson") do
    content =
      events
      |> Enum.reverse()
      |> Enum.map_join("\n", &Jason.encode!/1)

    {:ok, content}
  end

  defp export_events(_events, format) do
    {:error, "Unsupported format: #{format}"}
  end

  defp format_event_markdown(event) do
    timestamp = event.timestamp |> DateTime.to_time() |> Time.to_string()

    """
    ## #{timestamp} - #{String.upcase(event.type)}

    #{event.content}

    **Metadata:**
    #{format_metadata_markdown(event.metadata)}
    """
  end

  defp format_metadata_markdown(metadata) when is_map(metadata) do
    Enum.map_join(metadata, "\n", fn {key, value} -> "- #{key}: #{inspect(value)}" end)
  end

  defp format_metadata_markdown(_), do: ""

  defp generate_event_id do
    "event-#{System.unique_integer([:positive])}"
  end

  # NOTE: Reserved for future live event streaming feature (see render TODO)
  @doc false
  defp _get_event_icon(type) do
    case type do
      "stream_started" -> "▶"
      "stream_chunk" -> "📝"
      "stream_done" -> "✅"
      "agent_run" -> "🤖"
      "prompt_run" -> "📋"
      "thread_continue" -> "💬"
      "error" -> "❌"
      "cost_update" -> "💰"
      "blackboard_extract" -> "🧠"
      _ -> "📄"
    end
  end

  # NOTE: Reserved for future live event streaming feature (see render TODO)
  @doc false
  defp get_event_color_class(type) do
    case type do
      "stream_started" -> "text-blue-600 dark:text-blue-400"
      "stream_chunk" -> "text-gray-600 dark:text-gray-400"
      "stream_done" -> "text-green-600 dark:text-green-400"
      "agent_run" -> "text-purple-600 dark:text-purple-400"
      "prompt_run" -> "text-indigo-600 dark:text-indigo-400"
      "thread_continue" -> "text-cyan-600 dark:text-cyan-400"
      "error" -> "text-red-600 dark:text-red-400"
      "cost_update" -> "text-yellow-600 dark:text-yellow-400"
      "blackboard_extract" -> "text-pink-600 dark:text-pink-400"
      _ -> "text-gray-600 dark:text-gray-400"
    end
  end

  # NOTE: Reserved for future live event streaming feature (see render TODO)
  @doc false
  defp format_timestamp(timestamp) do
    timestamp
    |> DateTime.to_time()
    |> Time.to_string()
    |> String.slice(0, 8)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="h-full bg-black text-green-400 font-mono text-sm">
      <div class="p-4">
        <h3 class="text-lg font-semibold text-green-300">Transcript</h3>
        <p class="text-xs text-green-500">Live event stream</p>
        <!-- TODO: Implement live event streaming -->
        <div class="mt-4 text-xs">
          Transcript component coming soon...
        </div>
      </div>
    </div>
    """
  end
end
