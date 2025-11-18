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
  @spec mount(term()) :: term()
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
  @spec update(term(), term(), term(), term()) :: term()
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
  @spec update(term(), term(), term(), term()) :: term()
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
  @spec update(term(), term(), term()) :: term()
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
  @spec update(term(), term(), term()) :: term()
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
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  @impl true
  @spec handle_event(term(), term(), term(), term()) :: term()
  def handle_event("filter:update", %{"field" => field, "value" => value}, socket) do
    case parse_filter_field(field) do
      {:ok, field_atom} ->
        filters = put_in(socket.assigns.filters[field_atom], value)
        socket = assign(socket, filters: filters)
        socket = filter_events(socket)
        {:noreply, socket}

      {:error, _} ->
        # Ignore invalid filter fields
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search:update", %{"query" => query}, socket) do
    socket = assign(socket, search_query: query)
    socket = filter_events(socket)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("event:expand", %{"event_id" => event_id}, socket) do
    expanded = MapSet.put(socket.assigns.expanded_events, event_id)
    {:noreply, assign(socket, expanded_events: expanded)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("event:collapse", %{"event_id" => event_id}, socket) do
    expanded = MapSet.delete(socket.assigns.expanded_events, event_id)
    {:noreply, assign(socket, expanded_events: expanded)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("auto_scroll:toggle", _params, socket) do
    {:noreply, assign(socket, auto_scroll: not socket.assigns.auto_scroll)}
  end

  # PLAT-341: Trigger download for transcript export ✅
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export", %{"format" => format}, socket) do
    case export_events(socket.assigns.events, format) do
      {:ok, content} ->
        # Determine MIME type and file extension
        {mime_type, extension} =
          case format do
            "json" -> {"application/json", "json"}
            "csv" -> {"text/csv", "csv"}
            "txt" -> {"text/plain", "txt"}
            _ -> {"text/plain", "txt"}
          end

        # Generate filename with timestamp
        timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic) |> String.slice(0..14)
        filename = "transcript_#{timestamp}.#{extension}"

        # Trigger browser download via push_event
        socket
        |> push_event("download_file", %{
          content: content,
          filename: filename,
          mime_type: mime_type
        })
        |> put_flash(:info, "Export downloaded: #{filename}")
        |> then(&{:noreply, &1})

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear", _params, socket) do
    {:noreply, assign(socket, events: [])}
  end

  # Private functions

  # Memory-safe filter field parsing
  defp parse_filter_field(field) when field in ["type", "provider", "model", "show_errors", "min_cost"] do
    {:ok, String.to_existing_atom(field)}
  end

  defp parse_filter_field(_field), do: {:error, :invalid_field}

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

  @impl true
  @spec render(term()) :: term()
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
