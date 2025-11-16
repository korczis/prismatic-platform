defmodule PrismaticWeb.OsintTimelineLive do
  @moduledoc """
  Chronological timeline view for person's activities and events.

  Features:
  - Chronological timeline of all activities
  - Event filtering by type (political, business, legal, media)
  - Interactive timeline navigation
  - Event details and document linking
  - Export timeline data
  - Time range filtering
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.OSINT.Investigations

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => investigation_id}, _session, socket) do
    case Investigations.get_investigation(investigation_id) do
      {:ok, investigation} ->
        if connected?(socket) do
          PubSub.subscribe(Prismatic.PubSub, "osint:investigation:#{investigation.investigation_id}")
        end

        timeline_events = build_timeline_events(investigation)

        {:ok,
         socket
         |> assign(:page_title, "Timeline: #{investigation.target_name}")
         |> assign(:investigation, investigation)
         |> assign(:timeline_events, timeline_events)
         |> assign(:filtered_events, timeline_events)
         |> assign(:filter_type, "all")
         |> assign(:selected_event, nil)
         |> assign(:time_range, "all")
         |> assign(:sort_order, "desc")}

      {:error, _} ->
        {:ok,
         socket
         |> put_flash(:error, "Investigation not found")
         |> push_navigate(to: ~p"/osint/investigate")}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_events", %{"type" => type}, socket) do
    filtered_events = filter_events_by_type(socket.assigns.timeline_events, type)

    {:noreply,
     socket
     |> assign(:filter_type, type)
     |> assign(:filtered_events, filtered_events)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_time_range", %{"range" => range}, socket) do
    filtered_events = filter_events_by_time(socket.assigns.timeline_events, range)

    {:noreply,
     socket
     |> assign(:time_range, range)
     |> assign(:filtered_events, filtered_events)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort_events", %{"order" => order}, socket) do
    sorted_events = sort_events(socket.assigns.filtered_events, order)

    {:noreply,
     socket
     |> assign(:sort_order, order)
     |> assign(:filtered_events, sorted_events)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_event", %{"id" => event_id}, socket) do
    event = Enum.find(socket.assigns.timeline_events, fn e -> e.id == event_id end)

    {:noreply, assign(socket, :selected_event, event)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_timeline", %{"format" => format}, socket) do
    export_data = generate_timeline_export(socket.assigns.filtered_events, format)

    {:noreply,
     push_event(socket, "download", %{
       filename: "timeline_#{socket.assigns.investigation.investigation_id}.#{format}",
       content: export_data,
       mime_type: export_mime_type(format)
     })}
  end

  @impl true
  def handle_info({:timeline_updated, investigation_id}, socket) do
    if socket.assigns.investigation.investigation_id == investigation_id do
      case Investigations.get_investigation_by_investigation_id(investigation_id) do
        {:ok, updated_investigation} ->
          timeline_events = build_timeline_events(updated_investigation)
          filtered_events = filter_events_by_type(timeline_events, socket.assigns.filter_type)

          {:noreply,
           socket
           |> assign(:investigation, updated_investigation)
           |> assign(:timeline_events, timeline_events)
           |> assign(:filtered_events, filtered_events)}

        {:error, _} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  # Private Functions

  defp build_timeline_events(investigation) do
    results = get_in(investigation.metadata, ["results"]) || %{}

    # Collect all events from different sources
    events =
      []
      |> add_political_events(results)
      |> add_business_events(results)
      |> add_legal_events(results)
      |> add_media_events(results)
      |> add_property_events(results)
      |> Enum.sort_by(& &1.date, {:desc, Date})

    events
  end

  defp add_political_events(events, results) do
    political_events =
      get_in(results, ["political", "events"]) ||
        Enum.map([], fn event ->
          %{
            id: event["id"] || "pol_#{:rand.uniform(100_000)}",
            type: "political",
            date: parse_date(event["date"]),
            title: event["title"] || "Political Event",
            description: event["description"],
            location: event["location"],
            metadata: event
          }
        end)

    events ++ political_events
  end

  defp add_business_events(events, results) do
    business_events =
      get_in(results, ["business", "events"]) ||
        Enum.map([], fn event ->
          %{
            id: event["id"] || "biz_#{:rand.uniform(100_000)}",
            type: "business",
            date: parse_date(event["date"]),
            title: event["title"] || "Business Event",
            description: event["description"],
            company: event["company"],
            metadata: event
          }
        end)

    events ++ business_events
  end

  defp add_legal_events(events, results) do
    legal_events =
      get_in(results, ["legal", "events"]) ||
        Enum.map([], fn event ->
          %{
            id: event["id"] || "legal_#{:rand.uniform(100_000)}",
            type: "legal",
            date: parse_date(event["date"]),
            title: event["title"] || "Legal Proceeding",
            description: event["description"],
            court: event["court"],
            case_number: event["case_number"],
            metadata: event
          }
        end)

    events ++ legal_events
  end

  defp add_media_events(events, results) do
    media_events =
      get_in(results, ["media", "news"]) ||
        Enum.map([], fn event ->
          %{
            id: event["id"] || "media_#{:rand.uniform(100_000)}",
            type: "media",
            date: parse_date(event["date"]),
            title: event["title"] || "Media Mention",
            description: event["excerpt"],
            source: event["source"],
            url: event["url"],
            metadata: event
          }
        end)

    events ++ media_events
  end

  defp add_property_events(events, results) do
    property_events =
      get_in(results, ["property", "events"]) ||
        Enum.map([], fn event ->
          %{
            id: event["id"] || "prop_#{:rand.uniform(100_000)}",
            type: "property",
            date: parse_date(event["date"]),
            title: event["title"] || "Property Transaction",
            description: event["description"],
            property_type: event["property_type"],
            metadata: event
          }
        end)

    events ++ property_events
  end

  defp parse_date(nil), do: Date.utc_today()

  defp parse_date(%Date{} = date), do: date

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      {:error, _} -> Date.utc_today()
    end
  end

  defp parse_date(_), do: Date.utc_today()

  defp filter_events_by_type(events, "all"), do: events

  defp filter_events_by_type(events, type) do
    Enum.filter(events, fn event -> event.type == type end)
  end

  defp filter_events_by_time(events, "all"), do: events

  defp filter_events_by_time(events, "last_year") do
    one_year_ago = Date.add(Date.utc_today(), -365)
    Enum.filter(events, fn event -> Date.compare(event.date, one_year_ago) != :lt end)
  end

  defp filter_events_by_time(events, "last_month") do
    one_month_ago = Date.add(Date.utc_today(), -30)
    Enum.filter(events, fn event -> Date.compare(event.date, one_month_ago) != :lt end)
  end

  defp filter_events_by_time(events, "last_week") do
    one_week_ago = Date.add(Date.utc_today(), -7)
    Enum.filter(events, fn event -> Date.compare(event.date, one_week_ago) != :lt end)
  end

  defp sort_events(events, "asc"), do: Enum.sort_by(events, & &1.date, {:asc, Date})
  defp sort_events(events, "desc"), do: Enum.sort_by(events, & &1.date, {:desc, Date})

  defp generate_timeline_export(events, "json") do
    Jason.encode!(events, pretty: true)
  end

  defp generate_timeline_export(events, "csv") do
    headers = "Date,Type,Title,Description\n"

    rows =
      Enum.map_join(events, fn event ->
        "#{event.date},#{event.type},\"#{event.title}\",\"#{event.description || ""}\"\n"
      end)

    headers <> rows
  end

  defp export_mime_type("json"), do: "application/json"
  defp export_mime_type("csv"), do: "text/csv"
  defp export_mime_type(_), do: "application/octet-stream"

  # Template Helper Functions

  defp format_date(date) do
    Calendar.strftime(date, "%d.%m.%Y")
  end

  defp event_type_badge(type) do
    case type do
      "political" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "business" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "legal" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "media" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "property" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
    end
  end

  defp event_icon(type) do
    case type do
      "political" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"/>)

      "business" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 13.255A23.931 23.931 0 0112 15c-3.183 0-6.22-.62-9-1.745M16 6V4a2 2 0 00-2-2h-4a2 2 0 00-2 2v2m4 6h.01M5 20h14a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"/>)

      "legal" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 6l3 1m0 0l-3 9a5.002 5.002 0 006.001 0M6 7l3 9M6 7l6-2m6 2l3-1m-3 1l-3 9a5.002 5.002 0 006.001 0M18 7l3 9m-3-9l-6-2m0-2v2m0 16V5m0 16H9m3 0h3"/>)

      "media" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 20H5a2 2 0 01-2-2V6a2 2 0 012-2h10a2 2 0 012 2v1m2 13a2 2 0 01-2-2V7m2 13a2 2 0 002-2V9a2 2 0 00-2-2h-2m-4-3H9M7 16h6M7 8h6v4H7V8z"/>)

      "property" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"/>)

      _ ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"/>)
    end
  end

  defp group_events_by_year(events) do
    events
    |> Enum.group_by(fn event -> event.date.year end)
    |> Enum.sort_by(fn {year, _} -> year end, :desc)
  end
end
